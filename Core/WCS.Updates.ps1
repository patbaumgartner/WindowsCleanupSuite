<#
.SYNOPSIS
    Update integration: runs Chocolatey or Winget package updates, then re-runs the
    debloat suite so re-installed bloatware gets removed again.

.DESCRIPTION
      - Uses winget when available, otherwise Chocolatey.
      - Upgrades everything, or only the packages given with -PackageIds (-Force
        reinstalls them, -IncludeUnknown also upgrades apps with an unknown version).
      - Logs every command and its output to Logs\<timestamp>-updates.log.
#>

. (Join-Path $PSScriptRoot 'CleanupEngine.ps1')

function Get-WCSActiveUpdateManager {
    <# Returns 'winget', 'choco', or $null when neither is available. #>
    if (Get-Command winget -ErrorAction SilentlyContinue) { return 'winget' }
    if (Get-Command choco -ErrorAction SilentlyContinue) { return 'choco' }
    return $null
}

function Get-WCSUpdateCommands {
    <# The argument lists to run: one for everything, or one per package (winget takes one --id). #>
    param([string]$Manager, [string[]]$PackageIds = @(), [switch]$Force, [switch]$IncludeUnknown)
    $ids = @($PackageIds | Where-Object { $_ })
    if ($Manager -eq 'choco') {
        $extra = if ($Force) { @('--force') } else { @() }
        $what = if ($ids.Count) { $ids } else { @('all') }
        return , @(, (@('upgrade') + $what + '-y' + $extra))
    }
    $base = @('upgrade', '--silent', '--disable-interactivity', '--accept-source-agreements', '--accept-package-agreements')
    if (-not $ids.Count) {
        $all = $base + '--all'
        if ($IncludeUnknown) { $all += '--include-unknown' }
        return , @(, $all)
    }
    $commands = @()
    foreach ($id in $ids) {
        $one = $base + @('--exact', '--id', $id)
        if ($Force) { $one += '--force' }
        $commands += , $one
    }
    return , $commands
}

function Test-WCSUpdateExitCode {
    <# 0 = updated; winget -1978335189 / -1978335188 = no (applicable) update; choco 1641/3010 = restart needed. #>
    param([string]$Manager, [int]$ExitCode)
    if ($ExitCode -eq 0) { return $true }
    if ($Manager -eq 'winget') { return ($ExitCode -in @(-1978335189, -1978335188)) }
    return ($ExitCode -in @(1641, 3010))
}

function Invoke-WCSUpdateManager {
    <# Runs the updates. Returns an object with Manager, Success, ExitCode, Output. #>
    param(
        [string[]]$PackageIds = @(),
        [switch]$Force,
        [switch]$IncludeUnknown
    )

    $manager = Get-WCSActiveUpdateManager
    if (-not $manager) {
        Write-Host 'No update manager found (winget or choco). Install one first, then re-run.' -ForegroundColor Yellow
        return [pscustomobject]@{ Manager = $null; Success = $false; ExitCode = 1; Output = '' }
    }

    Write-Host "Running updates via $manager..." -ForegroundColor Cyan
    $result = [pscustomobject]@{ Manager = $manager; Success = $true; ExitCode = 0; Output = '' }
    $log = New-Object System.Collections.Generic.List[string]
    $log.Add("WindowsCleanupSuite updates - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    foreach ($arguments in (Get-WCSUpdateCommands -Manager $manager -PackageIds $PackageIds -Force:$Force -IncludeUnknown:$IncludeUnknown)) {
        $log.Add("> $manager $($arguments -join ' ')")
        Write-Host "  Command: $manager $($arguments -join ' ')" -ForegroundColor Gray
        try {
            & $manager @arguments 2>&1 | ForEach-Object {
                $text = ([string]$_).Trim()
                # winget redraws progress bars and spinners; only real lines are worth keeping.
                if ($text -match '[A-Za-z0-9]{2}' -and $text -notmatch '^\S{0,40}\s+[\d.,]+ ?[KMG]?B / ') { $log.Add($text); Write-Host "  $text" }
            }
            $code = [int]$LASTEXITCODE
        } catch {
            $code = 1
            $log.Add("Error: $($_.Exception.Message)")
            Write-Warning "  $($_.Exception.Message)"
        }
        $log.Add("Exit code: $code")
        if (-not (Test-WCSUpdateExitCode -Manager $manager -ExitCode $code)) { $result.Success = $false; $result.ExitCode = $code }
    }
    $result.Output = $log -join [Environment]::NewLine

    try {
        $logsDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'Logs'
        if (-not (Test-Path $logsDir)) { New-Item -ItemType Directory -Path $logsDir -Force -ErrorAction Stop | Out-Null }
        $logFile = Join-Path $logsDir "$(Get-Date -Format 'yyyyMMdd-HHmmss')-updates.log"
        Set-Content -Path $logFile -Value $result.Output -Encoding UTF8 -ErrorAction Stop
        Write-Host "  Updates finished. Log: $logFile" -ForegroundColor Gray
    } catch { Write-Warning "  Could not write the update log: $($_.Exception.Message)" }
    return $result
}

function Invoke-WCSDebloatAfterUpdates {
    <# Re-runs the menu non-interactively at the given level (removes apps re-installed by updates).
       Topics/AllowRisky are forwarded so the re-debloat matches the user's selection
       instead of silently applying every level-default topic. #>
    param(
        [ValidateSet('Safe', 'Balanced', 'Aggressive', 'Extreme')][string]$Level = 'Safe',
        [string[]]$Topics = @(),
        [switch]$AllowRisky,
        [switch]$Apply
    )

    $menu = Join-Path (Split-Path -Parent $PSScriptRoot) 'Runners\Run-Menu.ps1'
    if (-not (Test-Path $menu)) { Write-Error "Run-Menu.ps1 not found at $menu"; return }
    # HASHTABLE splatting: array splatting ('-Topics', $csv) after named parameters
    # mis-binds positionally (the CSV lands on MaxParallel and throws). Named keys
    # always bind to the right parameter.
    $menuArgs = @{ NonInteractive = $true; Level = $Level }
    if ($Topics -and $Topics.Count) { $menuArgs['Topics'] = ($Topics -join ',') }
    if ($AllowRisky) { $menuArgs['AllowRisky'] = $true }
    Write-Host ''
    Write-Host "Re-debloating after updates (level: $Level)..." -ForegroundColor Cyan
    if ($Apply) {
        if (-not (Test-SuiteIsAdmin)) {
            Write-Warning 'Re-debloating after updates needs Administrator; running preview.'
            & $menu @menuArgs
        } else {
            $menuArgs['Apply'] = $true
            $menuArgs['AutoApprove'] = $true
            & $menu @menuArgs
        }
    } else {
        & $menu @menuArgs
    }
}
