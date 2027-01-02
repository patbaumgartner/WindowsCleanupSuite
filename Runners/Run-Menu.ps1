#requires -Version 5.1
<#
.SYNOPSIS
    Interactive menu for WindowsCleanupSuite: choose Level and Topics, preview or apply.

    Entry point; implementation is in Core\WCS.Menu.ps1.

.EXAMPLE
    Runners\Run-Menu.ps1
    Runners\Run-Menu.ps1 -NonInteractive -Level 2 -Topics 'AI,Privacy'
    Runners\Run-Menu.ps1 -Config my-pc.json
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string[]]$Topics,
    [string]$Level,
    [switch]$Apply,
    [switch]$AutoApprove,
    [switch]$NonInteractive,
    [switch]$SavePreferences,
    [switch]$AllowRisky,
    [switch]$Quick,
    [switch]$NoParallel,
    [int]$MaxParallel = 4,
    [int]$ScheduleDays = -1,
    [switch]$ReviewBackups,
    [string]$Config,
    [string]$ExportConfig,
    [switch]$ShowAll,
    [Parameter(DontShow = $true)][switch]$PauseAtEnd
)

$MenuPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'Core\WCS.Menu.ps1'
if (-not (Test-Path $MenuPath)) { Write-Error "Menu script not found: $MenuPath"; exit 1 }

& $MenuPath @PSBoundParameters
$exitCode = $LASTEXITCODE
exit $exitCode
