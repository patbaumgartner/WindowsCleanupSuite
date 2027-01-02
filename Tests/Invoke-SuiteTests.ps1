#requires -Version 5.1
<#
.SYNOPSIS
    Structural tests for the WindowsCleanupSuite (read-only, runs no cleanup).

.DESCRIPTION
    Syntax, manifests, schema, wiring between catalog, engine and scripts, archive layout,
    and source checks for safety rules that are hard to exercise. Behavior is covered by
    Invoke-UnitTests.ps1, complete previews by Invoke-SmokeTests.ps1.
    Invoke-AllTests.ps1 runs all of them.

.EXAMPLE
    & 'WindowsCleanupSuite\Tests\Invoke-SuiteTests.ps1'
#>
[CmdletBinding()]
param()

$SuiteRoot = Split-Path -Parent $PSScriptRoot
$script:Passed = 0
$script:Failed = 0

function Test-SuiteCheck {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][bool]$Pass,
        [string]$Detail = ''
    )

    if ($Pass) {
        $script:Passed++
        Write-Host "  PASS: $Name"
    } else {
        $script:Failed++
        Write-Host "  FAIL: $Name$(if ($Detail) { " - $Detail" })"
    }
}

Write-Host 'Structural tests for WindowsCleanupSuite'
Write-Host "Suite root: $SuiteRoot"
Write-Host ''

# --- 1. Every .ps1 file parses ---------------------------------------------------
foreach ($file in @(Get-ChildItem -Path $SuiteRoot -Recurse -File -Include '*.ps1' -ErrorAction SilentlyContinue)) {
    $tokens = $null
    $errors = $null
    $ast = $null
    $parseOk = $true
    $detail = ''
    try {
        $ast = [System.Management.Automation.Language.Parser]::ParseInput((Get-Content -Raw -Path $file.FullName -ErrorAction Stop), [ref]$tokens, [ref]$errors)
    } catch {
        $parseOk = $false
        $detail = $_.Exception.Message
    }
    $errors = @($errors | Where-Object { $null -ne $_ })
    if ($errors.Count -gt 0) {
        $detail = ($errors | Select-Object -First 1 | ForEach-Object { "$($_.Message) (line $($_.Extent.StartLine))" }) -join '; '
    }
    $pass = $parseOk -and ($null -ne $ast) -and ($errors.Count -eq 0)
    Test-SuiteCheck -Name "Parses: $(Split-Path -Leaf $file.FullName)" -Pass $pass -Detail $detail
}

# --- 2. Cleanup structure -----------------------------------------------------------
$expectedCleanups = @(
    @{ Cleanup = 'StartupBloat';      Manifest = 'Manifest.psd1'; Disable = 'Disable-StartupBloat.ps1';             Restore = 'Restore-StartupBloat.ps1';             Protected = @('*DSA*') },
    @{ Cleanup = 'WindowsSpeedup';    Manifest = 'Manifest.psd1'; Disable = 'Disable-ServicesAndTasks.ps1';       Restore = 'Restore-ServicesAndTasks.ps1';       Protected = @('*DSA*', '*Driver*Support*', 'WpnUserService*') },
    @{ Cleanup = 'InstalledSoftware'; Manifest = 'Manifest.psd1'; Disable = 'Disable-InstalledSoftware.ps1';      Restore = 'Restore-InstalledSoftware.ps1';      Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'WindowsAI';         Manifest = 'Manifest.psd1'; Disable = 'Disable-WindowsAI.ps1';               Restore = 'Restore-WindowsAI.ps1';               Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'Privacy';           Manifest = 'Manifest.psd1'; Disable = 'Disable-Privacy.ps1';                  Restore = 'Restore-Privacy.ps1';                  Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'Browsers';          Manifest = 'Manifest.psd1'; Disable = 'Disable-Browsers.ps1';                 Restore = 'Restore-Browsers.ps1';                 Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'Network';           Manifest = 'Manifest.psd1'; Disable = 'Disable-Network.ps1';                  Restore = 'Restore-Network.ps1';                  Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'TempAndJunkFiles';  Manifest = 'Manifest.psd1'; Disable = 'Disable-TempAndJunkFiles.ps1';       Restore = 'Restore-TempAndJunkFiles.ps1';       Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'PowerPlan';         Manifest = 'Manifest.psd1'; Disable = 'Enable-UltimatePerformancePlan.ps1'; Restore = 'Restore-PowerPlan.ps1';             Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'DNSReset';          Manifest = 'Manifest.psd1'; Disable = 'Disable-DNSReset.ps1';                Restore = 'Restore-DNSReset.ps1';                Protected = @('*DSA*', '*Driver*Support*') },
    # Menu-era cleanups
    @{ Cleanup = 'PrivacySettings';   Manifest = 'Manifest.psd1'; Disable = 'Disable-PrivacySettings.ps1';        Restore = 'Restore-PrivacySettings.ps1';        Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'WindowsUpdates';    Manifest = 'Manifest.psd1'; Disable = 'Disable-WindowsUpdates.ps1';         Restore = 'Restore-WindowsUpdates.ps1';         Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'OneDrive';          Manifest = 'Manifest.psd1'; Disable = 'Disable-OneDrive.ps1';               Restore = 'Restore-OneDrive.ps1';               Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'DesktopTweaks';     Manifest = 'Manifest.psd1'; Disable = 'Set-DesktopTweaks.ps1';              Restore = 'Restore-DesktopTweaks.ps1';          Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'Gaming';            Manifest = 'Manifest.psd1'; Disable = 'Disable-GameCapture.ps1';            Restore = 'Restore-Gaming.ps1';                 Protected = @('*DSA*', '*Driver*Support*') },
    @{ Cleanup = 'ExtremeExtras';     Manifest = 'Manifest.psd1'; Disable = 'Disable-ExtremeExtras.ps1';         Restore = 'Restore-ExtremeExtras.ps1';         Protected = @('*DSA*', '*Driver*Support*', 'WpnUserService*') }
)

