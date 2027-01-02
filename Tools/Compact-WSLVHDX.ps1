#requires -Version 5.1
<#
.SYNOPSIS
    Compacts WSL2 virtual disks (ext4.vhdx / docker_data.vhdx) and removes
    orphaned swap.vhdx files.

.DESCRIPTION
    WSL2 dynamic disks grow but do not shrink when files are deleted inside
    Linux. This tool discovers every WSL2 distro disk from the Lxss registry,
    shuts WSL down, compacts each disk and reports the size delta.

    It handles two problems that make manual compaction unreliable:
      1. Running from inside WSL: terminating a distro would kill the caller.
         The tool relaunches itself as a detached Windows process first.
      2. The VHD being re-locked while diskpart runs: compaction is retried
         after each fresh wsl --shutdown.

    Docker Desktop's data disk is included. com.docker.service (and the Docker
    Desktop UI) are stopped for the duration and the service is restarted at
    the end.

    Administrator privileges are requested through a UAC prompt when the tool
    is not already elevated.

.PARAMETER Distro
    Only compact these distro names (comma-separated). Default: all WSL2 distros.

.PARAMETER SetSparse
    Opt-in: enable sparse VHDs after compaction so future deletions are
    reclaimed automatically. Marked experimental by WSL.

.PARAMETER NoSwapCleanup
    Do not delete orphaned swap.vhdx files from %LOCALAPPDATA%\Temp.

.PARAMETER Retries
    Compaction attempts per disk (default 3).

.PARAMETER WhatIf
    Preview only: list discovered disks and swap files; make no system changes.
    A log file is still written, and preview never requests elevation.

.EXAMPLE
    & 'WindowsCleanupSuite\Tools\Compact-WSLVHDX.ps1' -WhatIf

.EXAMPLE
    & 'WindowsCleanupSuite\Tools\Compact-WSLVHDX.ps1'

.EXAMPLE
    & 'WindowsCleanupSuite\Tools\Compact-WSLVHDX.ps1' -Distro Ubuntu -SetSparse
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string[]]$Distro = @(),
    [switch]$SetSparse,
    [switch]$NoSwapCleanup,
    [ValidateRange(1, 10)]
    [int]$Retries = 3,

    # Internal markers used by the detached/elevated relaunch.
    [Parameter(DontShow = $true)]
    [switch]$Elevated,
    [Parameter(DontShow = $true)]
    [switch]$Detached,
    [Parameter(DontShow = $true)]
    [string]$LogPath = ''
)

# powershell.exe -File passes "Ubuntu,docker-desktop" as one string to
# [string[]]. Normalize so -File, -Command and the detached relaunch agree.
$Distro = @($Distro | ForEach-Object {
    if ($_ -match ',') { $_ -split ',' | ForEach-Object { $_.Trim() } } else { $_ }
} | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })

. (Join-Path (Split-Path -Parent $PSScriptRoot) 'Core\CleanupEngine.ps1')

$suiteRoot = Get-SuiteRoot
$logDir = Join-Path $suiteRoot 'Logs'

function New-WCSCompactLogPath {
    if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force -WhatIf:$false | Out-Null }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    return Join-Path $logDir "WSLVHDX-$stamp.log"
}
if ([string]::IsNullOrWhiteSpace($LogPath)) { $LogPath = New-WCSCompactLogPath }
$script:LogPath = $LogPath

function Write-WCSCompactLog {
    param([string]$Message, [string]$Color = 'White')
    $line = "$(Get-Date -Format 'HH:mm:ss')  $Message"
    Write-Host $line -ForegroundColor $Color
    Add-Content -Path $script:LogPath -Value $line -Encoding UTF8 -WhatIf:$false
}

function Test-WCSRanInsideWSL {
    $here = (Get-Location).Path
    if ($here -match '^(Microsoft\.PowerShell\.Core\\FileSystem::)?\\\\wsl(\.localhost|\$)\\') { return $true }
    if ($PSCommandPath -match '^\\\\wsl(\.localhost|\$)\\') { return $true }
    return $false
}

function Format-WCSArg {
    param([string]$Value)
    if ($Value -match '\s') { return '"' + $Value + '"' }
    return $Value
}

function Start-WCSRelaunch {
    param([bool]$NeedElevation)

    $psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Format-WCSArg $PSCommandPath))
    $argList += '-Elevated'
    $argList += '-Detached'
    $argList += @('-LogPath', (Format-WCSArg $script:LogPath))
    if ($Distro.Count -gt 0) { $argList += @('-Distro', (Format-WCSArg ($Distro -join ','))) }
    if ($SetSparse) { $argList += '-SetSparse' }
    if ($NoSwapCleanup) { $argList += '-NoSwapCleanup' }
    if ($Retries -ne 3) { $argList += @('-Retries', [string]$Retries) }
    if ($WhatIfPreference) { $argList += '-WhatIf' }

    if ($NeedElevation) {
        Write-Host 'Requesting administrator elevation - approve the UAC prompt...' -ForegroundColor Yellow
        Start-Process -FilePath $psExe -ArgumentList $argList -Verb RunAs
    } else {
        Start-Process -FilePath $psExe -ArgumentList $argList -WindowStyle Hidden
    }
}

