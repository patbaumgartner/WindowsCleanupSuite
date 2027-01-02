# Gaming cleanup manifest - background capture off. Opt-in topic.
# Do not select it if you record clips with Xbox Game Bar.
@{
    Project           = 'WindowsCleanupSuite'
    Cleanup           = 'Gaming'
    Description       = 'Turns Game DVR background recording and the Game Bar controller shortcut off (opt-in).'
    ProtectedPatterns = @('*DSA*', '*Driver*Support*')

    Entries = @(
        @{ RegistryKey = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_Enabled'; Value = 0; Type = 'DWord'; Reason = 'Turn Game DVR background recording off' },
        @{ RegistryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Value = 0; Type = 'DWord'; Reason = 'Turn app capture off' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR'; Name = 'AllowGameDVR'; Value = 0; Type = 'DWord'; Reason = 'Turn Game DVR off for all users' },
        @{ RegistryKey = 'HKCU:\Software\Microsoft\GameBar'; Name = 'UseNexusForGameBarEnabled'; Value = 0; Type = 'DWord'; Reason = 'The controller button does not open Game Bar' }
    )
}
