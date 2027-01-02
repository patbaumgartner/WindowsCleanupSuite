#requires -Version 5.1
<#
.SYNOPSIS
    Scheduled re-runs: registers a Windows Task Scheduler task that repeats the cleanup
    (Runners\Run-Menu.ps1 -NonInteractive -Apply) every N days.

.DESCRIPTION
    The task honors Config\UserPreferences.json:
      - AutoReRunDays = interval in days. -Days -1 resolves it (fallback 7), -Days 0
        unregisters the task.
      - Level / Topics = what the task runs (fallback: level 1, its default topics).

    It runs elevated as the user who registers it, while that user is signed in. It does
    not run as SYSTEM: SYSTEM has its own HKCU hive, so per-user settings would end up in
    the wrong place, and it must not execute scripts from a folder a user can write to.
    Registering requires Administrator (use -WhatIf to preview).
#>

$WCS_ReRunTaskName = 'WindowsCleanupSuite_ReRun'

function Get-WCSRoot { return Split-Path -Parent $PSScriptRoot }

function Get-WCSPowerShellExe {
    # An elevated task must not depend on a binary in a user-writable location: prefer the
    # machine-wide Windows PowerShell; pwsh is only a fallback.
    $systemPs = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (Test-Path $systemPs) { return $systemPs }
    $cmd = Get-Command pwsh -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { return $cmd.Source }
    return $systemPs
}

function Test-WCSIsAdmin {
    return ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-WCSReRunPreferences {
    <# Reads Config\UserPreferences.json; returns $null when missing or unreadable. #>
    $file = Join-Path (Get-WCSRoot) 'Config\UserPreferences.json'
    if (-not (Test-Path $file)) { return $null }
    try {
        $content = Get-Content -Raw -Path $file -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($content)) { return $null }
        return (ConvertFrom-Json -InputObject $content -ErrorAction Stop)
    } catch { return $null }
}

function Get-WCSReRunDays {
    <# Effective interval in days: -1 -> AutoReRunDays from prefs (fallback 7). #>
    param([int]$Days = -1, [psobject]$Prefs = $null)
    if ($Days -ge 0) { return $Days }
    if ($null -eq $Prefs) { $Prefs = Get-WCSReRunPreferences }
    if ($Prefs -and $Prefs.AutoReRunDays) {
        $d = 0
        if ([int]::TryParse([string]$Prefs.AutoReRunDays, [ref]$d) -and $d -gt 0) { return $d }
    }
    return 7
}

function Get-WCSReRunActionArguments {
    <# Run-Menu.ps1 argument string for the scheduled task; honors stored Level/Topics.
       Values are validated first: the task runs elevated, so a malformed or hostile
       preference (e.g. Level = '4 -AllowRisky') must not become extra CLI arguments. #>
    param([psobject]$Prefs = $null)
    if ($null -eq $Prefs) { $Prefs = Get-WCSReRunPreferences }
    $validLevels = @('1', '2', '3', '4', 'Safe', 'Balanced', 'Aggressive', 'Extreme')
    $levelArg = '1'
    if ($Prefs -and $Prefs.Level) {
        $candidate = [string]$Prefs.Level
        if ($validLevels -contains $candidate) { $levelArg = $candidate }
        else { Write-Warning "Ignoring invalid stored Level '$candidate' (valid: $($validLevels -join ', ')) - falling back to 1." }
    }
    $arg = "-NonInteractive -Level $levelArg -Apply -AutoApprove"
    if ($Prefs -and $Prefs.Topics -and @($Prefs.Topics).Count) {
        $validTopics = @()
        $catalogTopics = $null
        if (Get-Command Get-WCSValidTopicNames -ErrorAction SilentlyContinue) { $catalogTopics = @(Get-WCSValidTopicNames) }
        foreach ($t in @($Prefs.Topics)) {
            $name = [string]$t
            if ($catalogTopics) {
                if ($catalogTopics -contains $name) { $validTopics += $name }
                else { Write-Warning "Ignoring unknown stored topic '$name'." }
            } elseif ($name -match '^[A-Za-z0-9]+$') {
                # Catalog not loaded: only accept simple alphanumeric names (no injection).
                $validTopics += $name
            } else {
                Write-Warning 'Ignoring unsafe stored topic value.'
            }
        }
        if ($validTopics.Count) { $arg += " -Topics '$($validTopics -join ',')'" }
    }
    return $arg
}

