# Temp-and-junk-files cleanup manifest.
#
# Path       environment variables (%TEMP%) and wildcards are expanded.
# MinAgeHours only items untouched for this long are deleted (installers in progress).
# Level      lowest menu level that cleans the folder (1 when missing).
#
# Deliberately not cleaned: the Recycle Bin, Downloads, browser history and cookies, the
# PowerShell history, and %PROGRAMDATA%\Package Cache (needed to repair and uninstall apps).
@{
    Project = 'WindowsCleanupSuite'
    Cleanup = 'TempAndJunkFiles'
    Description = 'Deletes temporary files, crash dumps, and browser, shader and thumbnail caches. Level 3 and up also clears prefetch, setup logs and the event logs.'
    ProtectedPatterns = @('*DSA*', '*Driver*Support*')

    Directories = @(
        @{ Path = '%TEMP%';                       MinAgeHours = 24 },
        @{ Path = '%LOCALAPPDATA%\Temp';          MinAgeHours = 24 },
        @{ Path = '%SYSTEMROOT%\Temp';            MinAgeHours = 24 },
        @{ Path = '%SYSTEMROOT%\Minidump' },
        @{ Path = '%SYSTEMROOT%\SoftwareDistribution\Download'; MinAgeHours = 24 },
        @{ Path = '%PROGRAMDATA%\Microsoft\Windows\WER\Temp' },
        @{ Path = '%LOCALAPPDATA%\CrashDumps' },
        @{ Path = '%LOCALAPPDATA%\Microsoft\Windows\INetCache' },
        @{ Path = '%LOCALAPPDATA%\D3DSCache' },
        @{ Path = '%LOCALAPPDATA%\NVIDIA\DXCache' },
        @{ Path = '%LOCALAPPDATA%\NVIDIA\GLCache' },
        @{ Path = '%USERPROFILE%\AppData\LocalLow\NVIDIA\DXCache' },
        @{ Path = '%USERPROFILE%\AppData\LocalLow\Intel\ShaderCache' },
        @{ Path = '%LOCALAPPDATA%\Google\Chrome\User Data\*\Cache' },
        @{ Path = '%LOCALAPPDATA%\Google\Chrome\User Data\*\Code Cache' },
        @{ Path = '%LOCALAPPDATA%\Google\Chrome\User Data\*\GPUCache' },
        @{ Path = '%LOCALAPPDATA%\Microsoft\Edge\User Data\*\Cache' },
        @{ Path = '%LOCALAPPDATA%\Microsoft\Edge\User Data\*\Code Cache' },
        @{ Path = '%LOCALAPPDATA%\Microsoft\Edge\User Data\*\GPUCache' },
        @{ Path = '%LOCALAPPDATA%\BraveSoftware\Brave-Browser\User Data\*\Cache' },
        @{ Path = '%LOCALAPPDATA%\BraveSoftware\Brave-Browser\User Data\*\Code Cache' },
        @{ Path = '%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*\cache2' },
        @{ Path = '%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*\startupCache' },
        @{ Path = '%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*\thumbnails' },

        # Useful for troubleshooting, or rebuilt by Windows at a cost: aggressive levels only.
        @{ Path = '%LOCALAPPDATA%\Microsoft\Windows\Explorer'; Level = 3 },
        @{ Path = '%SYSTEMROOT%\Prefetch';            Level = 3 },
        @{ Path = '%SYSTEMROOT%\Logs\MoSetup';        Level = 3 },
        @{ Path = '%SYSTEMROOT%\Panther';             Level = 3 },
        @{ Path = '%SYSTEMDRIVE%\AMD';                Level = 3 },
        @{ Path = '%SYSTEMDRIVE%\NVIDIA';             Level = 3 }
    )

    ClearEventLogs = @{ Level = 3 }

    # Handlers that are ticked for "cleanmgr /sagerun:5". Never the Recycle Bin,
    # Downloads or previous Windows installations.
    DiskCleanup = @{
        SageRun  = 5
        Timeout  = 600
        Handlers = @(
            'Active Setup Temp Folders', 'D3D Shader Cache', 'Delivery Optimization Files',
            'Downloaded Program Files', 'Internet Cache Files', 'Setup Log Files',
            'System error memory dump files', 'System error minidump files',
            'Temporary Setup Files', 'Update Cleanup', 'Windows Error Reporting Files'
        )
    }
}
