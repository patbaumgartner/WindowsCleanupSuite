#requires -Version 5.1
<#
.SYNOPSIS
    Runs the structural, unit and smoke tests at the same time and reports one result.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File Tests\Invoke-AllTests.ps1
#>
[CmdletBinding()]
param()

$exe = (Get-Process -Id $PID).Path
$work = Join-Path ([System.IO.Path]::GetTempPath()) "wcs-tests-$PID"
New-Item -ItemType Directory -Path $work -Force | Out-Null
$failed = @()
try {
    $runs = foreach ($name in @('Invoke-SuiteTests', 'Invoke-UnitTests', 'Invoke-SmokeTests')) {
        $log = Join-Path $work "$name.log"
        $process = Start-Process -FilePath $exe -PassThru -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err" -ArgumentList @(
            '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $PSScriptRoot "$name.ps1")`"")
        $null = $process.Handle   # keeps the exit code available in Windows PowerShell 5.1
        [pscustomobject]@{ Name = $name; Process = $process; Log = $log }
    }
    foreach ($run in $runs) {
        $run.Process.WaitForExit()
        $lines = @(Get-Content -LiteralPath $run.Log) + @(Get-Content -LiteralPath "$($run.Log).err")
        $code = $run.Process.ExitCode
        Write-Host "=== $($run.Name) (exit $code) ==="
        if ($code -ne 0) { $failed += $run.Name; $lines | Where-Object { $_ -notmatch '^\s*PASS:' } | ForEach-Object { Write-Host $_ } }
        else { $lines | Where-Object { $_ -match '^Results:' } | ForEach-Object { Write-Host "  $_" } }
    }
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
if ($failed.Count) { Write-Host "FAILED: $($failed -join ', ')"; exit 1 }
Write-Host 'All tests passed.'
exit 0
