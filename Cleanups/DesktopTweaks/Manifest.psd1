# DesktopTweaks cleanup manifest - File Explorer, taskbar and Start menu comfort settings.
# Opt-in topic. Rows run when the menu level is >= Level. Keys follow the
# Win11Debloat (Raphire, MIT) registry files.
@{
    Project           = 'WindowsCleanupSuite'
    Cleanup           = 'DesktopTweaks'
    Description       = 'File Explorer, taskbar and Start menu comfort settings for the current user (opt-in).'
    ProtectedPatterns = @('*DSA*', '*Driver*Support*')

    Entries = @(
        # --- Level 1: useful everywhere, easy to get used to ---
        @{ Level = 1; RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideFileExt'; Value = 0; Type = 'DWord'; Reason = 'Show file name extensions (invoice.pdf.exe is visible as such)' },
        @{ Level = 1; RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'LaunchTo'; Value = 1; Type = 'DWord'; Reason = 'Open File Explorer on "This PC" instead of Home' },
        @{ Level = 1; RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings'; Name = 'TaskbarEndTask'; Value = 1; Type = 'DWord'; Reason = 'Add "End task" to the taskbar right-click menu (Windows 11)' },
        @{ Level = 1; RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarMn'; Value = 0; Type = 'DWord'; Reason = 'Hide the Chat/Meet button on the taskbar' },
        @{ Level = 1; RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_IrisRecommendations'; Value = 0; Type = 'DWord'; Reason = 'No tips, shortcuts and app promotions in Start' },
        @{ Level = 1; RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name = 'StartupDelayInMSec'; Value = 0; Type = 'DWord'; Reason = 'Start the remaining startup apps without the artificial delay' },
        # --- Level 2 ---
        @{ Level = 2; RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowTaskViewButton'; Value = 0; Type = 'DWord'; Reason = 'Hide the Task View button (Win+Tab keeps working)' },
        @{ Level = 2; RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'LastActiveClick'; Value = 1; Type = 'DWord'; Reason = 'Clicking a taskbar group opens its last active window' },
        # --- Level 3: changes familiar Windows 11 surfaces ---
        @{ Level = 3; RegistryKey = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'; Name = '(default)'; Value = ''; Type = 'String'; Reason = 'Classic right-click menu without "Show more options" (Windows 11)' },
        @{ Level = 3; RegistryKey = 'HKCU:\Software\Classes\CLSID\{e88865ea-0e1c-4e20-9aa6-edcd0212c87c}'; Name = 'System.IsPinnedToNameSpaceTree'; Value = 0; Type = 'DWord'; Reason = 'Hide Gallery in the File Explorer navigation pane' },
        @{ Level = 3; RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Value = 0; Type = 'DWord'; Reason = 'Turn window transparency off (less GPU work)' }
    )
}
