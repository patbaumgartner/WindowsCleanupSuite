# Installed-software cleanup manifest - Marvin700/Raphire/LeDragoX bloatware lists.
@{
    Project           = 'WindowsCleanupSuite'
    Cleanup           = 'InstalledSoftware'
    Description       = 'Removes commonly unwanted preinstalled and promotional Store apps. Levels 1 and 2 only remove promotional and discontinued apps; level 3 and up also remove inbox and OEM apps such as Mail, Media Player and Phone Link.'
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
    #
    # Level = lowest menu level that removes the app (1 when missing):
    #   1  promotional, discontinued or advertising apps nobody misses
    #   3  apps many people do use (music, mail, notes, social media, OEM tools)
    # A Kept entry always wins, also when another pattern matches the same package.
    UwpApps = @(
        @{ NamePattern = 'MSTeams*';                                  Reason = 'Microsoft Teams'; Kept = $true },
        @{ NamePattern = 'MicrosoftTeams*';                           Reason = 'Microsoft Teams (Windows 11 chat client)'; Kept = $true },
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
        @{ NamePattern = 'Microsoft.BingWeather';                    Reason = 'Bing Weather'; Level = 3 },
        @{ NamePattern = 'Microsoft.CommsPhone';                      Reason = 'Phone dialer companion' },
        @{ NamePattern = 'Microsoft.ConnectivityStore';              Reason = 'Connectivity Store' },
        @{ NamePattern = 'Microsoft.Copilot';                         Reason = 'Microsoft Copilot (UWP)' },
        @{ NamePattern = 'Microsoft.News';                           Reason = 'Microsoft News (Feed)' },
        @{ NamePattern = 'Microsoft.GetHelp';                         Reason = 'GetHelp' },
        @{ NamePattern = 'Microsoft.Getstarted';                      Reason = 'Tips' },
        @{ NamePattern = 'Microsoft.Messaging';                       Reason = 'Messaging' },
        @{ NamePattern = 'Microsoft.Microsoft3DViewer';                Reason = '3D Viewer' },
        @{ NamePattern = 'Microsoft.MicrosoftOfficeHub';              Reason = 'Office Hub'; Level = 3 },
        @{ NamePattern = 'Microsoft.MicrosoftPowerBIForWindows';      Reason = 'Power BI for Windows'; Level = 3 },
        @{ NamePattern = 'Microsoft.MicrosoftSolitaireCollection';    Reason = 'Microsoft Solitaire Collection' },
        @{ NamePattern = 'Microsoft.MixedReality.Portal';             Reason = 'Mixed Reality Portal' },
        @{ NamePattern = 'Microsoft.NetworkSpeedTest';                Reason = 'Network Speed Test' },
        @{ NamePattern = 'Microsoft.Office.OneNote';                  Reason = 'OneNote'; Level = 3 },
        @{ NamePattern = 'Microsoft.Office.Sway';                     Reason = 'Sway' },
        @{ NamePattern = 'Microsoft.OneConnect';                     Reason = 'OneConnect' },
        @{ NamePattern = 'Microsoft.MSPaint';                         Reason = 'Paint 3D' },
        @{ NamePattern = 'Microsoft.People';                          Reason = 'People'; Level = 3 },
        @{ NamePattern = 'Microsoft.PowerAutomateDesktop';           Reason = 'Power Automate'; Level = 3 },
        @{ NamePattern = 'Microsoft.Print3D';                         Reason = 'Print 3D' },
        @{ NamePattern = 'Microsoft.SkypeApp';                        Reason = 'Skype (retired)' },
        @{ NamePattern = 'Microsoft.Todos';                           Reason = 'Microsoft To Do'; Level = 3 },
        @{ NamePattern = 'Microsoft.MicrosoftStickyNotes';           Reason = 'Sticky Notes'; Level = 3 },
        @{ NamePattern = 'Microsoft.Wallet';                         Reason = 'Wallet' },
        @{ NamePattern = 'Microsoft.Whiteboard';                      Reason = 'Microsoft Whiteboard'; Level = 3 },
        @{ NamePattern = 'Microsoft.WindowsAlarms';                   Reason = 'Alarms'; Level = 3 },
        @{ NamePattern = 'Microsoft.windowscommunicationsapps';       Reason = 'Mail & Calendar'; Level = 3 },
        @{ NamePattern = 'Microsoft.WindowsFeedbackHub';              Reason = 'Feedback Hub' },
        @{ NamePattern = 'Microsoft.WindowsMaps';                    Reason = 'Maps'; Level = 3 },
        @{ NamePattern = 'Microsoft.WindowsPhone';                    Reason = 'Phone' },
        @{ NamePattern = 'Microsoft.WindowsReadingList';              Reason = 'Reading List' },
        @{ NamePattern = 'Microsoft.WindowsSoundRecorder';            Reason = 'Sound Recorder'; Level = 3 },
        @{ NamePattern = 'Microsoft.XboxApp';                          Reason = 'Xbox Console Companion'; Level = 3 },
        @{ NamePattern = 'Microsoft.YourPhone';                        Reason = 'Phone Link'; Level = 3 },
        @{ NamePattern = 'Microsoft.ZuneMusic';                       Reason = 'Media Player (formerly Groove Music)'; Level = 3 },
        @{ NamePattern = 'Microsoft.ZuneVideo';                       Reason = 'Movies & TV'; Level = 3 },
        @{ NamePattern = 'MicrosoftWindows.Client.CoPilot';           Reason = 'Copilot' },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - Windows 11 apps ---
        @{ NamePattern = 'Clipchamp.Clipchamp';                       Reason = 'Clipchamp (video editor)'; Level = 3 },
        @{ NamePattern = 'Microsoft.OutlookForWindows';                Reason = 'Outlook (new)'; Level = 3 },

        @{ NamePattern = 'MicrosoftWindows.Client.WebExperience';     Reason = 'Taskbar Widgets' },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - ThirdPartyApps ---
        @{ NamePattern = '*ACGMediaPlayer*';                          Reason = 'ACG Media Player' },
        @{ NamePattern = '*ActiproSoftwareLLC*';                     Reason = 'Actipro Software controls'; Level = 3 },
        @{ NamePattern = '*AdobePhotoshopExpress*';                  Reason = 'Adobe Photoshop Express'; Level = 3 },
        @{ NamePattern = 'Amazon.com.Amazon';                        Reason = 'Amazon Shop'; Level = 3 },
        @{ NamePattern = '*Asphalt8Airborne*';                        Reason = 'Asphalt 8 Airborne' },
        @{ NamePattern = '*AutodeskSketchBook*';                     Reason = 'Autodesk SketchBook'; Level = 3 },
        @{ NamePattern = '*BubbleWitch3Saga*';                       Reason = 'Bubble Witch 3 Saga' },
        @{ NamePattern = '*CaesarsSlotsFreeCasino*';                  Reason = 'Caesars Slots' },
        @{ NamePattern = '*CandyCrush*';                              Reason = 'Candy Crush' },
        @{ NamePattern = '*COOKINGFEVER*';                           Reason = 'Cooking Fever' },
        @{ NamePattern = '*CyberLinkMediaSuiteEssentials*';         Reason = 'CyberLink suite' },
        @{ NamePattern = '*DisneyMagicKingdoms*';                    Reason = 'Disney Magic Kingdoms' },
        # Dolby Access (gaming/headphone app) only - a bare '*Dolby*' would also
        # match Dolby DAX API Service / Dolby Digital Plus driver components and
        # break laptop audio.
        @{ NamePattern = '*DolbyAccess*';                             Reason = 'Dolby Access app'; Level = 3 },
        @{ NamePattern = '*DrawboardPDF*';                          Reason = 'Drawboard PDF'; Level = 3 },
        @{ NamePattern = '*Duolingo-LearnLanguagesforFree*';         Reason = 'Duolingo'; Level = 3 },
        @{ NamePattern = '*EclipseManager*';                         Reason = 'Eclipse Manager' },
        @{ NamePattern = '*FarmVille2CountryEscape*';                Reason = 'FarmVille 2' },
        @{ NamePattern = '*FitbitCoach*';                            Reason = 'Fitbit Coach' },
        @{ NamePattern = '*Flipboard*';                              Reason = 'Flipboard'; Level = 3 },
        @{ NamePattern = '*HiddenCity*';                             Reason = 'Hidden City' },
        @{ NamePattern = '*LinkedInforWindows*';                      Reason = 'LinkedIn'; Level = 3 },
        @{ NamePattern = '*MarchofEmpires*';                         Reason = 'March of Empires' },
        @{ NamePattern = '*NYTCrossword*';                           Reason = 'NYT Crossword'; Level = 3 },
        @{ NamePattern = '*OneCalendar*';                            Reason = 'One Calendar'; Level = 3 },
        @{ NamePattern = '*PandoraMediaInc*';                        Reason = 'Pandora'; Level = 3 },
        @{ NamePattern = '*PhototasticCollage*';                     Reason = 'Phototastic Collage' },
        @{ NamePattern = '*PicsArt-PhotoStudio*';                    Reason = 'PicsArt'; Level = 3 },
        @{ NamePattern = '*PolarrPhotoEditorAcademicEdition*';      Reason = 'Polarr Photo Editor'; Level = 3 },
        @{ NamePattern = '*RoyalRevolt*';                            Reason = 'Royal Revolt' },
        @{ NamePattern = '*Shazam*';                                 Reason = 'Shazam'; Level = 3 },
        @{ NamePattern = '*Sidia.LiveWallpaper*';                    Reason = 'Sidia Live Wallpaper' },
        @{ NamePattern = '*Speed Test*';                             Reason = 'Speed Test' },
        @{ NamePattern = '*WinZipUniversal*';                        Reason = 'WinZip Universal'; Level = 3 },
        @{ NamePattern = '*Wunderlist*';                            Reason = 'Wunderlist' },
        @{ NamePattern = 'XINGAG.XING';                                   Reason = 'XING'; Level = 3 },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - ManufacturerApps (Dell/Samsung) ---
        # Dell Command Update / Dell Update / SupportAssist OS Recovery are NOT
        # listed: they deliver BIOS/driver/firmware updates and must stay.
        @{ NamePattern = 'DB6EA5DB.MediaSuiteEssentialsforDell';    Reason = 'Dell MediaSuite Essentials'; Level = 3 },
        @{ NamePattern = 'DB6EA5DB.PowerDirectorforDell';            Reason = 'Dell PowerDirector'; Level = 3 },
        @{ NamePattern = 'DB6EA5DB.Power2GoforDell';                Reason = 'Dell Power2Go'; Level = 3 },
        @{ NamePattern = 'DB6EA5DB.PowerMediaPlayerforDell';        Reason = 'Dell PowerMediaPlayer'; Level = 3 },
        @{ NamePattern = 'DellInc.DellCustomerConnect';              Reason = 'Dell Customer Connect'; Level = 3 },
        @{ NamePattern = 'DellInc.DellDigitalDelivery';             Reason = 'Dell Digital Delivery'; Level = 3 },
        @{ NamePattern = 'DellInc.DellHelpSupport';                  Reason = 'Dell Help Support'; Level = 3 },
        @{ NamePattern = 'DellInc.DellProductRegistration';          Reason = 'Dell Product Registration'; Level = 3 },
        @{ NamePattern = 'DellInc.MyDell';                           Reason = 'My Dell'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.NewVoiceNote';    Reason = 'Samsung New Voice Note'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.StudioPlus';      Reason = 'Samsung Studio Plus'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungWelcome';  Reason = 'Samsung Welcome'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungUpdate';   Reason = 'Samsung Update'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungSecurity1.2'; Reason = 'Samsung Security'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungQuickSearch'; Reason = 'Samsung Quick Search'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungPCCleaner'; Reason = 'Samsung PC Cleaner'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.SamsungCloudBluetoothSync'; Reason = 'Samsung Cloud Bluetooth Sync'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.PCGallery';      Reason = 'Samsung PC Gallery'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCO.LTD.OnlineSupportSService'; Reason = 'Samsung Online Support S Service'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCoLtd.SamsungFlux';      Reason = 'Samsung Flux'; Level = 3 },
        @{ NamePattern = 'SAMSUNGELECTRONICSCoLtd.SamsungNotes';     Reason = 'Samsung Notes'; Level = 3 },
        @{ NamePattern = '4AE8B7C2.BOOKING.COMPARTNERAPPSAMSUNGEDITION'; Reason = 'Booking.com partner app' },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - SocialMediaApps ---
        @{ NamePattern = 'BytedancePte.Ltd.TikTok';                  Reason = 'TikTok'; Level = 3 },
        @{ NamePattern = 'FACEBOOK.317180B0BB486';                   Reason = 'Messenger'; Level = 3 },
        @{ NamePattern = 'FACEBOOK.FACEBOOK';                        Reason = 'Facebook'; Level = 3 },
        @{ NamePattern = 'Facebook.Instagram*';                      Reason = 'Instagram'; Level = 3 },
        @{ NamePattern = '*Twitter*';                                Reason = 'Twitter'; Level = 3 },
        @{ NamePattern = '*Viber*';                                  Reason = 'Viber'; Level = 3 },

        # --- Marvin700 Remove-BloatwareAppsList.ps1 - StreamingServicesApps ---
        @{ NamePattern = 'AmazonVideo.PrimeVideo';                   Reason = 'Amazon Prime Video'; Level = 3 },
        @{ NamePattern = '*Hulu*';                                   Reason = 'Hulu'; Level = 3 },
        @{ NamePattern = '*iHeartRadio*';                            Reason = 'iHeartRadio'; Level = 3 },
        @{ NamePattern = '*Netflix*';                                Reason = 'Netflix'; Level = 3 },
        @{ NamePattern = '*.Plex*';                                 Reason = 'Plex'; Level = 3 },
        @{ NamePattern = '*SlingTV*';                               Reason = 'Sling TV'; Level = 3 },
        @{ NamePattern = 'SpotifyAB.SpotifyMusic';                  Reason = 'Spotify'; Level = 3 },
        # --- Newer Windows 11 inbox apps ---
        @{ NamePattern = 'Microsoft.BingSearch';                     Reason = 'Bing web search in Start' },
        @{ NamePattern = 'Microsoft.Windows.DevHome*';               Reason = 'Dev Home (retired)' },
        @{ NamePattern = 'Microsoft.Windows.AIHub';                  Reason = 'AI Hub (Copilot+ PCs)' },
        @{ NamePattern = 'MicrosoftCorporationII.MicrosoftFamily';   Reason = 'Microsoft Family Safety'; Level = 3 },
        @{ NamePattern = 'Microsoft.M365Companions';                 Reason = 'Microsoft 365 companion apps' },
        @{ NamePattern = 'Microsoft.MicrosoftJournal';               Reason = 'Microsoft Journal'; Level = 3 },
        @{ NamePattern = 'Microsoft.StartExperiencesApp';            Reason = 'Widgets feed (MSN)' },
        @{ NamePattern = 'MicrosoftCorporationII.QuickAssist';       Reason = 'Quick Assist (remote help, often abused by scammers)'; Level = 3 },

        @{ NamePattern = '*TuneInRadio*';                           Reason = 'TuneIn Radio'; Level = 3 }
    )
}

