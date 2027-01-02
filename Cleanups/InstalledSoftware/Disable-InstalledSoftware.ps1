#requires -Version 5.1
<#
.SYNOPSIS
    Removes commonly unwanted third-party software: Win32 apps (via their
    uninstaller) and Windows 10+ UWP apps (via Get-AppxPackage).

.DESCRIPTION
    - Win32Apps: reads the UninstallString from the HKLM Uninstall keys,
      backs up the key values, and runs the uninstaller.
    - UwpApps: removes UWP apps for all users via Remove-AppxPackage, and
      removes provisioned packages via Remove-AppxProvisionedPackage.

    Based on Marvin700 Remove-BloatwareAppsList.ps1, Raphire Win11Debloat,
    and LeDragoX Win-Debloat-Tools.

.PARAMETER WhatIf
    Preview mode - shows what would change without touching the system.

.PARAMETER Level
    Menu level (1-4, default 4). Entries whose manifest Level is higher are kept.

.PARAMETER Quick
    Fast preview: enumerates the Uninstall keys once (single pass) instead of once per
    manifest entry, and skips the full provisioned-package scan.

.EXAMPLE
    & 'WindowsCleanupSuite\Cleanups\InstalledSoftware\Disable-InstalledSoftware.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$Quick,
    [ValidateRange(1, 4)]
    [int]$Level = 4
)

if ($Quick -and -not $WhatIfPreference) {
    Write-Error '-Quick is a preview-only fast mode and cannot be combined with apply mode. Use -WhatIf or drop -Quick.'
    exit 1
}

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$manifest   = Get-SuiteManifest -CleanupName 'InstalledSoftware'
$backupRoot = Get-SuiteBackupRoot -CleanupName 'InstalledSoftware'

# ---------------- Win32 apps ----------------
Write-Host 'Installed-software cleanup (Win32 apps)'
$uninstallKeys = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')

# Single-pass index of every Uninstall entry: enumerating the subkeys once and matching
# in memory is O(total entries) instead of O(manifest entries x total entries).
$script:uninstallIndex = $null
function Get-SuiteUninstallIndex {
    if ($null -ne $script:uninstallIndex) { return $script:uninstallIndex }
    $idx = @()
    foreach ($keyPath in $uninstallKeys) {
        if (-not (Test-Path $keyPath)) { continue }
        foreach ($subKey in @(Get-ChildItem $keyPath -ErrorAction SilentlyContinue)) {
            try { $ip = Get-ItemProperty -Path $subKey.PSPath -ErrorAction Stop } catch { continue }
            $idx += [pscustomobject]@{
                DisplayName     = if ($ip.PSObject.Properties.Name -contains 'DisplayName') { [string]$ip.DisplayName } else { '' }
                Publisher       = if ($ip.PSObject.Properties.Name -contains 'Publisher') { [string]$ip.Publisher } else { '' }
                HasPublisher    = [bool]($ip.PSObject.Properties.Name -contains 'Publisher')
                UninstallString = if ($ip.PSObject.Properties.Name -contains 'UninstallString') { [string]$ip.UninstallString } else { '' }
                RegKeyPath      = $subKey.PSPath
                AllValues       = $ip
            }
        }
    }
    $script:uninstallIndex = $idx
    return $idx
}

