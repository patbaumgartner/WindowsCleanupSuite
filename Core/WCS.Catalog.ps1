<#
.SYNOPSIS
    Menu catalog: Level definitions (menu levels 1-4 -> Balanced/Maximum profiles)
    and Topic definitions (which cleanups run per topic, default-on by level).

.DESCRIPTION
    The menu UI (Core\WCS.Menu.ps1) and the non-interactive CLI share this single
    source of truth so behavior is identical for both entry points.
#>

function Get-WCSLevelDefinitions {
    <#
        Levels map to Profiles used by the ServicesTasks cleanup
        (Cleanups\WindowsSpeedup\Disable-ServicesAndTasks.ps1):
          Safe (1) + Balanced (2) -> Balanced
          Aggressive (3) + Extreme (4) -> Maximum
        Each level's Topics with DefaultOn[LevelKey]: $true means the topic is
        preselected when the user picks that level.
    #>
    return @(
        @{
            Key         = 'Safe'
            Level       = 1
            Profile     = 'Balanced'
            Label       = 'Safe (Recommended)'
            Description = 'Startup apps, services, telemetry, ads and temp files. Only promotional apps are removed.'
        }
        @{
            Key         = 'Balanced'
            Level       = 2
            Profile     = 'Balanced'
            Label       = 'Balanced'
            Description = 'Safe, plus Copilot/Recall and the other AI features off, and OneDrive autostart off.'
        }
        @{
            Key         = 'Aggressive'
            Level       = 3
            Profile     = 'Maximum'
            Label       = 'Aggressive'
            Description = 'More services on demand, and inbox apps such as Mail, Media Player and Phone Link removed.'
        }
        @{
            Key         = 'Extreme'
            Level       = 4
            Profile     = 'Maximum'
            Label       = 'Extreme'
            Description = 'Aggressive, plus the App Readiness, Store broker and SMS routing services disabled.'
        }
    )
}

function Get-WCSTopicDefinitions {
    return @(
        @{
            Topic       = 'ServicesTasks'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $true; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\StartupBloat\Disable-StartupBloat.ps1', 'Cleanups\WindowsSpeedup\Disable-ServicesAndTasks.ps1', 'Cleanups\InstalledSoftware\Disable-InstalledSoftware.ps1')
            Description = 'Startup apps, background services, scheduled tasks, animations and preinstalled apps.'
        },
        @{
            Topic       = 'PrivacySettings'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $true; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\PrivacySettings\Disable-PrivacySettings.ps1')
            Description = 'Personalization switches: tailored experiences, typing data, activity feed.'
        },
        @{
            Topic       = 'AI'
            MinLevel    = 2
            DefaultOn   = @{ Safe = $false; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\WindowsAI\Disable-WindowsAI.ps1')
            Description = 'Copilot, Recall, Click to Do and the AI features in Edge, Office, Paint and Notepad off.'
        },
        @{
            Topic       = 'OneDrive'
            MinLevel    = 2
            DefaultOn   = @{ Safe = $false; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\OneDrive\Disable-OneDrive.ps1')
            Description = 'OneDrive no longer starts with Windows (your files stay where they are).'
        },
        @{
            Topic       = 'Desktop'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $false; Balanced = $false; Aggressive = $false; Extreme = $false }
            Cleanups    = @('Cleanups\DesktopTweaks\Set-DesktopTweaks.ps1')
            Description = 'Explorer and taskbar: file extensions, End task, no promotions in Start (opt-in).'
        },
        @{
            Topic       = 'Gaming'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $false; Balanced = $false; Aggressive = $false; Extreme = $false }
            Cleanups    = @('Cleanups\Gaming\Disable-GameCapture.ps1')
            Description = 'Game Bar capture and background recording off (opt-in).'
        },
        @{
            Topic       = 'ExtremeExtras'
            MinLevel    = 4
            DefaultOn   = @{ Safe = $false; Balanced = $false; Aggressive = $false; Extreme = $true }
            Cleanups    = @('Cleanups\ExtremeExtras\Disable-ExtremeExtras.ps1')
            Description = 'App Readiness, Store broker and SMS routing services off (level 4). Notifications keep working.'
        },
        @{
            Topic       = 'Maintenance'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $true; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\TempAndJunkFiles\Disable-TempAndJunkFiles.ps1')
            Description = 'Temp files and caches, Disk Cleanup, drive optimization (level 3+: prefetch, event logs).'
        },
        @{
            Topic       = 'DNS'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $true; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\DNSReset\Disable-DNSReset.ps1')
            Description = 'DNS cache flush and default TCP settings (full network reset only with -AllowRisky).'
        },
        @{
            Topic       = 'WindowsUpdates'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $true; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\WindowsUpdates\Disable-WindowsUpdates.ps1')
            Description = 'No surprise restarts, no driver updates, no upload to other PCs. Updates keep working.'
        },
        @{
            Topic       = 'Privacy'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $true; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\Privacy\Disable-Privacy.ps1')
            Description = 'Telemetry, advertising ID, ads and suggestions in Start, Settings and Explorer off.'
        },
        @{
            Topic       = 'Browsers'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $true; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\Browsers\Disable-Browsers.ps1')
            Description = 'Edge, Chrome, Firefox and Brave: background mode, ads and promotions off.'
        },
        @{
            Topic       = 'Network'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $true; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\Network\Disable-Network.ps1')
            Description = 'LLMNR and Delivery Optimization off (static DNS only with -AllowRisky).'
        },
        @{
            Topic       = 'PowerPlan'
            MinLevel    = 1
            DefaultOn   = @{ Safe = $true; Balanced = $true; Aggressive = $true; Extreme = $true }
            Cleanups    = @('Cleanups\PowerPlan\Enable-UltimatePerformancePlan.ps1')
            Description = 'Ultimate Performance plan, hibernation off (laptops: level 3+ only).'
        }
    )
}