foreach ($expected in $expectedCleanups) {
    $cleanupRoot = Join-Path $SuiteRoot ('Cleanups\' + $expected.Cleanup)
    Test-SuiteCheck -Name "Directory exists: Cleanups\$($expected.Cleanup)" -Pass (Test-Path $cleanupRoot)
    Test-SuiteCheck -Name "Script exists: $($expected.Disable)" -Pass (Test-Path (Join-Path $cleanupRoot $expected.Disable))
    Test-SuiteCheck -Name "Script exists: $($expected.Restore)" -Pass (Test-Path (Join-Path $cleanupRoot $expected.Restore))

    $manifestPath = Join-Path $cleanupRoot $expected.Manifest
    $manifest = $null
    if (Test-Path $manifestPath) {
        try { $manifest = Import-PowerShellDataFile -Path $manifestPath -ErrorAction Stop } catch { $manifest = $null }
    }
    Test-SuiteCheck -Name "Manifest imports: $($expected.Manifest)" -Pass ($null -ne $manifest)
    if ($manifest) {
        Test-SuiteCheck -Name 'Manifest defines ProtectedPatterns' -Pass ($null -ne $manifest.ProtectedPatterns -and @($manifest.ProtectedPatterns).Count -gt 0)
        foreach ($p in $expected.Protected) {
            Test-SuiteCheck -Name "Manifest ProtectedPatterns covers '$p'" -Pass (@($manifest.ProtectedPatterns) -contains $p)
        }
        $entriesKey = switch ($expected.Cleanup) {
            'StartupBloat'      { 'Targets' }
            'InstalledSoftware' { 'Win32Apps' }
            'WindowsAI'         { 'Entries' }
            'Privacy'           { 'Entries' }
            'Browsers'          { 'Entries' }
            'Network'           { 'Entries' }
            'TempAndJunkFiles'  { 'Directories' }
            'PowerPlan'         { 'PowerPlans' }
            'DNSReset'          { 'Commands' }
            'PrivacySettings'   { 'Entries' }
            'WindowsUpdates'    { 'RegistryEntries' }
            'OneDrive'          { 'Entries' }
            'ExtremeExtras'     { 'Services' }
            { $_ -in @('DesktopTweaks', 'Gaming') } { 'Entries' }
            default             { 'Services' }
        }
        $entries = @($manifest.$entriesKey | Where-Object { $null -ne $_ })
        Test-SuiteCheck -Name "Manifest defines '$entriesKey' ($($entries.Count) entries)" -Pass ($entries.Count -gt 0)
        if ($expected.Cleanup -eq 'WindowsSpeedup') {
            foreach ($key in @('Tasks', 'RunAutoruns', 'StartupApproved', 'AppModelStartup', 'ProcessStops')) {
                $sub = @($manifest.$key | Where-Object { $null -ne $_ })
                Test-SuiteCheck -Name "Manifest defines '$key' ($($sub.Count) entries)" -Pass ($sub.Count -gt 0)
            }
            $riskySvcs = @($manifest.Services | Where-Object { $null -ne $_ -and $_.Risky -eq $true })
            Test-SuiteCheck -Name "WindowsSpeedup has Risky-flagged services gated by -AllowRisky ($($riskySvcs.Count))" -Pass ($riskySvcs.Count -gt 0)
        }
        if ($expected.Cleanup -eq 'Network') {
            $svcs = @($manifest.Services | Where-Object { $null -ne $_ })
            Test-SuiteCheck -Name "Network manifest defines 'Services' ($($svcs.Count))" -Pass ($svcs.Count -gt 0)
            Test-SuiteCheck -Name 'Network manifest defines Dns block with Servers + Risky' -Pass ($null -ne $manifest.Dns -and @($manifest.Dns.Servers).Count -gt 0 -and $manifest.Dns.Risky -eq $true)
            $riskyReg = @($manifest.Entries | Where-Object { $null -ne $_ -and $_.Risky -eq $true })
            Test-SuiteCheck -Name "Network has Risky-flagged registry entries ($($riskyReg.Count))" -Pass ($riskyReg.Count -gt 0)
        }
        if ($expected.Cleanup -in @('Privacy', 'Browsers', 'Network')) {
            $disablePath = Join-Path $cleanupRoot $expected.Disable
            $disableText = if (Test-Path $disablePath) { Get-Content -Raw -Path $disablePath } else { '' }
            Test-SuiteCheck -Name "$($expected.Cleanup): Disable script has -AllowRisky + SupportsShouldProcess" -Pass ($disableText -match '\[switch\]\$AllowRisky' -and $disableText -match 'SupportsShouldProcess')
        }
    }
}

# --- 3. Menu-era schema checks ------------------------------------------------------

$menuEraCleanups = @('PrivacySettings', 'WindowsUpdates', 'OneDrive', 'ExtremeExtras', 'Privacy', 'Browsers', 'Network')
foreach ($cleanupName in $menuEraCleanups) {
    $manifestPath = Join-Path $SuiteRoot "Cleanups\$cleanupName\Manifest.psd1"
    if (-not (Test-Path $manifestPath)) { continue }
    $manifest = Import-PowerShellDataFile -Path $manifestPath -ErrorAction SilentlyContinue
    Test-SuiteCheck -Name "Schema: $cleanupName manifest imports" -Pass ($null -ne $manifest)
    if (-not $manifest) { continue }

    $entriesKey = @{ PrivacySettings = 'Entries'; WindowsUpdates = 'RegistryEntries'; OneDrive = 'Entries'; ExtremeExtras = 'Services'; Privacy = 'Entries'; Browsers = 'Entries'; Network = 'Entries' }[$cleanupName]
    $entries = @($manifest.$entriesKey | Where-Object { $null -ne $_ })
    Test-SuiteCheck -Name "Schema: $cleanupName defines $entriesKey ($($entries.Count) entries)" -Pass ($entries.Count -gt 0)

    foreach ($entry in $entries) {
        $entryKeys = @($entry.Keys)
        $name = if ($entryKeys -contains 'Name') { [string]$entry.Name } else { '<unnamed>' }
        switch ($cleanupName) {
            'PrivacySettings' {
                Test-SuiteCheck -Name "Schema: PrivacySettings entry '$name' Level in 1..4" -Pass ([int]$entry.Level -ge 1 -and [int]$entry.Level -le 4)
                Test-SuiteCheck -Name "Schema: PrivacySettings entry '$name' has Path/Name/Value/Reason" -Pass (
                    ($entryKeys -contains 'Path') -and
                    ($entryKeys -contains 'Name') -and
                    ($entryKeys -contains 'Value') -and
                    ($entryKeys -contains 'Reason'))
            }
            'Privacy' {
                $hasRegKey = ($entryKeys -contains 'RegistryKey') -or ($entryKeys -contains 'Path') -or ($entryKeys -contains 'Registry') -or ($entryKeys -contains 'Name')
                Test-SuiteCheck -Name "Schema: Privacy entry '$name' has RegistryKey/Name/Value/Reason/Type" -Pass (
                    $hasRegKey -and
                    ($entryKeys -contains 'Reason') -and
                    ($entryKeys -contains 'Value'))
            }
            'Browsers' {
                Test-SuiteCheck -Name "Schema: Browsers entry '$name' has RegistryKey/Name/Value/Reason" -Pass (
                    ($entryKeys -contains 'RegistryKey') -and
                    ($entryKeys -contains 'Name') -and
                    ($entryKeys -contains 'Value') -and
                    ($entryKeys -contains 'Reason'))
            }
            'Network' {
                Test-SuiteCheck -Name "Schema: Network entry '$name' has RegistryKey/Name/Value/Reason or services/DNS sections" -Pass (($entryKeys -contains 'Reason') -or ($manifest.Services) -or ($manifest.Dns))
                foreach ($svc in @($manifest.Services | Where-Object { $_ -ne $null })) {
                    $svcKeys = @($svc.Keys)
                    Test-SuiteCheck -Name "Schema: Network service '$($svc.Name)' has Name + Reason" -Pass (
                        ($svcKeys -contains 'Name') -and
                        ($svcKeys -contains 'Reason'))
                }
                Test-SuiteCheck -Name "Schema: Network defines Dns" -Pass ($null -ne $manifest.Dns)
            }
            'WindowsUpdates' {
                foreach ($svc in @($manifest.Services | Where-Object { $_ -ne $null })) {
                    Test-SuiteCheck -Name "Schema: WindowsUpdates service '$($svc.Name)' action allowed (Manual/Automatic/Disabled)" -Pass ($svc.Action -in @('Manual', 'Automatic', 'Disabled'))
                }
                Test-SuiteCheck -Name "Schema: WindowsUpdates entry '$name' has Path/Name/Value/Reason" -Pass (
                    ($entryKeys -contains 'Path') -and
                    ($entryKeys -contains 'Name') -and
                    ($entryKeys -contains 'Value') -and
                    ($entryKeys -contains 'Reason'))
            }
            'OneDrive' {
                Test-SuiteCheck -Name "Schema: OneDrive entry '$name' has Action + Reason + Path/Name" -Pass (
                    ($entryKeys -contains 'Action') -and
                    ($entryKeys -contains 'Reason') -and
                    ($entryKeys -contains 'Name') -and
                    ($entryKeys -contains 'Path'))
            }
            'ExtremeExtras' {
                Test-SuiteCheck -Name "Schema: ExtremeExtras entry '$name' Level=4 + Reason" -Pass (
                    [int]$entry.Level -eq 4 -and
                    ($entryKeys -contains 'Reason') -and
                    ($entryKeys -contains 'Name'))
            }
        }
    }
}

# --- 3b. Extension manifests ---------------------------------------------------------
$tjManifest = Import-PowerShellDataFile -Path (Join-Path $SuiteRoot 'Cleanups\TempAndJunkFiles\Manifest.psd1')
$tjPaths = @($tjManifest.Directories | ForEach-Object { [string]$_.Path })
Test-SuiteCheck -Name 'TempAndJunkFiles: covers temp folders and Chrome/Edge/Firefox/NVIDIA caches' -Pass (
    ($tjPaths -contains '%LOCALAPPDATA%\Temp') -and
    (@($tjPaths -like '*Chrome*Cache*').Count -ge 3) -and
    (@($tjPaths -like '*Edge*Cache*').Count -ge 3) -and
    (@($tjPaths -like '*NVIDIA\DXCache').Count -ge 1) -and
    (@($tjPaths -like '*Firefox*\cache2').Count -eq 1))
Test-SuiteCheck -Name 'TempAndJunkFiles: no personal data, installer payloads or fixed drive letters' -Pass (
    @($tjPaths | Where-Object { $_ -match 'Recycle|Downloads|History|Cookies|PSReadLine|Package Cache|safebrowsing|remote-settings|^[A-Za-z]:' }).Count -eq 0)
Test-SuiteCheck -Name 'TempAndJunkFiles: temp folders keep recent files' -Pass (
    @($tjManifest.Directories | Where-Object { $_.Path -match '(\\Temp|%TEMP%)$' -and $_.Path -notmatch 'WER' -and -not $_.MinAgeHours }).Count -eq 0)
Test-SuiteCheck -Name 'TempAndJunkFiles: Disk Cleanup leaves Recycle Bin, Downloads and Windows.old alone' -Pass (
    @($tjManifest.DiskCleanup.Handlers).Count -gt 0 -and
    @($tjManifest.DiskCleanup.Handlers | Where-Object { $_ -match 'Recycle|Download(s)?Folder|Previous Installations' }).Count -eq 0)

$dnsManifest = Import-PowerShellDataFile -Path (Join-Path $SuiteRoot 'Cleanups\DNSReset\Manifest.psd1')
$dnsSafe = @($dnsManifest.Commands | ForEach-Object { $_.Command })
Test-SuiteCheck -Name 'DNSReset: default commands never drop the connection or static IP settings' -Pass (
    ($dnsSafe -contains 'ipconfig /flushdns') -and @($dnsSafe | Where-Object { $_ -match 'release|ip reset|winsock|rss=disabled|restricted' }).Count -eq 0)
Test-SuiteCheck -Name 'DNSReset: network stack reset is a RiskyCommand' -Pass (@($dnsManifest.RiskyCommands | Where-Object { $_.Command -match 'reset' }).Count -eq 2)

$powerManifest = Import-PowerShellDataFile -Path (Join-Path $SuiteRoot 'Cleanups\PowerPlan\Manifest.psd1')
Test-SuiteCheck -Name 'Extension: PowerPlan has PowerPlans' -Pass (@($powerManifest.PowerPlans).Count -gt 0)

# --- 4. Runner / audit / engine / menu / tools files --------------------------------
foreach ($rel in @(
    'Runners\Run-Menu.ps1',
    'Audit\Audit-State.ps1', 'Audit\Audit-InstalledSoftware.ps1', 'Audit\Audit-RunningServices.ps1', 'Audit\Check-SystemHealth.ps1', 'Audit\Perf-Snapshot.ps1',
    'Tests\Invoke-SuiteTests.ps1', 'Tests\Invoke-UnitTests.ps1', 'Tests\Invoke-SmokeTests.ps1', 'Tests\Invoke-AllTests.ps1', 'Tests\Invoke-PS51ParseCheck.ps1',
    'Core\CleanupEngine.ps1', 'Core\WCS.Catalog.ps1', 'Core\WCS.UI.ps1', 'Core\WCS.Menu.ps1', 'Core\WCS.Updates.ps1', 'Core\WCS.Scheduler.ps1',
    'Tools\Restore-WCSBackup.ps1', 'Tools\Review-WCSBackup.ps1', 'Tools\New-WCSZip.ps1', 'Launcher.ps1',
    'Tools\Compact-WSLVHDX.ps1', 'Tools\Clear-WSLCaches.ps1', 'Tools\WSL-Caches.psd1',
    'LICENSE', 'CHANGELOG.md', 'VERSION', 'README.md'
)) {
    Test-SuiteCheck -Name "File exists: $rel" -Pass (Test-Path (Join-Path $SuiteRoot $rel))
}

# Legacy entry points are removed on purpose (no backwards compatibility).
foreach ($legacy in @('Runners\Run-Cleanup.ps1', 'Runners\Run-Monthly.ps1', 'Runners\Restore-All.ps1')) {
    Test-SuiteCheck -Name "Legacy entry point removed: $legacy" -Pass (-not (Test-Path (Join-Path $SuiteRoot $legacy)))
}

# --- 4b. Wiring drift checks: engine order, runner steps, restore coverage ------------
. (Join-Path $SuiteRoot 'Core\CleanupEngine.ps1')
$engineOrder = @(Get-SuiteCleanupNames)
foreach ($expected in $expectedCleanups) {
    Test-SuiteCheck -Name "Engine run order includes '$($expected.Cleanup)'" -Pass ($engineOrder -contains $expected.Cleanup)
    $restore = Get-ChildItem -Path (Join-Path $SuiteRoot "Cleanups\$($expected.Cleanup)") -Filter 'Restore-*.ps1' -ErrorAction SilentlyContinue
    Test-SuiteCheck -Name "Restore flow can restore '$($expected.Cleanup)' (Restore-*.ps1 present)" -Pass ($null -ne $restore)
}

# Catalog wiring: ServicesTasks must map to the individual cleanup scripts
# (the legacy Runners\Run-Cleanup.ps1 orchestrator is gone).
$catalogText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Core\WCS.Catalog.ps1')
Test-SuiteCheck -Name 'Catalog: ServicesTasks no longer points to legacy Run-Cleanup.ps1' -Pass ($catalogText -notmatch 'Runners\\Run-Cleanup\.ps1')
Test-SuiteCheck -Name 'Catalog: ServicesTasks runs StartupBloat + ServicesAndTasks + InstalledSoftware' -Pass (
    $catalogText -match [regex]::Escape("Cleanups\StartupBloat\Disable-StartupBloat.ps1") -and
    $catalogText -match [regex]::Escape("Cleanups\WindowsSpeedup\Disable-ServicesAndTasks.ps1") -and
    $catalogText -match [regex]::Escape("Cleanups\InstalledSoftware\Disable-InstalledSoftware.ps1"))

# No code file may reference the removed legacy runners anymore.
$legacyPattern = 'Run-Cleanup\.ps1|Run-Monthly\.ps1|Restore-All\.ps1'
$codeFiles = @(Get-ChildItem -Path $SuiteRoot -Recurse -File -Include '*.ps1', '*.psd1', '*.yml', '*.yaml' -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -ine $PSCommandPath })
$legacyHits = @()
foreach ($f in $codeFiles) { $legacyHits += @(Select-String -Path $f.FullName -Pattern $legacyPattern -ErrorAction SilentlyContinue) }
Test-SuiteCheck -Name 'No code references legacy runners (Run-Cleanup/Run-Monthly/Restore-All)' -Pass ($legacyHits.Count -eq 0)

