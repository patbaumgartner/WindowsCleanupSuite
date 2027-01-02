#requires -Version 5.1
<#
.SYNOPSIS
    Turns off Game DVR background recording and the Game Bar controller shortcut.

.DESCRIPTION
    Opt-in: games keep working, only background capture is turned off.
    Data-driven from Manifest.psd1. Every value is backed up to Backups\Gaming
    before it is changed. HKLM entries require Administrator and are skipped otherwise.

.PARAMETER WhatIf
    Preview mode - shows what would change without touching the system.

.EXAMPLE
    & '.\Disable-GameCapture.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$manifest   = Get-SuiteManifest -CleanupName 'Gaming'
$backupRoot = Get-SuiteBackupRoot -CleanupName 'Gaming'

foreach ($entry in @($manifest.Entries)) {
    Invoke-SuiteRegistryEntry -Entry $entry -Manifest $manifest -BackupRoot $backupRoot -Preview:$WhatIfPreference
}

Write-Host ''
Write-Host "Done. Backups are in $backupRoot"
