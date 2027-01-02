#requires -Version 5.1
<#
.SYNOPSIS
    Self-executing launcher for WindowsCleanupSuite: downloads the latest GitHub
    Release zip (or, when no release exists yet, the branch source archive),
    extracts it, and launches the interactive menu (Runners\Run-Menu.ps1).

    Run directly with PowerShell (the Raphire/Win11Debloat style) - the `| iex`
    is what executes it; plain `irm <url>` only prints the script:

      irm https://raw.githubusercontent.com/patbaumgartner/WindowsCleanupSuite/main/Launcher.ps1 | iex

    Or via curl (Windows):

      curl.exe -L https://raw.githubusercontent.com/patbaumgartner/WindowsCleanupSuite/main/Launcher.ps1 -o "%TEMP%\Launcher.ps1"
      powershell -NoProfile -ExecutionPolicy Bypass -File "%TEMP%\Launcher.ps1"

    Works on Windows PowerShell 5.1 and PowerShell 7.x.

    It extracts the zip and runs the extracted menu, so you always get the
    latest published version (and can re-run the launcher to update later).

    Updating: the new version is downloaded, verified and unpacked next to the old one
    first. Only then are the program files replaced; Backups, Config and Logs stay where
    they are. When anything fails, the previous version is put back.

    Integrity: release downloads are checked against the SHA-256 file of the release. A
    mismatch, or a checksum that exists but cannot be downloaded, stops the launcher.

.PARAMETER ZipUrl
    Use this zip (URL or local file) instead of the latest release.

.PARAMETER Branch
    Branch for the source-archive fallback when no GitHub release exists (default: main).

.PARAMETER InstallDir
    Install folder (default: %LOCALAPPDATA%\WindowsCleanupSuite). A folder that contains
    something other than this suite is never touched.

.PARAMETER Launch
    Start the menu afterwards (default). -Launch:$false only installs or updates.

.PARAMETER WhatIf
    Show what would be done, without downloading or changing anything.

.PARAMETER SkipHashCheck
    Do not verify the SHA-256 checksum.

.EXAMPLE
    irm https://raw.githubusercontent.com/patbaumgartner/WindowsCleanupSuite/main/Launcher.ps1 | iex
#>
# NOTE: `irm <url>` alone only prints the script text - always pipe to `iex`
# (or download it and run with -File) to actually execute the launcher.
[CmdletBinding()]
param(
    [string]$ZipUrl,
    [string]$Branch = 'main',
    [string]$InstallDir,
    [switch]$Launch = $true,
    [switch]$WhatIf,
    [switch]$SkipHashCheck
)

