#requires -Version 5.1
<#
.SYNOPSIS
    Restores the capture settings changed by Disable-GameCapture.ps1.

.DESCRIPTION
    Reads the backup records in Backups\Gaming and puts the original values back.
    Values (and registry keys) that did not exist before the cleanup are removed again.

.PARAMETER WhatIf
    Preview mode - shows what would be restored without touching the system.

.EXAMPLE
    & '.\Restore-Gaming.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$backupRoot = Get-SuiteBackupRoot -CleanupName 'Gaming'

Restore-SuiteRegistryRecords -BackupRoot $backupRoot -Preview:$WhatIfPreference

Write-Host 'Done.'