$wsDisableText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\WindowsSpeedup\Disable-ServicesAndTasks.ps1')
Test-SuiteCheck -Name 'WindowsSpeedup Disable has -AllowRisky + risky gates (services/tasks/processes)' -Pass ($wsDisableText -match '\[switch\]\$AllowRisky' -and (@([regex]::Matches($wsDisableText, 'Test-SuiteEntryRiskyAllowed')).Count -ge 3))

# --- 4c. Release/snapshot zip layout: New-WCSZip must preserve the structure -------
# (Compress-Archive flattens all entries to file names - even with relative paths -
#  so the Manifest.psd1 files would collide and the extracted suite would be unusable.)
. (Join-Path $SuiteRoot 'Tools\New-WCSZip.ps1')
$zipTest = Join-Path ([System.IO.Path]::GetTempPath()) "wcs-zip-test-$PID.zip"
$zipInRoot = Join-Path $SuiteRoot "wcs-zip-test-$PID.zip"
try {
    $null = New-WCSZip -DestinationPath $zipTest
    # Destination inside the source root must not end up inside itself.
    $null = New-WCSZip -DestinationPath $zipInRoot
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $z = [System.IO.Compression.ZipFile]::OpenRead($zipTest)
    $zipEntries = @($z.Entries | ForEach-Object { $_.FullName })
    $z.Dispose()
    Test-SuiteCheck -Name 'Zip: archive contains the suite files' -Pass ($zipEntries.Count -gt 50) -Detail "$($zipEntries.Count) entries"
    Test-SuiteCheck -Name 'Zip: entries keep directory structure (nested entries)' -Pass (@($zipEntries | Where-Object { $_ -match '/' }).Count -gt 50)
    Test-SuiteCheck -Name 'Zip: Runners/Run-Menu.ps1 archived under its folder' -Pass ($zipEntries -contains 'Runners/Run-Menu.ps1')
    Test-SuiteCheck -Name "Zip: all $($expectedCleanups.Count) Manifest.psd1 present (no name collisions)" -Pass (@($zipEntries | Where-Object { $_ -like '*/Manifest.psd1' }).Count -eq $expectedCleanups.Count)
    Test-SuiteCheck -Name 'Zip: no machine inventories or personal settings' -Pass (@($zipEntries | Where-Object { $_ -like 'Audit/*.csv' -or $_ -like 'Config/*' }).Count -eq 0)
    Test-SuiteCheck -Name 'Zip: no legacy runners in archive' -Pass (@($zipEntries | Where-Object { $_ -match 'Run-Cleanup|Run-Monthly|Restore-All' }).Count -eq 0)
    Test-SuiteCheck -Name 'Zip: .git/Logs/Backups excluded' -Pass (@($zipEntries | Where-Object { $_ -match '(^|/)\.git/|(^|/)Logs/|(^|/)Backups/' }).Count -eq 0)
    $z2 = [System.IO.Compression.ZipFile]::OpenRead($zipInRoot)
    $zipInRootEntries = @($z2.Entries | ForEach-Object { $_.FullName })
    $z2.Dispose()
    Test-SuiteCheck -Name 'Zip: destination inside source root is not archived into itself' -Pass (
        (Test-Path $zipInRoot) -and
        (@($zipInRootEntries | Where-Object { $_ -like 'wcs-zip-test-*' }).Count -eq 0))
} catch {
    # Without this, an exception would skip the remaining checks and still count as success.
    Test-SuiteCheck -Name 'Zip: archive is created' -Pass $false -Detail $_.Exception.Message
} finally {
    if (Test-Path $zipTest) { Remove-Item $zipTest -Force -ErrorAction SilentlyContinue }
    if (Test-Path $zipInRoot) { Remove-Item $zipInRoot -Force -ErrorAction SilentlyContinue }
}

