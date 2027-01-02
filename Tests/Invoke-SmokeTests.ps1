#requires -Version 5.1
<#
.SYNOPSIS
    Runs the real entry points in preview mode on this computer. Nothing is changed.

.DESCRIPTION
    Every case is a separate PowerShell process of the same edition, and up to -MaxParallel
    of them run at the same time. The output of a failing case is printed completely.
#>
[CmdletBinding()]
param([ValidateRange(1, 8)][int]$MaxParallel = 4)

$SuiteRoot = Split-Path -Parent $PSScriptRoot
$menu = Join-Path $SuiteRoot 'Runners\Run-Menu.ps1'
$exe = (Get-Process -Id $PID).Path
$work = Join-Path ([System.IO.Path]::GetTempPath()) "wcs-smoke-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
$exported = Join-Path $work 'export.json'
$broken = Join-Path $work 'broken.json'
Set-Content -Path $broken -Value '{ "Level": "2", "Topics": [ "NoSuchTopic" ] }' -Encoding ASCII
$custom = Join-Path $work 'custom.json'
Set-Content -Path $custom -Value '{ "Level": "3", "Topics": [ "Gaming" ], "Protect": [ "GameDVR_Enabled" ] }' -Encoding ASCII

$cases = @(
    @{ Name = 'Preview: services, startup, apps (level 4)'; Script = $menu; Args = '-NonInteractive -Level 4 -Topics ServicesTasks'; Exit = 0; Match = 'nothing was modified' },
    @{ Name = 'Preview: temp files (level 2)'; Script = $menu; Args = '-NonInteractive -Level 2 -Topics Maintenance'; Exit = 0; Match = 'Would free' },
    @{ Name = 'Preview: all other topics, sequential, risky items'; Script = $menu; Args = '-NonInteractive -Level 4 -NoParallel -AllowRisky -Topics "PrivacySettings,Privacy,AI,OneDrive,Browsers,Network,WindowsUpdates,PowerPlan,DNS,Desktop,Gaming,ExtremeExtras"'; Exit = 0; Match = 'netsh winsock reset' },
    @{ Name = 'Preview: quick, parallel'; Script = $menu; Args = '-NonInteractive -Level 2 -Quick'; Exit = 0; Match = '\+quick \+parallel' },
    @{ Name = '-Apply -WhatIf is a preview'; Script = $menu; Args = '-NonInteractive -Level 1 -Topics DNS -Apply -WhatIf'; Exit = 0; Match = 'Mode: PREVIEW' },
    @{ Name = '-Apply -Quick is refused'; Script = $menu; Args = '-NonInteractive -Level 2 -Apply -Quick'; Exit = 1; Match = 'cannot be combined' },
    @{ Name = 'Unknown topic is refused'; Script = $menu; Args = '-NonInteractive -Topics Nonsense'; Exit = 1; Match = 'Invalid topic' },
    @{ Name = 'Unknown level is refused'; Script = $menu; Args = '-NonInteractive -Level 9'; Exit = 1; Match = 'Invalid level' },
    @{ Name = '-ExportConfig writes a file'; Script = $menu; Args = "-Level 2 -Topics `"AI,DNS`" -ExportConfig `"$exported`""; Exit = 0; Match = 'Saved' },
    @{ Name = '-Config runs the topics and protects names'; Script = $menu; Args = "-NonInteractive -Config `"$custom`""; Exit = 0; Match = '(?s)Topics: Gaming.*Skipped \(Protected\)[^\r\n]*GameDVR_Enabled' },
    @{ Name = '-Config with an unknown topic is refused'; Script = $menu; Args = "-NonInteractive -Config `"$broken`""; Exit = 1; Match = 'NoSuchTopic' },
    @{ Name = '-ScheduleDays 3 -WhatIf'; Script = $menu; Args = '-ScheduleDays 3 -WhatIf'; Exit = 0; Match = 'Would register' },
    @{ Name = '-ReviewBackups'; Script = $menu; Args = '-ReviewBackups'; Exit = 0; Match = '' },
    @{ Name = 'Restore tool -WhatIf'; Script = (Join-Path $SuiteRoot 'Tools\Restore-WCSBackup.ps1'); Args = '-WhatIf'; Exit = 0; Match = 'nothing was modified' },
    @{ Name = 'Restore tool refuses an unknown cleanup'; Script = (Join-Path $SuiteRoot 'Tools\Restore-WCSBackup.ps1'); Args = '-Cleanup Nonsense -WhatIf'; Exit = 1; Match = 'unknown cleanup' },
    @{ Name = 'Measure-Teams'; Script = (Join-Path $SuiteRoot 'Tools\Measure-Teams.ps1'); Args = '-Seconds 3'; Exit = 0; Match = 'Teams' },
    @{ Name = 'Launcher -WhatIf'; Script = (Join-Path $SuiteRoot 'Launcher.ps1'); Args = '-WhatIf'; Exit = 0; Match = 'dry run' },
    @{ Name = 'Clear-WSLCaches -List'; Script = (Join-Path $SuiteRoot 'Tools\Clear-WSLCaches.ps1'); Args = '-List'; Exit = 0; Match = 'WSL cache categories' },
    @{ Name = 'Compact-WSLVHDX -WhatIf'; Script = (Join-Path $SuiteRoot 'Tools\Compact-WSLVHDX.ps1'); Args = '-WhatIf'; Exit = 0; Match = '' }
)

Write-Host "Smoke tests (previews only) with $exe"
$passed = 0
$failed = 0
$queue = New-Object System.Collections.Queue
foreach ($case in $cases) { $queue.Enqueue($case) }
$running = @()
try {
    while ($queue.Count -or $running.Count) {
        while ($queue.Count -and $running.Count -lt $MaxParallel) {
            $case = $queue.Dequeue()
            $info = New-Object System.Diagnostics.ProcessStartInfo
            $info.FileName = $exe
            $info.Arguments = "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$($case.Script)`" $($case.Args)"
            $info.UseShellExecute = $false
            $info.RedirectStandardOutput = $true
            $info.RedirectStandardError = $true
            $info.RedirectStandardInput = $true
            $process = [System.Diagnostics.Process]::Start($info)
            $process.StandardInput.Close()
            $running += @{ Case = $case; Process = $process; Out = $process.StandardOutput.ReadToEndAsync(); Err = $process.StandardError.ReadToEndAsync(); Started = Get-Date }
        }
        $done = @($running | Where-Object { $_.Process.HasExited })
        foreach ($item in @($running | Where-Object { -not $_.Process.HasExited -and ((Get-Date) - $_.Started).TotalSeconds -gt 300 })) {
            # Our own child process; a hanging preview is a failed test.
            $item.Process.Kill(); $item.Process.WaitForExit(); $done += $item
        }
        foreach ($item in $done) {
            $text = ($item.Out.Result + $item.Err.Result) -replace '\x1b\[[0-9;]*m', ''
            $ok = $item.Process.ExitCode -eq $item.Case.Exit -and (-not $item.Case.Match -or $text -match $item.Case.Match)
            $seconds = [int]((Get-Date) - $item.Started).TotalSeconds
            if ($ok) { $passed++; Write-Host "  PASS: $($item.Case.Name) (${seconds}s)" }
            else {
                $failed++
                Write-Host "  FAIL: $($item.Case.Name) - exit $($item.Process.ExitCode), expected $($item.Case.Exit) and '$($item.Case.Match)'"
                Write-Host '--- output ---'
                Write-Host $text
                Write-Host '--- end of output ---'
            }
        }
        $running = @($running | Where-Object { $done -notcontains $_ })
        if (-not $done.Count) { Start-Sleep -Milliseconds 200 }
    }
    $saved = if (Test-Path $exported) { Get-Content -Raw $exported | ConvertFrom-Json } else { $null }
    if ($saved -and $saved.Level -eq 'Balanced' -and (@($saved.Topics) -join ',') -eq 'AI,DNS') { $passed++; Write-Host '  PASS: exported configuration is complete' }
    else { $failed++; Write-Host '  FAIL: exported configuration is complete' }
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host "Results: $passed passed, $failed failed"
if ($failed) { exit 1 }
exit 0
