#requires -Version 5.1
<#
.SYNOPSIS
    Interactive menu for WindowsCleanupSuite: choose Level and Topics, preview or apply.

.DESCRIPTION
    UX entry point. Data comes from Core\WCS.Catalog.ps1. Non-interactive mode:
      Runners\Run-Menu.ps1 -NonInteractive -Level 2 -Topics 'ServicesTasks,PrivacySettings' -Apply
    Interactive mode walks you through level selection, topic toggles and actions.

.PARAMETER Level
    Skip the interactive level menu (non-interactive). Accepts 1-4 or Safe/Balanced/Aggressive/Extreme.

.PARAMETER Topics
    Topics to run (non-interactive). Accepts topic names from the catalog (ServicesTasks,
    Privacy, PrivacySettings, AI, OneDrive, Browsers, Network, WindowsUpdates, PowerPlan,
    DNS, Maintenance, Desktop, Gaming, ExtremeExtras).

.PARAMETER Apply
    Actually change system state (requires Administrator). Creates a System Restore point first.

.PARAMETER WhatIf
    Preview without prompting/applying (scripts honor -WhatIf; useful for testing).

.PARAMETER NonInteractive
    Run without any prompts (uses -Level/-Topics or stored defaults); required with -Apply for automation.

.PARAMETER AutoApprove
    With -Apply, skip the confirmation prompt (used by NonInteractive).

.PARAMETER SavePreferences
    Write the selected level+topics to Config\UserPreferences.json (interactive defaults source).

.PARAMETER Quick
    Preview-only fast mode: skips the expensive full-machine scans (Uninstall-key
    enumeration, provisioned-package scan, recursive junk-file scan, full
    service/task enumeration). Cannot be combined with -Apply.

.PARAMETER NoParallel
    Disables the parallel preview (runspace pool); topic scripts run sequentially.

.PARAMETER MaxParallel
    Maximum number of cleanup scripts running concurrently in preview mode (default 4).

.PARAMETER ScheduleDays
    Non-interactive scheduled re-run management: N >= 1 registers the re-run task every
    N days (honoring AutoReRunDays/Level/Topics from Config\UserPreferences.json),
    0 unregisters it, -1 uses the stored AutoReRunDays. Exits after the action.

.PARAMETER Config
    JSON file with Level, Topics and Protect (names that are never touched), for example
    one written by -ExportConfig. Parameters on the command line win over the file.
    Risky items are never enabled by a file, only by -AllowRisky.

.PARAMETER ExportConfig
    Writes the effective level, topics and protection list to this file and exits.

.PARAMETER ShowAll
    Also print the items that are already in the wanted state.

.PARAMETER ReviewBackups
    Non-interactive: list all backup records (Tools\Review-WCSBackup.ps1 -List) and exit.

.EXAMPLE
    Runners\Run-Menu.ps1                                     # interactive menu
    Runners\Run-Menu.ps1 -NonInteractive -Level 2            # preview, no questions
    Runners\Run-Menu.ps1 -NonInteractive -Level 2 -Topics 'AI,Privacy' -Apply -AutoApprove
    Runners\Run-Menu.ps1 -ExportConfig my-pc.json -Level 2   # save a setup ...
    Runners\Run-Menu.ps1 -Config my-pc.json                  # ... and use it on another PC
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string[]]$Topics,

    [switch]$Apply,

    [switch]$AutoApprove,

    [switch]$NonInteractive,

    [string]$Level,

    [switch]$SavePreferences,

    [switch]$AllowRisky,

    [switch]$Quick,

    [switch]$NoParallel,

    [int]$MaxParallel = 4,

    [int]$ScheduleDays = -1,

    [switch]$ReviewBackups,

    [string]$Config,

    [string]$ExportConfig,

    [switch]$ShowAll,

    # Internal: keeps the elevated window open until the result has been read.
    [Parameter(DontShow = $true)]
    [switch]$PauseAtEnd
)

$SuiteRoot = Split-Path -Parent $PSScriptRoot

. (Join-Path $SuiteRoot 'Core\CleanupEngine.ps1')
. (Join-Path $SuiteRoot 'Core\WCS.Catalog.ps1')
. (Join-Path $SuiteRoot 'Core\WCS.UI.ps1')
. (Join-Path $SuiteRoot 'Core\WCS.Updates.ps1')
. (Join-Path $SuiteRoot 'Core\WCS.Scheduler.ps1')

$global:WCS_MenuFailed = $false

# --------------------------------------------------------------------------- helpers

function Get-WCSMenuInput {
    <# Reads ONE line and returns it trimmed. '' = user pressed Enter (accept default)
       and is returned IMMEDIATELY - retrying on empty input made Enter look ignored.
       $null is returned only when no input is available at all (EOF on piped stdin). #>
    param([string]$Prompt)

    $value = Read-Host $Prompt
    if ($null -eq $value) { return $null }
    return ([string]$value).Trim()
}