foreach ($entry in @($manifest.Win32Apps | Where-Object { -not $_.Level -or [int]$_.Level -le $Level })) {
    if ($entry.Kept) { Write-Host "  Kept by user request: $(Get-SuiteEntryLabel -Entry $entry)"; continue }

    # Match installed apps FIRST (read-only, also in preview) so -WhatIf/-Quick report
    # what is actually installed instead of 'Would remove' for every manifest entry.
    $found = $false
    foreach ($app in @(Get-SuiteUninstallIndex | Where-Object {
        if ($entry.NamePattern) { $_.DisplayName -like $entry.NamePattern } else { $_.DisplayName -eq $entry.Name }
    })) {
        if ($entry.Publisher -and $app.HasPublisher -and $app.Publisher -notlike $entry.Publisher) {
            Write-Host "  Publisher mismatch for '$($app.DisplayName)' ('$($app.Publisher)' vs '$($entry.Publisher)'), skipping"
            continue
        }
        if (Test-SuiteIsProtected -Name $app.DisplayName -Manifest $manifest) {
            Write-Host "  Skipped (Protected): $($app.DisplayName)"
            $found = $true
            continue
        }
        if ($app.UninstallString) {
            if (-not $PSCmdlet.ShouldProcess($app.DisplayName, 'Remove Win32 app via uninstaller')) {
                Write-Host "  Would remove Win32 app: $($app.DisplayName)"
                $found = $true
                continue
            }
            $ip = $app.AllValues
            $displayName = $app.DisplayName
                $values = @($ip.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object {
                    @{
                        Name = $_.Name
                        Value = if ($_.Value -is [byte[]]) { [Convert]::ToBase64String($_.Value) } else { $_.Value }
                        Type = Get-WCSRegistryType $_.Value
                    }
                })
                $record = @{
                    Type = 'Win32'; Name = $displayName
                    Publisher = $app.Publisher
                    UninstallString = $app.UninstallString
                    RegKeyPath = $app.RegKeyPath
                    Values = $values
                }
                New-SuiteBackupFile -BackupRoot $backupRoot -FileName "win32_$(Get-SuiteSafeFileName $displayName).json" -Record $record | Out-Null
                try {
                    $proc = Start-Process -FilePath cmd.exe -ArgumentList '/c', $app.UninstallString -Wait -PassThru -ErrorAction Stop
                } catch {
                    Write-Warning "  Could not start uninstaller for '$displayName': $($_.Exception.Message) (backup kept in $backupRoot)"
                    $proc = $null
                }
                $exitCode = if ($proc) { $proc.ExitCode } else { $null }
                # 1641/3010: success, restart required.
                if ($null -ne $exitCode -and $exitCode -in @(0, 1641, 3010)) {
                    Write-Host "  Removed Win32 app: $displayName"
                } elseif ($null -ne $exitCode) {
                    Write-Warning "  Uninstaller for '$displayName' exited with code $exitCode (failed or cancelled) - backup kept in $backupRoot"
                }
                $found = $true
        } else {
            Write-Warning "  No uninstaller string for '$($app.DisplayName)' - skipping"
        }
    }
    if (-not $found) { Write-Host "  Win32 app not installed or no uninstaller: $(Get-SuiteEntryLabel -Entry $entry)" }
}

# ---------------- UWP apps ----------------
Write-Host 'Installed-software cleanup (UWP apps)'
# -AllUsers / Remove-AppxPackage -AllUsers need elevation; stay at current-user scope otherwise.
$canAllUsers = Test-SuiteIsAdmin
$keptPatterns = @($manifest.UwpApps | Where-Object { $_.Kept } | ForEach-Object { Get-SuiteEntryLabel -Entry $_ })
function Test-SuiteAppKept {
    param([string]$Name)
    foreach ($keptPattern in $keptPatterns) { if ($Name -like $keptPattern) { return $true } }
    return (Test-SuiteIsProtected -Name $Name -Manifest $manifest)
}

# Enumerate once and match in memory. NonRemovable packages are part of Windows.
$installed = @()
try {
    $installed = if ($canAllUsers) { @(Get-AppxPackage -AllUsers -ErrorAction Stop) } else { @(Get-AppxPackage -ErrorAction Stop) }
} catch { Write-Warning "  Could not list Store apps: $($_.Exception.Message)" }
$provisioned = @()
if ($canAllUsers -and -not $Quick) {
    # Get-AppxProvisionedPackage has no -AllUsers parameter.
    try { $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop) } catch { Write-Host "  Provisioned-package scan skipped: $($_.Exception.Message)" }
} elseif ($Quick) { Write-Host '  Provisioned-package scan skipped (-Quick)' }