function Install-WCSSuite {
    <# Puts the unpacked suite in $Source into $Target; keeps user data, rolls back on failure. #>
    param([string]$Source, [string]$Target)

    $keep = @('Backups', 'Config', 'Logs')
    if (Test-Path -LiteralPath $Target) {
        $content = @(Get-ChildItem -LiteralPath $Target -Force | Where-Object { $keep -notcontains $_.Name })
        $isSuite = (Test-Path -LiteralPath (Join-Path $Target 'Core\CleanupEngine.ps1')) -or (Test-Path -LiteralPath (Join-Path $Target 'Runners\Run-Menu.ps1'))
        if ($content.Count -and -not $isSuite) { throw "'$Target' contains other files. Choose an empty folder with -InstallDir." }
    } else { New-Item -ItemType Directory -Path $Target -Force -ErrorAction Stop | Out-Null }

    $new = @(Get-ChildItem -LiteralPath $Source -Force | Where-Object { $keep -notcontains $_.Name })
    $known = @('Audit', 'Cleanups', 'Core', 'Runners', 'Tests', 'Tools') + @($new | ForEach-Object { $_.Name }) | Select-Object -Unique
    $previous = Join-Path $Target ('.previous-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $previous -Force -ErrorAction Stop | Out-Null
    $moved = @()
    try {
        foreach ($name in $known) {
            $old = Join-Path $Target $name
            if (-not (Test-Path -LiteralPath $old)) { continue }
            Move-Item -LiteralPath $old -Destination (Join-Path $previous $name) -ErrorAction Stop
            $moved += $name
        }
        foreach ($item in $new) { Copy-Item -LiteralPath $item.FullName -Destination $Target -Recurse -Force -ErrorAction Stop }
    } catch {
        $reason = $_.Exception.Message
        $stuck = @()
        foreach ($name in $moved) {
            $current = Join-Path $Target $name
            try {
                if (Test-Path -LiteralPath $current) { Remove-Item -LiteralPath $current -Recurse -Force -ErrorAction Stop }
                Move-Item -LiteralPath (Join-Path $previous $name) -Destination $current -ErrorAction Stop
            } catch { $stuck += $name }
        }
        if ($stuck.Count) { throw "Update failed: $reason. These folders of the previous version are still in '$previous': $($stuck -join ', ')" }
        Remove-Item -LiteralPath $previous -Recurse -Force -ErrorAction SilentlyContinue
        throw "Update failed, the previous version was kept: $reason (is the suite still open?)"
    }
    # Inventories written by the audit scripts belong to the user as well.
    foreach ($csv in @(Get-ChildItem -Path (Join-Path $previous 'Audit') -Filter '*.csv' -File -ErrorAction SilentlyContinue)) {
        $copy = Join-Path $Target "Audit\$($csv.Name)"
        if (-not (Test-Path -LiteralPath $copy)) { Copy-Item -LiteralPath $csv.FullName -Destination $copy -ErrorAction SilentlyContinue }
    }
    Remove-Item -LiteralPath $previous -Recurse -Force -ErrorAction SilentlyContinue
}

function Invoke-WCSLauncher {
    <# Returns the exit code. #>
    param([string]$ZipUrl, [string]$Branch, [string]$InstallDir, [bool]$Launch, [bool]$DryRun, [bool]$SkipHashCheck)

    # The progress bar makes downloads in Windows PowerShell 5.1 many times slower.
    $ProgressPreference = 'SilentlyContinue'
    $repo = 'patbaumgartner/WindowsCleanupSuite'
    $legacyDir = Join-Path $env:TEMP 'WindowsCleanupSuite'
    $isDefaultDir = -not $InstallDir
    if ($isDefaultDir) { $InstallDir = Join-Path $env:LOCALAPPDATA 'WindowsCleanupSuite' }
    $InstallDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InstallDir)
    $branchUrl = "https://codeload.github.com/$repo/zip/refs/heads/$Branch"

    if ($DryRun) {
        Write-Host 'Launcher (dry run):' -ForegroundColor Cyan
        if ($ZipUrl) { Write-Host "  Zip: $ZipUrl" }
        else {
            Write-Host "  Would look up the latest release of $repo"
            Write-Host "  Fallback without a release: $branchUrl"
        }
        Write-Host "  Install to: $InstallDir"
        if ($Launch) { Write-Host '  Start the menu: Runners\Run-Menu.ps1' }
        return 0
    }

    # Windows PowerShell 5.1 on older Windows builds does not offer TLS 1.2 by itself.
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    }

    $url = $ZipUrl
    $hashUrl = if ($ZipUrl) { "$ZipUrl.SHA256" } else { '' }
    $hashRequired = $false
    if ($ZipUrl) { Write-Host "Source: $ZipUrl" }
    else {
        try {
            $release = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -UseBasicParsing -TimeoutSec 60 -ErrorAction Stop
            $asset = @($release.assets | Where-Object { $_.name -like 'WindowsCleanupSuite-*.zip' }) | Select-Object -First 1
            if ($asset) {
                $url = $asset.browser_download_url
                $hashAsset = @($release.assets | Where-Object { $_.name -eq "$($asset.name).SHA256" }) | Select-Object -First 1
                $hashUrl = if ($hashAsset) { $hashAsset.browser_download_url } else { '' }
                $hashRequired = [bool]$hashAsset
                Write-Host "Source: release $($release.tag_name)"
            }
        } catch { Write-Host "Could not look up the latest release: $($_.Exception.Message)" -ForegroundColor Yellow }
        if (-not $url) {
            $url = $branchUrl
            Write-Host "Source: branch '$Branch' (development version, without checksum)" -ForegroundColor Yellow
        }
    }

    $work = Join-Path $env:TEMP ('wcs-setup-' + [guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $work -Force -ErrorAction Stop | Out-Null
        $zipFile = Join-Path $work 'suite.zip'
        $isLocal = $ZipUrl -and (Test-Path -LiteralPath $ZipUrl -PathType Leaf)
        Write-Host "Downloading: $url"
        if ($isLocal) { Copy-Item -LiteralPath $ZipUrl -Destination $zipFile -ErrorAction Stop }
        else { Invoke-WebRequest -Uri $url -OutFile $zipFile -UseBasicParsing -TimeoutSec 300 -ErrorAction Stop }

        if (-not $SkipHashCheck -and $hashUrl) {
            $hashFile = Join-Path $work 'suite.SHA256'
            try {
                if ($isLocal) { Copy-Item -LiteralPath $hashUrl -Destination $hashFile -ErrorAction Stop }
                else { Invoke-WebRequest -Uri $hashUrl -OutFile $hashFile -UseBasicParsing -TimeoutSec 60 -ErrorAction Stop }
            } catch {
                if ($hashRequired) { throw "The checksum of this release could not be downloaded: $($_.Exception.Message)" }
                Write-Host '  No checksum file found - continuing without integrity check.' -ForegroundColor Yellow
            }
            if (Test-Path -LiteralPath $hashFile) {
                $text = [string](Get-Content -LiteralPath $hashFile -Raw)
                if ($text -notmatch '^\s*([a-fA-F0-9]{64})\b') { throw 'The checksum file is not valid.' }
                $expected = $Matches[1].ToUpperInvariant()
                $actual = (Get-FileHash -LiteralPath $zipFile -Algorithm SHA256).Hash.ToUpperInvariant()
                if ($expected -ne $actual) { throw "SHA-256 MISMATCH - the download was discarded.`n  Expected: $expected`n  Actual:   $actual" }
                Write-Host '  SHA-256 checksum OK' -ForegroundColor Green
            }
        }

        $unpacked = Join-Path $work 'unpacked'
        Expand-Archive -LiteralPath $zipFile -DestinationPath $unpacked -Force -ErrorAction Stop
        # Branch archives have a top-level '<repo>-<branch>' folder, release zips do not.
        $root = @($unpacked) + @(Get-ChildItem -LiteralPath $unpacked -Directory | ForEach-Object { $_.FullName }) |
            Where-Object { (Test-Path -LiteralPath (Join-Path $_ 'Runners\Run-Menu.ps1')) -and (Test-Path -LiteralPath (Join-Path $_ 'Cleanups')) } | Select-Object -First 1
        if (-not $root) { throw 'The archive does not contain the suite (no Cleanups\ and Runners\).' }

        Write-Host "Installing to: $InstallDir"
        Install-WCSSuite -Source $root -Target $InstallDir

        # Up to v1.4 the launcher installed to %TEMP%: take the backups and settings along.
        if ($isDefaultDir) {
            foreach ($name in @('Backups', 'Config')) {
                $old = Join-Path $legacyDir $name
                $new = Join-Path $InstallDir $name
                if ((Test-Path -LiteralPath $old) -and -not (Test-Path -LiteralPath $new)) {
                    Copy-Item -LiteralPath $old -Destination $new -Recurse -ErrorAction Stop
                    Write-Host "  Copied $name from the previous install in $legacyDir" -ForegroundColor Gray
                }
            }
        }
    } catch {
        Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
        return 1
    } finally {
        if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    }

    $menu = Join-Path $InstallDir 'Runners\Run-Menu.ps1'
    if (-not $Launch) {
        Write-Host "Ready. Start with: powershell -ExecutionPolicy Bypass -File `"$menu`"" -ForegroundColor Green
        return 0
    }
    # A child process: "irm | iex" also works where the execution policy blocks script files.
    $exe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    & $exe -NoProfile -ExecutionPolicy Bypass -File $menu | Out-Host
    return [int]$LASTEXITCODE
}

$wcsExit = Invoke-WCSLauncher -ZipUrl $ZipUrl -Branch $Branch -InstallDir $InstallDir -Launch ([bool]$Launch) -DryRun ([bool]$WhatIf) -SkipHashCheck ([bool]$SkipHashCheck)
# "exit" would close the window of somebody who pasted the "irm | iex" one-liner.
if ($PSCommandPath) { exit $wcsExit }
