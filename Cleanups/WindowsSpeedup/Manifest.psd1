# WindowsSpeedup cleanup manifest.
#
# Data-driven lists of services, scheduled tasks, startup apps, AppModel startup
# tasks, process stops and visual effects to disable. Entries with Profile =
# 'Balanced' run by default; entries with Profile = 'Maximum' run only with
# -Profile Maximum. ProtectedPatterns are never modified, in any profile/mode.
@{
    Project           = 'WindowsCleanupSuite'
    Cleanup           = 'WindowsSpeedup'
    Description       = 'Disables nonessential Windows services and scheduled tasks to speed up boot and reduce background load.'
    ProtectedPatterns = @(
        # Driver & support tooling - NEVER disable (driver/software upgrade path):
        # Intel Driver & Support Assistant (DSAService/DSAUpdateService/DSATray)
        # and Dell Command Update / Dell Update (DellCommandUpdate, UpdateService).
        '*DSA*',
        '*Driver*Support*',
        # Dell Command Update only - NOT a broad '*Dell*Update*' (that would also
        # protect the SupportAssist auto-update task this manifest disables).
        '*Dell Command*Update*',
        '*DellCommandUpdate*',
        '*Dell*CommandUpdate*',
        '*Dell Update*',
        # Recovery tool stays (needed for OS recovery), SupportAssist proper does not.
        '*SupportAssist OS Recovery*',
        # kDrive 4.0.4 waits for Windows notification registration before creating
        # its tray icon; disabling this per-user service breaks normal launches.
        'WpnUserService*',
        # VPN / secure-access stack - breaking these cuts off remote work:
        # Cisco Secure Client (vpnagent), Citrix Workspace, GlobalProtect, WireGuard,
        # OpenVPN, Nord/Surfshark/Mullvad/Tailscale/Proton/PIA/IVPN daemons.
        '*vpnagent*',
        '*PanGPS*',
        '*WireGuard*',
        '*openvpn*',
        '*nordvpn*',
        '*tailscaled*',
        '*mullvad*',
        '*ivpn*',
        '*protonvpn*',
        '*windscribe*',
        # Core VPN/remote-access plumbing (built-in VPN client breaks otherwise).
        'RasMan',
        'TapiSrv',
        'RemoteAccess'
    )
    LoginSafeExclusions = @(
        'csc_vpnagent',
        'CtxsDPS',
        'CWAUpdaterService',
        'WSearch'
    )
    VisualEffects     = $true

    Services = @(
        # --- Balanced (safe) services ---
        @{ Name = 'DiagTrack'; Reason = 'Microsoft Connected User Experiences and Telemetry'; Profile = 'Balanced' },
        @{ Name = 'SupportAssistAgent'; Reason = 'Dell SupportAssist agent'; Profile = 'Balanced' },
        @{ Name = 'DellTechHub'; Reason = 'Dell TechHub'; Profile = 'Balanced' },
        @{ Name = 'DellClientManagementService'; Reason = 'Dell Client Management Service'; Profile = 'Balanced' },
        @{ Name = 'Dell Digital Delivery Services'; Reason = 'Dell Digital Delivery Services'; Profile = 'Balanced' },
        @{ Name = 'DellPairService'; Reason = 'Dell Pair Service'; Profile = 'Balanced' },
        @{ Name = 'Dell SupportAssist Remediation'; Reason = 'Dell SupportAssist Remediation'; Profile = 'Balanced' },
        @{ Name = 'SystemUsageReportSvc_QUEENCREEK'; Reason = 'Intel System Usage Report (telemetry)'; Profile = 'Balanced' },
        @{ Name = 'dptftcs'; Reason = 'Intel Dynamic Tuning Technology Telemetry'; Profile = 'Balanced' },
        @{ Name = 'ESRV_SVC_QUEENCREEK'; Reason = 'Intel Energy Server Service (telemetry)'; Profile = 'Balanced' },
        @{ Name = 'XTU3SERVICE'; Reason = 'Intel XTU overclock service (not overclocking)'; Profile = 'Balanced' },
        @{ Name = 'Killer Analytics Service'; Reason = 'Killer Network Analytics'; Profile = 'Balanced' },
        @{ Name = 'Killer Provider Data Helper Service'; Reason = 'Killer Provider Data Helper'; Profile = 'Balanced' },
        @{ Name = 'TeamViewer'; Reason = 'TeamViewer always-on background service'; Profile = 'Balanced' },
        @{ Name = 'ZoomCptService'; Reason = 'Zoom VDI Sharing Service'; Profile = 'Balanced' },
        @{ Name = 'ZoomCptServiceForVDIPluginMgmt'; Reason = 'Zoom VDI Plugin Management'; Profile = 'Balanced' },
        @{ Name = 'StiSvc'; Reason = 'Windows Image Acquisition (scanner support)'; Profile = 'Balanced' },
        @{ Name = 'PCManager Service Store'; Reason = 'Microsoft PC Manager background service'; Profile = 'Balanced' },
        @{ Name = 'PhoneSvc'; Reason = 'Phone Link background service'; Profile = 'Balanced' },
        @{ Name = 'FusionService'; Reason = 'Dell Fusion background service'; Profile = 'Balanced' },
        @{ Name = 'OptionsPlusUpdaterService'; Reason = 'Logitech Options+ updater service'; Profile = 'Balanced' },
        @{ Name = 'LogiSyncStub'; Reason = 'Logitech sync helper service'; Profile = 'Balanced' },
        @{ Name = 'edgeupdate'; Reason = 'Microsoft Edge updater service'; Profile = 'Balanced' },
        @{ NamePattern = 'DropboxUpdaterInternalService*'; Reason = 'Dropbox updater internal service'; Profile = 'Balanced' },
        @{ NamePattern = 'DropboxUpdaterService*'; Reason = 'Dropbox updater service'; Profile = 'Balanced' },
        @{ NamePattern = 'GoogleUpdaterInternalService*'; Reason = 'Google updater internal service'; Profile = 'Balanced' },
        @{ NamePattern = 'GoogleUpdaterService*'; Reason = 'Google updater service'; Profile = 'Balanced' },
        @{ Name = 'InventorySvc'; Reason = 'Windows compatibility inventory service'; Profile = 'Balanced' },
        @{ Name = 'TrkWks'; Reason = 'Distributed link tracking client'; Profile = 'Balanced' },
        @{ Name = 'MapsBroker'; Reason = 'Downloaded maps manager'; Profile = 'Balanced' },
        @{ Name = 'dmwappushservice'; Reason = 'Device management WAP push routing service'; Profile = 'Balanced' },
        @{ Name = 'DusmSvc'; Reason = 'Data usage monitoring service'; Profile = 'Balanced' },
        # --- All profiles: cloud/app background services and telemetry. Entries
        #     without a Profile run in every level; the app can still start them on demand. ---
        @{ Name = 'DbxSvc'; Reason = 'Dropbox background service (starts on demand when Dropbox is launched manually)' },
        @{ Name = 'OneDrive.Sync.Service'; Reason = 'OneDrive sync service (also handled by the OneDrive topic)' },
        @{ Name = 'IntelCollectorService'; Reason = 'Intel telemetry collector' },
        @{ Name = 'IntelCstService'; Reason = 'Intel Context Sensing Technology service' },
        @{ Name = 'IntelCstSupportService'; Reason = 'Intel Context Sensing Technology support service' },
        @{ Name = 'IntelTelemetryAgent'; Reason = 'Intel telemetry agent service' },
        @{ Name = 'PresentMonSharedService'; Reason = 'Intel PresentMon shared telemetry service' },
        @{ Name = 'whesvc'; Reason = 'Windows Health and Optimized Experiences telemetry' },
        @{ Name = 'wuqisvc'; Reason = 'Microsoft Usage and Quality Insights telemetry' },
        @{ Name = 'SysMain'; Reason = 'SysMain/Superfetch preloading (on-demand after a manual start)' },
        @{ Name = 'lfsvc'; Reason = 'Geolocation service (apps can still request location on demand)' },
        @{ Name = 'NcdAutoSetup'; Reason = 'Network Connected Devices Auto-Setup' },
        @{ Name = 'PcaSvc'; Reason = 'Program Compatibility Assistant compatibility/telemetry service' },

        # --- Maximum (aggressive) services ---
        @{ Name = 'CCleaner7'; Reason = 'CCleaner realtime/background service'; Profile = 'Maximum' },
        @{ Name = 'com.docker.service'; Reason = 'Docker Desktop service (set manual when not actively using Docker)'; Profile = 'Maximum' },
        @{ Name = 'IntelGraphicsSoftwareService'; Reason = 'Intel graphics helper service'; Profile = 'Maximum' },
        @{ Name = 'WSLService'; Reason = 'WSL service (set manual if not using WSL every boot)'; Profile = 'Maximum' },
        @{ Name = 'CDPSvc'; Reason = 'Connected Devices Platform service (Phone Link/cross-device triggers)'; Profile = 'Maximum'; Risky = $true },
        @{ NamePattern = 'CDPUserSvc_*'; Reason = 'Connected Devices Platform per-user service (Phone Link/cross-device triggers)'; Profile = 'Maximum'; Risky = $true },
        @{ Name = 'ClickToRunSvc'; Reason = 'Microsoft Office Click-to-Run background service'; Profile = 'Maximum' },
        @{ Name = 'CmService'; Reason = 'Windows container manager service'; Profile = 'Maximum' },
        @{ Name = 'csc_vpnagent'; Reason = 'Cisco Secure Client VPN agent (manual unless VPN always-on is required)'; Profile = 'Maximum'; Risky = $true },
        @{ Name = 'CtxsDPS'; Reason = 'Citrix Device Posture service (manual unless always required)'; Profile = 'Maximum'; Risky = $true },
        @{ Name = 'CWAUpdaterService'; Reason = 'Citrix Workspace updater service'; Profile = 'Maximum'; Risky = $true },
        @{ Name = 'Killer Network Service'; Reason = 'Killer suite background service (driver still works)'; Profile = 'Maximum' },
        @{ NamePattern = 'cbdhsvc_*'; Reason = 'Cloud Store background service (OneDrive/Store sync helper)'; Profile = 'Maximum' },
        @{ Name = 'Spooler'; Reason = 'Print Spooler (enable only if you print)'; Profile = 'Maximum'; Risky = $true },
        @{ Name = 'WSearch'; Reason = 'Windows Search indexing service (maximum performance profile)'; Profile = 'Maximum'; Risky = $true },

        # --- Marvin700 WindowsTweaks_Services additions (Disabled) ---
        @{ Name = 'WpcMonSvc'; Reason = 'Windows PushToInstall Service (telemetry)'; Profile = 'Balanced' },
        @{ Name = 'SharedRealitySvc'; Reason = 'Shared Reality Service (telemetry)'; Profile = 'Balanced' },
        @{ Name = 'autotimesvc'; Reason = 'Auto Time Service'; Profile = 'Balanced' },
        @{ Name = 'wisvc'; Reason = 'Windows Insiders Service'; Profile = 'Balanced' },
        # Known-bad: Intel LMS (Local Management Service, part of Intel AMT/CSME
        # tooling on vPro machines). Ships listening on all interfaces historically;
        # affected by AMT vulnerabilities (CVE-2017-5689). Winutil ships a dedicated
        # "Disable Intel MM (vPro LMS)" tweak. Only exists on machines with Intel
        # AMT - absent elsewhere, so the exact-name probe simply finds nothing.
        @{ Name = 'LMS'; Reason = 'Intel Local Management Service (AMT/vPro tooling, known vulnerable - Winutil removes it)'; Profile = 'Balanced' },
        @{ Name = 'SDRSVC'; Reason = 'System Restore Service (set point)'; Profile = 'Balanced' },
        @{ Name = 'MixedRealityOpenXRSvc'; Reason = 'Mixed Reality OpenXR Service'; Profile = 'Balanced' },
        @{ Name = 'WalletService'; Reason = 'Wallet Service'; Profile = 'Balanced' },
        @{ Name = 'SmsRouter'; Reason = 'SMS Router Service'; Profile = 'Balanced' },
        @{ Name = 'MicrosoftEdgeElevationService'; Reason = 'Microsoft Edge Elevation Service'; Profile = 'Balanced' },
        @{ Name = 'RetailDemo'; Reason = 'Retail Demo Service'; Profile = 'Balanced' },
        @{ Name = 'MessagingService'; Reason = 'Messaging Service'; Profile = 'Balanced' },
        @{ Name = 'diagsvc'; Reason = 'Diagnostic Hub Service'; Profile = 'Balanced' },
        @{ Name = 'WerSvc'; Reason = 'Windows Error Reporting Service'; Profile = 'Balanced' },
        @{ Name = 'wercplsupport'; Reason = 'Windows Error Reporting Control Panel Help'; Profile = 'Balanced' },
        @{ Name = 'SEMgrSvc'; Reason = 'SEMgr Service'; Profile = 'Balanced' },
        @{ Name = 'ScDeviceEnum'; Reason = 'Scanner Device Enumeration Service'; Profile = 'Balanced' },
        @{ Name = 'TabletInputService'; Reason = 'Tablet Input Service'; Profile = 'Balanced' },
        @{ Name = 'icssvc'; Reason = 'Internet Connection Sharing Service'; Profile = 'Balanced' },
        @{ Name = 'OneSyncSvc'; Reason = 'OneSync Service'; Profile = 'Balanced' },

        # --- Marvin700 WindowsTweaks_Services additions (Manual) ---
        @{ Name = 'BITS'; Reason = 'Background Intelligent Transfer Service (on-demand)'; Profile = 'Balanced' },
        @{ Name = 'SCardSvr'; Reason = 'Smart Card Service'; Profile = 'Balanced' },
        @{ Name = 'WbioSrvc'; Reason = 'Windows Biometric Service (fingerprint/facial)'; Profile = 'Balanced' },
        @{ Name = 'WMPNetworkSvc'; Reason = 'Windows Media Player Network Sharing Service'; Profile = 'Balanced' },
        @{ Name = 'WpnService'; Reason = 'Windows Push Notification Services (WNS)'; Profile = 'Balanced' }
    )

    Tasks = @(
        # --- Balanced ---
        @{ Path = '\Microsoft\XblGameSave\'; Name = 'XblGameSaveTask'; Reason = 'Xbox game save sync'; Profile = 'Balanced' },
        @{ Path = '\Mozilla\'; NamePattern = 'Firefox Background Update*'; Reason = 'Firefox background updater'; Profile = 'Balanced' },
        @{ Path = '\Mozilla\'; NamePattern = 'Firefox Default Browser Agent*'; Reason = 'Firefox default browser agent'; Profile = 'Balanced' },
        @{ Path = '\GoogleUserPEH\'; Name = 'RunPlatformExperienceHelperOnUnlock'; Reason = 'Google platform experience helper on unlock'; Profile = 'Balanced' },
        @{ Path = '\GoogleUserPEH\'; Name = 'RunPlatformExperienceHelper_Daily'; Reason = 'Google platform experience helper daily'; Profile = 'Balanced' },
        @{ Path = '\GoogleUserPEH\'; Name = 'RunPlatformExperienceHelper_Metrics'; Reason = 'Google platform experience helper metrics'; Profile = 'Balanced' },
        @{ PathPattern = '\SoftLanding\*\'; NamePattern = 'SoftLandingCreativeManagementTask'; Reason = 'SoftLanding creative management (adware task)'; Profile = 'Balanced' },
        @{ Path = '\'; NamePattern = 'IntelSURQC-Upgrade*'; Reason = 'Intel telemetry upgrade task'; Profile = 'Balanced' },
        @{ Path = '\'; Name = 'USER_ESRV_SVC_QUEENCREEK'; Reason = 'Intel ESRV per-user task'; Profile = 'Balanced' },
        @{ Path = '\Intel\'; Name = 'Intel Telemetry 3'; Reason = 'Intel telemetry scheduled task'; Profile = 'Balanced' },
        @{ Path = '\'; Name = 'RNIdle Task'; Reason = 'Killer/Rivet Networks idle helper task'; Profile = 'Balanced' },
        @{ Path = '\'; Name = 'Dell SupportAssistAgent AutoUpdate'; Reason = 'Dell SupportAssist auto-update task'; Profile = 'Balanced' },
        @{ Path = '\'; NamePattern = 'MicrosoftEdgeUpdateTaskMachineCore*'; Reason = 'Microsoft Edge updater core task'; Profile = 'Balanced' },
        @{ Path = '\'; NamePattern = 'MicrosoftEdgeUpdateTaskMachineUA*'; Reason = 'Microsoft Edge updater task'; Profile = 'Balanced' },
        @{ Path = '\DropboxSystem\DropboxUpdater\'; NamePattern = 'DropboxUpdaterTaskSystem*'; Reason = 'Dropbox updater scheduled task'; Profile = 'Balanced' },
        @{ Path = '\GoogleSystem\GoogleUpdater\'; NamePattern = 'GoogleUpdaterTaskSystem*'; Reason = 'Google updater scheduled task'; Profile = 'Balanced' },

        # --- Maximum ---
        @{ Path = '\Piriform\'; NamePattern = 'CCleaner*'; Reason = 'CCleaner background/login/reporting task'; Profile = 'Maximum' },
        @{ Path = '\PowerToys\'; NamePattern = 'Autorun*'; Reason = 'PowerToys logon autorun task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Actions Server'; Reason = 'Office actions availability task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office ClickToRun Service Monitor'; Reason = 'Office Click-to-Run service monitor task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Automatic Updates 2.0'; Reason = 'Office background updater task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Background Push Maintenance'; Reason = 'Office background push task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Feature Updates C2R Client Logon'; Reason = 'Office Click-to-Run logon updater task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Feature Updates'; Reason = 'Office feature update task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Feature Updates Logon'; Reason = 'Office feature update task at logon'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Startup Maintenance'; Reason = 'Office startup maintenance task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Serviceability Manager'; Reason = 'Office serviceability maintenance task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Performance Monitor'; Reason = 'Office performance monitor task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Feature Updates 2.0'; Reason = 'Office feature updates 2.0 task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Office\'; Name = 'Office Telemetry Agent'; Reason = 'Office telemetry agent task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Windows\Sustainability\'; Name = 'SustainabilityTelemetry'; Reason = 'Windows sustainability telemetry task'; Profile = 'Maximum' },
        @{ Path = '\Microsoft\Windows\DirectX\'; Name = 'DirectXDatabaseUpdater'; Reason = 'DirectX database updater task'; Profile = 'Maximum' },
        @{ Path = '\Intel\'; NamePattern = '*'; Reason = 'All non-protected Intel scheduled tasks (Intel DSA* tasks are protected - required for driver updates)'; Profile = 'Maximum' },

        # --- Marvin700 WindowsTweaks_Tasks additions ---
        @{ Path = '\'; Name = 'Proxy'; Reason = 'Autochk Proxy'; Profile = 'Balanced' },
        @{ Path = '\'; Name = 'Consolidator'; Reason = 'CEIP Consolidator'; Profile = 'Balanced' },
        @{ Path = '\'; Name = 'KernelCeipTask'; Reason = 'CEIP KernelCeipTask'; Profile = 'Balanced' },
        @{ Path = '\'; Name = 'Uploader'; Reason = 'CEIP Uploader'; Profile = 'Balanced' },
        @{ Path = '\'; Name = 'UsbCeip'; Reason = 'CEIP UsbCeip'; Profile = 'Balanced' },
        @{ Path = '\Microsoft\Windows\DiskDiagnostic\'; Name = 'Microsoft-Windows-DiskDiagnosticDataCollector'; Reason = 'Disk Diagnostic'; Profile = 'Balanced' },
        @{ Path = '\Microsoft\Windows\Maps\'; NamePattern = 'MapsToastTask'; Reason = 'Maps Toast'; Profile = 'Balanced' },
        @{ Path = '\Microsoft\Windows\Maps\'; NamePattern = 'MapsUpdateTask'; Reason = 'Maps Update'; Profile = 'Balanced' },
        @{ Path = '\Microsoft\Windows\Shell\'; NamePattern = 'FamilySafetyMonitor'; Reason = 'Family Safety Monitor'; Profile = 'Balanced' },
        @{ Path = '\Microsoft\Windows\Shell\'; NamePattern = 'FamilySafetyRefreshTask'; Reason = 'Family Safety Refresh'; Profile = 'Balanced' },
        @{ Path = '\Microsoft\Windows\Shell\'; NamePattern = 'FamilySafetyUpload'; Reason = 'Family Safety Upload'; Profile = 'Balanced' },
        @{ Path = '\Microsoft\Windows\Customer Experience Improvement Program\'; Name = 'FODCleanupTask'; Reason = 'Feature-on-Demand Cleanup Task'; Profile = 'Balanced' },
        @{ Path = '\Microsoft\Windows\AppCompat\'; Name = 'ProgramDataUpdater'; Reason = 'AppCompat ProgramDataUpdater'; Profile = 'Balanced' },
        @{ Path = '\Microsoft\Windows\AppCompat\'; Name = 'StartupAppTask'; Reason = 'AppCompat StartupAppTask'; Profile = 'Balanced' }
    )

    RunAutoruns = @(
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Name = 'OneDrive'; Reason = 'OneDrive background autorun'; ExcludeWhenLoginSafe = $true },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; Name = 'Microsoft.Lists'; Reason = 'Microsoft Lists OneDrive-backed autorun' }
    )

    StartupApproved = @(
        # Run32 = the per-user toggle for 32-bit Run values, including the HKLM
        # WOW6432Node\...\Run keys (Dropbox). No elevation needed for these.
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'; Name = 'Dropbox'; Reason = 'Dropbox 32-bit Run autorun' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'; NamePattern = '*Dropbox*'; Reason = 'Dropbox updater/helper 32-bit autorun' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'BingSvc'; Reason = 'Bing startup service app entry' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Microsoft.Lists'; Reason = 'Microsoft Lists startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Teams'; Reason = 'Teams startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'kDrive'; Reason = 'kDrive startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; NamePattern = '*kDrive*'; Reason = 'kDrive startup app (name variants)' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Microsoft.YourPhone'; Reason = 'Phone Link startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Phone Link'; Reason = 'Phone Link startup app (alt name)' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'WhatsApp.Root'; Reason = 'WhatsApp startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; NamePattern = '*WhatsApp*'; Reason = 'WhatsApp startup app (name variants)' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Discord'; Reason = 'Discord startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Windscribe'; Reason = 'Windscribe startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'OneDrive'; Reason = 'OneDrive startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'CCleaner'; Reason = 'CCleaner startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Intel Graphics Software'; Reason = 'Intel Graphics startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Skype'; Reason = 'Skype startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Skype for Desktop'; Reason = 'Skype startup app (current name)' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'zoommsirepair'; Reason = 'Zoom MSI repair startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'BraveSoftware Update'; Reason = 'Brave browser updater startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Lync'; Reason = 'Lync/Skype for Business startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; Name = 'Adobe Acrobat Synchronizer'; Reason = 'Adobe Acrobat cloud sync startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; NamePattern = 'GoogleChromeAutoLaunch_*'; Reason = 'Google Chrome auto-launch startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; NamePattern = 'MicrosoftEdgeAutoLaunch_*'; Reason = 'Microsoft Edge auto-launch startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; NamePattern = '*Slack*'; Reason = 'Slack startup app' },
        @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; NamePattern = '*Zoom*'; Reason = 'Zoom startup app' }
    )

    # Packaged (AppX/MSIX) apps store their startup tasks outside the Run key.
    # Task IDs are often GUIDs and CHANGE with app updates, so entries match the
    # package family and the disable script resolves the current TaskId from the
    # installed package manifest. State 1 = DisabledByUser (the app cannot re-enable
    # it silently; the user can still turn it on in Settings > Startup apps).
    AppModelStartup = @(
        @{ PackageFamilyPattern = '5319275A.WhatsAppDesktop_*'; Name = 'State'; DisableValue = 1; Reason = 'WhatsApp startup task' },
        @{ PackageFamilyPattern = 'MSTeams_*'; Name = 'State'; DisableValue = 1; Reason = 'New Teams startup task' },
        @{ PackageFamilyPattern = 'MicrosoftTeams_*'; Name = 'State'; DisableValue = 1; Reason = 'Classic Teams startup task' },
        @{ PackageFamilyPattern = 'Microsoft.YourPhone_*'; Name = 'State'; DisableValue = 1; Reason = 'Phone Link startup task' },
        @{ PackageFamilyPattern = 'MicrosoftWindows.CrossDevice_*'; Name = 'State'; DisableValue = 1; Reason = 'Mobile devices cross-device startup task' },
        @{ PackageFamilyPattern = 'com.tinyspeck.slackdesktop_*'; Name = 'State'; DisableValue = 1; Reason = 'Slack startup task' },
        @{ PackageFamilyPattern = 'DropboxInc.Dropbox_*'; Name = 'State'; DisableValue = 1; Reason = 'Dropbox packaged startup task' },
        @{ PackageFamilyPattern = 'Infomaniak.kDrive*'; Name = 'State'; DisableValue = 1; Reason = 'kDrive packaged startup task' },
        @{ PackageFamilyPattern = 'Microsoft.OneDriveSync_*'; Name = 'State'; DisableValue = 1; Reason = 'OneDrive packaged startup task' },
        @{ PackageFamilyPattern = 'Microsoft.OneDrive.Photos_*'; Name = 'State'; DisableValue = 1; Reason = 'OneDrive Photos startup task' },
        @{ PackageFamilyPattern = 'Microsoft.Windows.Photos_*'; Name = 'State'; DisableValue = 1; Reason = 'Photos startup task' },
        @{ PackageFamilyPattern = 'Microsoft.WindowsTerminal_*'; Name = 'State'; DisableValue = 1; Reason = 'Windows Terminal startup task' },
        @{ PackageFamilyPattern = 'AppUp.IntelArcSoftware_*'; Name = 'State'; DisableValue = 1; Reason = 'Intel Graphics tray startup task (protected: WpnUserService dependency — disabling causes kDrive tray-icon hang)' },
        @{ PackageFamilyPattern = 'AppUp.IntelGraphicsExperience_*'; Name = 'State'; DisableValue = 1; Reason = 'Intel Graphics tray startup task (older package)' },
        @{ PackageFamilyPattern = 'Microsoft.M365Companions_*'; Name = 'State'; DisableValue = 1; Reason = 'Microsoft 365 companion startup tasks' },
        @{ PackageFamilyPattern = 'Microsoft.CommandPalette_*'; Name = 'State'; DisableValue = 1; Reason = 'Command Palette startup task' },
        @{ PackageFamilyPattern = 'SpotifyAB.SpotifyMusic_*'; Name = 'State'; DisableValue = 1; Reason = 'Spotify startup task' },
        @{ PackageFamilyPattern = 'Microsoft.SkypeApp_*'; Name = 'State'; DisableValue = 1; Reason = 'Skype startup task' },
        @{ PackageFamilyPattern = 'Microsoft.GamingApp_*'; Name = 'State'; DisableValue = 1; Reason = 'Xbox app startup task' },
        @{ PackageFamilyPattern = 'Microsoft.PowerAutomateDesktop_*'; Name = 'State'; DisableValue = 1; Reason = 'Power Automate Desktop startup task' },
        @{ PackageFamilyPattern = 'Microsoft.Todos_*'; Name = 'State'; DisableValue = 1; Reason = 'Microsoft To Do startup task' }
    )

    # Scheduled tasks sometimes use versioned/GUID names. Match the executable
    # path instead so new updater task names are caught after an app update.
    TaskActionPatterns = @(
        @{ Pattern = '\Dropbox\'; Reason = 'Dropbox background/updater task' },
        @{ Pattern = '\kDrive\'; Reason = 'kDrive background task' },
        @{ Pattern = '\WhatsApp\'; Reason = 'WhatsApp background/updater task' },
        @{ Pattern = '\Microsoft OneDrive\'; Reason = 'OneDrive background/updater task' },
        @{ Pattern = '\Slack\'; Reason = 'Slack background/updater task' },
        @{ Pattern = '\Microsoft\Teams\'; Reason = 'Teams background/updater task' },
        @{ Pattern = '\Discord\'; Reason = 'Discord background/updater task' },
        @{ Pattern = '\Google\Chrome\Application\'; Reason = 'Chrome background/updater task' },
        @{ Pattern = '\Microsoft\Edge\Application\'; Reason = 'Edge background/updater task' }
    )

    ProcessStops = @(
        @{ Name = 'Discord'; Reason = 'Discord user app' },
        @{ Name = 'slack'; Reason = 'Slack user app' },
        @{ Name = 'ms-teams'; Reason = 'Microsoft Teams user app' },
        @{ Name = 'Teams'; Reason = 'Classic Teams process name variant' },
        @{ Name = 'Docker Desktop'; Reason = 'Docker Desktop GUI process' },
        @{ Name = 'Dropbox'; Reason = 'Dropbox desktop process' },
        @{ Name = 'OneDrive'; Reason = 'OneDrive desktop process' },
        @{ Name = 'OneDrive.Sync.Service'; Reason = 'OneDrive sync service process' },
        @{ Name = 'PhoneExperienceHost'; Reason = 'Phone Link app process' },
        @{ Name = 'CrossDeviceService'; Reason = 'Cross-device background process' },
        @{ Name = 'CrossDeviceResume'; Reason = 'Cross-device resume process' },
        @{ Name = 'WhatsApp'; Reason = 'WhatsApp desktop process' },
        @{ Name = 'kDrive'; Reason = 'kDrive desktop process' },
        @{ Name = 'IGCCTray'; Reason = 'Intel Graphics tray process' },
        @{ Name = 'Microsoft.Lists'; Reason = 'Microsoft Lists sync process' }
    )
}