function Read-WCSPreferences {
    <#
        Level, Topics, Protect and AutoReRunDays from -Config or Config\UserPreferences.json.
        Unknown levels and topics are dropped with a warning; -Config is strict instead,
        because running something else than the file says would be a surprise.
    #>
    param([switch]$Strict)
    $file = if ($env:WCS_CONFIG) { $env:WCS_CONFIG } else { Join-Path (Get-SuiteRoot) 'Config\UserPreferences.json' }
    if (-not (Test-Path -LiteralPath $file)) { return $null }
    try {
        $content = Get-Content -Raw -LiteralPath $file -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($content)) { return $null }
        $prefs = ConvertFrom-Json -InputObject $content -ErrorAction Stop
    } catch {
        if ($Strict) { throw "Could not read '$file': $($_.Exception.Message)" }
        Write-Warning "  Could not read preferences file ($file): $($_.Exception.Message)"
        return $null
    }
    $level = $null
    if ($prefs.Level) {
        try { $level = ConvertFrom-WCSLevelInput -LevelString ([string]$prefs.Level) }
        catch { if ($Strict) { throw } else { Write-Warning "  Ignoring stored level: $($_.Exception.Message)" } }
    }
    $valid = @(Get-WCSValidTopicNames)
    $topics = @()
    foreach ($name in @($prefs.Topics | Where-Object { $_ })) {
        if ($valid -contains [string]$name) { $topics += @($valid | Where-Object { $_ -eq [string]$name }) }
        elseif ($Strict) { throw "Unknown topic '$name' in '$file'. Valid topics: $($valid -join ', ')" }
        else { Write-Warning "  Ignoring unknown stored topic '$name'" }
    }
    $days = 0
    [void][int]::TryParse([string]$prefs.AutoReRunDays, [ref]$days)
    return [pscustomobject]@{
        Level         = $level
        Topics        = [string[]]$topics
        Protect       = [string[]]@($prefs.Protect | Where-Object { $_ } | ForEach-Object { [string]$_ })
        AutoReRunDays = $days
    }
}

function Save-WCSPreferences {
    param([string]$LevelKey, [string[]]$TopicNames, [string]$Path = '')

    try {
        $file = $Path
        if (-not $file) {
            $configDir = Join-Path (Get-SuiteRoot) 'Config'
            if (-not (Test-Path $configDir)) { New-Item -ItemType Directory -Path $configDir -Force | Out-Null }
            $file = Join-Path $configDir 'UserPreferences.json'
        }
        # Keep what this run did not ask about: the re-run interval and the protection list.
        $existing = Read-WCSPreferences
        $autoDays = if ($existing -and $existing.AutoReRunDays -gt 0) { [int]$existing.AutoReRunDays } else { 7 }
        $protect = if ($existing) { @($existing.Protect) } else { @() }
        $prefs = [ordered]@{
            Level = $LevelKey; Topics = [string[]]@($TopicNames); Protect = [string[]]@($protect)
            AutoReRunDays = $autoDays; Created = (Get-Date -Format 'yyyy-MM-ddTHH:mm:ss')
        }
        # Write and rename: the scheduled run must never read a half-written file.
        $tmp = "$file.tmp"
        $prefs | ConvertTo-Json | Set-Content -LiteralPath $tmp -Encoding UTF8 -ErrorAction Stop
        Move-Item -Path $tmp -Destination $file -Force -ErrorAction Stop
        Write-Host "  Saved: $file" -ForegroundColor Green
        return $true
    } catch {
        Write-Warning "  Could not save preferences: $($_.Exception.Message)"
        return $false
    }
}

function ConvertTo-WCSTokens {
    <# Splits menu input on spaces, commas and semicolons: "1 3", "1,3" and "1, 3" are equal. #>
    param([string]$Text)
    return @($Text -split '[\s,;]+' | Where-Object { $_ })
}

function Show-WCSLevelMenu {
    param([string]$DefaultKey = '')
    Write-WCSMenuHeader 'Level' 'How thorough should the cleanup be? You can preview every level without changing anything.'
    if (-not $DefaultKey) {
        $prefs = Read-WCSPreferences
        $DefaultKey = if ($prefs -and $prefs.Level) { $prefs.Level } else { 'Safe' }
    }

    foreach ($level in (Get-WCSLevelDefinitions)) {
        $marker = if ($level.Key -eq $defaultKey) { '*' } else { ' ' }
        Write-WCSMenuItem -Key $level.Level -Marker $marker -Text $level.Label
        Write-Host "           $($level.Description)" -ForegroundColor DarkGray
    }
    Write-Host ''
    Write-Host "  1-4, Enter for $defaultKey (*), q to quit." -ForegroundColor Gray

    while ($true) {
        $choice = Get-WCSMenuInput -Prompt 'Level'
        if ($null -eq $choice -or $choice -in @('q', 'quit')) { return $null }
        if ($choice -eq '') { return $defaultKey }   # Enter = accept the default (marked with *)
        try { return (ConvertFrom-WCSLevelInput -LevelString $choice) }
        catch { Write-Host "  '$choice' is not a level. Try 1, 2, 3 or 4." -ForegroundColor Yellow }
    }
}

