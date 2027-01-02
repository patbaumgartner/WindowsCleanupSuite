#requires -Version 5.1
<#
.SYNOPSIS
    Deletes temporary files, crash dumps and caches, and optimizes the system drive.

.DESCRIPTION
    Folders come from Manifest.psd1. Files in use are skipped, temp folders keep
    everything younger than 24 hours, and a WindowsCleanupSuite installation (with its
    backups) is never deleted, even when it lives in the temp folder.

.PARAMETER Level
    Menu level (1-4, default 4). Level 3 and up also clears prefetch, setup logs and the
    event logs.

.PARAMETER WhatIf
    Preview mode - shows what would change without touching the system.

.PARAMETER Quick
    Fast preview: does not measure folder sizes.

.EXAMPLE
    & 'WindowsCleanupSuite\Cleanups\TempAndJunkFiles\Disable-TempAndJunkFiles.ps1' -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$Quick,
    [ValidateRange(1, 4)]
    [int]$Level = 4
)

if ($Quick -and -not $WhatIfPreference) {
    Write-Error '-Quick is a preview-only fast mode and cannot be combined with apply mode. Use -WhatIf or drop -Quick.'
    exit 1
}

. (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

$manifest  = Get-SuiteManifest -CleanupName 'TempAndJunkFiles'
$isAdmin   = Test-SuiteIsAdmin
$suiteRoot = [System.IO.Path]::GetFullPath((Get-SuiteRoot)).TrimEnd('\')
$script:freed = [long]0

function Test-JunkHoldsSuite {
    # True when the item is, contains or lies inside a suite installation.
    param([string]$Path)
    $full = [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
    if ("$suiteRoot\" -like "$([System.Management.Automation.WildcardPattern]::Escape($full))\*") { return $true }
    if ("$full\" -like "$([System.Management.Automation.WildcardPattern]::Escape($suiteRoot))\*") { return $true }
    if (-not [System.IO.Directory]::Exists($full)) { return $false }
    foreach ($candidate in @($full) + @(Get-ChildItem -LiteralPath $full -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })) {
        if ([System.IO.File]::Exists("$candidate\Core\CleanupEngine.ps1")) { return $true }
    }
    return $false
}

function Get-JunkSize {
    param($Item)
    if (-not $Item.PSIsContainer) { return [long]$Item.Length }
    if ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) { return [long]0 }
    $sum = (Get-ChildItem -LiteralPath $Item.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    return [long]$sum
}

function Format-JunkSize {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return '{0:N1} GB' -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return '{0:N0} MB' -f ($Bytes / 1MB) }
    return '{0:N0} KB' -f ($Bytes / 1KB)
}

function Remove-JunkItem {
    param($Item)
    # Unlink a junction or symlink instead of following it to its target.
    if ($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        if ($Item.PSIsContainer) { [System.IO.Directory]::Delete($Item.FullName, $false) } else { [System.IO.File]::Delete($Item.FullName) }
        return
    }
    Remove-Item -LiteralPath $Item.FullName -Recurse -Force -ErrorAction Stop
}

function Clear-JunkFolder {
    param([string]$Path, [int]$MinAgeHours)
    $items = @(Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue)
    if ($MinAgeHours -gt 0) {
        $limit = (Get-Date).AddHours(-$MinAgeHours)
        $items = @($items | Where-Object { $_.LastWriteTime -lt $limit -and $_.CreationTime -lt $limit })
    }
    $suite = @($items | Where-Object { Test-JunkHoldsSuite -Path $_.FullName })
    foreach ($item in $suite) { Write-Host "  Skipped (Protected): $($item.FullName)" }
    $items = @($items | Where-Object { $suite -notcontains $_ })
    if (-not $items.Count) { return }

    $size = [long]0
    if (-not $Quick) { foreach ($item in $items) { $size += Get-JunkSize -Item $item } }
    $label = if ($Quick) { "$($items.Count) item(s)" } else { "$($items.Count) item(s), $(Format-JunkSize $size)" }

    if (-not $PSCmdlet.ShouldProcess($Path, 'Delete junk folder contents')) {
        Write-Host "  Would clean: $Path ($label)"
        $script:freed += $size
        return
    }
    $failed = 0
    $removed = [long]0
    foreach ($item in $items) {
        $before = Get-JunkSize -Item $item
        try { Remove-JunkItem -Item $item; $removed += $before }
        catch {
            $failed++
            $left = if (Test-Path -LiteralPath $item.FullName) { Get-JunkSize -Item (Get-Item -LiteralPath $item.FullName -Force) } else { 0 }
            $removed += [Math]::Max([long]0, $before - $left)
        }
    }
    $script:freed += $removed
    $note = if ($failed) { ", $failed item(s) in use" } else { '' }
    Write-Host "  Cleaned: $Path ($(Format-JunkSize $removed)$note)"
}

$seen = @{}
foreach ($entry in @($manifest.Directories | Where-Object { -not $_.Level -or [int]$_.Level -le $Level })) {
    $expanded = [Environment]::ExpandEnvironmentVariables([string]$entry.Path)
    # An unset variable stays as %NAME%: never guess what it meant.
    if ($expanded -match '%' -or -not [System.IO.Path]::IsPathRooted($expanded)) { Write-Host "  Skipped (not available): $($entry.Path)"; continue }
    foreach ($folder in @(Get-Item -Path $expanded -Force -ErrorAction SilentlyContinue | Where-Object { $_.PSIsContainer })) {
        # %TEMP% may be an 8.3 name of the same folder.
        $key = $folder.FullName.TrimEnd('\').ToLowerInvariant()
        if ($seen.ContainsKey($key)) { continue }
        $seen[$key] = $true
        if (-not $folder.Parent) { continue } # never a drive root
        if (-not $isAdmin -and $key -like "$($env:SystemRoot.ToLowerInvariant())\*") {
            if ($WhatIfPreference) { Write-Host "  Would clean: $($folder.FullName) (size unknown without administrator rights)" }
            else { Write-Host "  Skipped (Admin): $($folder.FullName)" }
            continue
        }
        Clear-JunkFolder -Path $folder.FullName -MinAgeHours ([int]$entry.MinAgeHours)
    }
}

if ($manifest.ClearEventLogs -and $Level -ge [int]$manifest.ClearEventLogs.Level) {
    if (-not (Test-SuiteMayWrite)) {
        Write-Host '  Skipped (Admin): clear event logs'
    } elseif (-not $PSCmdlet.ShouldProcess('Windows Event Logs', 'Clear event logs (wevtutil cl)')) {
        Write-Host '  Would clear event logs'
    } else {
        # The Security log is an audit trail and stays.
        foreach ($log in @(wevtutil.exe el 2>$null | Where-Object { $_ -ne 'Security' })) { wevtutil.exe cl "$log" 2>$null | Out-Null }
        Write-Host '  Cleared event logs (Security log kept)'
    }
}

$disk = $manifest.DiskCleanup
$cleanmgr = Join-Path $env:SystemRoot 'System32\cleanmgr.exe'
if ($disk -and (Test-Path $cleanmgr)) {
    if (-not (Test-SuiteMayWrite)) {
        Write-Host '  Skipped (Admin): Disk Cleanup'
    } elseif (-not $PSCmdlet.ShouldProcess('Disk Cleanup', "Run cleanmgr /sagerun:$($disk.SageRun)")) {
        Write-Host "  Would run: cleanmgr /sagerun:$($disk.SageRun)"
    } else {
        $flag   = 'StateFlags{0:d4}' -f [int]$disk.SageRun
        $caches = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches'
        foreach ($cache in @(Get-ChildItem $caches -ErrorAction SilentlyContinue)) {
            $state = if (@($disk.Handlers) -contains $cache.PSChildName) { 2 } else { 0 }
            Set-ItemProperty -Path $cache.PSPath -Name $flag -Value $state -Type DWord -ErrorAction SilentlyContinue
        }
        try {
            $proc = Start-Process -FilePath $cleanmgr -ArgumentList "/sagerun:$($disk.SageRun)" -PassThru -ErrorAction Stop
            if ($proc.WaitForExit([int]$disk.Timeout * 1000)) { Write-Host "  Ran: cleanmgr /sagerun:$($disk.SageRun)" }
            else { Write-Host '  Disk Cleanup is still working and finishes in the background' }
        } catch { Write-Warning "  Disk Cleanup failed: $($_.Exception.Message)" }
    }
}

# /O picks the right optimization for the media type: TRIM on SSDs, defragmentation on hard disks.
$drive = $env:SystemDrive
if (-not (Test-SuiteMayWrite)) {
    Write-Host "  Skipped (Admin): optimize drive $drive"
} elseif ($PSCmdlet.ShouldProcess($drive, 'Optimize drive (defrag /O)')) {
    & defrag.exe $drive /O 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-Host "  Optimized drive: $drive" } else { Write-Warning "  Optimizing $drive ended with code $LASTEXITCODE" }
    $global:LASTEXITCODE = 0
} else {
    Write-Host "  Would optimize drive: $drive"
}

if (-not $Quick) {
    $verb = if ($WhatIfPreference) { 'Would free' } else { 'Freed' }
    Write-Host "Done. $verb about $(Format-JunkSize $script:freed)."
} else { Write-Host 'Done.' }
