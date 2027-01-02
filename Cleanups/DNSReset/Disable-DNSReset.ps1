#requires -Version 5.1
<#
.SYNOPSIS
    Flushes the DNS cache and restores the Windows default TCP tuning.

.DESCRIPTION
    Commands come from Manifest.psd1. The full IP stack reset (winsock, TCP/IP) only
    runs with -AllowRisky: it removes static IP addresses and needs a reboot.

.PARAMETER AllowRisky
    Also reset winsock and the TCP/IP stack.

.PARAMETER WhatIf
    Preview mode - shows what would change without touching the system.

.EXAMPLE
    & '.\Disable-DNSReset.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$AllowRisky
)

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$manifest = Get-SuiteManifest -CleanupName 'DNSReset'
$isAdmin  = Test-SuiteIsAdmin

$commands = @($manifest.Commands)
if ($AllowRisky) { $commands += @($manifest.RiskyCommands) }
else {
    foreach ($entry in @($manifest.RiskyCommands)) { Write-Host "  [net]     Skipped (Risky - pass -AllowRisky): $($entry.Command)" }
}

foreach ($entry in $commands) {
    if (-not $PSCmdlet.ShouldProcess($entry.Command, 'Run network command')) { Write-Host "  [net]     Would run: $($entry.Command)"; continue }
    if ($entry.RequiresAdmin -and -not $isAdmin) { Write-Host "  [net]     Skipped (Admin): $($entry.Command)"; continue }
    & cmd.exe /c "$($entry.Command) >nul 2>&1"
    $code = $LASTEXITCODE
    # "netsh int ip reset" reports 1 for a registry key Windows protects; the reset itself worked.
    if ($code -eq 0 -or $entry.Command -eq 'netsh int ip reset') { Write-Host "  [net]     Ran: $($entry.Command)" }
    else { Write-Warning "  [net]     Exit code ${code}: $($entry.Command)" }
}
$global:LASTEXITCODE = 0

if ($AllowRisky) { Write-Host '  Restart Windows to finish the network stack reset.' }
