#requires -Version 5.1
<#
.SYNOPSIS
    Makes Windows Update less intrusive without turning security updates off.

.DESCRIPTION
    Data-driven from Manifest.psd1: the update service starts on demand, restarts never
    happen while somebody is signed in, and drivers are left to the vendor tools.
    Changes are reversible via Restore-WindowsUpdates.ps1.

.PARAMETER Level
    Menu level (1-4, default 4). Registry entries with a higher Level are skipped.

.PARAMETER WhatIf
    Preview mode - shows what would change without touching the system.

.EXAMPLE
    & '.\Disable-WindowsUpdates.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateRange(1, 4)]
    [int]$Level = 4
)

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$manifest   = Get-SuiteManifest -CleanupName 'WindowsUpdates'
$backupRoot = Get-SuiteBackupRoot -CleanupName 'WindowsUpdates'

foreach ($entry in @($manifest.Services)) {
    Invoke-SuiteServiceEntry -Entry $entry -Manifest $manifest -BackupRoot $backupRoot -Mode $entry.Action -Preview:$WhatIfPreference
}
foreach ($entry in @($manifest.RegistryEntries | Where-Object { -not $_.Level -or [int]$_.Level -le $Level })) {
    Set-WCSRegistryEntry -Entry $entry -BackupRoot $backupRoot
}

Write-Host "Done. Backups are in $backupRoot"
