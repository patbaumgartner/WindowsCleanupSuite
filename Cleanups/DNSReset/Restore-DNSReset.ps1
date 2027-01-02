#requires -Version 5.1
<#
.SYNOPSIS
    Nothing to restore: the cleanup only flushes a cache and sets Windows defaults.

.PARAMETER WhatIf
    Preview mode.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

Write-Host 'DNSReset: nothing to restore (cache flush and Windows default TCP settings).'
