#requires -Version 5.1
<#
.SYNOPSIS
    Makes File Explorer, the taskbar and the Start menu calmer and more useful.

.DESCRIPTION
    Opt-in: no level selects this topic by default, because it changes how the desktop looks.
    Data-driven from Manifest.psd1. Every value is backed up to Backups\DesktopTweaks
    before it is changed. HKLM entries require Administrator and are skipped otherwise.

.PARAMETER Level
    Menu level (1-4, default 4). Entries with a higher Level are skipped.

.PARAMETER WhatIf
    Preview mode - shows what would change without touching the system.

.EXAMPLE
    & '.\Set-DesktopTweaks.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateRange(1, 4)]
    [int]$Level = 4
)

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$manifest   = Get-SuiteManifest -CleanupName 'DesktopTweaks'
$backupRoot = Get-SuiteBackupRoot -CleanupName 'DesktopTweaks'

foreach ($entry in @($manifest.Entries | Where-Object { -not $_.Level -or [int]$_.Level -le $Level })) {
    Invoke-SuiteRegistryEntry -Entry $entry -Manifest $manifest -BackupRoot $backupRoot -Preview:$WhatIfPreference
}

Write-Host ''
Write-Host "Done. Backups are in $backupRoot"
