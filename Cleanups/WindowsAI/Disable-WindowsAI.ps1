#requires -Version 5.1
<#
.SYNOPSIS
    Disables Copilot, Recall, Click to Do and the AI features of Edge, Chrome, Paint, Notepad and Office.

.DESCRIPTION
    Sets documented policies only; no Windows component is removed.
    Data-driven from Manifest.psd1. Every value is backed up to Backups\WindowsAI
    before it is changed. HKLM entries require Administrator and are skipped otherwise.

.PARAMETER WhatIf
    Preview mode - shows what would change without touching the system.

.EXAMPLE
    & '.\Disable-WindowsAI.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$manifest   = Get-SuiteManifest -CleanupName 'WindowsAI'
$backupRoot = Get-SuiteBackupRoot -CleanupName 'WindowsAI'

foreach ($entry in @($manifest.Entries)) {
    Invoke-SuiteRegistryEntry -Entry $entry -Manifest $manifest -BackupRoot $backupRoot -Preview:$WhatIfPreference
}

Write-Host ''
Write-Host "Done. Backups are in $backupRoot"
