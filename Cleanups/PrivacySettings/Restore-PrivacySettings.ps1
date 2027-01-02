#requires -Version 5.1
<#
.SYNOPSIS
    Restores the privacy settings changed by Disable-PrivacySettings.ps1.

.DESCRIPTION
    Reads the backup records in Backups\PrivacySettings and puts the original values back.
    Values (and registry keys) that did not exist before the cleanup are removed again.

.PARAMETER WhatIf
    Preview mode - shows what would be restored without touching the system.

.EXAMPLE
    & '.\Restore-PrivacySettings.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$backupRoot = Get-SuiteBackupRoot -CleanupName 'PrivacySettings'

Restore-SuiteRegistryRecords -BackupRoot $backupRoot -Preview:$WhatIfPreference

Write-Host 'Done.'
