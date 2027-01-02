#requires -Version 5.1
<#
.SYNOPSIS
    Behavior tests. They write only below HKCU:\Software\WCS-Test-<pid> and to a folder in
    %TEMP%, and remove both afterwards. No admin rights needed.
#>
[CmdletBinding()]
param()

$SuiteRoot = Split-Path -Parent $PSScriptRoot
$script:Passed = 0
$script:Failed = 0
function Test-SuiteCheck {
    param([string]$Name, [scriptblock]$Check)
    $detail = ''
    try { $ok = [bool](& $Check) } catch { $ok = $false; $detail = " - $($_.Exception.Message)" }
    if ($ok) { $script:Passed++; Write-Host "  PASS: $Name" } else { $script:Failed++; Write-Host "  FAIL: $Name$detail" }
}
function Get-SuiteFunctionSource {
    # Function definitions of a script, without running the script itself.
    param([string]$Path)
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
    return (@($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false) | ForEach-Object { $_.Extent.Text }) -join "`n")
}

. (Join-Path $SuiteRoot 'Core\CleanupEngine.ps1')
. (Join-Path $SuiteRoot 'Core\WCS.Catalog.ps1')
. (Join-Path $SuiteRoot 'Core\WCS.UI.ps1')
. (Join-Path $SuiteRoot 'Core\WCS.Updates.ps1')
. ([scriptblock]::Create((Get-SuiteFunctionSource (Join-Path $SuiteRoot 'Core\WCS.Menu.ps1'))))