function Get-WCSValidTopicNames {
    return @((Get-WCSTopicDefinitions).Topic)
}

function Get-WCSValidTopicByName {
    param([string]$Topic)
    return @((Get-WCSTopicDefinitions) | Where-Object { $_.Topic -eq $Topic })
}

function Get-WCSDefaultTopicSelection {
    param(
        [ValidateSet('Safe', 'Balanced', 'Aggressive', 'Extreme')]
        [string]$LevelKey
    )
    $level = (Get-WCSLevelDefinitions | Where-Object { $_.Key -eq $LevelKey })
    $result = @()
    foreach ($topic in (Get-WCSTopicDefinitions)) {
        if ($topic.MinLevel -le $level.Level -and $topic.DefaultOn[$LevelKey]) {
            $result += $topic.Topic
        }
    }
    return @($result)
}

function Get-WCSLevelByKey {
    param([ValidateSet('Safe', 'Balanced', 'Aggressive', 'Extreme')][string]$Key)
    return (Get-WCSLevelDefinitions | Where-Object { $_.Key -eq $Key })
}

function ConvertFrom-WCSLevelInput {
    <#
        Accepts: '1'-'4', 'Safe', 'Balanced', 'Aggressive', 'Extreme' (case-insensitive).
        Returns the canonical Key string, or throws when invalid.
    #>
    param([string]$LevelString)

    $trimmed = [string]$LevelString.Trim()
    if ([string]::IsNullOrWhiteSpace($trimmed)) { throw "Empty level input" }

    switch ($trimmed.ToLowerInvariant()) {
        '1' { $canonical = 'Safe' }
        '2' { $canonical = 'Balanced' }
        '3' { $canonical = 'Aggressive' }
        '4' { $canonical = 'Extreme' }
        'safe' { $canonical = 'Safe' }
        'balanced' { $canonical = 'Balanced' }
        'aggressive' { $canonical = 'Aggressive' }
        'extreme' { $canonical = 'Extreme' }
        default { throw "Invalid level '$trimmed'. Valid: 1, 2, 3, 4, Safe, Balanced, Aggressive, Extreme" }
    }
    if ($canonical -notin @((Get-WCSLevelDefinitions).Key)) {
        throw "Invalid level '$trimmed'. Valid: 1, 2, 3, 4, Safe, Balanced, Aggressive, Extreme"
    }
    return $canonical
}
