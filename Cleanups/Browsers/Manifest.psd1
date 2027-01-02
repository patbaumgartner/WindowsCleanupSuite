# Browsers cleanup manifest - stop Edge/Chrome/Firefox from running in the
# background after close, disable Edge Startup Boost and turn off the built-in
# ads, shopping and rewards promotions of Edge and Brave.
@{
    Project           = 'WindowsCleanupSuite'
    Cleanup           = 'Browsers'
    Description       = 'Disables browser background modes (Edge/Chrome BackgroundModeEnabled, Firefox BackgroundAppUpdate), Edge Startup Boost, Edge/Brave ads and promotions, and Firefox Pocket. HKLM policies apply to all users.'
    ProtectedPatterns = @('*DSA*', '*Driver*Support*')

    Entries = @(
        # --- Microsoft Edge ---
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'BackgroundModeEnabled'; Value = 0; Type = 'DWord'; RequiresAdmin = $true; Reason = 'Edge: do not keep running in background after close' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'StartupBoostEnabled'; Value = 0; Type = 'DWord'; RequiresAdmin = $true; Reason = 'Edge: disable Startup Boost (faster sign-in)' },

        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'PersonalizationReportingEnabled'; Value = 0; Type = 'DWord'; Reason = 'Edge: no browsing data for personalized ads' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'DiagnosticData'; Value = 0; Type = 'DWord'; Reason = 'Edge: no diagnostic data' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'EdgeShoppingAssistantEnabled'; Value = 0; Type = 'DWord'; Reason = 'Edge: no shopping assistant' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'ShowMicrosoftRewards'; Value = 0; Type = 'DWord'; Reason = 'Edge: no Microsoft Rewards' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'ShowRecommendationsEnabled'; Value = 0; Type = 'DWord'; Reason = 'Edge: no feature recommendations' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'SpotlightExperiencesAndRecommendationsEnabled'; Value = 0; Type = 'DWord'; Reason = 'Edge: no Spotlight promotions' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'NewTabPageContentEnabled'; Value = 0; Type = 'DWord'; Reason = 'Edge: no MSN feed on the new tab page' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'HideFirstRunExperience'; Value = 1; Type = 'DWord'; Reason = 'Edge: no first-run wizard' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'; Name = 'DefaultBrowserSettingsCampaignEnabled'; Value = 0; Type = 'DWord'; Reason = 'Edge: no "set as default browser" campaigns' },

        # --- Brave (policies are ignored when Brave is not installed) ---
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'; Name = 'BraveRewardsDisabled'; Value = 1; Type = 'DWord'; Reason = 'Brave: no Rewards' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'; Name = 'BraveWalletDisabled'; Value = 1; Type = 'DWord'; Reason = 'Brave: no crypto wallet' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'; Name = 'BraveVPNDisabled'; Value = 1; Type = 'DWord'; Reason = 'Brave: no VPN promotion' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'; Name = 'BraveAIChatEnabled'; Value = 0; Type = 'DWord'; Reason = 'Brave: no Leo AI chat' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'; Name = 'BraveNewsDisabled'; Value = 1; Type = 'DWord'; Reason = 'Brave: no news feed' },

        # --- Google Chrome ---
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Google\Chrome'; Name = 'BackgroundModeEnabled'; Value = 0; Type = 'DWord'; RequiresAdmin = $true; Reason = 'Chrome: do not keep running in background after close' },

        # --- Mozilla Firefox ---
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Mozilla\Firefox'; Name = 'BackgroundAppUpdate'; Value = 0; Type = 'DWord'; RequiresAdmin = $true; Reason = 'Firefox: disable background app update' },
        @{ RegistryKey = 'HKLM:\SOFTWARE\Policies\Mozilla\Firefox'; Name = 'DisablePocket'; Value = 1; Type = 'DWord'; RequiresAdmin = $true; Reason = 'Firefox: disable Pocket' }
    )
}