function Show-WCSTopicMenu {
    param([string[]]$Selection)

    $topics = @(Get-WCSTopicDefinitions)
    $selection = @($Selection)

    while ($true) {
        Write-WCSMenuHeader 'Topics' 'What should be covered? Type numbers to switch topics on or off.'
        $idx = 1
        foreach ($topic in $topics) {
            $marker = if ($selection -contains $topic.Topic) { '[x]' } else { '[ ]' }
            Write-WCSMenuItem -Key $idx -Marker $marker -Text $topic.Topic.PadRight(16) -Note $topic.Description
            $idx++
        }
        Write-Host ''
        Write-Host '  Numbers such as "1 3", [a]ll, [n]one, Enter to continue.' -ForegroundColor Gray

        $answer = Get-WCSMenuInput -Prompt 'Topics'
        if ($null -eq $answer -or $answer -eq '') { return $selection }
        if ($answer -in @('a', 'all')) { $selection = @($topics | ForEach-Object { $_.Topic }); continue }
        if ($answer -in @('n', 'none')) { $selection = @(); continue }

        foreach ($token in (ConvertTo-WCSTokens -Text $answer)) {
            $n = 0
            if (-not [int]::TryParse($token, [ref]$n) -or $n -lt 1 -or $n -gt $topics.Count) {
                Write-Host "  Ignoring '$token' (1-$($topics.Count))." -ForegroundColor Yellow
                continue
            }
            $name = $topics[$n - 1].Topic
            if ($selection -contains $name) { $selection = @($selection | Where-Object { $_ -ne $name }) }
            else { $selection += $name }
        }
    }
}

function Get-WCSCleanupJobArgs {
    <# Argument hashtable for one cleanup script invocation (splatted at the call site). #>
    param(
        [string]$Script,
        [psobject]$Level,
        [switch]$Apply,
        [switch]$AllowRisky,
        [switch]$Quick
    )
    $jobArgs = @{}
    if ($Script -eq 'Cleanups\WindowsSpeedup\Disable-ServicesAndTasks.ps1') {
        # Profile comes from the level; LoginSafe keeps only login-critical
        # services, not OneDrive/cloud app auto-start.
        $jobArgs['Profile'] = $Level.Profile
        $jobArgs['LoginSafe'] = $true
        $jobArgs['AllowRisky'] = [bool]$AllowRisky
        if ($Quick) { $jobArgs['Quick'] = $true }
    } elseif ($Script -in @('Cleanups\PrivacySettings\Disable-PrivacySettings.ps1', 'Cleanups\ExtremeExtras\Disable-ExtremeExtras.ps1',
            'Cleanups\WindowsUpdates\Disable-WindowsUpdates.ps1', 'Cleanups\PowerPlan\Enable-UltimatePerformancePlan.ps1', 'Cleanups\DesktopTweaks\Set-DesktopTweaks.ps1')) {
        $jobArgs['Level'] = $Level.Level
    } elseif ($Script -in @('Cleanups\Privacy\Disable-Privacy.ps1', 'Cleanups\Browsers\Disable-Browsers.ps1',
            'Cleanups\Network\Disable-Network.ps1', 'Cleanups\DNSReset\Disable-DNSReset.ps1')) {
        # Risky items stay off unless the user passes -AllowRisky.
        $jobArgs['AllowRisky'] = [bool]$AllowRisky
    } elseif ($Script -in @('Cleanups\InstalledSoftware\Disable-InstalledSoftware.ps1', 'Cleanups\TempAndJunkFiles\Disable-TempAndJunkFiles.ps1')) {
        $jobArgs['Level'] = $Level.Level
        if ($Quick) { $jobArgs['Quick'] = $true }
    }
    if (-not $Apply) { $jobArgs['WhatIf'] = $true }   # preview = -WhatIf, apply = run without
    return $jobArgs
}

function New-WCSTopicJobs {
    <# Expands level+topics into an ordered list of cleanup-script jobs. #>
    param(
        [ValidateSet('Safe', 'Balanced', 'Aggressive', 'Extreme')][string]$LevelKey,
        [string[]]$Topics,
        [switch]$Apply,
        [switch]$AllowRisky,
        [switch]$Quick
    )
    $level = Get-WCSLevelByKey $LevelKey
    $root = Get-SuiteRoot
    $jobs = @()
    foreach ($topicName in $Topics) {
        $topic = @(Get-WCSValidTopicByName -Topic $topicName)[0]
        if (-not $topic) {
            Write-Error "  Unknown topic: $topicName"
            $global:WCS_MenuFailed = $true
            return $null
        }
        foreach ($script in $topic.Cleanups) {
            $path = Join-Path $root $script
            if (-not (Test-Path $path)) {
                # Never run a partial apply: a missing selected script (e.g. a broken
                # launcher archive) must fail the run, not be skipped with exit 0.
                Write-Error "  Missing script: $script - aborting (incomplete suite installation?)."
                $global:WCS_MenuFailed = $true
                return $null
            }
            $jobs += [pscustomobject]@{
                Topic       = $topic.Topic
                Description = $topic.Description
                Script      = $script
                Path        = $path
                Args        = Get-WCSCleanupJobArgs -Script $script -Level $level -Apply:$Apply -AllowRisky:$AllowRisky -Quick:$Quick
            }
        }
    }
    return $jobs
}