# --- 5b. Launcher checks ---------------------------------------------------------------
Test-SuiteCheck -Name 'Launcher: has -ZipUrl, -InstallDir, -Launch, -WhatIf params' -Pass (
    (Get-Content -Raw (Join-Path $SuiteRoot 'Launcher.ps1') -ErrorAction SilentlyContinue) -match '\[string\]\$ZipUrl' -and
    (Get-Content -Raw (Join-Path $SuiteRoot 'Launcher.ps1') -ErrorAction SilentlyContinue) -match '\[string\]\$InstallDir' -and
    (Get-Content -Raw (Join-Path $SuiteRoot 'Launcher.ps1')) -match '\[switch\]\$Launch' -and
    (Get-Content -Raw (Join-Path $SuiteRoot 'Launcher.ps1')) -match '\[switch\]\$WhatIf')

# --- 5c. Launcher one-liner docs + PS 5.1 compatibility --------------------------------
$launcherText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Launcher.ps1') -ErrorAction SilentlyContinue
$readmeText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'README.md') -ErrorAction SilentlyContinue
$oneLiner = 'irm https://raw.githubusercontent.com/patbaumgartner/WindowsCleanupSuite/main/Launcher.ps1 | iex'
Test-SuiteCheck -Name 'Docs: one-liner pipes to iex in Launcher help AND README (plain irm never executes)' -Pass (
    $launcherText -match [regex]::Escape($oneLiner) -and $readmeText -match [regex]::Escape($oneLiner))
Test-SuiteCheck -Name 'Launcher: #requires -Version 5.1 (loadable on Windows PowerShell 5.1)' -Pass ($launcherText -match '#requires -Version 5\.1')
Test-SuiteCheck -Name 'Launcher: no PS7-only operators (??, ?., &&, ||)' -Pass ($launcherText -notmatch '\?\?|\?\.|&&|\|\|')

# $PSScriptRoot is empty inside parameter DEFAULT values on PS 5.1 - it must only
# be used in script bodies. Scan all suite files for the param-default pattern.
$paramDefaultRoot = @()
foreach ($f in @(Get-ChildItem -Path $SuiteRoot -Recurse -File -Include '*.ps1' -ErrorAction SilentlyContinue)) {
    if ($f.FullName -match '\\\.git\\') { continue }
    if ((Get-Content -Raw -LiteralPath $f.FullName) -match '=\s*\(Split-Path\s+-Parent\s+\$PSScriptRoot\)') { $paramDefaultRoot += $f.FullName }
}
Test-SuiteCheck -Name 'No $PSScriptRoot in parameter defaults (empty on PS 5.1)' -Pass ($paramDefaultRoot.Count -eq 0) -Detail ($paramDefaultRoot -join '; ')

# Run the PS 5.1 parser over all files when powershell.exe is available (Windows).
$ps51 = if ($env:OS -eq 'Windows_NT') { Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe' } else { $null }
if ($ps51 -and (Test-Path $ps51)) {
    & $ps51 -NoProfile -ExecutionPolicy Bypass -File (Join-Path $SuiteRoot 'Tests\Invoke-PS51ParseCheck.ps1') -SuiteRoot $SuiteRoot | Out-Host
    Test-SuiteCheck -Name 'PS 5.1 parser accepts all suite files' -Pass ($LASTEXITCODE -eq 0)
} else {
    Test-SuiteCheck -Name 'PS 5.1 parser accepts all suite files (skipped: no powershell.exe)' -Pass $true
}

# --- 5d. Runtime-safe expressions (statements in parens throw at RUNTIME on 5.1+7) ------
# A statement used as an expression must be wrapped in $(...) or @(...); a bare
# "(if ...)" parses as a command invocation and fails with "The term 'if' is not
# recognized" when the line executes (apply mode). Scan comment-stripped code only
# (comments and this test's own pattern strings would false-positive).
function Get-SuiteCodeWithoutComments {
    param([string]$Path)
    return ((Get-Content -LiteralPath $Path) -replace '#.*$', '') -join "`n"
}
$parenStatement = @()
$dotVarChained = @()
foreach ($f in @(Get-ChildItem -Path $SuiteRoot -Recurse -File -Include '*.ps1' -ErrorAction SilentlyContinue)) {
    if ($f.FullName -match '\\\.git\\') { continue }
    $code = Get-SuiteCodeWithoutComments -Path $f.FullName
    # statement-in-parens in expression position: after = , return or at line start
    if ($code -match '(?:^|[=,]|\breturn)\s*\((?:if|switch|foreach|while|for)\b') { $parenStatement += $f.FullName }
    # chained dynamic member .$var.prop parses as (($obj).$var).prop -> always $null
    if ($code -match '\.\$\w+\.\w+') { $dotVarChained += $f.FullName }
}
Test-SuiteCheck -Name 'No statement-in-parens (if/switch/foreach/...) - throws at runtime on PS 5.1 AND 7.x' -Pass ($parenStatement.Count -eq 0) -Detail ($parenStatement -join '; ')
$dotVarName = 'No chained dynamic member access (dot-' + '$var' + '.prop) - always yields $null; use the parenthesized form'
Test-SuiteCheck -Name $dotVarName -Pass ($dotVarChained.Count -eq 0) -Detail ($dotVarChained -join '; ')

# An UNBOUND optional [ValidateSet] parameter throws on variable access (PS 5.1 + 7.x).
# Optional ValidateSet params must be read via $PSBoundParameters only.
$engineText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Core\CleanupEngine.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Engine: Set-WCSRegistryEntry has no [ValidateSet] on optional -Type (unbound read throws)' -Pass (
    $engineText -match '\[string\]\$Type' -and $engineText -notmatch '\[ValidateSet\([^\)]*\)\]\s*\r?\n\s*\[string\]\$Type')