# Relaunch before doing anything destructive: elevation for apply mode, and a
# detached Windows process so terminating WSL cannot kill this script.
if (-not $WhatIfPreference -and -not (Test-SuiteIsAdmin) -and -not $Elevated) {
    Start-WCSRelaunch -NeedElevation $true
    Write-Host "Compaction launched elevated. Log: $script:LogPath"
    exit 0
}
if (-not $WhatIfPreference -and -not $Detached -and (Test-WCSRanInsideWSL)) {
    Start-WCSRelaunch -NeedElevation $false
    Write-Host "Compaction launched detached. Log: $script:LogPath"
    exit 0
}

function Get-WSLVhdDisks {
    $rows = @()
    $lxss = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss'
    if (-not (Test-Path -LiteralPath $lxss)) { return $rows }
    foreach ($key in @(Get-ChildItem -Path $lxss -ErrorAction SilentlyContinue)) {
        $props = Get-ItemProperty -Path $key.PSPath -ErrorAction SilentlyContinue
        if ($null -eq $props) { continue }
        if ([int]$props.Version -ne 2) { continue }
        $name = [string]$props.DistributionName
        if ([string]::IsNullOrWhiteSpace($name)) { continue }
        $base = [string]$props.BasePath
        if ($base.StartsWith('\\?\')) { $base = $base.Substring(4) }
        if (-not (Test-Path -LiteralPath $base)) { continue }

        $vhdx = Join-Path $base 'ext4.vhdx'
        if (Test-Path -LiteralPath $vhdx) {
            $rows += [pscustomobject]@{ Distro = $name; Path = $vhdx; Kind = 'Distro' }
        }
        if ($name -ieq 'docker-desktop') {
            $dataDir = Join-Path (Split-Path -Parent $base) 'disk'
            $dataDisk = Join-Path $dataDir 'docker_data.vhdx'
            if (Test-Path -LiteralPath $dataDisk) {
                $rows += [pscustomobject]@{ Distro = $name; Path = $dataDisk; Kind = 'DockerData' }
            }
        }
    }
    return $rows
}

function Get-WCSGB {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return 0 }
    return [math]::Round(((Get-Item -LiteralPath $Path).Length / 1GB), 2)
}

function Invoke-WCSDiskPartCompact {
    param([string]$Path)
    $dp = Join-Path $env:TEMP ("wcs-compact-" + [guid]::NewGuid().ToString('N') + '.txt')
    $commands = @"
select vdisk file="$Path"
attach vdisk readonly
compact vdisk
detach vdisk
exit
"@
    Set-Content -Path $dp -Value $commands -Encoding ASCII
    $output = & diskpart /s $dp 2>&1 | Out-String
    Remove-Item -LiteralPath $dp -Force -ErrorAction SilentlyContinue
    return [pscustomobject]@{
        Success = ($output -match 'successfully compacted')
        Output = $output
    }
}

function Invoke-WCSManageCompact {
    param([string]$Name)
    $output = & wsl --manage $Name --compact 2>&1 | Out-String
    $exitCode = $LASTEXITCODE
    $failed = ($output -match '(?i)error|failed|could not|in use')
    return [pscustomobject]@{
        Success = (($exitCode -eq 0) -and (-not $failed))
        Output = $output
    }
}

# --- discover and filter ------------------------------------------------------------
$disks = @(Get-WSLVhdDisks)
if ($Distro.Count -gt 0) {
    $disks = @($disks | Where-Object { $Distro -contains $_.Distro })
}
$swaps = @()
if (-not $NoSwapCleanup) {
    $tempRoot = Join-Path $env:LOCALAPPDATA 'Temp'
    $swaps = @(Get-ChildItem -Path $tempRoot -Recurse -Filter 'swap.vhdx' -Attributes !ReparsePoint -ErrorAction SilentlyContinue)
}

Write-WCSCompactLog "WSL2 disk compaction - $(if ($WhatIfPreference) { 'PREVIEW' } else { 'APPLY' })" 'Cyan'
Write-WCSCompactLog "Log: $script:LogPath"
if ($disks.Count -eq 0) {
    Write-WCSCompactLog 'No WSL2 distro disks found (HKCU Lxss registry).' 'Yellow'
} else {
    foreach ($disk in $disks) {
        Write-WCSCompactLog ("  {0,-15} {1,-11} {2,8:N2} GB  {3}" -f $disk.Distro, $disk.Kind, (Get-WCSGB $disk.Path), $disk.Path)
    }
}
Write-WCSCompactLog "Orphaned swap candidates: $($swaps.Count)"

if ($WhatIfPreference) {
    foreach ($swap in $swaps) { Write-WCSCompactLog "  Would delete: $($swap.FullName)" }
    if ($SetSparse) { Write-WCSCompactLog '  Would enable sparse VHDs (experimental)' }
    Write-WCSCompactLog 'Preview only - no system changes were made (log written).' 'Green'
    exit 0
}

# --- stop Docker, shut WSL down -------------------------------------------------------
$needsDockerStop = [bool](@($disks | Where-Object { $_.Kind -eq 'DockerData' }).Count)
$dockerApproved = $true
$serviceWasRunning = $false
$dockerService = Get-Service -Name 'com.docker.service' -ErrorAction SilentlyContinue
if ($needsDockerStop -and $null -ne $dockerService -and $dockerService.Status -eq 'Running') {
    $serviceWasRunning = $true
    if ($PSCmdlet.ShouldProcess('com.docker.service', 'Stop Docker service for compaction')) {
        Stop-Service -Name 'com.docker.service' -Force -ErrorAction SilentlyContinue
        Write-WCSCompactLog 'Stopped com.docker.service'
    } else {
        $dockerApproved = $false
    }
}
if ($needsDockerStop) {
    foreach ($proc in @(Get-Process -Name 'Docker Desktop' -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess($proc.ProcessName, 'Close Docker Desktop for compaction')) {
            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
        } else {
            $dockerApproved = $false
        }
    }
}
if (-not $dockerApproved) {
    Write-WCSCompactLog 'Cancelled by ShouldProcess - Docker must be stopped before compacting its disk.' 'Yellow'
    exit 0
}

if (-not $PSCmdlet.ShouldProcess('WSL', 'Shut down all WSL distros for compaction')) {
    Write-WCSCompactLog 'Cancelled by ShouldProcess - nothing was changed.' 'Yellow'
    exit 0
}
& wsl --shutdown 2>&1 | Out-Null
Write-WCSCompactLog 'wsl --shutdown complete'

$failures = 0
try {
    foreach ($disk in $disks) {
        if (-not $PSCmdlet.ShouldProcess($disk.Path, 'Compact VHDX')) { continue }
        $before = Get-WCSGB $disk.Path
        $success = $false
        $lastOutput = ''
        for ($attempt = 1; $attempt -le $Retries; $attempt++) {
            if ($disk.Kind -eq 'DockerData') {
                $result = Invoke-WCSDiskPartCompact -Path $disk.Path
            } else {
                & wsl --terminate $disk.Distro 2>&1 | Out-Null
                $result = Invoke-WCSManageCompact -Name $disk.Distro
            }
            $lastOutput = $result.Output
            if ($result.Success) { $success = $true; break }
            & wsl --shutdown 2>&1 | Out-Null
            Start-Sleep -Milliseconds 700
        }
        $after = Get-WCSGB $disk.Path
        if ($success) {
            Write-WCSCompactLog ("Compacted: {0} ({1}) {2:N2} -> {3:N2} GB, saved {4:N2} GB" -f $disk.Distro, $disk.Kind, $before, $after, ($before - $after)) 'Green'
        } else {
            $failures++
            Write-WCSCompactLog ("FAILED: {0} ({1}) - {2}" -f $disk.Distro, $disk.Kind, $lastOutput.Trim()) 'Red'
        }
    }

    if ($SetSparse) {
        foreach ($disk in @($disks | Where-Object { $_.Kind -eq 'Distro' })) {
            if (-not $PSCmdlet.ShouldProcess($disk.Distro, 'Enable sparse VHD (experimental)')) { continue }
            $out = & wsl --manage $disk.Distro --set-sparse true 2>&1 | Out-String
            $sparseExit = $LASTEXITCODE
            Write-WCSCompactLog "set-sparse $($disk.Distro): $($out.Trim())"
            if ($sparseExit -ne 0) {
                $failures++
                Write-WCSCompactLog "FAILED: set-sparse $($disk.Distro) exited with code $sparseExit" 'Red'
            }
        }
    }

    if (-not $NoSwapCleanup) {
        $removed = 0
        $freed = 0.0
        foreach ($swap in $swaps) {
            if (-not $PSCmdlet.ShouldProcess($swap.FullName, 'Delete orphaned swap.vhdx')) { continue }
            $bytes = $swap.Length
            Remove-Item -LiteralPath $swap.FullName -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path -LiteralPath $swap.FullName)) {
                $removed++
                $freed += $bytes
            }
        }
        Write-WCSCompactLog ("Removed {0} orphaned swap file(s), freed {1:N2} GB" -f $removed, ($freed / 1GB)) 'Green'
    }
} finally {
    if ($serviceWasRunning) {
        Start-Service -Name 'com.docker.service' -ErrorAction SilentlyContinue
        Write-WCSCompactLog 'Restarted com.docker.service'
    }
}

if ($failures -eq 0) { Write-WCSCompactLog 'Done.' 'Green' } else { Write-WCSCompactLog "Done with $failures failure(s)." 'Red' }
exit $(if ($failures -eq 0) { 0 } else { 1 })
