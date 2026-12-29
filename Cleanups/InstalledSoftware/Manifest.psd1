# Installed-software cleanup manifest - Marvin700/Raphire/LeDragoX bloatware lists.
@{
    Project           = 'WindowsCleanupSuite'
    Cleanup           = 'InstalledSoftware'
    Description       = 'Removes commonly unwanted third-party software: Win32 apps via their uninstaller (Discord, Signal, ...), and Windows 10+ UWP apps via Remove-AppxPackage/Remove-AppxProvisionedPackage.'
    ProtectedPatterns = @(
        # Win32 apps: protected patterns match BOTH DISPLAY NAME (uninstaller journal)
        # AND PACKAGE NAME so Dell Command Update and Intel DSA are never removed
        # even if they somehow get into Win32Apps removals.
        '*DSA*',
        '*Driver*Support*',
        # Dell Command Update / Dell Update (driver/firmware upgrades - not bloat).
        '*DellCommandUpdate*',
        '*Dell*CommandUpdate*',
        '*Dell Update*'
    )

    # Win32 apps: removed via their UninstallString from the Uninstall registry keys.
    Win32Apps = @(
        # User request: keep these - not flagged as bloatware (Discord, Signal, Telegram, Wavebox, PowerToys, TeamViewer, Dropbox, MS Teams).
        @{ Name = 'Discord';                     Publisher = 'Discord Inc';                     Reason = 'Discord voice/chat client';   Kept = $true },
        # Any Signal install regardless of version suffix survives as Kept
        # (Pattern-only:matched via -like, no uninstaller pipeline in this catalog).
        @{ NamePattern = 'Signal*';    Reason = 'Signal secure messenger'; Kept = $true },
        @{ Name = 'Telegram Desktop';            Publisher = 'Telegram FZ-LLC';                 Reason = 'Telegram messenger';           Kept = $true },
        @{ Name = 'Wavebox';                     Publisher = 'The Wavebox Authors';             Reason = 'Wavebox web-apps browser';     Kept = $true },
        @{ Name = 'PowerToys (Preview) x64';     Publisher = 'Microsoft Corporation';           Reason = 'PowerToys utilities';           Kept = $true },
        @{ Name = 'TeamViewer';                  Publisher = 'TeamViewer';                      Reason = 'TeamViewer remote desktop';    Kept = $true },
        @{ Name = 'Dropbox';                     Publisher = 'Dropbox, Inc.';                   Reason = 'Dropbox cloud storage client'; Kept = $true },
        @{ Name = 'Webex VDI Plugin Installer Engine'; Publisher = 'Cisco Systems, Inc';      Reason = 'Cisco Webex VDI plugin';      Kept = $true }
    )

    # UWP apps: removed via Get-AppxPackage -AllUsers + Remove-AppxProvisionedPackage -Online -AllUsers.
    # Lists based on Marvin700 Remove-BloatwareAppsList.ps1, Raphire Win11Debloat, LeDragoX Win-Debloat-Tools.
    # NOTE: 'MSTeams' and 'M*S*Teams' both listed - 'M*S*Teams' catches the classic
    # per-machine Teams package; 'MSTeams' the new personal Teams client. If your
    # org uses Teams and you want it kept, mark the entry Kept = $true.
    UwpApps = @(
        # User request: kept - not flagged (Microsoft Teams / MSTeams). 'M*S*Teams'
        # also matches the new 'MSTeams' personal client package, so one entry
        # covers both; the second entry documents that explicitly.
        @{ NamePattern = 'M*S*Teams';                                 Reason = 'Microsoft Teams (24H2+ and MSTeams personal client)'; Kept = $true },
        @{ NamePattern = 'MSTeams';                                   Reason = 'Microsoft Teams personal client (kept by user request)'; Kept = $true },
        # --- Marvin700 Remove-BloatwareAppsList.ps1 - Microsoft Apps ---
        @{ NamePattern = 'Microsoft.3DBuilder';                       Reason = '3D Builder' },
        @{ NamePattern = 'Microsoft.549981C3F5F10';                   Reason = 'Cortana' },
        @{ NamePattern = 'Microsoft.Appconnector';                    Reason = 'AppConnector' },
        @{ NamePattern = 'Microsoft.BingFinance';                     Reason = 'Bing Finance' },
        @{ NamePattern = 'Microsoft.BingFoodAndDrink';               Reason = 'Bing Food And Drink' },
        @{ NamePattern = 'Microsoft.BingHealthAndFitness';          Reason = 'Bing Health And Fitness' },
        @{ NamePattern = 'Microsoft.BingNews';                        Reason = 'Bing News' },
        @{ NamePattern = 'Microsoft.BingSports';                     Reason = 'Bing Sports' },
        @{ NamePattern = 'Microsoft.BingTranslator';                  Reason = 'Bing Translator' },
        @{ NamePattern = 'Microsoft.BingTravel';                     Reason = 'Bing Travel' },
        @{ NamePattern = 'Microsoft.BingWeather';                    Reason = 'Bing Weather' },
        @{ NamePattern = 'Microsoft.CommsPhone';                      Reason = 'Messaging app' },
        @{ NamePattern = 'Microsoft.ConnectivityStore';              Reason = 'Connectivity Store' },
        @{ NamePattern = 'MSTeams';                                  Reason = 'Microsoft Teams (personal, new client)' },
        @{ NamePattern = 'Microsoft.Copilot';                         Reason = 'Microsoft Copilot (UWP)' },
        @{ NamePattern = 'Microsoft.News';                           Reason = 'Microsoft News (Feed)' },
        @{ NamePattern = 'Microsoft.GetHelp';                         Reason = 'GetHelp' },
        @{ NamePattern = 'Microsoft.Getstarted';                      Reason = 'GetStarted (Microsoft 365 setup)' },
        @{ NamePattern = 'Microsoft.Messaging';                       Reason = 'Messaging' },
        @{ NamePattern = 'Microsoft.Microsoft3DViewer';                Reason = '3D Viewer' },
        @{ NamePattern = 'Microsoft.MicrosoftOfficeHub';              Reason = 'Office Hub' },
        @{ NamePattern = 'Microsoft.MicrosoftPowerBIForWindows';      Reason = 'Power BI for Windows' },
        @{ NamePattern = 'Microsoft.MicrosoftSolitaireCollection';    Reason = 'Microsoft Solitaire Collection' },
        @{ NamePattern = 'Microsoft.MixedReality.Portal';             Reason = 'Mixed Reality Portal' },
        @{ NamePattern = 'Microsoft.NetworkSpeedTest';                Reason = 'Network Speed Test' },
        @{ NamePattern = 'Microsoft.Office.OneNote';                  Reason = 'OneNote' },
        @{ NamePattern = 'Microsoft.Office.Sway';                     Reason = 'Sway' },
        @{ NamePattern = 'Microsoft.OneConnect';                     Reason = 'OneConnect' },
        @{ NamePattern = 'Microsoft.MSPaint';                         Reason = 'Paint 3D' },
        @{ NamePattern = 'Microsoft.People';                          Reason = 'People' },
        @{ NamePattern = 'Microsoft.PowerAutomateDesktop';           Reason = 'Power Automate' },
        @{ NamePattern = 'Microsoft.Print3D';                         Reason = 'Print 3D' },
        @{ NamePattern = 'Microsoft.SkypeApp';                        Reason = 'Skype (use Discord)' },
        @{ NamePattern = 'Microsoft.Todos';                           Reason = 'Microsoft To Do' },
        @{ NamePattern = 'Microsoft.MicrosoftStickyNotes';           Reason = 'Sticky Notes' },
        @{ NamePattern = 'Microsoft.Wallet';                         Reason = 'Wallet' },
        @{ NamePattern = 'Microsoft.Whiteboard';                      Reason = 'Microsoft Whiteboard' },
        @{ NamePattern = 'Microsoft.WindowsAlarms';                   Reason = 'Alarms' },
        @{ NamePattern = 'Microsoft.windowscommunicationsapps';       Reason = 'Mail & Calendar' },
        @{ NamePattern = 'Microsoft.WindowsFeedbackHub';              Reason = 'Feedback Hub' },
        @{ NamePattern = 'Microsoft.WindowsMaps';                    Reason = 'Maps' },
        @{ NamePattern = 'Microsoft.WindowsPhone';                    Reason = 'Phone' },
        @{ NamePattern = 'Microsoft.WindowsReadingList';              Reason = 'Reading List' },
        @{ NamePattern = 'Microsoft.WindowsSoundRecorder';            Reason = 'Windows Sound Recorder' },
        @{ NamePattern = 'Microsoft.XboxApp';                          Reason = 'Xbox Console Companion' },
        @{ NamePattern = 'Microsoft.YourPhone';                        Reason = 'Your Phone' },
        @{ NamePattern = 'Microsoft.ZuneMusic';                       Reason = 'Groove Music' },
        @{ NamePattern = 'Microsoft.ZuneVideo';                       Reason = 'Movies & TV' },
        @{ NamePattern = 'MicrosoftWindows.Client.CoPilot';           Reason = 'Copilot dependency' },
        @{ NamePattern = 'Microsoft.Advertising.Xaml';                Reason = 'Advertising Xaml (dependency)' },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - Windows 11 apps ---
        @{ NamePattern = 'Clipchamp.Clipchamp';                       Reason = 'Clipchamp (video editor)' },
        @{ NamePattern = 'Microsoft.OutlookForWindows';                Reason = 'Microsoft Outlook' },

        @{ NamePattern = 'MicrosoftWindows.Client.WebExperience';     Reason = 'Taskbar Widgets' },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - ThirdPartyApps ---
        @{ NamePattern = '*ACGMediaPlayer*';                          Reason = 'ACG Media Player' },
        @{ NamePattern = '*ActiproSoftwareLLC*';                     Reason = 'Actipro Software controls' },
        @{ NamePattern = '*AdobePhotoshopExpress*';                  Reason = 'Adobe Photoshop Express' },
        @{ NamePattern = 'Amazon.com.Amazon';                        Reason = 'Amazon Shop' },
        @{ NamePattern = '*Asphalt8Airborne*';                        Reason = 'Asphalt 8 Airborne' },
        @{ NamePattern = '*AutodeskSketchBook*';                     Reason = 'Autodesk SketchBook' },
        @{ NamePattern = '*BubbleWitch3Saga*';                       Reason = 'Bubble Witch 3 Saga' },
        @{ NamePattern = '*CaesarsSlotsFreeCasino*';                  Reason = 'Caesars Slots' },
        @{ NamePattern = '*CandyCrush*';                              Reason = 'Candy Crush' },
        @{ NamePattern = '*COOKINGFEVER*';                           Reason = 'Cooking Fever' },
        @{ NamePattern = '*CyberLinkMediaSuiteEssentials*';         Reason = 'CyberLink suite' },
        @{ NamePattern = '*DisneyMagicKingdoms*';                    Reason = 'Disney Magic Kingdoms' },
        # Dolby Access (gaming/headphone app) only - a bare '*Dolby*' would also
        # match Dolby DAX API Service / Dolby Digital Plus driver components and
        # break laptop audio.
        @{ NamePattern = '*DolbyAccess*';                             Reason = 'Dolby Access app' },
        @{ NamePattern = '*DrawboardPDF*';                          Reason = 'Drawboard PDF' },
        @{ NamePattern = '*Duolingo-LearnLanguagesforFree*';         Reason = 'Duolingo' },
        @{ NamePattern = '*EclipseManager*';                         Reason = 'Eclipse Manager' },
        @{ NamePattern = '*FarmVille2CountryEscape*';                Reason = 'FarmVille 2' },
        @{ NamePattern = '*FitbitCoach*';                            Reason = 'Fitbit Coach' },
        @{ NamePattern = '*Flipboard*';                              Reason = 'Flipboard' },
        @{ NamePattern = '*HiddenCity*';                             Reason = 'Hidden City' },
        @{ NamePattern = '*Keeper*';                                 Reason = 'Keeper' },
        @{ NamePattern = '*LinkedInforWindows*';                      Reason = 'LinkedIn' },
        @{ NamePattern = '*MarchofEmpires*';                         Reason = 'March of Empires' },
        @{ NamePattern = '*NYTCrossword*';                           Reason = 'NYT Crossword' },
        @{ NamePattern = '*OneCalendar*';                            Reason = 'One Calendar' },
        @{ NamePattern = '*PandoraMediaInc*';                        Reason = 'Pandora' },
        @{ NamePattern = '*PhototasticCollage*';                     Reason = 'Phototastic Collage' },
        @{ NamePattern = '*PicsArt-PhotoStudio*';                    Reason = 'PicsArt' },
        @{ NamePattern = '*PolarrPhotoEditorAcademicEdition*';      Reason = 'Polarr Photo Editor' },
        @{ NamePattern = '*RoyalRevolt*';                            Reason = 'Royal Revolt' },
        @{ NamePattern = '*Shazam*';                                 Reason = 'Shazam' },
        @{ NamePattern = '*Sidia.LiveWallpaper*';                    Reason = 'Sidia Live Wallpaper' },
        @{ NamePattern = '*Speed Test*';                             Reason = 'Speed Test' },
        @{ NamePattern = '*Sway*';                                   Reason = 'Sway (Web/IM)' },
        @{ NamePattern = '*WinZipUniversal*';                        Reason = 'WinZip Universal' },
        @{ NamePattern = '*Wunderlist*';                            Reason = 'Wunderlist' },
        @{ NamePattern = '*XING*';                                   Reason = 'XING' },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - ManufacturerApps (Dell/Samsung) ---
        # Dell Command Update / Dell Update / SupportAssist OS Recovery are NOT
        # listed: they deliver BIOS/driver/firmware updates and must stay.
        @{ NamePattern = 'DB6EA5DB.MediaSuiteEssentialsforDell';    Reason = 'Dell MediaSuite Essentials' },
        @{ NamePattern = 'DB6EA5DB.PowerDirectorforDell';            Reason = 'Dell PowerDirector' },
        @{ NamePattern = 'DB6EA5DB.Power2GoforDell';                Reason = 'Dell Power2Go' },
        @{ NamePattern = 'DB6EA5DB.PowerMediaPlayerforDell';        Reason = 'Dell PowerMediaPlayer' },
        @{ NamePattern = 'DellInc.DellCustomerConnect';              Reason = 'Dell Customer Connect' },
        @{ NamePattern = 'DellInc.DellDigitalDelivery';             Reason = 'Dell Digital Delivery' },
        @{ NamePattern = 'DellInc.DellHelpSupport';                  Reason = 'Dell Help Support' },
        @{ NamePattern = 'DellInc.DellProductRegistration';          Reason = 'Dell Product Registration' },
        @{ NamePattern = 'DellInc.MyDell';                           Reason = 'My Dell' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.NewVoiceNote';    Reason = 'Samsung New Voice Note' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.StudioPlus';      Reason = 'Samsung Studio Plus' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungWelcome';  Reason = 'Samsung Welcome' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungUpdate';   Reason = 'Samsung Update' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungSecurity1.2'; Reason = 'Samsung Security' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungQuickSearch'; Reason = 'Samsung Quick Search' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungPCCleaner'; Reason = 'Samsung PC Cleaner' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungCloudBluetoothSync'; Reason = 'Samsung Cloud Bluetooth Sync' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.PCGallery';      Reason = 'Samsung PC Gallery' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.OnlineSupportSService'; Reason = 'Samsung Online Support S Service' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCoLtd.SamsungFlux';      Reason = 'Samsung Flux' },
        @{ NamePattern = 'SAMSUNGELECTRONICSCoLtd.SamsungNotes';     Reason = 'Samsung Notes' },
        @{ NamePattern = '4AE8B7C2.BOOKING.COMPARTNERAPPSAMSUNGEDITION'; Reason = 'Booking.com partner app' },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - SocialMediaApps ---
        @{ NamePattern = 'BytedancePte.Ltd.TikTok';                  Reason = 'TikTok' },
        @{ NamePattern = 'FACEBOOK.317180B0BB486';                   Reason = 'Messenger' },
        @{ NamePattern = 'FACEBOOK.FACEBOOK';                        Reason = 'Facebook' },
        @{ NamePattern = 'Facebook.Instagram*';                      Reason = 'Instagram' },
        @{ NamePattern = '*Twitter*';                                Reason = 'Twitter' },
        @{ NamePattern = '*Viber*';                                  Reason = 'Viber' },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - StreamingServicesApps ---
        @{ NamePattern = 'AmazonVideo.PrimeVideo';                   Reason = 'Amazon Prime Video' },
        @{ NamePattern = '*Hulu*';                                   Reason = 'Hulu' },
        @{ NamePattern = '*iHeartRadio*';                            Reason = 'iHeartRadio' },
        @{ NamePattern = '*Netflix*';                                Reason = 'Netflix' },
        @{ NamePattern = '*Plex*';                                  Reason = 'Plex' },
        @{ NamePattern = '*SlingTV*';                               Reason = 'Sling TV' },
        @{ NamePattern = 'SpotifyAB.SpotifyMusic';                  Reason = 'Spotify' },
        @{ NamePattern = '*TuneInRadio*';                           Reason = 'TuneIn Radio' }
    )
}