Test-SuiteCheck -Name 'Engine: Get-WCSRegistryValue reads value via .($Entry.Name)' -Pass (
    $engineText -match '\.\(\$Entry\.Name\)' -or $engineText -match 'Get-WCSRegistryRaw -Path \$Entry\.Path')

# --- 6. Independence from the previous project ---------------------------------------
$previousProjectRefs = @('run-full-debloat', 'run-monthly-debloat', 'startup-bloat', 'windows-speedup')
$thisFile = Join-Path $PSScriptRoot 'Invoke-SuiteTests.ps1'
$files = @(Get-ChildItem -Path $SuiteRoot -Recurse -File -Include '*.ps1', '*.psd1' -ErrorAction SilentlyContinue)
foreach ($ref in $previousProjectRefs) {
    $hits = @()
    foreach ($f in $files) {
        if ($f.FullName -ieq $thisFile) { continue }
        $hits += @(Select-String -Path $f.FullName -Pattern $ref -ErrorAction SilentlyContinue)
    }
    Test-SuiteCheck -Name "No references to previous project ('$ref')" -Pass ($hits.Count -eq 0)
}

# --- 9. Menu, scheduler and tools ------------------------------------------------------
$menuText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Core\WCS.Menu.ps1') -ErrorAction SilentlyContinue
$runnerText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Runners\Run-Menu.ps1') -ErrorAction SilentlyContinue
function Get-SuiteParameterNames {
    param([string]$Path)
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
    return @($ast.ParamBlock.Parameters | ForEach-Object { $_.Name.VariablePath.UserPath } | Sort-Object)
}
Test-SuiteCheck -Name 'Runner: Run-Menu.ps1 accepts exactly the parameters of Core\WCS.Menu.ps1' -Pass (
    ((Get-SuiteParameterNames (Join-Path $SuiteRoot 'Runners\Run-Menu.ps1')) -join ',') -eq ((Get-SuiteParameterNames (Join-Path $SuiteRoot 'Core\WCS.Menu.ps1')) -join ','))
Test-SuiteCheck -Name 'Menu: preview jobs are refused without -WhatIf' -Pass ($menuText -match "if \(-not \`$job\.Args\['WhatIf'\]\) \{ throw")

# 9b. -Quick on the heavy cleanup scripts ---------------------------------------------
$quickScripts = @(
    'Cleanups\InstalledSoftware\Disable-InstalledSoftware.ps1',
    'Cleanups\TempAndJunkFiles\Disable-TempAndJunkFiles.ps1',
    'Cleanups\WindowsSpeedup\Disable-ServicesAndTasks.ps1'
)
foreach ($rel in $quickScripts) {
    $t = Get-Content -Raw -Path (Join-Path $SuiteRoot $rel) -ErrorAction SilentlyContinue
    Test-SuiteCheck -Name "Quick: $rel declares [switch]\$Quick" -Pass ($t -match '\[switch\]\$Quick')
}
$instText = Get-Content -Raw -Path (Join-Path $SuiteRoot $quickScripts[0]) -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Quick: InstalledSoftware builds a single-pass Uninstall index and skips the provisioned scan' -Pass (
    $instText -match 'function Get-SuiteUninstallIndex' -and
    $instText -match 'Provisioned-package scan skipped \(-Quick\)')
$wsText = Get-Content -Raw -Path (Join-Path $SuiteRoot $quickScripts[2]) -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Quick: ServicesAndTasks probes exact names directly and skips the OneDrive pattern scan' -Pass (
    $wsText -match 'Get-Service -Name \$Entry\.Name' -and
    $wsText -match 'Get-ScheduledTask -TaskName \$Entry\.Name -TaskPath \$Entry\.Path' -and
    $wsText -match 'Skipped OneDrive pattern scan \(-Quick\)')

# 9c. Scheduler: AutoReRunDays integration (WhatIf paths are safe non-admin) -----------
. (Join-Path $SuiteRoot 'Core\WCS.Scheduler.ps1')
Test-SuiteCheck -Name 'Scheduler: task name is WindowsCleanupSuite_ReRun' -Pass ($WCS_ReRunTaskName -eq 'WindowsCleanupSuite_ReRun')
# NOTE: -Prefs $null makes the functions read the real Config\UserPreferences.json
# (git-ignored, machine-dependent) - pass an empty object to test the deterministic fallback.
Test-SuiteCheck -Name 'Scheduler: -Days -1 resolves AutoReRunDays pref, fallback 7; explicit days pass through' -Pass (
    ((Get-WCSReRunDays -Days -1 -Prefs ([pscustomobject]@{ AutoReRunDays = 3 })) -eq 3) -and
    ((Get-WCSReRunDays -Days -1 -Prefs ([pscustomobject]@{})) -eq 7) -and
    ((Get-WCSReRunDays -Days 5) -eq 5))
Test-SuiteCheck -Name 'Scheduler: task command line honors stored Level/Topics (fallback -Level 1)' -Pass (
    ((Get-WCSReRunActionArguments -Prefs ([pscustomobject]@{})) -match '-Level 1') -and
    ((Get-WCSReRunActionArguments -Prefs ([pscustomobject]@{ Level = '2'; Topics = @('ServicesTasks', 'PrivacySettings') })) -match '-Level 2') -and
    ((Get-WCSReRunActionArguments -Prefs ([pscustomobject]@{ Level = '2'; Topics = @('ServicesTasks', 'PrivacySettings') })) -match 'ServicesTasks,PrivacySettings'))
Test-SuiteCheck -Name 'Scheduler: -WhatIf register/unregister previews return $true without touching the system' -Pass (
    (Register-WCSReRunTask -Days 3 -WhatIf -Prefs ([pscustomobject]@{})) -eq $true -and
    (Register-WCSReRunTask -Days 0 -WhatIf -Prefs ([pscustomobject]@{})) -eq $true)
$schedText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Core\WCS.Scheduler.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Scheduler: registers for the current user (not SYSTEM), elevated, not from the temp folder' -Pass (
    $schedText -match 'ValidateRange\(-1, 365\)' -and
    $schedText -notmatch "-User 'SYSTEM'" -and
    $schedText -match '-LogonType Interactive -RunLevel Highest' -and
    $schedText -match 'The suite is in the temp folder' -and
    $schedText -match 'Test-WCSIsAdmin' -and
    $schedText -match 'AutoReRunDays' -and
    $schedText -match 'if \(\$Days -eq 0\)')

