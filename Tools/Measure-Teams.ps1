#requires -Version 5.1
<#
.SYNOPSIS
    Shows what Microsoft Teams costs during a call, and sets which GPU it uses.

.DESCRIPTION
    Run it while you are sharing your screen. It measures the CPU, GPU and memory use of
    Teams and its browser processes, lists what else is busy, and names likely causes on
    this computer. Measuring changes nothing.

    On laptops with two GPUs the faster one is not always the better one for calls, so
    try a setting, restart Teams, and measure again.

.PARAMETER Seconds
    How long to measure (default 20).

.PARAMETER Gpu
    Sets the GPU for Teams (current user): HighPerformance, PowerSaving or Default (let
    Windows decide). Same setting as Windows Settings, System, Display, Graphics.
    Undo with: Tools\Restore-WCSBackup.ps1 -Cleanup TeamsPerformance

.PARAMETER WhatIf
    With -Gpu: show the change without making it.

.EXAMPLE
    & 'Tools\Measure-Teams.ps1'
    & 'Tools\Measure-Teams.ps1' -Gpu PowerSaving
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateRange(1, 300)][int]$Seconds = 20,
    [ValidateSet('HighPerformance', 'PowerSaving', 'Default')][string]$Gpu
)

. (Join-Path (Split-Path -Parent $PSScriptRoot) 'Core\CleanupEngine.ps1')

# Loading the Appx module would otherwise print a preview line for each of its aliases.
$preview = $WhatIfPreference
$WhatIfPreference = $false
Import-Module Appx -ErrorAction SilentlyContinue -WarningAction SilentlyContinue
$WhatIfPreference = $preview
$package = Get-AppxPackage -Name 'MSTeams' -ErrorAction SilentlyContinue | Select-Object -First 1

if ($Gpu) {
    if (-not $package) { Write-Host 'The new Microsoft Teams is not installed for this user.' -ForegroundColor Yellow; exit 1 }
    $number = @{ Default = 0; PowerSaving = 1; HighPerformance = 2 }[$Gpu]
    Set-WCSRegistryEntry -BackupRoot (Get-SuiteBackupRoot -CleanupName 'TeamsPerformance') -Type 'String' -Entry @{
        Path = 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'; Name = "$($package.PackageFamilyName)!MSTeams"
        Value = "GpuPreference=$number;"; Reason = "Teams GPU: $Gpu"
    }
    Write-Host 'Quit Teams completely (tray icon, Quit), start it again, and measure during a call.'
    exit 0
}

function Get-TeamsProcessId {
    # Teams draws its window in msedgewebview2 child processes, so follow the process tree.
    $all = @(Get-CimInstance -ClassName Win32_Process -Property ProcessId, ParentProcessId, Name)
    $ids = @{}
    foreach ($p in $all) { if ($p.Name -in @('ms-teams.exe', 'Teams.exe')) { $ids[[int]$p.ProcessId] = $true } }
    do {
        $before = $ids.Count
        foreach ($p in $all) { if ($ids.ContainsKey([int]$p.ParentProcessId)) { $ids[[int]$p.ProcessId] = $true } }
    } while ($ids.Count -gt $before)
    return @($ids.Keys)
}

$teamsIds = @(Get-TeamsProcessId)
if (-not $teamsIds.Count) { Write-Host 'Teams is not running. Start a call, share your screen, and run this again.' -ForegroundColor Yellow; exit 0 }

Write-Host "Measuring for $Seconds seconds. Keep the call and the screen sharing running..." -ForegroundColor Cyan
$cores = [Environment]::ProcessorCount
$start = @{}
foreach ($p in Get-Process) { $start[$p.Id] = $p.CPU }
$watch = [System.Diagnostics.Stopwatch]::StartNew()
$gpuTotals = @{}
$gpuSamples = 0
while ($watch.Elapsed.TotalSeconds -lt $Seconds) {
    try {
        # CIM class names are not translated, unlike performance counter paths.
        $engines = @(Get-CimInstance -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop)
        $gpuSamples++
        foreach ($e in $engines) {
            if ($e.UtilizationPercentage -gt 0 -and $e.Name -match '^pid_(\d+)_.*engtype_(.+)$' -and $teamsIds -contains [int]$Matches[1]) {
                $gpuTotals[$Matches[2]] = [double]$gpuTotals[$Matches[2]] + $e.UtilizationPercentage
            }
        }
    } catch { Write-Verbose "No GPU counters: $($_.Exception.Message)" }
    Start-Sleep -Milliseconds 1000
}
$elapsed = $watch.Elapsed.TotalSeconds

