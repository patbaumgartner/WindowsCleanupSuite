#requires -Version 5.1
<#
.SYNOPSIS
    Restores changes made by the WindowsCleanupSuite, from JSON backups and/or a
    Windows System Restore point.

.DESCRIPTION
    -Backups (default):
      - Runs the Restore-*.ps1 script of every cleanup, last applied first.
      - Restores registry records of cleanups that no longer exist in this version.
    -RestorePoint N or -Latest:
      - Rolls Windows back to a System Restore point. This restarts the computer.

.PARAMETER Backups
    Restore all backups (runs restore scripts + generic registry records).

.PARAMETER Cleanup
    Restore only these cleanups, for example OneDrive or WindowsSpeedup (folder names
    below Cleanups\).

.PARAMETER RestorePoint
    Restore the System Restore point with this sequence number.

.PARAMETER Latest
    Restore the newest System Restore point.

.PARAMETER WhatIf
    Preview mode - shows what would be restored without touching the system.

.EXAMPLE
    & 'Tools\Restore-WCSBackup.ps1'                   # restore all backups
    & 'Tools\Restore-WCSBackup.ps1' -Cleanup OneDrive
    & 'Tools\Restore-WCSBackup.ps1' -Latest           # restore most recent restore point
    & 'Tools\Restore-WCSBackup.ps1' -RestorePoint 3 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true, DefaultParameterSetName = 'Backups')]
param(
    [Parameter(ParameterSetName = 'Backups')][switch]$Backups,
    [Parameter(ParameterSetName = 'Backups')][string[]]$Cleanup,

    [Parameter(ParameterSetName = 'RestorePoint')][int]$RestorePoint,
    [Parameter(ParameterSetName = 'RestorePoint')][switch]$Latest
    # -WhatIf comes from SupportsShouldProcess (declaring it again would conflict).
)

. (Join-Path (Split-Path -Parent $PSScriptRoot) 'Core\CleanupEngine.ps1')

# Default parameter set is 'Backups': a bare invocation (no switch) restores backups.
if ($PSCmdlet.ParameterSetName -eq 'Backups' -and -not $PSBoundParameters.ContainsKey('Backups')) { $Backups = $true }

$SuiteRoot = Get-SuiteRoot
$global:WCS_RestoreFailed = $false

function Invoke-WCSToolRestore {
    param([string]$Name)
    $script = @(Get-ChildItem -Path (Join-Path $SuiteRoot "Cleanups\$Name") -Filter 'Restore-*.ps1' -ErrorAction SilentlyContinue) | Select-Object -First 1
    if (-not $script) { Write-Warning "  No restore script for $Name - skipping"; return }

    Write-Host "--- $Name ---" -ForegroundColor Cyan
    try {
        # Keep going after a failed item, and report the run as failed at the end.
        & $script.FullName -WhatIf:$WhatIfPreference -ErrorAction Continue *>&1 | ForEach-Object {
            if ($_ -is [System.Management.Automation.ErrorRecord]) {
                if ($_.FullyQualifiedErrorId -like 'NativeCommandError*') { return }
                $global:WCS_RestoreFailed = $true
                Write-Host "  ERROR: $($_.Exception.Message.Trim())" -ForegroundColor Red
            } elseif ($_ -is [System.Management.Automation.WarningRecord]) { Write-Warning $_.Message }
            elseif ($_ -is [System.Management.Automation.InformationRecord]) { Write-Host $_.MessageData }
            elseif ($null -ne $_) { Write-Host $_ }
        }
    } catch {
        $global:WCS_RestoreFailed = $true
        Write-Warning "  Restore script failed: $Name - $($_.Exception.Message)"
    }
}

# --- Backups mode -------------------------------------------------------------------

if ($Backups -or $Cleanup) {
    # Two cleanups may have changed the same setting: undoing them in reverse order ends
    # with the value from before the first one.
    $known = @(Get-SuiteCleanupNames)
    $backupDir = Join-Path $SuiteRoot 'Backups'
    $orphans = @(Get-ChildItem -Path $backupDir -Directory -ErrorAction SilentlyContinue | Where-Object { $known -notcontains $_.Name } | ForEach-Object { $_.Name })
    $selected = $known
    if ($Cleanup) {
        $selected = @($Cleanup | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        $unknown = @($selected | Where-Object { $known -notcontains $_ -and $orphans -notcontains $_ })
        if ($unknown.Count) {
            Write-Host "ERROR: unknown cleanup: $($unknown -join ', '). Valid: $($known -join ', ')" -ForegroundColor Red
            exit 1
        }
        $orphans = @($orphans | Where-Object { $selected -contains $_ })
    }

    Write-Host 'Restoring backups...'
    foreach ($name in $orphans) {
        Write-Host "--- $name (no longer part of the suite) ---" -ForegroundColor Cyan
        Restore-SuiteRegistryRecords -BackupRoot (Join-Path $backupDir $name) -Preview:$WhatIfPreference
    }
    for ($i = $known.Count - 1; $i -ge 0; $i--) {
        if ($selected -contains $known[$i]) { Invoke-WCSToolRestore -Name $known[$i] }
    }

    Write-Host ''
    if ($global:WCS_RestoreFailed) {
        Write-Warning 'Restore finished WITH errors - see the messages above.'
        exit 1
    }
    if ($WhatIfPreference) { Write-Host 'Preview done - nothing was modified.' -ForegroundColor Gray }
    else { Write-Host 'Restore complete. Sign out or restart to finish.' -ForegroundColor Green }
    exit 0
}

# --- RestorePoint mode ---------------------------------------------------------------

if (-not (Get-Command Get-ComputerRestorePoint -ErrorAction SilentlyContinue)) {
    Write-Host 'ERROR: the System Restore commands are not available here. Run this tool in Windows PowerShell (powershell.exe).' -ForegroundColor Red
    exit 1
}

if ($Latest) {
    $points = @(Get-ComputerRestorePoint | Where-Object { $_.SequenceNumber })
    if (-not $points.Count) { Write-Error 'No System Restore points found.'; exit 1 }
    $points = @($points | Sort-Object SequenceNumber)
    $RestorePoint = $points[-1].SequenceNumber
    Write-Host "Restoring newest point: #$RestorePoint"
}

if ($null -ne $RestorePoint) {
    if (-not (Test-SuiteIsAdmin)) {
        Write-Error 'Restoring a System Restore point requires Administrator privileges.'
        exit 1
    }

    $points = @(Get-ComputerRestorePoint | Where-Object { $_.SequenceNumber -eq $RestorePoint })
    if (-not $points.Count) { Write-Error "System Restore point #$RestorePoint not found."; exit 1 }

    # NOTE: the variable is $WhatIfPreference - SupportsShouldProcess does NOT create $WhatIf.
    if (-not $WhatIfPreference) {
        $confirm = Read-Host "Restore point #$RestorePoint ($($points[0].Description))? This triggers a reboot after restoring. Type YES"
        if ($confirm -ne 'YES') { Write-Host 'Canceled.'; exit 0 }
    }

    if ($PSCmdlet.ShouldProcess("SequenceNumber $RestorePoint", 'Restore-Computer')) {
        Restore-Computer -SequenceNumber $RestorePoint -ErrorAction Stop -WhatIf:$WhatIfPreference
        Write-Host "Restore initiated for point #$RestorePoint."
    }
    exit 0
}

Write-Error 'No action specified. Use -Backups or -RestorePoint N or -Latest.'
exit 1