# 9d. Backup review tool ---------------------------------------------------------------
$reviewText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Tools\Review-WCSBackup.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Review: tool has -List/-Cleanup/-Restore, uses Get-SuiteBackupReview, admin-gates restore' -Pass (
    $reviewText -match '\[switch\]\$List' -and
    $reviewText -match '\[string\]\$Cleanup' -and
    $reviewText -match '\[switch\]\$Restore' -and
    $reviewText -match 'Get-SuiteBackupReview' -and
    $reviewText -match 'Test-SuiteIsAdmin' -and
    $reviewText -match 'Restore-WCSBackup\.ps1')
Test-SuiteCheck -Name 'Engine: Get-SuiteBackupReview enumerates Backups records' -Pass (
    $engineText -match 'function Get-SuiteBackupReview')

# 9d2. WSL maintenance tools -------------------------------------------------------------
$compactTool = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Tools\Compact-WSLVHDX.ps1') -ErrorAction SilentlyContinue
$cacheTool = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Tools\Clear-WSLCaches.ps1') -ErrorAction SilentlyContinue
$cachesManifest = Import-PowerShellDataFile -Path (Join-Path $SuiteRoot 'Tools\WSL-Caches.psd1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'WSL compact: self-elevates, detaches from WSL, previews safely' -Pass (
    $compactTool -match 'SupportsShouldProcess' -and
    $compactTool -match '-Verb RunAs' -and
    $compactTool -match 'function Test-WCSRanInsideWSL' -and
    $compactTool -match 'if \(\$WhatIfPreference\)' -and
    $compactTool -match 'exit 0')
Test-SuiteCheck -Name 'WSL compact: wsl --manage + diskpart retry, Docker service and swap cleanup' -Pass (
    $compactTool -match 'wsl --manage \$Name --compact' -and
    $compactTool -match 'Invoke-WCSDiskPartCompact' -and
    $compactTool -match 'for \(\$attempt = 1; \$attempt -le \$Retries' -and
    $compactTool -match 'com\.docker\.service' -and
    $compactTool -match 'swap\.vhdx')
Test-SuiteCheck -Name 'WSL compact: Docker decline cancels, set-sparse failures counted, internal switches hidden' -Pass (
    $compactTool -match '\$dockerApproved' -and
    $compactTool -match 'Cancelled by ShouldProcess - Docker' -and
    $compactTool -match 'sparseExit -ne 0' -and
    $compactTool -match 'DontShow')
Test-SuiteCheck -Name 'WSL caches: manifest-driven, -List/-Category/-All/-WhatIf, base64 shell delivery' -Pass (
    $cacheTool -match 'SupportsShouldProcess' -and
    $cacheTool -match '\[switch\]\$List' -and
    $cacheTool -match '\[string\[\]\]\$Category' -and
    $cacheTool -match '\[switch\]\$All' -and
    $cacheTool -match 'Import-PowerShellDataFile' -and
    $cacheTool -match 'base64 -d \| sh')
Test-SuiteCheck -Name 'WSL caches: validator and safe glob expansion block protected paths' -Pass (
    $cacheTool -match 'function Test-WCSCacheManifest' -and
    $cacheTool -match '\$NeverDeleteFragments' -and
    $cacheTool -match 'OrdinalIgnoreCase' -and
    $cacheTool -match 'Unknown cache category' -and
    $cacheTool -match 'find \$rootQuoted -maxdepth 1' -and
    $cacheTool -match '_failed=0')
if ($null -ne $cachesManifest) {
    $cacheCategories = @($cachesManifest.Categories | Where-Object { $null -ne $_ })
    Test-SuiteCheck -Name "WSL caches: manifest defines $($cacheCategories.Count) categories" -Pass ($cacheCategories.Count -ge 10)
    $shaped = @($cacheCategories | Where-Object { $_.Name -and $_.Description -and ($null -ne $_.DefaultOn) -and (@($_.Paths).Count -gt 0 -or $_.Command) })
    Test-SuiteCheck -Name 'WSL caches: every category has Name/Description/DefaultOn and Paths or Command' -Pass ($shaped.Count -eq $cacheCategories.Count)
    $categoryNames = @($cacheCategories | ForEach-Object { [string]$_.Name })
    foreach ($required in @('GradleCaches', 'npmCache', 'SdkmanInstallers', 'KotlinCaches', 'CargoCaches', 'BunCache')) {
        Test-SuiteCheck -Name "WSL caches: manifest has '$required' category" -Pass ($categoryNames -contains $required)
    }
    $neverDelete = @('HermesUvCache', 'PlatformIOToolchains', 'NodeToolchains', 'DownloadedBinaries', 'BuildOutputs', 'NodeModules', 'VSCodeServerExtensions', 'DockerCliCache')
    $leaked = @($neverDelete | Where-Object { $categoryNames -contains $_ })
    Test-SuiteCheck -Name 'WSL caches: toolchains, binaries, build outputs, extensions and Docker config are not selectable' -Pass ($leaked.Count -eq 0)
    $needsPreview = @($cacheCategories | Where-Object { $_.Command -and -not $_.PreviewCommand })
    Test-SuiteCheck -Name 'WSL caches: every Command has a PreviewCommand' -Pass ($needsPreview.Count -eq 0)
} else {
    Test-SuiteCheck -Name 'WSL caches: manifest imports' -Pass $false
}
# --- 10. Hardening regressions (deep-review fixes) --------------------------------------

# 10a. Backups: a second run must never overwrite the ORIGINAL pre-change record.
$tmpBackup = Join-Path ([System.IO.Path]::GetTempPath()) "wcs-backup-test-$PID"
try {
    $null = New-SuiteBackupFile -BackupRoot $tmpBackup -FileName 'svc_test.txt' -Record @{ Type = 'Service'; StartType = 2 }
    $null = New-SuiteBackupFile -BackupRoot $tmpBackup -FileName 'svc_test.txt' -Record @{ Type = 'Service'; StartType = 3 }
    $savedRecord = Get-Content -Raw -Path (Join-Path $tmpBackup 'svc_test.txt') | ConvertFrom-Json
    Test-SuiteCheck -Name 'Backups: repeated runs preserve the ORIGINAL record (no overwrite)' -Pass ($savedRecord.StartType -eq 2)
} finally {
    if (Test-Path $tmpBackup) { Remove-Item -Recurse -Force $tmpBackup -ErrorAction SilentlyContinue }
}

# 10b. -Quick is preview-only in the heavy scripts themselves (not just the menu).
$quickGuardOk = $true
foreach ($rel in @('Cleanups\InstalledSoftware\Disable-InstalledSoftware.ps1', 'Cleanups\TempAndJunkFiles\Disable-TempAndJunkFiles.ps1', 'Cleanups\WindowsSpeedup\Disable-ServicesAndTasks.ps1')) {
    $t = Get-Content -Raw -Path (Join-Path $SuiteRoot $rel) -ErrorAction SilentlyContinue
    if ($t -notmatch '\$Quick -and -not \$WhatIfPreference') { $quickGuardOk = $false }
}
Test-SuiteCheck -Name 'Quick: all three heavy scripts reject -Quick without -WhatIf standalone' -Pass $quickGuardOk

# 10c. InstalledSoftware: provisioned handling is PS 5.1-compatible and preview-safe.
$instText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\InstalledSoftware\Disable-InstalledSoftware.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'InstalledSoftware: provisioned scan has no -AllUsers (PS 5.1), removes by PackageName, ShouldProcess-gated' -Pass (
    ($instText -notmatch 'Get-AppxProvisionedPackage -Online -AllUsers') -and
    ($instText -match 'Remove-AppxProvisionedPackage -Online -PackageName \$pkg\.PackageName') -and
    ($instText -match 'ShouldProcess\(\$pkg\.DisplayName, ''Remove provisioned app''\)') -and
    ($instText -match 'PackageName = \$pkg\.PackageName'))
