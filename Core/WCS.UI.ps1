<#
.SYNOPSIS
    Console presentation shared by the menu: banner, sections, result lines, summary.

.DESCRIPTION
    Box-drawing characters are built from code points, because Windows PowerShell 5.1
    reads scripts without BOM as ANSI. Redirected output (CI, log files) is plain ASCII.
#>

function Test-WCSRichConsole {
    try { return ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected) } catch { return $false }
}

$script:WCSRich  = Test-WCSRichConsole
$script:WCSGlyph = if ($script:WCSRich) {
    @{ H = [string][char]0x2500; V = [string][char]0x2502; TL = [string][char]0x250C; TR = [string][char]0x2510; BL = [string][char]0x2514; BR = [string][char]0x2518 }
} else {
    @{ H = '-'; V = '|'; TL = '+'; TR = '+'; BL = '+'; BR = '+' }
}
$script:WCSWidth = 74

function Write-WCSBanner {
    param([string]$Version, [bool]$IsAdmin)
    $g = $script:WCSGlyph
    $line = $g.H * $script:WCSWidth
    $mode = if ($IsAdmin) { 'Administrator' } else { 'Standard user (preview only)' }
    $title = "  WindowsCleanupSuite $Version".TrimEnd()
    Write-Host ''
    Write-Host "$($g.TL)$line$($g.TR)" -ForegroundColor DarkCyan
    Write-Host $g.V -NoNewline -ForegroundColor DarkCyan
    Write-Host $title.PadRight($script:WCSWidth - $mode.Length - 2) -NoNewline -ForegroundColor White
    Write-Host "$mode  " -NoNewline -ForegroundColor $(if ($IsAdmin) { 'Green' } else { 'Yellow' })
    Write-Host $g.V -ForegroundColor DarkCyan
    Write-Host $g.V -NoNewline -ForegroundColor DarkCyan
    Write-Host '  Preview first, back up every setting, undo with one command.'.PadRight($script:WCSWidth) -NoNewline -ForegroundColor Gray
    Write-Host $g.V -ForegroundColor DarkCyan
    Write-Host "$($g.BL)$line$($g.BR)" -ForegroundColor DarkCyan
}

function Write-WCSMenuHeader {
    param([string]$Title, [string]$Subtitle = '')
    Write-Host ''
    $rule = [Math]::Max(3, $script:WCSWidth - $Title.Length - 3)
    Write-Host "$($script:WCSGlyph.H * 2) " -NoNewline -ForegroundColor DarkCyan
    Write-Host $Title -NoNewline -ForegroundColor White
    Write-Host " $($script:WCSGlyph.H * $rule)" -ForegroundColor DarkCyan
    if ($Subtitle) { Write-Host "  $Subtitle" -ForegroundColor Gray }
}

function Write-WCSMenuItem {
    param([string]$Key, [string]$Text, [string]$Note = '', [string]$Marker = '', [string]$Color = 'White')
    Write-Host "  [$Key]".PadRight(7) -NoNewline -ForegroundColor Cyan
    if ($Marker) { Write-Host "$Marker " -NoNewline -ForegroundColor $(if ($Marker -eq '[x]' -or $Marker -eq '*') { 'Green' } else { 'DarkGray' }) }
    Write-Host $Text -NoNewline -ForegroundColor $Color
    if ($Note) { Write-Host "  $Note" -ForegroundColor DarkGray } else { Write-Host '' }
}

function Get-WCSLineKind {
    <#
        Classifies one line of cleanup output. The wording is a convention of the
        cleanup scripts: "Would ..." in previews, "Skipped ..." with a reason,
        "Already ..." / "Not installed ..." when there is nothing to do.
    #>
    param([string]$Text)
    $body = ($Text -replace '^\s*(\[[a-z]+\]\s*)?', '')
    if ([string]::IsNullOrWhiteSpace($body)) { return 'Info' }
    if ($body -match '^Would ') { return 'Would' }
    if ($body -match '^Skipped') { return 'Skipped' }
    if ($body -match '^(Already|Not installed|No key|No matches|Kept|Win32 app not installed|Publisher mismatch)') { return 'Unchanged' }
    if ($body -match '^(Disabled|Removed|Set |Cleaned|Cleared|Ran|Moved|Stopped|Activated|Optimized)') { return 'Changed' }
    return 'Info'
}

