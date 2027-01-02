#requires -Version 5.1
<#
.SYNOPSIS
    Disables advertising, typing/inking collection and personalization for the current user.

.DESCRIPTION
    Data-driven from Manifest.psd1. Each change is backed up in Backups\PrivacySettings
    so Restore-PrivacySettings.ps1 can restore the previous state. Machine-wide
    telemetry policies belong to the Privacy cleanup.

.PARAMETER Level
    Menu level (1-4, default 1). Entries with a higher Level are skipped.

.PARAMETER WhatIf
    Preview mode - shows what would change without touching the system.

.EXAMPLE
    & '.\Disable-PrivacySettings.ps1' -WhatIf -Level 2
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateRange(1, 4)]
    [int]$Level = 1
)

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$manifest   = Get-SuiteManifest -CleanupName 'PrivacySettings'
$backupRoot = Get-SuiteBackupRoot -CleanupName 'PrivacySettings'

foreach ($entry in @($manifest.Entries | Where-Object { [int]$_.Level -le $Level })) {
    Set-WCSRegistryEntry -Entry $entry -BackupRoot $backupRoot
}