function Write-WCSJobHeader {
    param([psobject]$Job)
    if ($Job.Topic -eq $script:WCSLastTopic) { return }
    Write-WCSMenuHeader $Job.Topic $Job.Description
    $script:WCSLastTopic = $Job.Topic
}

function Invoke-WCSSequentialCleanups {
    <#
        Apply mode: one script after the other, output as it happens. A failing item is
        reported and the script carries on with the next one, so a single protected
        registry key does not leave the rest of the topic undone.
    #>
    param([psobject[]]$Jobs, [hashtable]$Stats, [switch]$ShowAll, [System.IO.TextWriter]$Log)
    foreach ($job in $Jobs) {
        Write-WCSJobHeader -Job $job
        if ($Log) { $Log.WriteLine("=== $($job.Script) ===") }
        try {
            $argHash = $job.Args
            & $job.Path @argHash -ErrorAction Continue *>&1 |
                ForEach-Object { Write-WCSResult -Record $_ -Topic $job.Topic -Stats $Stats -ShowAll:$ShowAll -Log $Log }
        } catch {
            Write-WCSResult -Record $_ -Topic $job.Topic -Stats $Stats -Log $Log
        }
    }
}

function Invoke-WCSPreviewCleanups {
    <#
        Preview mode: every script runs with -WhatIf in its own runspace, several at a time
        (PS 5.1 has no ForEach-Object -Parallel), and is printed in menu order. Scripts
        report failures through Write-Error; a leftover exit code of a console tool they
        probed with is not a failure.
    #>
    param([psobject[]]$Jobs, [int]$MaxParallel = 4, [hashtable]$Stats, [switch]$ShowAll)

    $runnerScript = @'
param([string]$ScriptPath, [hashtable]$JobArgs)
try { & $ScriptPath @JobArgs *>&1 } catch { $_ }
'@

    $max = [Math]::Max(1, [Math]::Min($MaxParallel, $Jobs.Count))
    $pool = $null
    $instances = @()
    try {
        # Without our host, "What if:" lines cannot leak into the console.
        $pool = [runspacefactory]::CreateRunspacePool(1, $max)
        $pool.ApartmentState = 'STA'
        $pool.Open()
        $asyncs = @()
        foreach ($job in $Jobs) {
            if (-not $job.Args['WhatIf']) { throw "Internal error: $($job.Script) is not a preview job" }
            $ps = [powershell]::Create()
            $ps.RunspacePool = $pool
            [void]$ps.AddScript($runnerScript).AddArgument($job.Path).AddArgument($job.Args)
            $instances += $ps
            $asyncs += $ps.BeginInvoke()
        }
        for ($i = 0; $i -lt $Jobs.Count; $i++) {
            Write-WCSJobHeader -Job $Jobs[$i]
            try { $records = @($instances[$i].EndInvoke($asyncs[$i])) } catch { $records = @($_) }
            foreach ($record in $records) { Write-WCSResult -Record $(if ($record -is [psobject] -and $record.psobject.BaseObject) { $record.psobject.BaseObject } else { $record }) -Topic $Jobs[$i].Topic -Stats $Stats -ShowAll:$ShowAll }
        }
    } finally {
        foreach ($ps in $instances) { try { $ps.Dispose() } catch { Write-Debug $_ } }
        if ($pool) { try { $pool.Close(); $pool.Dispose() } catch { Write-Debug $_ } }
    }
}

function Invoke-WCSTopicCleanups {
    <# Runs the cleanup scripts of the selected topics (a preview without -Apply). #>
    param(
        [ValidateSet('Safe', 'Balanced', 'Aggressive', 'Extreme')][string]$LevelKey,
        [string[]]$Topics,
        [switch]$Apply,
        [switch]$AllowRisky,
        [switch]$Quick,
        [switch]$NoParallel,
        [int]$MaxParallel = 4
    )

    $jobs = @(New-WCSTopicJobs -LevelKey $LevelKey -Topics $Topics -Apply:$Apply -AllowRisky:$AllowRisky -Quick:$Quick | Where-Object { $null -ne $_ })
    if (-not $jobs.Count) { return }

    $script:WCSLastTopic = $null
    $stats = New-WCSRunStats
    if ($Apply) {
        $log = $null
        $logFile = ''
        try {
            $logsDir = Join-Path (Get-SuiteRoot) 'Logs'
            if (-not (Test-Path $logsDir)) { New-Item -ItemType Directory -Path $logsDir -Force | Out-Null }
            $logFile = Join-Path $logsDir "$(Get-Date -Format 'yyyyMMdd-HHmmss')-apply.log"
            $log = New-Object System.IO.StreamWriter($logFile, $false)
            $log.AutoFlush = $true
            $log.WriteLine("WindowsCleanupSuite $(Get-WCSVersion) - level $LevelKey - topics $($Topics -join ', ')")
        } catch { Write-Warning "  No run log: $($_.Exception.Message)"; $logFile = '' }
        try { Invoke-WCSSequentialCleanups -Jobs $jobs -Stats $stats -ShowAll:$ShowAll -Log $log }
        finally { if ($log) { $log.Dispose() } }
        Write-WCSSummary -Stats $stats -Apply -LogFile $logFile
    } else {
        $parallel = if ($NoParallel) { 1 } else { $MaxParallel }
        Invoke-WCSPreviewCleanups -Jobs $jobs -MaxParallel $parallel -Stats $stats -ShowAll:$ShowAll
        Write-WCSSummary -Stats $stats
    }
    if (-not $ShowAll -and $stats.Unchanged) { Write-Host "  $($stats.Unchanged) items are already fine and not listed (-ShowAll lists them)." -ForegroundColor DarkGray }
    if ($stats.Failed) { $global:WCS_MenuFailed = $true }
}

