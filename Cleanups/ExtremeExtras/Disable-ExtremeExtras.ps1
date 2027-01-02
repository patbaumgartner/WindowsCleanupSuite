#requires -Version 5.1
<#
.SYNOPSIS
    Fully disables the level-4 services (app readiness, Store broker, SMS routing).

.DESCRIPTION
    Data-driven from Manifest.psd1. The original start type is recorded in
    Backups\ExtremeExtras first. Requires Administrator.

.PARAMETER Level
    Menu level (default 4). Entries with a higher Level are skipped.

.PARAMETER WhatIf
    Preview mode - shows what would change without touching the system.

.EXAMPLE
    & '.\Disable-ExtremeExtras.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateRange(1, 4)]
    [int]$Level = 4
)

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$manifest   = Get-SuiteManifest -CleanupName 'ExtremeExtras'
$backupRoot = Get-SuiteBackupRoot -CleanupName 'ExtremeExtras'

foreach ($entry in @($manifest.Services)) {
    if ([int]$entry.Level -gt $Level) {
        Write-Host "  [service] Skipped (requires level $($entry.Level)): $($entry.Name)"
        continue
    }
    Invoke-SuiteServiceEntry -Entry $entry -Manifest $manifest -BackupRoot $backupRoot -Mode 'Disabled' -Preview:$WhatIfPreference
}