function Register-WCSReRunTask {
    <#
        Registers WindowsCleanupSuite_ReRun at -Hour, every -Days days.
        -Days -1 resolves AutoReRunDays from the prefs (fallback 7); -Days 0 unregisters.
        Returns $true on success.
    #>
    param(
        [ValidateRange(-1, 365)][int]$Days = -1,
        [ValidateRange(0, 23)][int]$Hour = 8,
        [switch]$WhatIf,
        [psobject]$Prefs = $null   # injectable for tests; default reads Config\UserPreferences.json
    )

    if ($Days -eq 0) { return (Unregister-WCSReRunTask -WhatIf:$WhatIf) }

    $root = Get-WCSRoot
    if ($null -eq $Prefs) {
        $Prefs = Get-WCSReRunPreferences
        if ($null -eq $Prefs -and (Test-Path (Join-Path $root 'Config\UserPreferences.json'))) {
            Write-Warning 'Config\UserPreferences.json exists but is unreadable/invalid JSON - fix or remove it before registering.'
            return $false
        }
    }
    $interval = Get-WCSReRunDays -Days $Days -Prefs $Prefs
    $runScript = Join-Path $root 'Runners\Run-Menu.ps1'
    if (-not (Test-Path $runScript)) { Write-Warning "Run-Menu.ps1 not found at $runScript"; return $false }

    $exe = Get-WCSPowerShellExe
    $actionArgs = Get-WCSReRunActionArguments -Prefs $Prefs
    $at = Get-Date -Hour $Hour -Minute 0 -Second 0 -Millisecond 0
    $user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $argument = "-WindowStyle Minimized -NoProfile -ExecutionPolicy Bypass -File `"$runScript`" $actionArgs"

    $summary = "task '$WCS_ReRunTaskName' (every $interval day(s) at $($at.ToShortTimeString()), elevated as $user, command: $exe $argument)"
    if ($WhatIf) {
        Write-Host "Would register $summary" -ForegroundColor Cyan
        return $true
    }
    if (-not (Test-WCSIsAdmin)) {
        Write-Warning 'Scheduling requires Administrator - start PowerShell with "Run as administrator" and try again.'
        return $false
    }
    $temp = [System.IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')
    if ("$root\".StartsWith("$temp\", [StringComparison]::OrdinalIgnoreCase)) {
        Write-Warning "The suite is in the temp folder ($root), where Windows may delete it. Install it elsewhere before scheduling (Launcher.ps1 uses %LOCALAPPDATA%\WindowsCleanupSuite)."
        return $false
    }

    try {
        $definition = @{
            TaskName    = $WCS_ReRunTaskName
            TaskPath    = '\'
            Trigger     = New-ScheduledTaskTrigger -Daily -DaysInterval $interval -At $at -ErrorAction Stop
            # -NoProfile: no side effects of a user profile; Bypass: the scripts are unsigned.
            Action      = New-ScheduledTaskAction -Execute $exe -Argument $argument -ErrorAction Stop
            Settings    = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew -ErrorAction Stop
            Principal   = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest -ErrorAction Stop
            Description = 'Repeats the WindowsCleanupSuite cleanup with your saved level and topics.'
        }
        Register-ScheduledTask @definition -Force -ErrorAction Stop | Out-Null
        Write-Host "Registered $summary" -ForegroundColor Green
        Write-Host 'Stop it with: Runners\Run-Menu.ps1 -ScheduleDays 0' -ForegroundColor Gray
        return $true
    } catch {
        Write-Warning "Failed to register task: $($_.Exception.Message)"
        return $false
    }
}

function Unregister-WCSReRunTask {
    param([switch]$WhatIf)
    if ($WhatIf) { Write-Host "Would unregister '$WCS_ReRunTaskName'"; return $true }
    if (-not (Get-WCSReRunTask)) {
        Write-Host "Task '$WCS_ReRunTaskName' is not registered." -ForegroundColor Gray
        return $true
    }
    if (-not (Test-WCSIsAdmin)) {
        Write-Warning "Unregistering '$WCS_ReRunTaskName' requires Administrator - run elevated."
        return $false
    }
    try {
        Unregister-ScheduledTask -TaskName $WCS_ReRunTaskName -Confirm:$false -ErrorAction Stop
        Write-Host "Unregistered '$WCS_ReRunTaskName'." -ForegroundColor Green
        return $true
    } catch {
        Write-Warning "Failed to unregister: $($_.Exception.Message)"
        return $false
    }
}

function Get-WCSReRunTask {
    <# Returns the task or $null. #>
    try { return Get-ScheduledTask -TaskName $WCS_ReRunTaskName -ErrorAction SilentlyContinue } catch { return $null }
}