function Get-WCSVersion {
    $file = Join-Path (Get-SuiteRoot) 'VERSION'
    if (Test-Path $file) { return "v$((Get-Content -Raw -Path $file).Trim())" }
    return ''
}

function Show-WCSPlan {
    param([string]$LevelKey, [string[]]$Topics)
    Write-WCSMenuHeader 'Plan' "Level: $((Get-WCSLevelByKey $LevelKey).Label)   Topics: $($Topics -join ', ')"
    $protect = @(Get-SuiteUserProtectedPatterns)
    if ($protect.Count) { Write-Host "  Never touched: $($protect -join ', ')" -ForegroundColor Gray }
}

function Start-WCSElevated {
    <# Restarts the apply step with administrator rights (UAC prompt). Returns $true when started. #>
    param([string]$LevelKey, [string[]]$Topics, [switch]$AllowRisky)
    $exe = (Get-Process -Id $PID).Path
    $runner = Join-Path (Get-SuiteRoot) 'Runners\Run-Menu.ps1'
    $line = "-NoProfile -ExecutionPolicy Bypass -File `"$runner`" -Level $LevelKey -Topics `"$($Topics -join ',')`" -Apply -PauseAtEnd"
    if ($AllowRisky) { $line += ' -AllowRisky' }
    if ($ShowAll) { $line += ' -ShowAll' }
    if ($env:WCS_CONFIG) { $line += " -Config `"$($env:WCS_CONFIG)`"" }
    try {
        Start-Process -FilePath $exe -ArgumentList $line -Verb RunAs -ErrorAction Stop
        Write-Host '  Continuing in the elevated window.' -ForegroundColor Green
        return $true
    } catch {
        Write-Warning "  Could not elevate: $($_.Exception.Message)"
        return $false
    }
}

function Confirm-WCSApply {
    <# -Apply needs an explicit confirmation unless -AutoApprove is given (automation
       and the scheduled task pass -AutoApprove; action menu [2] IS the confirmation). #>
    param([switch]$AutoApprove)
    if ($AutoApprove) { return $true }
    Write-Host '  APPLY MODE: this changes system state (a System Restore point is created first).' -ForegroundColor Yellow
    $ans = Read-Host "  Type YES to apply the selected cleanups, anything else cancels"
    return ($ans -eq 'YES')
}

function New-WCSRestorePoint {
    <#
        Creates a System Restore point; returns bool. Runs in Windows PowerShell, where
        the restore-point cmdlets are native (PowerShell 7 only proxies them).
    #>
    if (-not (Test-SuiteIsAdmin)) {
        Write-Warning '  Could not create System Restore point: Administrator required.'
        return $false
    }
    Write-Host '  Creating a System Restore point...' -ForegroundColor Gray
    # Windows silently skips a restore point when the last one is younger than 24 hours
    # (SystemRestorePointCreationFrequency), so lift that limit for this one call.
    $code = @'
$ErrorActionPreference = 'Stop'
$key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
$name = 'SystemRestorePointCreationFrequency'
try {
    Enable-ComputerRestore -Drive "$env:SystemDrive\"
    $old = (Get-ItemProperty -Path $key).$name
    Set-ItemProperty -Path $key -Name $name -Value 0 -Type DWord
    try { Checkpoint-Computer -Description 'WindowsCleanupSuite - before cleanup' -RestorePointType MODIFY_SETTINGS -WarningAction Stop }
    finally {
        if ($null -ne $old) { Set-ItemProperty -Path $key -Name $name -Value $old -Type DWord }
        else { Remove-ItemProperty -Path $key -Name $name -ErrorAction SilentlyContinue }
    }
} catch { Write-Output $_.Exception.Message; exit 1 }
exit 0
'@
    $ps51 = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($code))
    try {
        $message = @(& $ps51 -NoProfile -NonInteractive -ExecutionPolicy Bypass -OutputFormat Text -EncodedCommand $encoded 2>$null)
        if ($LASTEXITCODE -eq 0) {
            Write-Host '  System Restore point created.' -ForegroundColor Green
            return $true
        }
        Write-Warning "  Could not create System Restore point: $($message -join ' ')"
    } catch { Write-Warning "  Could not create System Restore point: $($_.Exception.Message)" }
    return $false
}

function Show-WCSHelp {
    Write-WCSMenuHeader 'Help'
    Write-Host @"
  Levels decide how thorough the cleanup is, topics decide what it covers.
  A preview never changes anything. Applying creates a System Restore point, backs up
  every setting to Backups\ and writes a log to Logs\.

  Undo
    Menu action 5, or Tools\Restore-WCSBackup.ps1 [-Cleanup <name>]
    Removed Store apps are not part of the backup: reinstall them from the Store.

  Protect something
    Add names (wildcards allowed) to "Protect" in Config\UserPreferences.json:
      { "Protect": [ "Spotify*", "DbxSvc" ] }

  Command line
    Runners\Run-Menu.ps1 -NonInteractive -Level 2              preview
    Runners\Run-Menu.ps1 -NonInteractive -Level 2 -Quick       fast preview
    Runners\Run-Menu.ps1 -NonInteractive -Level 2 -Apply       apply (asks for YES)
    Runners\Run-Menu.ps1 -ExportConfig my-pc.json -Level 2     save a setup
    Runners\Run-Menu.ps1 -Config my-pc.json                    use it
    Runners\Run-Menu.ps1 -ScheduleDays 7                       repeat weekly (0 = stop)

  Risky items (printing, static DNS, network reset) only run with -AllowRisky.
"@ -ForegroundColor Gray
}

function Show-WCSActionMenu {
    param([string]$LevelKey, [string[]]$Topics)
    Write-WCSMenuHeader 'Actions' "Level: $((Get-WCSLevelByKey $LevelKey).Label), $($Topics.Count) topics"
    Write-WCSMenuItem -Key '1' -Text 'Preview'.PadRight(24) -Note 'shows what would change'
    Write-WCSMenuItem -Key '2' -Text 'Apply'.PadRight(24) -Note $(if (Test-SuiteIsAdmin) { 'creates a restore point first' } else { 'asks for administrator rights' })
    Write-WCSMenuItem -Key '3' -Text 'Update apps, then apply'.PadRight(24) -Note 'winget or Chocolatey'
    Write-WCSMenuItem -Key '4' -Text 'Schedule'.PadRight(24) -Note 'repeat automatically'
    Write-WCSMenuItem -Key '5' -Text 'Undo'.PadRight(24) -Note 'review the backups and restore them'
    Write-WCSMenuItem -Key '6' -Text 'Audit'.PadRight(24) -Note 'current state and installed software'
    Write-WCSMenuItem -Key '7' -Text 'Change level and topics'
    Write-WCSMenuItem -Key '8' -Text 'Save as my default'
    Write-WCSMenuItem -Key 'h' -Text 'Help'
    Write-WCSMenuItem -Key '0' -Text 'Exit'
    return Get-WCSMenuInput -Prompt 'Action'
}

function Invoke-WCSApply {
    <# Confirmation, restore point, cleanup. Returns $false when nothing was applied. #>
    param([string]$LevelKey, [string[]]$Topics, [switch]$AllowRisky, [switch]$AutoApprove)
    if (-not (Confirm-WCSApply -AutoApprove:$AutoApprove)) {
        Write-Warning '  Apply canceled, nothing was changed (for automation, pass -AutoApprove together with -Apply).'
        return $false
    }
    if (-not (New-WCSRestorePoint)) {
        Write-Warning '  Apply aborted: no System Restore point could be created. Turn on System Protection for the system drive and retry - applying without a safety net is not allowed.'
        return $false
    }
    Invoke-WCSTopicCleanups -LevelKey $LevelKey -Topics $Topics -Apply -AllowRisky:$AllowRisky | Out-Null
    Write-Host '  Done. Some changes need a restart or a new sign-in. Undo: menu action 5.' -ForegroundColor Green
    return $true
}

function Invoke-WCSActionMenu {
    param([string]$LevelKey, [string[]]$Topics, [switch]$AllowRisky, [switch]$Quick, [switch]$NoParallel, [int]$MaxParallel = 4)

    while ($true) {
        $choice = Show-WCSActionMenu -LevelKey $LevelKey -Topics $Topics
        if ($null -eq $choice) { return }
        switch ($choice) {
            '1' {
                Show-WCSPlan -LevelKey $LevelKey -Topics $Topics
                Invoke-WCSTopicCleanups -LevelKey $LevelKey -Topics $Topics -AllowRisky:$AllowRisky -Quick:$Quick -NoParallel:$NoParallel -MaxParallel $MaxParallel
            }
            '2' {
                Show-WCSPlan -LevelKey $LevelKey -Topics $Topics
                if (Test-SuiteIsAdmin) { $null = Invoke-WCSApply -LevelKey $LevelKey -Topics $Topics -AllowRisky:$AllowRisky }
                elseif (Start-WCSElevated -LevelKey $LevelKey -Topics $Topics -AllowRisky:$AllowRisky) { return }
            }
            '3' {
                $updates = Invoke-WCSUpdateManager
                if (-not $updates.Success) {
                    Write-Warning '  Not every update succeeded (see the log). The cleanup was not started.'
                } elseif (Test-SuiteIsAdmin) {
                    Show-WCSPlan -LevelKey $LevelKey -Topics $Topics
                    $null = Invoke-WCSApply -LevelKey $LevelKey -Topics $Topics -AllowRisky:$AllowRisky
                } elseif (Start-WCSElevated -LevelKey $LevelKey -Topics $Topics -AllowRisky:$AllowRisky) { return }
            }
            '4' {
                $prefs = Read-WCSPreferences
                $defaultDays = if ($prefs -and $prefs.AutoReRunDays -gt 0) { [int]$prefs.AutoReRunDays } else { 7 }
                $ans = Get-WCSMenuInput -Prompt "Repeat every how many days? [$defaultDays] (0 = stop repeating, q = cancel)"
                if ($null -eq $ans -or $ans -in @('q', 'quit')) { continue }
                if ($ans -eq '') { $ans = "$defaultDays" }
                $days = 0
                if (-not [int]::TryParse($ans, [ref]$days) -or $days -lt 0 -or $days -gt 365) {
                    Write-Host '  Please enter a number from 0 to 365.' -ForegroundColor Yellow
                    continue
                }
                # The scheduled run reads the saved selection, so save what is on screen.
                if ($days -gt 0 -and -not (Save-WCSPreferences -LevelKey $LevelKey -TopicNames $Topics)) { continue }
                $null = Register-WCSReRunTask -Days $days
            }
            '5' {
                $reviewTool = Join-Path (Get-SuiteRoot) 'Tools\Review-WCSBackup.ps1'
                if (Test-Path $reviewTool) { & $reviewTool | Out-Host } else { Write-Warning "  Missing: $reviewTool" }
            }
            '6' {
                foreach ($script in @('Audit\Audit-State.ps1', 'Audit\Audit-InstalledSoftware.ps1')) {
                    $path = Join-Path (Get-SuiteRoot) $script
                    if (Test-Path $path) { & $path | Out-Host }
                }
            }
            '7' {
                $newLevel = Show-WCSLevelMenu -DefaultKey $LevelKey
                if (-not $newLevel) { continue }
                $start = if ($newLevel -eq $LevelKey) { $Topics } else { @(Get-WCSDefaultTopicSelection -LevelKey $newLevel) }
                $newTopics = @(Show-WCSTopicMenu -Selection $start)
                if (-not $newTopics.Count) { Write-Host '  No topics selected - keeping the previous selection.' -ForegroundColor Yellow; continue }
                $LevelKey = $newLevel
                $Topics = $newTopics
            }
            '8' { $null = Save-WCSPreferences -LevelKey $LevelKey -TopicNames $Topics }
            'h' { Show-WCSHelp }
            { $_ -in @('', '0', 'q') } { return }   # Enter at the action menu = exit
            default { Write-Host "  '$choice' is not an action." -ForegroundColor Yellow }
        }
    }
}

function Invoke-WCSMain {
    <# Returns the process exit code. #>
    if ($Apply -and $Quick) {
        Write-Host '  ERROR: -Quick is a preview-only fast mode and cannot be combined with -Apply.' -ForegroundColor Red
        return 1
    }

    # Scheduled re-run: N registers, 0 unregisters, -1 uses AutoReRunDays.
    if ($script:WCSBound.ContainsKey('ScheduleDays')) {
        if (Register-WCSReRunTask -Days $ScheduleDays -WhatIf:$WhatIfPreference) { return 0 } else { return 1 }
    }

    if ($ReviewBackups) {
        $reviewTool = Join-Path (Get-SuiteRoot) 'Tools\Review-WCSBackup.ps1'
        if (-not (Test-Path $reviewTool)) { Write-Host "  ERROR: missing $reviewTool" -ForegroundColor Red; return 1 }
        $global:LASTEXITCODE = 0
        & $reviewTool -List | Out-Host
        return [int]($global:LASTEXITCODE -ne 0)
    }

    $prefs = Read-WCSPreferences -Strict:([bool]$Config)
    # A broken exclusion list must stop the run before anything starts.
    $null = Get-SuiteUserProtectedPatterns

    $levelKey = if ($Level) { ConvertFrom-WCSLevelInput -LevelString $Level } elseif (($NonInteractive -or $ExportConfig -or $Config) -and $prefs) { $prefs.Level } else { $null }
    if (-not $levelKey -and ($NonInteractive -or $ExportConfig)) { $levelKey = 'Safe' }

    # Comma-separated strings and arrays both work: -Topics 'A,B' and -Topics 'A','B'.
    $topicNames = @()
    $valid = @(Get-WCSValidTopicNames)
    foreach ($name in @($Topics | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().Trim("'", '"') } | Where-Object { $_ })) {
        $match = @($valid | Where-Object { $_ -eq $name })
        if (-not $match.Count) { throw "Invalid topic: '$name'. Valid topics: $($valid -join ', ')" }
        if ($topicNames -notcontains $match[0]) { $topicNames += $match[0] }
    }

    if ($NonInteractive -or $ExportConfig) {
        if (-not $topicNames.Count) { $topicNames = if ($prefs -and $prefs.Topics.Count) { @($prefs.Topics) } else { @(Get-WCSDefaultTopicSelection -LevelKey $levelKey) } }
        if ($ExportConfig) {
            $target = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ExportConfig)
            if (Save-WCSPreferences -LevelKey $levelKey -TopicNames $topicNames -Path $target) { return 0 } else { return 1 }
        }

        # -Apply -WhatIf asks for a preview.
        $doApply = $Apply -and -not $WhatIfPreference
        $modeText = if ($doApply) { 'APPLY' } else { 'PREVIEW' }
        if ($Quick) { $modeText += ' +quick' }
        if (-not $doApply -and -not $NoParallel) { $modeText += ' +parallel' }
        Write-WCSMenuHeader 'Non-interactive run' "Level: $((Get-WCSLevelByKey $levelKey).Label), Topics: $($topicNames -join ', '), Mode: $modeText"

        if ($doApply) {
            if (-not (Test-SuiteIsAdmin)) {
                Write-Host '  ERROR: -Apply requires Administrator privileges. Start PowerShell with "Run as administrator".' -ForegroundColor Red
                return 1
            }
            if (-not (Invoke-WCSApply -LevelKey $levelKey -Topics $topicNames -AllowRisky:$AllowRisky -AutoApprove:$AutoApprove)) { return 1 }
        } else {
            Invoke-WCSTopicCleanups -LevelKey $levelKey -Topics $topicNames -AllowRisky:$AllowRisky -Quick:$Quick -NoParallel:$NoParallel -MaxParallel $MaxParallel
            Write-Host '  Preview done - nothing was modified (use -Apply to change state).' -ForegroundColor Gray
        }
    } else {
        $chosen = [bool]$topicNames.Count
        if (-not $levelKey) { $levelKey = Show-WCSLevelMenu; if (-not $levelKey) { return 0 } }
        if (-not $chosen) {
            # The saved topics belong to the saved level.
            $start = if ($prefs -and $prefs.Topics.Count -and (-not $prefs.Level -or $prefs.Level -eq $levelKey)) { @($prefs.Topics) } else { @(Get-WCSDefaultTopicSelection -LevelKey $levelKey) }
            $topicNames = @(Show-WCSTopicMenu -Selection $start)
        }
        if (-not $topicNames.Count) { Write-Host '  No topics selected - nothing to do.' -ForegroundColor Yellow; return 0 }

        if ($Apply -and -not $WhatIfPreference) {
            Show-WCSPlan -LevelKey $levelKey -Topics $topicNames
            if (-not (Test-SuiteIsAdmin)) { return [int](-not (Start-WCSElevated -LevelKey $levelKey -Topics $topicNames -AllowRisky:$AllowRisky)) }
            if (-not (Invoke-WCSApply -LevelKey $levelKey -Topics $topicNames -AllowRisky:$AllowRisky -AutoApprove:$AutoApprove)) { return 1 }
        } else {
            Invoke-WCSActionMenu -LevelKey $levelKey -Topics $topicNames -AllowRisky:$AllowRisky -Quick:$Quick -NoParallel:$NoParallel -MaxParallel $MaxParallel
        }
    }

    if ($SavePreferences) { $null = Save-WCSPreferences -LevelKey $levelKey -TopicNames $topicNames }
    return [int][bool]$global:WCS_MenuFailed
}

# --------------------------------------------------------------------------- main

$script:WCSBound = $PSBoundParameters
$previousConfig = $env:WCS_CONFIG
$exitCode = 1
try {
    Write-WCSBanner -Version (Get-WCSVersion) -IsAdmin (Test-SuiteIsAdmin)
    if ($Config) {
        if (-not (Test-Path -LiteralPath $Config -PathType Leaf)) { throw "Configuration file not found: $Config" }
        # The preview runspaces see environment variables, but not our variables.
        $env:WCS_CONFIG = (Resolve-Path -LiteralPath $Config).ProviderPath
    }
    # Everything the functions print goes to the host; the last value is the exit code.
    $exitCode = [int](@(Invoke-WCSMain)[-1])
} catch {
    Write-Host "  ERROR: $($_.Exception.Message)" -ForegroundColor Red
} finally {
    $env:WCS_CONFIG = $previousConfig
    if ($PauseAtEnd) { $null = Read-Host '  Press Enter to close this window' }
}

# An explicit exit code: otherwise the caller inherits the one of the last console tool.
if ($exitCode -ne 0) { exit $exitCode }
exit 0