function New-WCSRunStats {
    return @{ Changed = 0; Would = 0; Skipped = 0; Unchanged = 0; Warning = 0; Failed = 0; Topics = [ordered]@{} }
}

function Add-WCSStat {
    param([hashtable]$Stats, [string]$Topic, [string]$Kind)
    if ($Kind -eq 'Info') { return }
    if (-not $Stats.Topics.Contains($Topic)) { $Stats.Topics[$Topic] = @{ Changed = 0; Would = 0; Skipped = 0; Unchanged = 0; Warning = 0; Failed = 0 } }
    $Stats[$Kind]++
    $Stats.Topics[$Topic][$Kind]++
}

function Write-WCSResult {
    <# Prints one record of a cleanup script, counts it, and appends it to the run log. #>
    param($Record, [string]$Topic, [hashtable]$Stats, [switch]$ShowAll, [System.IO.TextWriter]$Log)
    if ($null -eq $Record) { return }
    $kind = 'Info'
    if ($Record -is [System.Management.Automation.ErrorRecord]) {
        # Windows PowerShell 5.1 wraps stderr of console tools in ErrorRecords.
        if ($Record.FullyQualifiedErrorId -like 'NativeCommandError*') { return }
        $kind = 'Failed'; $text = "  ERROR: $($Record.Exception.Message.Trim())"
    } elseif ($Record -is [System.Management.Automation.WarningRecord]) {
        $kind = 'Warning'; $text = "  WARNING: $($Record.Message.Trim())"
    } elseif ($Record -is [System.Management.Automation.InformationRecord]) {
        $text = [string]$Record.MessageData
        # ShouldProcess writes its own "What if:" line next to the suite's "Would ..." line.
        if ($text -like 'What if:*') { return }
        $kind = Get-WCSLineKind -Text $text
    } elseif ($Record -is [System.Management.Automation.VerboseRecord] -or $Record -is [System.Management.Automation.DebugRecord]) {
        return
    } else { $text = [string]$Record; $kind = Get-WCSLineKind -Text $text }

    # The summary already says where the backups and the log are.
    if ($text -like 'Done. Backups are in*') { return }

    Add-WCSStat -Stats $Stats -Topic $Topic -Kind $kind
    if ($Log) { $Log.WriteLine($text) }
    if ([string]::IsNullOrWhiteSpace($text)) { return }
    if ($kind -eq 'Unchanged' -and -not $ShowAll) { return }
    $color = switch ($kind) {
        'Changed' { 'Green' } 'Would' { 'Cyan' } 'Warning' { 'Yellow' } 'Failed' { 'Red' } 'Skipped' { 'DarkGray' } 'Unchanged' { 'DarkGray' } default { 'Gray' }
    }
    Write-Host $text -ForegroundColor $color
}

function Write-WCSSummary {
    param([hashtable]$Stats, [switch]$Apply, [string]$LogFile = '')
    Write-WCSMenuHeader 'Summary'
    $main = if ($Apply) { 'Changed' } else { 'Would' }
    $label = if ($Apply) { 'Changed' } else { 'To change' }
    Write-Host ("  {0,-18}{1,10}{2,12}{3,10}{4,10}" -f 'Topic', $label, 'Up to date', 'Skipped', 'Problems') -ForegroundColor Gray
    foreach ($name in $Stats.Topics.Keys) {
        $t = $Stats.Topics[$name]
        $problems = $t.Warning + $t.Failed
        Write-Host ("  {0,-18}" -f $name) -NoNewline -ForegroundColor White
        Write-Host ("{0,10}" -f $t[$main]) -NoNewline -ForegroundColor $(if ($t[$main]) { if ($Apply) { 'Green' } else { 'Cyan' } } else { 'DarkGray' })
        Write-Host ("{0,12}{1,10}" -f $t.Unchanged, $t.Skipped) -NoNewline -ForegroundColor DarkGray
        Write-Host ("{0,10}" -f $problems) -ForegroundColor $(if ($t.Failed) { 'Red' } elseif ($problems) { 'Yellow' } else { 'DarkGray' })
    }
    Write-Host ("  {0,-18}{1,10}{2,12}{3,10}{4,10}" -f 'Total', $Stats[$main], $Stats.Unchanged, $Stats.Skipped, ($Stats.Warning + $Stats.Failed)) -ForegroundColor White
    if ($LogFile) { Write-Host "  Log: $LogFile" -ForegroundColor DarkGray }
}
