# WindowsCleanupSuite - PrivacySettings cleanup manifest.
#
# Level model: 1 (Safe) .. 4 (Extreme). Entries with Level N run when the
# selected menu level is >= N. ProtectedPatterns are never modified.
@{
    Project           = 'WindowsCleanupSuite'
    Cleanup           = 'PrivacySettings'
    Topic             = 'PrivacySettings'
    Description       = 'Disables the advertising ID, tailored experiences, speech/inking/typing collection and personalization for the current user. Machine-wide telemetry policies are part of the Privacy cleanup.'
    ProtectedPatterns = @('*DSA*', '*Driver*Support*')

    Entries = @(
        # --- Level 1 (Safe) - universal privacy toggles (HKCU) ---
        @{ Level = 1; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name = 'Enabled'; Value = 0; Reason = 'Disable the Windows advertising ID (tracked ads, suggestions)' },
        @{ Level = 1; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; Name = 'TailoredExperiencesWithDiagnosticDataEnabled'; Value = 0; Reason = 'Disable "Tailored experiences" (version/experience personalization)' },
        @{ Level = 1; Path = 'HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy'; Name = 'HasAccepted'; Value = 0; Reason = 'Decline online speech recognition consent (voice dictation consent)' },
        @{ Level = 1; Path = 'HKCU:\Software\Microsoft\Input\TIPC'; Name = 'Enabled'; Value = 0; Reason = 'Do not send inking and typing data to Microsoft' },
        @{ Level = 1; Path = 'HKCU:\Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitInkCollection'; Value = 1; Reason = 'Restrict implicit ink collection' },
        @{ Level = 1; Path = 'HKCU:\Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitTextCollection'; Value = 1; Reason = 'Restrict implicit text collection' },
        @{ Level = 1; Path = 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore'; Name = 'HarvestContacts'; Value = 0; Reason = 'Disable harvesting of contacts for learned input suggestions' },
        @{ Level = 1; Path = 'HKCU:\Software\Microsoft\Personalization\Settings'; Name = 'AcceptedPrivacyPolicy'; Value = 0; Reason = 'Decline the personalization privacy policy' },

        # --- Level 2 (Balanced) ---
        @{ Level = 2; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackProgs'; Value = 0; Reason = 'Stop tracking app launches in the taskbar' },

        # --- Level 3 (Aggressive) ---
        @{ Level = 3; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353694Enabled'; Value = 0; Reason = 'Disable Windows Spotlight (desktop picture suggestions)' },
        @{ Level = 3; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-3423Enabled'; Value = 0; Reason = 'Disable suggested apps & content in Settings/Home' },
        @{ Level = 3; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SubscribedContent-353695Enabled'; Value = 0; Reason = 'Disable suggested apps in Start menu' }
    )
}
