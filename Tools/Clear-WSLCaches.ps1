#requires -Version 5.1
<#
.SYNOPSIS
    Deletes regenerable tool caches inside a WSL distro, driven by a manifest.

.DESCRIPTION
    Cache categories live in Tools\WSL-Caches.psd1. Each category has a Name,
    Description, DefaultOn flag and either Paths (shell paths/globs under the
    distro's $HOME) or a Command (shell snippet, with a mandatory PreviewCommand
    that only measures). Add or edit categories in the manifest to extend the
    tool - no script changes needed.

    By default only categories marked DefaultOn = $true run. Use -All to include
    opt-in categories (Android system images, downloaded Playwright browsers) or
    -Category to select specific ones. Installed toolchains, downloaded binaries,
    build outputs, node_modules, installed VS Code server extensions, Docker
    configuration and workspace-specific caches are rejected by the manifest
    validator and are never touched.

    Every path is validated against a strict $HOME allowlist and a protected-path
    denylist before a shell script is generated. Globs are expanded with find,
    never by unquoted shell word splitting, so a $HOME containing spaces is safe.
    The script is delivered as base64 so UNC paths and quoting cannot break it.
    -WhatIf runs a size-reporting version that deletes nothing.

.PARAMETER Distro
    WSL distro to clean (default Ubuntu).

.PARAMETER Category
    Only these category names (from the manifest). Overrides DefaultOn. Unknown
    names are an error, not a silent no-op.

.PARAMETER All
    Include opt-in categories as well as the defaults.

.PARAMETER List
    Print the manifest and exit (no WSL call, no changes).

.PARAMETER ManifestPath
    Alternate manifest file, for a personal fork of the category list. It is
    validated with the same rules as the shipped manifest.

.PARAMETER WhatIf
    Preview: report sizes for every matching path, delete nothing.

.EXAMPLE
    & 'WindowsCleanupSuite\Tools\Clear-WSLCaches.ps1' -WhatIf

.EXAMPLE
    & 'WindowsCleanupSuite\Tools\Clear-WSLCaches.ps1' -List

.EXAMPLE
    & 'WindowsCleanupSuite\Tools\Clear-WSLCaches.ps1' -Distro Ubuntu -Category GradleCaches, npmCache

.EXAMPLE
    & 'WindowsCleanupSuite\Tools\Clear-WSLCaches.ps1' -Distro Ubuntu -All
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$Distro = 'Ubuntu',
    [string[]]$Category = @(),
    [switch]$All,
    [switch]$List,
    [string]$ManifestPath = ''
)

# powershell.exe -File passes "A,B" as one string to [string[]] parameters.
# Normalize here so both -File and interactive callers behave the same.
$Category = @($Category | ForEach-Object {
    if ($_ -match ',') { $_ -split ',' | ForEach-Object { $_.Trim() } } else { $_ }
} | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })

# Fragments that must never appear in a path or command, even if someone adds a
# new category or supplies -ManifestPath. This is the enforcement behind the
# manifest's "never delete" comment.
$NeverDeleteFragments = @(
    '/.platformio/packages', '/.platformio/tools', '/.platformio/dist',
    '/.npm-global/lib', '/.nvm/versions', '/.cargo/bin', '/go/bin',
    '/.bun/install/global', '/.bun/bin', '/.local/share/pipx',
    '/.local/share/uv/python', '/.opencode/bin', '/.cache/opencode/bin',
    '/.wasmtime/bin', '/app/build', '/.pio/build', '/host/target',
    '/spring-petclinic/target', '/spring-petclinic/build', '/zhaw/bamc/wbe/build',
    '/node_modules', '/.vscode-server/extensions', '/hermes-agent/data/cache/uv',
    '/.docker/buildx', '/.docker/desktop'
)