$usage = @(Get-Process | Where-Object { $start.ContainsKey($_.Id) -and $null -ne $_.CPU -and $_.Id -ne $PID } | ForEach-Object {
    [pscustomobject]@{
        Name = if ($teamsIds -contains $_.Id) { 'Teams' } else { $_.Name }
        Cpu  = [Math]::Max(0, ($_.CPU - $start[$_.Id]) / $elapsed / $cores * 100)
        Mb   = $_.WorkingSet64 / 1MB
    }
} | Group-Object Name | ForEach-Object {
    [pscustomobject]@{ Name = $_.Name; Cpu = ($_.Group | Measure-Object Cpu -Sum).Sum; Mb = ($_.Group | Measure-Object Mb -Sum).Sum }
} | Sort-Object Cpu -Descending)
$teams = $usage | Where-Object { $_.Name -eq 'Teams' } | Select-Object -First 1

Write-Host ''
if ($teams) { Write-Host ("Teams   CPU {0:N1} %   memory {1:N0} MB" -f $teams.Cpu, $teams.Mb) -ForegroundColor White }
if ($gpuSamples) {
    foreach ($name in ($gpuTotals.Keys | Sort-Object)) { Write-Host ("        GPU {0}: {1:N1} %" -f $name, ($gpuTotals[$name] / $gpuSamples)) }
    if (-not $gpuTotals.Count) { Write-Host '        GPU: no use measured' }
} else { Write-Host '        GPU: no counters available' }
Write-Host ''
Write-Host 'Busiest other programs:'
$usage | Where-Object { $_.Name -ne 'Teams' } | Select-Object -First 6 | ForEach-Object { Write-Host ("  {0,-30} CPU {1,5:N1} %   {2,6:N0} MB" -f $_.Name, $_.Cpu, $_.Mb) }

Write-Host ''
Write-Host 'This computer:'
$adapters = @(Get-CimInstance -ClassName Win32_VideoController)
foreach ($a in $adapters) {
    $mode = if ($a.CurrentHorizontalResolution) { ", $($a.CurrentHorizontalResolution)x$($a.CurrentVerticalResolution) at $($a.CurrentRefreshRate) Hz" } else { '' }
    $date = if ($a.DriverDate) { ", driver from $($a.DriverDate.ToString('yyyy-MM-dd'))" } else { '' }
    Write-Host "  $($a.Name)$mode$date"
}
$battery = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
if ($battery) { Write-Host "  Power: $(if ($battery.BatteryStatus -eq 1) { 'battery' } else { 'plugged in' })" }

Write-Host ''
Write-Host 'Worth trying, one at a time, then measure again:' -ForegroundColor Cyan
if ($battery -and $battery.BatteryStatus -eq 1) { Write-Host '  - Plug in the charger. Laptops slow down on battery.' }
if (@($adapters | Where-Object { $_.CurrentHorizontalResolution -gt 2560 }).Count) { Write-Host '  - Share a single window instead of the whole screen, or lower the resolution: this screen has far more pixels than Full HD.' }
if (@($adapters | Where-Object { $_.DriverDate -and $_.DriverDate -lt (Get-Date).AddMonths(-12) -and $_.Name -notmatch 'Virtual' }).Count) { Write-Host '  - Update the graphics driver (Intel Driver & Support Assistant or Dell Command Update).' }
if (@($adapters | Where-Object { $_.Name -match 'NVIDIA|AMD|Radeon|Intel' }).Count -gt 1) { Write-Host '  - This computer has two GPUs: compare -Gpu PowerSaving and -Gpu HighPerformance.' }
Write-Host '  - In the call: turn off background blur and other video effects, and your camera if you do not need it.'
Write-Host '  - In the call: turn off incoming video while you present.'
Write-Host '  - Close the busiest programs in the list above.'
exit 0