$scope = if ($canAllUsers) { 'all users' } else { 'current user' }
$notInstalled = 0
$handled = @{}
foreach ($entry in @($manifest.UwpApps)) {
    $pattern = Get-SuiteEntryLabel -Entry $entry
    if ($entry.Kept) { Write-Host "  Kept by user request: $pattern"; continue }
    $apps = @($installed | Where-Object { $_.Name -like $pattern -and -not $handled.ContainsKey([string]$_.PackageFullName) })
    $images = @($provisioned | Where-Object { $_.DisplayName -like $pattern -and -not $handled.ContainsKey([string]$_.PackageName) })
    if (-not $apps.Count -and -not $images.Count) { $notInstalled++; continue }
    if ($entry.Level -and [int]$entry.Level -gt $Level) {
        Write-Host "  Kept (removed from level $($entry.Level)): $($entry.Reason)"
        continue
    }

    foreach ($app in $apps) {
        $handled[[string]$app.PackageFullName] = $true
        if (Test-SuiteAppKept -Name $app.Name) { Write-Host "  Skipped (Protected): $($app.Name)"; continue }
        if ($app.NonRemovable) { Write-Host "  Skipped (part of Windows): $($app.Name)"; continue }
        # Remove-AppxPackage has no usable -WhatIf: gate explicitly so previews are read-only.
        if (-not $PSCmdlet.ShouldProcess($app.Name, "Remove UWP app ($scope)")) {
            Write-Host "  Would remove UWP app ($scope): $($app.Name)"
            continue
        }
        New-SuiteBackupFile -BackupRoot $backupRoot -FileName "uwp_removed_$(Get-SuiteSafeFileName $app.Name).json" -Record @{
            Type = 'UwpRemoved'; Name = $app.Name; PackageFullName = $app.PackageFullName; Scope = $scope
        } | Out-Null
        # Some packages throw "Access is denied" even for admins: one failure must not end the run.
        try {
            if ($canAllUsers) { Remove-AppxPackage -AllUsers -Package $app.PackageFullName -ErrorAction Stop | Out-Null }
            else { Remove-AppxPackage -Package $app.PackageFullName -ErrorAction Stop | Out-Null }
            Write-Host "  Removed UWP app ($scope): $($app.Name)"
        } catch {
            Write-Warning "  Could not remove UWP app $($app.Name): $($_.Exception.Message)"
        }
    }

    # Provisioned packages are what Windows installs for every new user.
    foreach ($pkg in $images) {
        $handled[[string]$pkg.PackageName] = $true
        if (Test-SuiteAppKept -Name $pkg.DisplayName) { Write-Host "  Skipped (Protected): $($pkg.DisplayName)"; continue }
        if (-not $PSCmdlet.ShouldProcess($pkg.DisplayName, 'Remove provisioned app')) {
            Write-Host "  Would remove provisioned app: $($pkg.DisplayName)"
            continue
        }
        $record = @{ Type = 'UwpProvisioned'; DisplayName = $pkg.DisplayName; PackageName = $pkg.PackageName; PublisherId = $pkg.PublisherId; Architecture = $pkg.Architecture }
        New-SuiteBackupFile -BackupRoot $backupRoot -FileName "uwp_$(Get-SuiteSafeFileName $pkg.DisplayName).json" -Record $record | Out-Null
        try {
            Remove-AppxProvisionedPackage -Online -PackageName $pkg.PackageName -ErrorAction Stop | Out-Null
            Write-Host "  Removed provisioned app: $($pkg.DisplayName)"
        } catch {
            Write-Warning "  Could not remove provisioned app $($pkg.DisplayName): $($_.Exception.Message)"
        }
    }
}
Write-Host "  Not installed: $notInstalled catalog app(s)"
if (-not $canAllUsers) { Write-Host '  Note: run elevated to remove apps for all users. Removed apps can be reinstalled from the Microsoft Store.' }

Write-Host "Done. Backups are in $backupRoot"