function Test-WCSCacheManifest {
    param([object]$Manifest)

    $errors = @()
    if ($null -eq $Manifest) { return @('Manifest did not load.') }
    if ([int]$Manifest.Version -ne 1) {
        $errors += "Unsupported manifest Version '$($Manifest.Version)' (expected 1)."
    }
    $entries = @($Manifest.Categories | Where-Object { $null -ne $_ })
    if ($entries.Count -eq 0) { $errors += 'Manifest has no categories.' }

    $seen = @{}
    foreach ($entry in $entries) {
        $name = [string]$entry.Name
        if ([string]::IsNullOrWhiteSpace($name)) { $errors += 'A category has no Name.'; continue }
        if ($seen.ContainsKey($name)) { $errors += "Duplicate category name '$name'." }
        $seen[$name] = $true
        if ([string]::IsNullOrWhiteSpace([string]$entry.Description)) { $errors += "Category '$name' has no Description." }
        if ($null -eq $entry.DefaultOn) { $errors += "Category '$name' has no DefaultOn flag." }

        $paths = @($entry.Paths | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
        $command = [string]$entry.Command
        $previewCommand = [string]$entry.PreviewCommand
        if ($paths.Count -eq 0 -and [string]::IsNullOrWhiteSpace($command)) {
            $errors += "Category '$name' needs Paths or Command."
        }
        if (-not [string]::IsNullOrWhiteSpace($command) -and [string]::IsNullOrWhiteSpace($previewCommand)) {
            $errors += "Category '$name' has Command but no PreviewCommand."
        }

        foreach ($p in $paths) {
            $path = [string]$p
            if ($path -ne '$HOME' -and -not $path.StartsWith('$HOME/')) {
                $errors += "Category '$name' path '$path' must start with `$HOME/."
                continue
            }
            if ($path -match '\.\.' -or $path -like '/*' -or $path -like '~*') {
                $errors += "Category '$name' path '$path' escapes or bypasses `$HOME."
                continue
            }
            $segments = $path -split '/'
            $leaf = $segments[-1]
            $prefix = if ($segments.Count -gt 1) { ($segments[0..($segments.Count - 2)] -join '/') } else { '' }
            if ($prefix -match '[*?\[]') {
                $errors += "Category '$name' path '$path' has a wildcard outside the final segment."
            }
            foreach ($fragment in $NeverDeleteFragments) {
                if ($path.IndexOf($fragment, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
                    $errors += "Category '$name' targets protected path '$path'."
                    break
                }
            }
        }

        foreach ($cmd in @($command, $previewCommand)) {
            if ([string]::IsNullOrWhiteSpace($cmd)) { continue }
            foreach ($fragment in $NeverDeleteFragments) {
                if ($cmd.IndexOf($fragment, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
                    $errors += "Category '$name' command mentions protected path '$fragment'."
                    break
                }
            }
        }
    }
    return $errors
}

function ConvertTo-WCSSingleQuotedShellString {
    param([string]$Value)
    return "'" + $Value.Replace("'", "'\''") + "'"
}

function New-WCSCachePathLines {
    param([string]$PathPattern, [bool]$Preview)

    $lines = @()
    $segments = $PathPattern -split '/'
    $leaf = $segments[-1]
    $hasWildcard = ($leaf -match '[*?\[]')

    if (-not $hasWildcard) {
        # No glob: keep the whole path quoted so spaces cannot split it.
        $lines += "_path=`"$PathPattern`""
        $lines += 'if [ -e "$_path" ]; then'
        $lines += '  _size=$(du -sh "$_path" 2>/dev/null | cut -f1)'
        $lines += '  echo "  $_size  $_path"'
        if (-not $Preview) { $lines += '  rm -rf -- "$_path" || _failed=1' }
        $lines += 'fi'
        return $lines
    }

    # Glob in the final segment only: expand with find, not shell word splitting.
    $root = ($segments[0..($segments.Count - 2)] -join '/')
    $rootQuoted = "`"$root`""
    $nameQuoted = ConvertTo-WCSSingleQuotedShellString -Value $leaf
    $body = @(
        'for p do'
        '  [ -e "$p" ] || continue'
        '  _size=$(du -sh "$p" 2>/dev/null | cut -f1)'
        '  echo "  $_size  $p"'
    )
    if (-not $Preview) { $body += '  rm -rf -- "$p" || exit 1' }
    $body += 'done'
    $bodyText = ($body -join "`n")

    $lines += "if [ -d $rootQuoted ]; then"
    $lines += "  find $rootQuoted -maxdepth 1 -name $nameQuoted -prune -exec sh -c '$bodyText' sh {} + || _failed=1"
    $lines += 'fi'
    return $lines
}

if ([string]::IsNullOrWhiteSpace($ManifestPath)) {
    $ManifestPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'Tools\WSL-Caches.psd1'
}
if (-not (Test-Path -LiteralPath $ManifestPath)) {
    Write-Error "Cache manifest not found: $ManifestPath"
    exit 1
}
$manifest = Import-PowerShellDataFile -Path $ManifestPath -ErrorAction Stop
$manifestErrors = @(Test-WCSCacheManifest -Manifest $manifest)
if ($manifestErrors.Count -gt 0) {
    foreach ($message in $manifestErrors) { Write-Error "Invalid cache manifest: $message" }
    exit 1
}
$categories = @($manifest.Categories | Where-Object { $null -ne $_ })
$categoryNames = @($categories | ForEach-Object { [string]$_.Name })

if ($List) {
    Write-Host 'WSL cache categories:' -ForegroundColor Cyan
    foreach ($entry in $categories) {
        $mode = if ($entry.DefaultOn) { 'default' } else { 'opt-in' }
        Write-Host ("  [{0,-7}] {1,-22} {2}" -f $mode, $entry.Name, $entry.Description)
    }
    Write-Host "Total: $($categories.Count) category/categories in $ManifestPath" -ForegroundColor Green
    exit 0
}

if ($Category.Count -gt 0) {
    $unknown = @($Category | Where-Object { $categoryNames -notcontains $_ })
    if ($unknown.Count -gt 0) {
        Write-Error "Unknown cache category/categories: $($unknown -join ', '). Run with -List to see valid names."
        exit 1
    }
}

$selected = @()
foreach ($entry in $categories) {
    if ($Category.Count -gt 0) {
        if ($Category -contains $entry.Name) { $selected += $entry }
    } elseif ($All -or $entry.DefaultOn) {
        $selected += $entry
    }
}
if ($selected.Count -eq 0) {
    Write-Host 'No cache categories selected.' -ForegroundColor Yellow
    exit 0
}

function New-WCSCacheShellScript {
    param([object[]]$Entries, [bool]$Preview)

    $lines = @('#!/bin/sh', 'set -u', '_failed=0', '')
    foreach ($entry in $Entries) {
        $name = [string]$entry.Name
        $desc = [string]$entry.Description
        $lines += "echo '[wcs] $name - $desc'"
        foreach ($pattern in @($entry.Paths | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })) {
            $lines += New-WCSCachePathLines -PathPattern ([string]$pattern) -Preview $Preview
        }
        if ($entry.Command) {
            if ($Preview -and $entry.PreviewCommand) {
                $lines += [string]$entry.PreviewCommand
            } elseif (-not $Preview) {
                $lines += [string]$entry.Command
            }
        }
        $lines += ''
    }
    $lines += 'if [ "$_failed" -ne 0 ]; then'
    $lines += "  echo '[wcs] one or more deletions failed' >&2"
    $lines += '  exit 1'
    $lines += 'fi'
    $lines += "echo '[wcs] done'"
    return ($lines -join "`n")
}

$preview = [bool]$WhatIfPreference
$shellText = New-WCSCacheShellScript -Entries $selected -Preview $preview
$base64 = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($shellText))
$command = "echo $base64 | base64 -d | sh"

Write-Host "WSL cache cleanup - $Distro - $(if ($preview) { 'PREVIEW' } else { 'APPLY' })" -ForegroundColor Cyan
foreach ($entry in $selected) { Write-Host ("  + {0}" -f $entry.Name) }
if (-not $preview -and -not $PSCmdlet.ShouldProcess($Distro, 'Delete selected cache categories')) {
    Write-Host 'Cancelled by ShouldProcess - nothing was changed.' -ForegroundColor Yellow
    exit 0
}

$output = & wsl -d $Distro -e sh -c $command 2>&1 | Out-String
$exitCode = $LASTEXITCODE
Write-Host $output
if ($exitCode -ne 0) {
    Write-Host "wsl exited with code $exitCode" -ForegroundColor Red
    exit 1
}
if ($preview) { Write-Host 'Preview only - nothing was deleted.' -ForegroundColor Green }
exit 0