Test-SuiteCheck -Name 'InstalledSoftware: UWP removal is ShouldProcess-gated (preview cannot remove AppX)' -Pass (
    $instText -match 'ShouldProcess\(\$app\.Name, "Remove UWP app \(\$scope\)"\)')
Test-SuiteCheck -Name 'InstalledSoftware: Win32 preview scans installed apps BEFORE the ShouldProcess gate' -Pass (
    $instText -match 'Match installed apps FIRST')
$instRestoreText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\InstalledSoftware\Restore-InstalledSoftware.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'InstalledSoftware: restore documents provisioned records as not auto-restorable + admin gate' -Pass (
    ($instRestoreText -match 'UwpProvisioned') -and ($instRestoreText -match 'Skipped \(Admin\)'))

# 10d. LoginSafe exclusions only apply when -LoginSafe was actually requested.
$wsText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\WindowsSpeedup\Disable-ServicesAndTasks.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'ServicesAndTasks: LoginSafe exclusions gated behind -LoginSafe' -Pass (
    $wsText -match 'if \(\$LoginSafe -and \(Test-SuiteLoginSafeExcluded')
Test-SuiteCheck -Name 'ServicesAndTasks: AppModel backup records value existence (UserEnabledStartupOnceExists/LastDisabledTimeExists)' -Pass (
    ($wsText -match 'UserEnabledStartupOnceExists') -and ($wsText -match 'LastDisabledTimeExists'))
$wsRestoreText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\WindowsSpeedup\Restore-ServicesAndTasks.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'ServicesAndTasks: restore prefers Enabled flag, QWORD LastDisabledTime, removes originally-absent values' -Pass (
    ($wsRestoreText -match 'hasEnabled') -and
    ($wsRestoreText -match '\[long\]\$record\.LastDisabledTime') -and
    ($wsRestoreText -match 'LastDisabledTimeExists') -and
    ($wsRestoreText -match 'VisualFXSettingExists'))

# 10d2. Auto-start hardening: disable the flag AND remove the autorun, discover
# packaged startup tasks from the live package manifest, keep manual starts working.
$engineText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Core\CleanupEngine.ps1') -ErrorAction SilentlyContinue
$sbText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\StartupBloat\Disable-StartupBloat.ps1') -ErrorAction SilentlyContinue
$sbRestoreText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\StartupBloat\Restore-StartupBloat.ps1') -ErrorAction SilentlyContinue
$sbManifest = Import-PowerShellDataFile -Path (Join-Path $SuiteRoot 'Cleanups\StartupBloat\Manifest.psd1') -ErrorAction SilentlyContinue
$wsManifestAuto = Import-PowerShellDataFile -Path (Join-Path $SuiteRoot 'Cleanups\WindowsSpeedup\Manifest.psd1') -ErrorAction SilentlyContinue
$odText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\OneDrive\Disable-OneDrive.ps1') -ErrorAction SilentlyContinue
$odRestoreText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\OneDrive\Restore-OneDrive.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Engine: StartupApproved flags read as real REG_BINARY byte[]' -Pass (
    $engineText.Contains('function Get-WCSRegistryBinaryValue') -and
    $engineText.Contains('$key.GetValue($Name, $null)') -and
    $engineText.Contains('function New-WCSStartupDisabledFlag'))
Test-SuiteCheck -Name 'StartupBloat: disables StartupApproved flag as well as removing Run value' -Pass (
    $sbText.Contains('Get-WCSRunStartupApprovedPath') -and
    $sbText.Contains('New-WCSStartupDisabledFlag') -and
    $sbText.Contains("Type = 'StartupApprovedFlag'"))
Test-SuiteCheck -Name 'StartupBloat: Startup-folder shortcuts are moved to backups, not deleted' -Pass (
    @($sbManifest.StartupFolders).Count -gt 0 -and
    $sbText.Contains('Move-Item -LiteralPath') -and
    $sbRestoreText.Contains("record.Type -eq 'StartupShortcut'"))
Test-SuiteCheck -Name 'WindowsSpeedup: StartupApproved uses byte[] helper (no Object[] cast bug)' -Pass (
    $wsText.Contains('Get-WCSRegistryBinaryValue -Path $Entry.Path -Name $name') -and
    -not $wsText.Contains('value is not a binary StartupApproved flag'))
Test-SuiteCheck -Name 'WindowsSpeedup: packaged startup TaskIds discovered from installed app manifests' -Pass (
    $wsText.Contains('Get-WCSPackagedStartupTasks') -and
    $wsText.Contains('Get-AppxPackageManifest') -and
    @($wsManifestAuto.AppModelStartup | Where-Object { $_.PackageFamilyPattern -like '5319275A.WhatsAppDesktop*' }).Count -gt 0)
Test-SuiteCheck -Name 'WindowsSpeedup: versioned app updater tasks matched by executable path' -Pass (
    @($wsManifestAuto.TaskActionPatterns).Count -gt 0 -and
    $wsText.Contains('$task.Actions | ForEach-Object'))
Test-SuiteCheck -Name 'WindowsSpeedup: LoginSafe no longer skips OneDrive autorun/tasks' -Pass (
    -not $wsText.Contains('Skipped OneDrive Run autorun (LoginSafe)') -and
    -not $wsText.Contains('Skipped OneDrive scheduled task changes (LoginSafe)'))
Test-SuiteCheck -Name 'WindowsSpeedup: cloud app services are Manual in every level but still manually startable' -Pass (
    @($wsManifestAuto.Services | Where-Object { $_.Name -eq 'DbxSvc' -and $null -eq $_.Profile }).Count -gt 0 -and
    @($wsManifestAuto.Services | Where-Object { $_.Name -eq 'OneDrive.Sync.Service' -and $null -eq $_.Profile }).Count -gt 0 -and
    @($wsManifestAuto.Services | Where-Object { $_.Name -eq 'PcaSvc' -and $null -eq $_.Profile }).Count -gt 0 -and
    @($wsManifestAuto.Services | Where-Object { $_.Name -eq 'Spooler' -and $_.Risky -eq $true }).Count -gt 0)
Test-SuiteCheck -Name 'OneDrive: startup flag disabled and restorable when Run value is recreated' -Pass (
    $odText.Contains('New-WCSStartupDisabledFlag') -and
    $odRestoreText.Contains("'StartupApprovedFlag'"))
Test-SuiteCheck -Name 'StartupBloat: app-internal autorun settings backed up and restorable' -Pass (
    $engineText.Contains('function Get-WCSSqliteSingleValue') -and
    $engineText.Contains('function Set-WCSSqliteSingleValue') -and
    $engineText.Contains('function Get-WCSPythonCommand') -and
    $sbText.Contains('AppAutoStartSettings') -and
    $sbText.Contains("Type = 'AppAutoStartSqlite'") -and
    $sbText.Contains("Type = 'AppAutoStartRegistry'") -and
    $sbRestoreText.Contains("record.Type -eq 'AppAutoStartSqlite'") -and
    $sbRestoreText.Contains("record.Type -eq 'AppAutoStartRegistry'"))
Test-SuiteCheck -Name 'StartupBloat: kDrive autoStart and OneDrive AutoStartEnabled disabled by default' -Pass (
    @($sbManifest.AppAutoStartSettings | Where-Object { $_.Name -eq 'kDrive' -and $_.Kind -eq 'Sqlite' -and $_.Column -eq 'autoStart' -and $_.DisabledValue -eq 0 }).Count -gt 0 -and
    @($sbManifest.AppAutoStartSettings | Where-Object { $_.Name -eq 'OneDrive' -and $_.Kind -eq 'Registry' -and $_.ValueName -eq 'AutoStartEnabled' -and $_.DisabledValue -eq 0 }).Count -gt 0)