$ErrorActionPreference = 'Stop'
$work = Join-Path ([System.IO.Path]::GetTempPath()) "wcs-unit-$PID"
$reg = "HKCU:\Software\WCS-Test-$PID"
$previousConfig = $env:WCS_CONFIG
New-Item -ItemType Directory -Path $work -Force | Out-Null
New-Item -Path $reg -Force | Out-Null
Write-Host 'Unit tests'
try {
    # --- VPN, sign-in and driver updates are off limits ---
    $essential = @('FA_Scheduler', 'csc_vpnagent', 'RasMan', 'SstpSvc', 'IKEEXT', 'PolicyAgent', 'iphlpsvc', 'EapHost', 'WlanSvc', 'TapiSrv',
        'WbioSrvc', 'NgcSvc', 'NgcCtnrSvc', 'KeyIso', 'SamSs', 'Netlogon', 'VaultSvc', 'TokenBroker', 'wlidsvc', 'SCardSvr', 'ScDeviceEnum', 'CtxsDPS',
        'DSAService', 'DSAUpdateService', 'DellClientManagementService', 'DellTechHub', 'Dell Command | Update', 'SupportAssistAgent', 'Dell SupportAssist Remediation', 'Dell SupportAssistAgent AutoUpdate', 'Cisco Secure Client', 'FortiClient')
    $open = @()
    $targeted = @()
    foreach ($cleanup in Get-SuiteCleanupNames) {
        $m = Get-SuiteManifest -CleanupName $cleanup
        $open += @($essential | Where-Object { -not (Test-SuiteIsProtected -Name $_ -Manifest $m) } | ForEach-Object { "$cleanup/$_" })
        foreach ($entry in @($m.Services) + @($m.Tasks) + @($m.Targets) + @($m.StartupApproved) + @($m.ProcessStops) | Where-Object { $_ }) {
            $pattern = Get-SuiteEntryLabel -Entry $entry
            if ($pattern -eq '*') { continue }   # a whole task folder: protection is checked per task
            $targeted += @($essential | Where-Object { $_ -like $pattern } | ForEach-Object { "$cleanup/$_" })
        }
    }
    Test-SuiteCheck 'Essential: VPN, sign-in and driver updates are protected in every cleanup' { if ($open.Count) { throw ($open -join ', ') }; $true }
    Test-SuiteCheck 'Essential: no manifest lists them as a target' { if ($targeted.Count) { throw ($targeted -join ', ') }; $true }
    Test-SuiteCheck 'Essential: applying never ends a running Teams call' { @((Get-SuiteManifest -CleanupName 'WindowsSpeedup').ProcessStops | Where-Object { $_.Name -match 'teams' }).Count -eq 0 }

    # --- registry: change, back up, restore ---
    $b1 = Join-Path $work 'b1'
    New-ItemProperty -Path $reg -Name 'Number' -Value 7 -PropertyType DWord | Out-Null
    New-ItemProperty -Path $reg -Name 'Expand' -Value '%TEMP%\x' -PropertyType ExpandString | Out-Null
    New-ItemProperty -Path $reg -Name 'Bytes' -Value ([byte[]](1, 2, 3)) -PropertyType Binary | Out-Null
    $manifest = @{ ProtectedPatterns = @('Keep*') }
    $entries = @(
        @{ RegistryKey = $reg; Name = 'Number'; Value = 0; Type = 'DWord'; Reason = 'test' },
        @{ RegistryKey = $reg; Name = 'Expand'; Value = 'plain'; Type = 'String'; Reason = 'test' },
        @{ RegistryKey = $reg; Name = 'Bytes'; Value = @(9, 9); Type = 'Binary'; Reason = 'test' },
        @{ RegistryKey = "$reg\New\Deep"; Name = 'Added'; Value = 1; Type = 'DWord'; Reason = 'test' },
        @{ RegistryKey = $reg; Name = 'KeepMe'; Value = 1; Type = 'DWord'; Reason = 'test' }
    )
    $WhatIfPreference = $true
    foreach ($entry in $entries) { Invoke-SuiteRegistryEntry -Entry $entry -Manifest $manifest -BackupRoot $b1 -Preview:$true 6>$null }
    $WhatIfPreference = $false
    Test-SuiteCheck 'Registry: a preview changes nothing and writes no backup' { (Get-ItemProperty $reg).Number -eq 7 -and -not (Test-Path "$reg\New") -and -not (Test-Path $b1) }
    foreach ($entry in $entries) { Invoke-SuiteRegistryEntry -Entry $entry -Manifest $manifest -BackupRoot $b1 6>$null }
    Test-SuiteCheck 'Registry: values and kinds are written' { $k = Get-Item $reg; $k.GetValue('Number') -eq 0 -and $k.GetValueKind('Expand') -eq 'String' -and ($k.GetValue('Bytes') -join ',') -eq '9,9' -and (Get-Item "$reg\New\Deep").GetValue('Added') -eq 1 }
    Test-SuiteCheck 'Registry: protected names are left alone' { (Get-Item $reg).Property -notcontains 'KeepMe' }
    foreach ($entry in $entries) { Invoke-SuiteRegistryEntry -Entry $entry -Manifest $manifest -BackupRoot $b1 6>$null }
    Restore-SuiteRegistryRecords -BackupRoot $b1 6>$null
    Test-SuiteCheck 'Registry: restore after two runs brings back the original values and kinds' {
        $k = Get-Item $reg
        $k.GetValue('Number') -eq 7 -and $k.GetValueKind('Expand') -eq 'ExpandString' -and
        $k.GetValue('Expand', '', 'DoNotExpandEnvironmentNames') -eq '%TEMP%\x' -and ($k.GetValue('Bytes') -join ',') -eq '1,2,3'
    }
    Test-SuiteCheck 'Registry: restore removes the keys the suite created' { -not (Test-Path "$reg\New") }

    $b2 = Join-Path $work 'b2'
    Set-WCSRegistryEntry -Entry @{ Path = $reg; Name = 'Number'; Value = 5; Reason = 'test' } -BackupRoot $b2 -Type DWord 6>$null
    Set-WCSRegistryEntry -Entry @{ Path = "$reg\Other"; Name = 'Text'; Value = 'a'; Reason = 'test' } -BackupRoot $b2 -Type String 6>$null
    Test-SuiteCheck 'Registry: Set-WCSRegistryEntry writes' { (Get-ItemProperty $reg).Number -eq 5 -and (Get-ItemProperty "$reg\Other").Text -eq 'a' }
    Restore-SuiteRegistryRecords -BackupRoot $b2 6>$null
    Test-SuiteCheck 'Registry: Set-WCSRegistryEntry records restore' { (Get-ItemProperty $reg).Number -eq 7 -and -not (Test-Path "$reg\Other") }

    # --- startup flags ---
    Test-SuiteCheck 'Startup flag: 02 and 06 are enabled, 03 and 07 are disabled, none is enabled' {
        -not (Test-WCSStartupDisabledFlag -Value ([byte[]](2, 0, 0))) -and -not (Test-WCSStartupDisabledFlag -Value ([byte[]](6, 0, 0))) -and
        (Test-WCSStartupDisabledFlag -Value ([byte[]](3, 0, 0))) -and (Test-WCSStartupDisabledFlag -Value ([byte[]](7, 0, 0))) -and -not (Test-WCSStartupDisabledFlag -Value $null)
    }
    Test-SuiteCheck 'Startup flag: a new flag reads as disabled' { Test-WCSStartupDisabledFlag -Value (New-WCSStartupDisabledFlag -Existing ([byte[]](2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))) }

    # --- preferences and protection ---
    $env:WCS_CONFIG = Join-Path $work 'prefs.json'
    Set-Content -Path $env:WCS_CONFIG -Value '{ "Level": 3, "Topics": ["ai", "Bogus"], "Protect": ["MyApp*"], "AutoReRunDays": 14 }' -Encoding ASCII
    Test-SuiteCheck 'Protect: user names protect in every cleanup' { Test-SuiteIsProtected -Name 'MyAppUpdater' -Manifest (Get-SuiteManifest -CleanupName 'StartupBloat') }
    $prefs = Read-WCSPreferences 3>$null
    Test-SuiteCheck 'Preferences: level is normalized, unknown topics are dropped' { $prefs.Level -eq 'Aggressive' -and ($prefs.Topics -join ',') -ceq 'AI' }
    Test-SuiteCheck 'Preferences: strict mode rejects unknown topics' { try { $null = Read-WCSPreferences -Strict; $false } catch { $_.Exception.Message -match 'Bogus' } }
    $copy = Join-Path $work 'copy.json'
    $null = Save-WCSPreferences -LevelKey 'Safe' -TopicNames @('DNS') -Path $copy 6>$null
    Test-SuiteCheck 'Preferences: saving keeps Protect and AutoReRunDays' { $c = Get-Content -Raw $copy | ConvertFrom-Json; $c.Level -eq 'Safe' -and @($c.Protect)[0] -eq 'MyApp*' -and $c.AutoReRunDays -eq 14 }
    Set-Content -Path $env:WCS_CONFIG -Value '{ broken' -Encoding ASCII
    Test-SuiteCheck 'Protect: an unreadable file stops the run' { try { $null = Get-SuiteManifest -CleanupName 'StartupBloat'; $false } catch { $_.Exception.Message -match 'protection list' } }
    $env:WCS_CONFIG = $previousConfig

    # --- catalog and menu ---
    Test-SuiteCheck 'Menu input: "1 3", "1,3" and "1, 3" are equal' { ((ConvertTo-WCSTokens '1 3') -join '|') -eq '1|3' -and ((ConvertTo-WCSTokens '1,3') -join '|') -eq '1|3' -and ((ConvertTo-WCSTokens ' 1, 3 ') -join '|') -eq '1|3' }
    Test-SuiteCheck 'Catalog: Desktop and Gaming are never on by default' { @(foreach ($l in (Get-WCSLevelDefinitions)) { Get-WCSDefaultTopicSelection -LevelKey $l.Key }) -notcontains 'Desktop' -and @(Get-WCSDefaultTopicSelection -LevelKey 'Extreme') -notcontains 'Gaming' }
    Test-SuiteCheck 'Catalog: every cleanup belongs to a topic' {
        $used = @(Get-WCSTopicDefinitions | ForEach-Object { $_.Cleanups } | ForEach-Object { ($_ -split '\\')[1] })
        @(Get-SuiteCleanupNames | Where-Object { $used -notcontains $_ }).Count -eq 0
    }
    $badArgs = @()
    foreach ($level in (Get-WCSLevelDefinitions)) {
        foreach ($script in @(Get-WCSTopicDefinitions | ForEach-Object { $_.Cleanups })) {
            $accepted = (Get-Command (Join-Path $SuiteRoot $script)).Parameters.Keys
            foreach ($name in (Get-WCSCleanupJobArgs -Script $script -Level $level -AllowRisky -Quick).Keys) { if ($accepted -notcontains $name) { $badArgs += "$script -$name" } }
        }
    }
    Test-SuiteCheck 'Menu: every cleanup script accepts the arguments the menu passes' { if ($badArgs.Count) { throw ($badArgs -join ', ') }; $true }
    Test-SuiteCheck 'Menu: previews always pass -WhatIf' { (Get-WCSCleanupJobArgs -Script 'Cleanups\DNSReset\Disable-DNSReset.ps1' -Level (Get-WCSLevelByKey 'Safe')).WhatIf -eq $true }

    # --- runners ---
    $fake = Join-Path $work 'fake.ps1'
    Set-Content -Path $fake -Encoding ASCII -Value @'
[CmdletBinding(SupportsShouldProcess = $true)] param()
Write-Error 'first item failed'
if ($PSCmdlet.ShouldProcess('x', 'y')) { Write-Host '  Disabled second item' } else { Write-Host '  Would disable second item' }
Write-Host '  Already disabled: third item'
& cmd.exe /c exit 5
'@
    $ShowAll = $false
    $stats = New-WCSRunStats
    Invoke-WCSSequentialCleanups -Stats $stats -Jobs @([pscustomobject]@{ Topic = 'T'; Description = ''; Script = 'fake'; Path = $fake; Args = @{} }) 6>$null
    Test-SuiteCheck 'Apply: one failed item is reported and the next ones still run' { $stats.Failed -eq 1 -and $stats.Changed -eq 1 -and $stats.Unchanged -eq 1 }
    $stats = New-WCSRunStats
    Invoke-WCSPreviewCleanups -Stats $stats -Jobs @([pscustomobject]@{ Topic = 'T'; Description = ''; Script = 'fake'; Path = $fake; Args = @{ WhatIf = $true } }) 6>$null
    Test-SuiteCheck 'Preview: errors are counted, a leftover exit code is not an error' { $stats.Failed -eq 1 -and $stats.Would -eq 1 -and $stats.Changed -eq 0 }
    Test-SuiteCheck 'Preview: a job without -WhatIf is refused' { try { Invoke-WCSPreviewCleanups -Stats (New-WCSRunStats) -Jobs @([pscustomobject]@{ Topic = 'T'; Description = ''; Script = 'fake'; Path = $fake; Args = @{} }) 6>$null; $false } catch { $true } }

    # --- apps ---
    $apps = Import-PowerShellDataFile (Join-Path $SuiteRoot 'Cleanups\InstalledSoftware\Manifest.psd1')
    $removable = { param($Name, $Level) $hit = @($apps.UwpApps | Where-Object { $Name -like $_.NamePattern }); $hit.Count -and -not @($hit | Where-Object { $_.Kept }).Count -and @($hit | Where-Object { -not $_.Level -or $_.Level -le $Level }).Count }
    Test-SuiteCheck 'Apps: levels 1 and 2 keep apps people use' { @(@('SpotifyAB.SpotifyMusic', 'Microsoft.MicrosoftStickyNotes', 'Microsoft.Todos', 'Microsoft.ZuneMusic', 'Microsoft.OutlookForWindows', 'Microsoft.YourPhone', '4DF9E0F8.Netflix') | Where-Object { & $removable $_ 2 }).Count -eq 0 }
    Test-SuiteCheck 'Apps: promotional apps go at level 1' { (& $removable 'king.com.CandyCrushSaga' 1) -and (& $removable 'Microsoft.BingNews' 1) }
    Test-SuiteCheck 'Apps: Teams, Store, Terminal, Photos and Perplexity are never matched' { @(@('MSTeams', 'MicrosoftTeams', 'Microsoft.WindowsStore', 'Microsoft.WindowsTerminal', 'Microsoft.Windows.Photos', 'Microsoft.WindowsCalculator', 'Microsoft.DesktopAppInstaller', 'Perplexity.Comet') | Where-Object { & $removable $_ 4 }).Count -eq 0 }

    # --- temp files ---
    $junk = Join-Path $work 'junk'
    $outside = Join-Path $work 'outside'
    New-Item -ItemType Directory -Path "$junk\old", "$junk\WindowsCleanupSuite\Core", "$junk\nested\suite\Core", $outside -Force | Out-Null
    foreach ($f in "$junk\old\a.txt", "$junk\old.txt", "$junk\new.txt", "$junk\WindowsCleanupSuite\Core\CleanupEngine.ps1", "$junk\nested\suite\Core\CleanupEngine.ps1", "$outside\precious.txt") { Set-Content -Path $f -Value 'x' }
    $past = (Get-Date).AddDays(-3)
    foreach ($item in @(Get-ChildItem -LiteralPath $junk -Force | Where-Object { $_.Name -ne 'new.txt' })) { $item.CreationTime = $past; $item.LastWriteTime = $past }
    $junkSource = Get-SuiteFunctionSource (Join-Path $SuiteRoot 'Cleanups\TempAndJunkFiles\Disable-TempAndJunkFiles.ps1')
    function Invoke-JunkTest {
        [CmdletBinding(SupportsShouldProcess = $true)] param([string]$Path, [int]$Age = 24)
        $Quick = $false
        $suiteRoot = (Get-SuiteRoot).TrimEnd('\')
        . ([scriptblock]::Create($junkSource))
        Clear-JunkFolder -Path $Path -MinAgeHours $Age 6>$null
    }
    Invoke-JunkTest -Path $junk -WhatIf
    Test-SuiteCheck 'Temp files: a preview deletes nothing' { Test-Path "$junk\old\a.txt" }
    Invoke-JunkTest -Path $junk
    Test-SuiteCheck 'Temp files: old items are deleted, recent ones stay' { -not (Test-Path "$junk\old") -and -not (Test-Path "$junk\old.txt") -and (Test-Path "$junk\new.txt") }
    Test-SuiteCheck 'Temp files: a suite installation in the temp folder survives' { (Test-Path "$junk\WindowsCleanupSuite\Core\CleanupEngine.ps1") -and (Test-Path "$junk\nested\suite\Core\CleanupEngine.ps1") }
    New-Item -ItemType Directory -Path "$work\links" | Out-Null
    New-Item -ItemType Junction -Path "$work\links\link" -Value $outside | Out-Null
    Invoke-JunkTest -Path "$work\links" -Age 0
    Test-SuiteCheck 'Temp files: a link is removed without touching its target' { -not (Test-Path "$work\links\link") -and (Test-Path "$outside\precious.txt") }

    # --- updates ---
    Test-SuiteCheck 'Updates: winget gets one command per package' { $c = Get-WCSUpdateCommands -Manager 'winget' -PackageIds 'A.B', 'C.D' -Force; $c.Count -eq 2 -and ($c[1] -join ' ') -match '--id C\.D --force$' }
    Test-SuiteCheck 'Updates: one command upgrades everything' { $c = Get-WCSUpdateCommands -Manager 'winget' -IncludeUnknown; $c.Count -eq 1 -and ($c[0] -join ' ') -match '--all --include-unknown$' }
    Test-SuiteCheck 'Updates: choco upgrades all' { $c = Get-WCSUpdateCommands -Manager 'choco'; $c.Count -eq 1 -and ($c[0] -join ' ') -eq 'upgrade all -y' }
    Test-SuiteCheck 'Updates: "no update available" is a success, other codes are not' { (Test-WCSUpdateExitCode 'winget' -1978335189) -and (Test-WCSUpdateExitCode 'choco' 3010) -and -not (Test-WCSUpdateExitCode 'winget' 1) }

    # --- launcher (own process, local archive) ---
    . (Join-Path $SuiteRoot 'Tools\New-WCSZip.ps1')
    $zip = Join-Path $work 'suite.zip'
    $null = New-WCSZip -DestinationPath $zip
    "$((Get-FileHash $zip -Algorithm SHA256).Hash)  suite.zip" | Set-Content "$zip.SHA256" -Encoding ASCII
    $target = Join-Path $work 'install'
    $exe = (Get-Process -Id $PID).Path
    $launcher = Join-Path $SuiteRoot 'Launcher.ps1'
    $install = { param($Dir) & $exe -NoProfile -ExecutionPolicy Bypass -Command "& '$launcher' -ZipUrl '$zip' -InstallDir '$Dir' -Launch:`$false; exit `$LASTEXITCODE" *> (Join-Path $work 'launcher.log'); $LASTEXITCODE }
    Test-SuiteCheck 'Launcher: installs from an archive' { (& $install $target) -eq 0 -and (Test-Path "$target\Runners\Run-Menu.ps1") }
    New-Item -ItemType Directory -Path "$target\Backups\X", "$target\Config" -Force | Out-Null
    Set-Content "$target\Backups\X\record.json" '{}'
    Set-Content "$target\Config\UserPreferences.json" '{}'
    Set-Content "$target\Core\stale.ps1" '# from an older version'
    Test-SuiteCheck 'Launcher: an update keeps backups and settings and removes stale files' { (& $install $target) -eq 0 -and (Test-Path "$target\Backups\X\record.json") -and (Test-Path "$target\Config\UserPreferences.json") -and -not (Test-Path "$target\Core\stale.ps1") -and -not @(Get-ChildItem $target -Force -Filter '.previous-*').Count }
    $lock = [System.IO.File]::Open("$target\Core\CleanupEngine.ps1", 'Open', 'Read', 'None')
    try { $code = & $install $target } finally { $lock.Close() }
    Test-SuiteCheck 'Launcher: a file in use leaves the previous version complete' { $code -eq 1 -and (Test-Path "$target\Runners\Run-Menu.ps1") -and (Test-Path "$target\Core\WCS.Menu.ps1") -and (Test-Path "$target\Cleanups\Privacy\Manifest.psd1") -and (Test-Path "$target\Backups\X\record.json") }
    New-Item -ItemType Directory -Path "$outside\Logs" -Force | Out-Null
    Test-SuiteCheck 'Launcher: refuses a folder with other files' { (& $install $outside) -eq 1 -and (Test-Path "$outside\precious.txt") -and -not (Test-Path "$outside\Core") }
    ('0' * 64) | Set-Content "$zip.SHA256" -Encoding ASCII
    Test-SuiteCheck 'Launcher: a wrong checksum installs nothing' { $fresh = Join-Path $work 'fresh'; (& $install $fresh) -eq 1 -and -not (Test-Path $fresh) }
} catch {
    # An exception outside a check skips the remaining checks: that is a failure.
    $script:Failed++
    Write-Host "  FAIL: test run aborted at line $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message)"
} finally {
    $env:WCS_CONFIG = $previousConfig
    Remove-Item -Path $reg -Recurse -Force -ErrorAction SilentlyContinue
    if (Test-Path "$work\links\link") { [System.IO.Directory]::Delete("$work\links\link") }
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host "Results: $($script:Passed) passed, $($script:Failed) failed"
if ($script:Failed) { exit 1 }
exit 0