Test-SuiteCheck -Name 'WindowsSpeedup: WpnUserService is protected and no longer disabled' -Pass (
    @($wsManifestAuto.Services | Where-Object { $_.Name -like 'WpnUserService*' -or $_.NamePattern -like 'WpnUserService*' }).Count -eq 0 -and
    @($wsManifestAuto.ProtectedPatterns) -contains 'WpnUserService*')
$extManifest = Import-PowerShellDataFile -Path (Join-Path $SuiteRoot 'Cleanups\ExtremeExtras\Manifest.psd1') -ErrorAction SilentlyContinue
$extText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\ExtremeExtras\Disable-ExtremeExtras.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'ExtremeExtras: WpnUserService is protected and no longer disabled' -Pass (
    $null -ne $extManifest -and
    @($extManifest.Services | Where-Object { $_.Name -like 'WpnUserService*' }).Count -eq 0 -and
    @($extManifest.ProtectedPatterns) -contains 'WpnUserService*' -and
    $extText.Contains('Invoke-SuiteServiceEntry'))

# 10f. Network: static DNS on a DHCP interface must survive restore.
$netText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\Network\Disable-Network.ps1') -ErrorAction SilentlyContinue
$netRestoreText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\Network\Restore-Network.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Network: backup records WasStaticDns (DNS origin, not IP DHCP state)' -Pass (
    ($netText -match 'WasStaticDns = \[bool\]\$staticDns') -and ($netText -match "NameServer"))
Test-SuiteCheck -Name 'Network: restore honors WasStaticDns and is admin-gated' -Pass (
    ($netRestoreText -match 'WasStaticDns') -and ($netRestoreText -match 'nothing was applied'))

# 10g. PowerPlan: activates the DUPLICATED scheme, backs up previous plan + hibernation.
$ppText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\PowerPlan\Enable-UltimatePerformancePlan.ps1') -ErrorAction SilentlyContinue
$ppRestoreText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Cleanups\PowerPlan\Restore-PowerPlan.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'PowerPlan: parses the new GUID from -duplicatescheme and activates it' -Pass (
    ($ppText -match 'Get-WCSPowerCfgGuid') -and ($ppText -match '-setactive \$newGuid'))
Test-SuiteCheck -Name 'PowerPlan: PowerPlanState backup (previous scheme + hibernation); hibernate admin-gated' -Pass (
    ($ppText -match "Type = 'PowerPlanState'") -and
    ($ppText -match 'HibernateEnabled') -and
    ($ppText -match 'Skipped \(Admin\): disable hibernate'))
Test-SuiteCheck -Name 'PowerPlan: restore reactivates PreviousActiveScheme and restores hibernation ON/OFF' -Pass (
    ($ppRestoreText -match 'PreviousActiveScheme') -and ($ppRestoreText -match 'HIBERNATE \$onOff'))

# 10h. Menu/entry points: apply safety.
Test-SuiteCheck -Name 'Menu: both entry scripts support -WhatIf (SupportsShouldProcess)' -Pass (
    ($menuText -match 'CmdletBinding\(SupportsShouldProcess = \$true\)') -and
    ($runnerText -match 'CmdletBinding\(SupportsShouldProcess = \$true\)'))
Test-SuiteCheck -Name 'Menu: every apply goes through confirmation and restore point (Invoke-WCSApply)' -Pass (
    (@([regex]::Matches($menuText, 'Invoke-WCSTopicCleanups [^\r\n]* -Apply\b(?!:)')).Count -eq 1) -and
    ($menuText -match 'Apply aborted: no System Restore point'))
Test-SuiteCheck -Name 'Menu: missing cleanup script aborts job construction (no partial apply)' -Pass (
    $menuText -match 'Write-Error "  Missing script:')

# 10i. Scheduler: SYSTEM task hardening + argument-injection validation.
Test-SuiteCheck -Name 'Scheduler: task action uses -NoProfile -ExecutionPolicy Bypass and System32 PowerShell preferred' -Pass (
    ($schedText -match '-NoProfile -ExecutionPolicy Bypass -File') -and
    ($schedText -match 'if \(Test-Path \$systemPs\) \{ return \$systemPs \}'))
$injectedArgs = Get-WCSReRunActionArguments -Prefs ([pscustomobject]@{ Level = '4 -AllowRisky'; Topics = @('ServicesTasks', 'Bad;Topic') })
Test-SuiteCheck -Name 'Scheduler: hostile stored Level/Topics cannot inject task arguments' -Pass (
    ($injectedArgs -match '-Level 1 ') -and
    ($injectedArgs -notmatch '-AllowRisky') -and
    ($injectedArgs -notmatch 'Bad;Topic') -and
    ($injectedArgs -match "ServicesTasks"))
Test-SuiteCheck -Name 'Scheduler: unreadable prefs file fails registration instead of falling back to -Level 4' -Pass (
    $schedText -match 'unreadable/invalid JSON')

# 10j. Engine honesty + restore type fidelity.
Test-SuiteCheck -Name 'Engine: generic registry records capture PreviousType (old kind) + NewValue' -Pass (
    ($engineText -match 'PreviousType = \$prevType') -and ($engineText -match 'NewValue = \$Entry.Value'))
Test-SuiteCheck -Name 'Engine: service restore uses -ErrorAction Stop (no fake success)' -Pass (
    $engineText -match 'Set-Service -Name \$record\.Name -StartupType \$mode -ErrorAction Stop')
$toolText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Tools\Restore-WCSBackup.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Restore tool: no bare $WhatIf variable (only $WhatIfPreference)' -Pass (
    ($toolText -notmatch '\(-not \$WhatIf\)') -and ($toolText -notmatch '-WhatIf:\$WhatIf(?![A-Za-z])'))
Test-SuiteCheck -Name 'Restore tool: covers every cleanup of the engine, last applied first' -Pass (
    ($toolText -match 'Get-SuiteCleanupNames') -and ($toolText -match '\$i = \$known\.Count - 1'))

# 10k. Updates + audits + zip helper hardening.
$updatesText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Core\WCS.Updates.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Updates: re-debloat forwards Topics/AllowRisky via HASHTABLE splat (array splat mis-binds MaxParallel)' -Pass (
    ($updatesText -match '\[string\[\]\]\$Topics') -and
    ($updatesText -match "\`$menuArgs\['Topics'\]") -and
    ($updatesText -match '& \$menu \@menuArgs'))
$auditStateText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Audit\Audit-State.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Audit-State: PathPattern compared with -like (wildcards work)' -Pass (
    $auditStateText -match '\$pathIsPattern -and \$_\.TaskPath -like \$path')
$healthText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Audit\Check-SystemHealth.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'Check-SystemHealth: repair steps hard admin-gated (scan stays read-only)' -Pass (
    ($healthText -match 'Skipped \(Admin\): repair step') -and ($healthText -match '\$WhatIfPreference'))
$zipHelperText = Get-Content -Raw -Path (Join-Path $SuiteRoot 'Tools\New-WCSZip.ps1') -ErrorAction SilentlyContinue
Test-SuiteCheck -Name 'New-WCSZip: LiteralPath for wildcard-safe source handling' -Pass (
    ($zipHelperText -match 'Resolve-Path -LiteralPath') -and ($zipHelperText -match 'Get-ChildItem -LiteralPath'))

Write-Host ''
Write-Host "Results: $($script:Passed) passed, $($script:Failed) failed"
if ($script:Failed -gt 0) { exit 1 }
