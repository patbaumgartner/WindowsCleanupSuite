<#
    WindowsCleanupSuite - shared core engine
    Loaded by every cleanup script:
        . (Join-Path $PSScriptRoot '..\..\Core\CleanupEngine.ps1')

    Provides: suite root/manifest loading, protected-name rules, backup record
    IO, and registry helpers shared by the cleanups.
#>

# Suite root = parent of this Core\ folder: <SuiteRoot>\Core\CleanupEngine.ps1
if ($null -eq $global:SuiteRoot) {
    $global:SuiteRoot = Split-Path -Parent $PSScriptRoot
}

function Get-SuiteRoot {
    return $global:SuiteRoot
}

function Test-SuiteIsAdmin {
    return ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-SuiteMayWrite {
    # Admin gate for machine-wide settings. A preview passes as well: it has to show what an
    # elevated run would do, and it only reads.
    return ($WhatIfPreference -or (Test-SuiteIsAdmin))
}

function Get-SuiteManifest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CleanupName
    )

    # Dynamic validation: any folder under Cleanups\ with a Manifest.psd1 is a valid cleanup.
    $manifestPath = Join-Path (Get-SuiteRoot) "Cleanups\$CleanupName\Manifest.psd1"
    if (-not (Test-Path $manifestPath)) {
        $available = @(Get-ChildItem -Path (Join-Path (Get-SuiteRoot) 'Cleanups') -Directory -ErrorAction SilentlyContinue |
            Where-Object { Test-Path (Join-Path $_.FullName 'Manifest.psd1') } |
            Select-Object -ExpandProperty Name)
        throw "Manifest not found: $manifestPath (available cleanups: $($available -join ', '))"
    }
    $manifest = Import-PowerShellDataFile -Path $manifestPath
    # Personal exclusions apply to every cleanup on top of the built-in protection.
    $manifest.ProtectedPatterns = @($manifest.ProtectedPatterns) + @(Get-SuiteEssentialPatterns) + @(Get-SuiteUserProtectedPatterns)
    return $manifest
}

function Get-SuiteEssentialPatterns {
    <# Needed to connect, sign in and get driver updates: off limits in every cleanup and level. #>
    return @(
        # VPN clients: FortiClient (its service is called FA_Scheduler), Cisco, others
        'FA_Scheduler', '*Forti*', '*vpnagent*', 'csc_*', '*Cisco Secure Client*', '*AnyConnect*',
        '*PanGPS*', '*WireGuard*', '*openvpn*', '*tailscale*',
        # Built-in Windows VPN (IKEv2, L2TP, SSTP), Wi-Fi and 802.1X
        'RasMan', 'RasAuto', 'SstpSvc', 'IKEEXT', 'PolicyAgent', 'RemoteAccess', 'TapiSrv', 'iphlpsvc',
        'EapHost', 'WlanSvc', 'dot3svc',
        # Sign-in: password, PIN, fingerprint, face, smart card, work and Microsoft accounts
        'SamSs', 'Netlogon', 'KeyIso', 'VaultSvc', 'NgcSvc', 'NgcCtnrSvc', 'WbioSrvc', 'wlidsvc', 'TokenBroker',
        'CredentialEnrollmentManagerUserSvc*', 'SCardSvr', 'ScDeviceEnum', 'SCPolicySvc', 'CertPropSvc',
        # Citrix checks the device during sign-in
        'CtxsDPS',
        # Driver and firmware updates
        'DSAService', 'DSAUpdateService', 'DSATray*', 'DellClientManagementService', 'DellTechHub',
        '*Dell Command*', '*DellCommandUpdate*', '*Dell*CommandUpdate*', '*Dell Update*', '*SupportAssist*'
    )
}

function Get-SuiteUserProtectedPatterns {
    <#
        Names the user never wants touched (wildcards allowed): the "Protect" array of
        Config\UserPreferences.json, or of the file passed to Run-Menu.ps1 -Config
        (handed over in WCS_CONFIG so that the preview runspaces see it as well).
    #>
    $file = if ($env:WCS_CONFIG) { $env:WCS_CONFIG } else { Join-Path (Get-SuiteRoot) 'Config\UserPreferences.json' }
    if (-not (Test-Path -LiteralPath $file)) { return @() }
    try { $prefs = ConvertFrom-Json -InputObject (Get-Content -Raw -LiteralPath $file -ErrorAction Stop) -ErrorAction Stop }
    catch {
        # Fail closed: ignoring an unreadable exclusion list could change protected items.
        throw "Cannot read the protection list in '$file': $($_.Exception.Message)"
    }
    if ($null -eq $prefs -or $prefs.PSObject.Properties.Name -notcontains 'Protect') { return @() }
    return @($prefs.Protect | ForEach-Object { [string]$_ } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
}

function Get-SuiteCleanupNames {
    # All cleanups in canonical run order (referenced by the menu topics).
    return @('StartupBloat', 'WindowsSpeedup', 'InstalledSoftware', 'WindowsAI', 'Privacy', 'Browsers', 'Network', 'PrivacySettings', 'WindowsUpdates', 'OneDrive', 'DesktopTweaks', 'Gaming', 'ExtremeExtras', 'TempAndJunkFiles', 'PowerPlan', 'DNSReset')
}

function Test-SuiteEntryRiskyAllowed {
    # Entries flagged Risky = $true only run when -AllowRisky is passed.
    param(
        [Parameter(Mandatory = $true)]$Entry,
        [switch]$AllowRisky
    )
    if (-not $Entry.Risky) { return $true }
    return [bool]$AllowRisky
}

function Get-SuiteEntryLabel {
    param([Parameter(Mandatory = $true)]$Entry)
    if ($Entry.NamePattern) { return $Entry.NamePattern }
    return $Entry.Name
}

function Test-SuiteIsProtected {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)]$Manifest
    )

    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    foreach ($pattern in @($Manifest.ProtectedPatterns)) {
        if ($pattern -and $Name -like $pattern) { return $true }
    }
    return $false
}

function Test-SuiteTaskProtected {
    <#
        Scheduled-task protection must consider the FULL task identity
        (path + name), not just the task name: driver-updater tasks often have
        generic names (e.g. \Dell\UpdateService\Task, \Intel\DSA\<guid>) that no
        protected pattern would match, while the PATH reveals the vendor.
        Checking "path\name" lets patterns like '*Dell*', '*DSA*', '*Intel*Driver*'
        protect the whole subtree. Name-only matches still work as before.
    #>
    param(
        [Parameter(Mandatory = $true)][string]$TaskPath,
        [Parameter(Mandatory = $true)][string]$TaskName,
        [Parameter(Mandatory = $true)]$Manifest
    )

    if (Test-SuiteIsProtected -Name $TaskName -Manifest $Manifest) { return $true }
    if (Test-SuiteIsProtected -Name $TaskPath -Manifest $Manifest) { return $true }
    $identity = "$TaskPath$TaskName"
    foreach ($pattern in @($Manifest.ProtectedPatterns)) {
        if ($pattern -and $identity -like $pattern) { return $true }
    }
    return $false
}

function Test-SuiteEntryApplies {
    # Entries without a 'Profile' key run in every profile.
    param([Parameter(Mandatory = $true)]$Entry, [Parameter(Mandatory = $true)][string]$Profile)
    if ($null -eq $Entry.Profile) { return $true }
    return ($Entry.Profile -eq $Profile)
}

function Test-SuiteLoginSafeExcluded {
    param([Parameter(Mandatory = $true)]$Entry, $LoginSafeExclusions)
    if (-not $LoginSafeExclusions) { return $false }
    foreach ($excluded in $LoginSafeExclusions) {
        if ($Entry.Name -eq $excluded -or $Entry.NamePattern -eq $excluded) { return $true }
    }
    return $false
}

function Get-SuiteBackupRoot {
    param([Parameter(Mandatory = $true)][string]$CleanupName)
    return Join-Path (Join-Path (Get-SuiteRoot) 'Backups') $CleanupName
}

function Get-SuiteSafeFileName {
    param([Parameter(Mandatory = $true)][string]$Name)
    return ($Name -replace '[\\/:*?"<>|]', '_')
}

function New-SuiteBackupFile {
    param(
        [Parameter(Mandatory = $true)][string]$BackupRoot,
        [Parameter(Mandatory = $true)][string]$FileName,
        [Parameter(Mandatory = $true)]$Record
    )

    $target = Join-Path $BackupRoot $FileName
    if ($WhatIfPreference) { return $target }
    # Never overwrite an existing backup: repeated runs must preserve the ORIGINAL
    # pre-change state, otherwise a second run would back up the already-modified
    # state (e.g. service StartType=3 after the first run set it to Manual) and
    # restore would no longer restore the real original configuration.
    if (Test-Path $target) { return $target }
    if (-not (Test-Path $BackupRoot)) { New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null }
    $Record | ConvertTo-Json -Depth 4 | Set-Content -Path $target -Encoding UTF8
    return $target
}

function Get-SuiteBackupRecords {
    param([Parameter(Mandatory = $true)][string]$BackupRoot)
    $records = @()
    if (-not (Test-Path $BackupRoot)) { return $records }
    foreach ($file in @(Get-ChildItem -Path $BackupRoot -File -ErrorAction SilentlyContinue)) {
        $content = $null
        try { $content = Get-Content -Raw -Path $file.FullName -ErrorAction Stop } catch { $content = $null }
        if ([string]::IsNullOrWhiteSpace($content)) { continue }
        try { $records += (ConvertFrom-Json -InputObject $content -ErrorAction Stop) }
        catch { Write-Warning "Skipping unreadable backup file '$($file.FullName)'." }
    }
    return $records
}

# Full service/task enumerations are slow; cache them once per session so
# manifests with many NamePattern entries do not re-enumerate per entry.
function Get-SuiteCachedServices {
    if ($null -eq $global:WCS_ServiceCache) {
        $global:WCS_ServiceCache = @(Get-Service -ErrorAction SilentlyContinue | Sort-Object Name)
    }
    return $global:WCS_ServiceCache
}

function Get-SuiteCachedTasks {
    if ($null -eq $global:WCS_TaskCache) {
        $global:WCS_TaskCache = @(Get-ScheduledTask -ErrorAction SilentlyContinue | Sort-Object TaskPath, TaskName)
    }
    return $global:WCS_TaskCache
}

function Get-WCSRegistryBinaryValue {
    # Get-ItemProperty | Select-Object -ExpandProperty turns a REG_BINARY byte[]
    # into Object[] on PS 5.1 (so '-is [byte[]]' would always be false).
    # The registry provider's .GetValue() keeps the real byte[] and value kind.
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name
    )
    if (-not (Test-Path $Path)) { return $null }
    $key = Get-Item -Path $Path -ErrorAction SilentlyContinue
    if ($null -eq $key) { return $null }
    try { $value = $key.GetValue($Name, $null) } catch { return $null }
    if ($value -is [byte[]]) { return [byte[]]$value }
    return $null
}

function Get-WCSRegistryRaw {
    <# Value + real registry kind. Get-ItemProperty hides the kind and expands
       REG_EXPAND_SZ, so a restore based on it would change the original type. #>
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name
    )
    $missing = [pscustomobject]@{ Exists = $false; Value = $null; Kind = '' }
    $key = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    if ($null -eq $key) { return $missing }
    $valueName = if ($Name -eq '(default)') { '' } else { $Name }
    try {
        if (@($key.GetValueNames()) -notcontains $valueName) { return $missing }
        $value = $key.GetValue($valueName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $kind = [string]$key.GetValueKind($valueName)
    } catch { return $missing } finally { $key.Close() }
    return [pscustomobject]@{ Exists = $true; Value = $value; Kind = $kind }
}

function ConvertTo-WCSRegistryData {
    <# Casts manifest/JSON data to the .NET type of the registry kind. #>
    param($Value, [string]$Kind)
    switch ($Kind) {
        'Binary' {
            if ($Value -is [string]) { return , [byte[]][Convert]::FromBase64String($Value) }
            return , [byte[]]@($Value)
        }
        'MultiString' { return , [string[]]@($Value) }
        'DWord' { return [int]$Value }
        'QWord' { return [long]$Value }
        default { return [string]$Value }
    }
}

function Test-WCSRegistryDataEqual {
    param($Left, $Right)
    return ((@($Left) -join '|') -ceq (@($Right) -join '|'))
}

function New-WCSRegistryKey {
    <# Creates a missing key; returns the topmost key that had to be created ('' = existed). #>
    param([Parameter(Mandatory = $true)][string]$Path)
    if (Test-Path -LiteralPath $Path) { return '' }
    $created = $Path
    $parent = Split-Path -Parent $Path
    while ($parent -and -not (Test-Path -LiteralPath $parent)) { $created = $parent; $parent = Split-Path -Parent $parent }
    New-Item -Path $Path -Force -ErrorAction Stop | Out-Null
    return $created
}

function Remove-WCSEmptyRegistryKey {
    <# Removes a key tree only when it holds no values at all. #>
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $keys = @(Get-Item -LiteralPath $Path) + @(Get-ChildItem -LiteralPath $Path -Recurse -ErrorAction SilentlyContinue)
    if (@($keys | Where-Object { $_.ValueCount -gt 0 }).Count) { return }
    Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue
}

function New-WCSStartupDisabledFlag {
    # StartupApproved flags are 12-byte values: byte 0 = 2 enabled / 3 disabled,
    # the last 8 bytes = the timestamp Task Manager writes when toggling the entry.
    param([byte[]]$Existing)
    $flag = New-Object byte[] 12
    if ($null -ne $Existing -and $Existing.Length -ge 12) {
        [Array]::Copy($Existing, 0, $flag, 0, 12)
    }
    # Keep the other flag bits (6 -> 7); a missing flag becomes the usual 3.
    $flag[0] = [byte](([int]$flag[0] -bor 3))
    return $flag
}

function Test-WCSStartupDisabledFlag {
    param([byte[]]$Value)
    if ($null -eq $Value -or $Value.Length -eq 0) { return $false }
    # Bit 0 is the "disabled" bit: 2 and 6 are enabled, 3 and 7 are disabled.
    return (([int]$Value[0] -band 1) -eq 1)
}

function Test-SuiteRunValueExists {
    # Is there an auto-start entry of that name for this user or this machine?
    param([Parameter(Mandatory = $true)][string]$Name)
    foreach ($key in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
            'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run')) {
        if (@((Get-Item -Path $key -ErrorAction SilentlyContinue).Property) -contains $Name) { return $true }
    }
    return $false
}

function Get-WCSRunStartupApprovedPath {
    # Per-user Task Manager toggle for a Run entry. 32-bit Run keys (including
    # HKLM\Software\WOW6432Node\...\Run) are toggled in the user's Run32 overlay,
    # which means Dropbox can be disabled without elevation.
    param([Parameter(Mandatory = $true)][string]$RunPath)
    if ($RunPath -like '*\StartupApproved\*') { return $RunPath }
    if ($RunPath -like '*\RunOnce') { return '' }
    if ($RunPath -like 'HKCU:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run*' -or
        $RunPath -like 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run*') {
        return 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'
    }
    if ($RunPath -like 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run*') {
        return 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
    }
    return 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
}

function Get-WCSPythonCommand {
    # SQLite helper for app settings (kDrive stores autoStart in .parms.db).
    # Prefer python; fall back to the py launcher with -3.
    foreach ($name in @('python', 'py')) {
        $cmd = Get-Command -Name $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($null -ne $cmd) {
            $prefix = if ($name -eq 'py') { @('-3') } else { @() }
            return [pscustomobject]@{ Path = $cmd.Source; Prefix = $prefix }
        }
    }
    return $null
}

function Resolve-WCSAppSettingPath {
    param([Parameter(Mandatory = $true)]$Entry)
    if ($Entry.PathKind -eq 'LocalAppData') { return Join-Path $env:LOCALAPPDATA $Entry.Path }
    if ($Entry.PathKind -eq 'AppData') { return Join-Path $env:APPDATA $Entry.Path }
    return $Entry.Path
}

function Get-WCSSqliteSingleValue {
    param(
        [Parameter(Mandatory = $true)][string]$Database,
        [Parameter(Mandatory = $true)][string]$Table,
        [Parameter(Mandatory = $true)][string]$Column,
        [switch]$Immutable
    )
    if (-not (Test-Path -LiteralPath $Database)) { return $null }
    $python = Get-WCSPythonCommand
    if ($null -eq $python) { return $null }

    $code = @'
import sqlite3, sys, urllib.parse
db, table, column, mode = sys.argv[1:5]
if mode == 'immutable':
    uri = 'file:' + urllib.parse.quote(db.replace('\\', '/')) + '?mode=ro&immutable=1'
    con = sqlite3.connect(uri, uri=True, timeout=5)
else:
    con = sqlite3.connect(db, timeout=10)
try:
    row = con.execute('select "{0}" from "{1}" limit 1'.format(column, table)).fetchone()
    print('' if row is None or row[0] is None else row[0])
finally:
    con.close()
'@
    $mode = if ($Immutable) { 'immutable' } else { 'normal' }
    $args = @() + @($python.Prefix) + @('-c', $code, $Database, $Table, $Column, $mode)
    $output = & $python.Path @args 2>$null
    if ($LASTEXITCODE -ne 0) { return $null }
    return (($output -join "`n").Trim())
}

function Set-WCSSqliteSingleValue {
    param(
        [Parameter(Mandatory = $true)][string]$Database,
        [Parameter(Mandatory = $true)][string]$Table,
        [Parameter(Mandatory = $true)][string]$Column,
        [Parameter(Mandatory = $true)][int]$Value
    )
    if (-not (Test-Path -LiteralPath $Database)) { return $false }
    $python = Get-WCSPythonCommand
    if ($null -eq $python) { return $false }

    $code = @'
import sqlite3, sys
db, table, column, value = sys.argv[1:5]
con = sqlite3.connect(db, timeout=10)
try:
    con.execute('update "{0}" set "{1}"=?'.format(table, column), (int(value),))
    con.commit()
finally:
    con.close()
'@
    $args = @() + @($python.Prefix) + @('-c', $code, $Database, $Table, $Column, [string]$Value)
    $null = & $python.Path @args 2>$null
    return ($LASTEXITCODE -eq 0)
}

function Stop-WCSAppProcesses {
    param([string[]]$Names)
    foreach ($name in @($Names | Where-Object { $_ } | Sort-Object -Unique)) {
        $procs = @(Get-Process -Name $name -ErrorAction SilentlyContinue)
        if ($procs.Count -eq 0) { continue }
        $procs | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
}

function Get-RegistryEntryValues {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)]$Entry
    )

    if (-not (Test-Path $Path)) { return @() }
    $names = @()
    try { $properties = @((Get-Item -Path $Path).Property) } catch { $properties = @() }
    if ($Entry.NamePattern) {
        $names = @($properties | Where-Object { $_ -like $Entry.NamePattern })
    } else {
        $names = @($Entry.Name)
    }

    $found = @()
    foreach ($name in $names) {
        $value = $null
        try { $value = (Get-ItemProperty -Path $Path -Name $name -ErrorAction Stop).$name } catch { $value = $null }
        if ($null -ne $value) { $found += [pscustomobject]@{ Name = $name; Value = $value } }
    }
    return $found
}

# ---------------------------------------------------------------------------
# Generic engines shared by the data-driven cleanups (Privacy, Browsers,
# Network, ...). Entries are manifest rows; every change is backed up first.
# $Preview = $true prints "Would ..." and changes nothing (used with -WhatIf).
# ---------------------------------------------------------------------------

function Invoke-SuiteRegistryEntry {
    param(
        [Parameter(Mandatory = $true)]$Entry,
        [Parameter(Mandatory = $true)]$Manifest,
        [Parameter(Mandatory = $true)][string]$BackupRoot,
        [bool]$Preview = $false,
        [switch]$AllowRisky
    )

    if (-not (Test-SuiteEntryRiskyAllowed -Entry $Entry -AllowRisky:$AllowRisky)) {
        Write-Host "  [reg]     Skipped (Risky - pass -AllowRisky): $(Get-SuiteEntryLabel -Entry $Entry) - $($Entry.Reason)"
        return
    }

    # Resolve target key path(s): single RegistryKey, or every key matching PathPattern.
    $keys = @()
    if ($Entry.PathPattern) {
        $keys = @(Get-ChildItem -Path $Entry.PathPattern -ErrorAction SilentlyContinue | Select-Object -ExpandProperty PSPath)
        if (-not $keys.Count) { Write-Host "  [reg]     No key matches: $($Entry.PathPattern) - $($Entry.Reason)"; return }
    } else {
        $keys = @($Entry.RegistryKey)
    }

    foreach ($key in $keys) {
        $names = @()
        if ($Entry.NamePattern) {
            if (Test-Path $key) { $names = @((Get-Item -Path $key).Property | Where-Object { $_ -like $Entry.NamePattern }) }
        } else {
            $names = @($Entry.Name)
        }

        foreach ($name in $names) {
            if (Test-SuiteIsProtected -Name $name -Manifest $Manifest) {
                Write-Host "  [reg]     Skipped (Protected): $key\$name"
                continue
            }
            $needsAdmin = ($Entry.RequiresAdmin -eq $true) -or ($key -like 'HKLM:*')
            if ($needsAdmin -and -not (Test-SuiteMayWrite)) {
                Write-Host "  [reg]     Skipped (Admin): $key\$name - $($Entry.Reason)"
                continue
            }

            $type = if ($Entry.Type) { [string]$Entry.Type } else { 'DWord' }
            $current = Get-WCSRegistryRaw -Path $key -Name $name
            $had = $current.Exists
            $prev = $current.Value
            $newValue = ConvertTo-WCSRegistryData -Value $Entry.Value -Kind $type

            # A service row (Services\<name>\Start) must never create a phantom service
            # and never loosen a start type the user made stricter (4 -> 3).
            if ($name -eq 'Start' -and $key -match '\\Services\\[^\\]+$') {
                if (-not $had) { Write-Host "  [reg]     Not installed: $key - $($Entry.Reason)"; continue }
                if ([int]$prev -gt [int]$newValue) { Write-Host "  [reg]     Already stricter: $key\$name = $prev"; continue }
            }

            # Nothing to do when value AND kind already match - skip backup+mutation so
            # repeated (e.g. scheduled) runs stay clean and never churn backups.
            if ($had -and $current.Kind -eq $type -and (Test-WCSRegistryDataEqual $prev $newValue)) {
                Write-Host "  [reg]     Already set: $key\$name = $($Entry.Value)"
                continue
            }

            if ($Preview) {
                Write-Host "  [reg]     Would set: $key\$name = $($Entry.Value) ($type) - $($Entry.Reason)"
                continue
            }

            # PreviousType = the kind of the OLD value (ValueType is the NEW kind);
            # restore must use the old kind or a changed type would be restored wrong.
            $prevType = $current.Kind
            try {
                $createdKey = New-WCSRegistryKey -Path $key
                $safeKey = ($key -replace '^[^:]*:', '') -replace '[\\/:*?"<>| ]', '_'
                New-SuiteBackupFile -BackupRoot $BackupRoot -FileName "reg_${safeKey}_$(Get-SuiteSafeFileName $name).json" -Record @{
                    Type = 'Registry'; RegistryKey = $key; Name = $name
                    HadPrevious = [bool]$had; PreviousValue = $prev; PreviousType = $prevType
                    NewValue = $Entry.Value; ValueType = $type; CreatedKey = $createdKey; Reason = $Entry.Reason
                } | Out-Null
                Set-ItemProperty -LiteralPath $key -Name $name -Value $newValue -Type $type -ErrorAction Stop
                Write-Host "  [reg]     Set: $key\$name = $($Entry.Value) - $($Entry.Reason)"
                if ($Entry.StopService) {
                    $svcName = Split-Path -Leaf $key
                    Stop-Service -Name $svcName -Force -ErrorAction SilentlyContinue
                }
            } catch {
                # Write-Error (non-terminating): the menu counts error records and exits
                # nonzero - a failed mutation must not look like a successful run.
                Write-Error "  [reg]     Failed: $key\$name - $($_.Exception.Message)"
            }
        }
    }
}

function Restore-SuiteRegistryRecords {
    <#
        Restores every Type='Registry' record of one cleanup. Two record shapes exist:
          Invoke-SuiteRegistryEntry: RegistryKey, HadPrevious, PreviousValue, PreviousType
          Set-WCSRegistryEntry:      Path, OldExists, OldValue, OldType
    #>
    param(
        [Parameter(Mandatory = $true)][string]$BackupRoot,
        [bool]$Preview = $false
    )
    $createdKeys = @()
    $isAdmin = Test-SuiteMayWrite
    foreach ($record in @(Get-SuiteBackupRecords -BackupRoot $BackupRoot | Where-Object { $_.Type -eq 'Registry' })) {
        $props = @($record.PSObject.Properties.Name)
        $path = if ($record.RegistryKey) { [string]$record.RegistryKey } else { [string]$record.Path }
        $name = [string]$record.Name
        if (-not $path -or -not $name) { Write-Warning '  Malformed registry backup record - skipping'; continue }
        if ($Preview) { Write-Host "  [reg]     Would restore: $path\$name"; continue }
        if (-not $isAdmin -and $path -match '^HKLM:|HKEY_LOCAL_MACHINE|HKEY_USERS') {
            Write-Host "  [reg]     Skipped (Admin): $path\$name"
            continue
        }

        if ($props -contains 'OldExists') {
            $had = [bool]$record.OldExists; $value = $record.OldValue; $kind = [string]$record.OldType
        } else {
            $had = [bool]$record.HadPrevious -and $null -ne $record.PreviousValue; $value = $record.PreviousValue
            # ValueType (the NEW kind) is only a best-effort fallback for older backups.
            $kind = if ($record.PreviousType) { [string]$record.PreviousType } else { [string]$record.ValueType }
        }
        try {
            if ($had) {
                if (-not $kind) { $kind = Get-WCSRegistryType $value }
                New-WCSRegistryKey -Path $path | Out-Null
                Set-ItemProperty -LiteralPath $path -Name $name -Value (ConvertTo-WCSRegistryData -Value $value -Kind $kind) -Type $kind -ErrorAction Stop
            } elseif ((Get-WCSRegistryRaw -Path $path -Name $name).Exists) {
                Remove-ItemProperty -LiteralPath $path -Name $name -ErrorAction Stop
            }
            if ($record.CreatedKey) { $createdKeys += [string]$record.CreatedKey }
            Write-Host "  [reg]     Restored: $path\$name"
        } catch {
            Write-Error "  [reg]     Restore failed: $path\$name - $($_.Exception.Message)"
        }
    }
    # Keys the suite created are removed again once nothing is left inside them.
    foreach ($key in @($createdKeys | Sort-Object -Unique)) { Remove-WCSEmptyRegistryKey -Path $key }
}

function Invoke-SuiteServiceEntry {
    param(
        [Parameter(Mandatory = $true)]$Entry,
        [Parameter(Mandatory = $true)]$Manifest,
        [Parameter(Mandatory = $true)][string]$BackupRoot,
        [string]$Mode = 'Manual',
        [bool]$Preview = $false,
        [switch]$AllowRisky
    )

    if (-not (Test-SuiteEntryRiskyAllowed -Entry $Entry -AllowRisky:$AllowRisky)) {
        Write-Host "  [service] Skipped (Risky - pass -AllowRisky): $(Get-SuiteEntryLabel -Entry $Entry) - $($Entry.Reason)"
        return
    }

    $services = @()
    if ($Entry.NamePattern) {
        $services = @(Get-SuiteCachedServices | Where-Object { $_.Name -like $Entry.NamePattern })
    } else {
        $services = @(Get-SuiteCachedServices | Where-Object { $_.Name -eq $Entry.Name })
    }
    if (-not $services.Count) {
        Write-Host "  [service] No matches: $(Get-SuiteEntryLabel -Entry $Entry) - $($Entry.Reason)"
        return
    }

    $modeValue = switch ($Mode) { 'Disabled' { 4 } 'Manual' { 3 } 'Automatic' { 2 } default { 3 } }

    foreach ($svc in $services) {
        if (Test-SuiteIsProtected -Name $svc.Name -Manifest $Manifest) {
            Write-Host "  [service] Skipped (Protected): $($svc.Name) - $($Entry.Reason)"
            continue
        }
        $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($svc.Name)"
        $start = $null
        try { $start = (Get-ItemProperty -Path $regPath -Name 'Start' -ErrorAction Stop).Start } catch { $start = $null }
        if ($null -eq $start) {
            Write-Host "  [service] Already absent: $($svc.Name) - $($Entry.Reason)"
            continue
        }
        if ([int]$start -eq $modeValue) {
            Write-Host "  [service] Already ${Mode}: $($svc.Name) - $($Entry.Reason)"
            continue
        }
        # Never loosen what the user made stricter (Disabled -> Manual) and never
        # touch boot/system start drivers (0/1).
        if ($Mode -ne 'Automatic' -and ([int]$start -gt $modeValue -or [int]$start -lt 2)) {
            Write-Host "  [service] Already stricter or driver (start type $start): $($svc.Name)"
            continue
        }

        if ($Preview) {
            Write-Host "  [service] Would set: $($svc.Name) -> $Mode - $($Entry.Reason)"
            continue
        }
        if (-not (Test-SuiteMayWrite)) {
            Write-Host "  [service] Skipped (Admin): $($svc.Name) - $($Entry.Reason)"
            continue
        }

        New-SuiteBackupFile -BackupRoot $BackupRoot -FileName "svc_$($svc.Name).txt" -Record @{
            Type = 'Service'; Name = $svc.Name; StartType = [int]$start
            DelayedAutostart = (Get-SuiteServiceDelayedStart -Name $svc.Name); Reason = $Entry.Reason
        } | Out-Null

        try {
            Set-Service -Name $svc.Name -StartupType $Mode -ErrorAction Stop
            if ($svc.Status -eq 'Running') { Stop-Service -Name $svc.Name -Force -ErrorAction SilentlyContinue }
            Write-Host "  [service] Set to ${Mode}: $($svc.Name) - $($Entry.Reason)"
        } catch {
            try {
                Set-ItemProperty -Path $regPath -Name 'Start' -Value $modeValue -Type DWord -ErrorAction Stop
                if ($svc.Status -eq 'Running') { Stop-Service -Name $svc.Name -Force -ErrorAction SilentlyContinue }
                Write-Host "  [service] Set to ${Mode} via registry: $($svc.Name) - $($Entry.Reason)"
            } catch {
                Write-Error "  [service] Failed to change $($svc.Name): $($_.Exception.Message)"
            }
        }
    }
}

function Get-SuiteServiceDelayedStart {
    param([Parameter(Mandatory = $true)][string]$Name)
    $raw = Get-WCSRegistryRaw -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$Name" -Name 'DelayedAutostart'
    return [bool]($raw.Exists -and [int]$raw.Value -eq 1)
}

function Restore-SuiteServiceRecords {
    <# Restores the original start type of every Type='Service' record of one cleanup. #>
    param(
        [Parameter(Mandatory = $true)][string]$BackupRoot,
        [bool]$Preview = $false
    )
    $startTypeMap = @{ 2 = 'Automatic'; 3 = 'Manual'; 4 = 'Disabled' }
    $isAdmin = Test-SuiteMayWrite
    foreach ($record in @(Get-SuiteBackupRecords -BackupRoot $BackupRoot | Where-Object { $_.Type -eq 'Service' })) {
        if (-not $record.Name) { continue }
        # Older backups store StartType as a STRING - parse before the int-keyed lookup.
        $st = 0
        if (-not [int]::TryParse([string]$record.StartType, [ref]$st) -or -not $startTypeMap.ContainsKey($st)) {
            Write-Warning "  [service] Unknown start type '$($record.StartType)' for $($record.Name) - skipping"
            continue
        }
        $mode = $startTypeMap[$st]
        if ($Preview) {
            Write-Host "  [service] Would restore start type: $($record.Name) -> $mode"
            continue
        }
        if (-not $isAdmin) { Write-Host "  [service] Skipped (Admin): $($record.Name)"; continue }
        # A missing service is expected (the app was uninstalled since the backup).
        $svc = $null
        try { $svc = Get-Service -Name $record.Name -ErrorAction Stop } catch { $svc = $null }
        if (-not $svc) { Write-Host "  [service] Not installed: $($record.Name) - nothing to restore"; continue }
        try {
            # -ErrorAction Stop: with SilentlyContinue an access-denied would still
            # print 'Restored' - success must only be reported after a real success.
            Set-Service -Name $record.Name -StartupType $mode -ErrorAction Stop
            if ($record.DelayedAutostart -eq $true) {
                Set-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$($record.Name)" -Name 'DelayedAutostart' -Value 1 -Type DWord -ErrorAction Stop
            }
            Write-Host "  [service] Restored: $($record.Name) -> $mode"
        } catch {
            Write-Error "  [service] Restore failed: $($record.Name) - $($_.Exception.Message)"
        }
    }
}

# --- Shared registry helpers (new cleanups) ----------------------------------------

function Get-WCSRegistryValue {
    param([Parameter(Mandatory = $true)]$Entry)
    $raw = Get-WCSRegistryRaw -Path $Entry.Path -Name $Entry.Name
    return [pscustomobject]@{ Exists = $raw.Exists; Value = $raw.Value; Type = $raw.Kind }
}

function Get-WCSRegistryType {
    param($Value)
    if ($null -eq $Value) { return 'String' }
    if ($Value -is [bool]) { return 'Binary' }
    if ($Value -is [byte[]]) { return 'Binary' }
    if ($Value -is [int]) { return 'DWord' }
    if ($Value -is [long]) { return 'QWord' }
    return 'String'
}

function Set-WCSRegistryEntry {
    <#
        Sets a registry value after backing up the current state.
        Records: Type='Registry', OldExists, OldValue, OldType, Path, Name, Reason.
        Restorable by Restore-<Cleanup>.ps1 (filters on Type='Registry').
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)]$Entry,
        [Parameter(Mandatory = $true)][string]$BackupRoot,
        # NOTE: no [ValidateSet] here - reading an UNBOUND optional [ValidateSet]
        # parameter throws ("The variable cannot be validated because the value is
        # not a valid value for the Type variable") on PS 5.1 and 7.x. Callers omit
        # -Type on purpose; it is validated manually below via $PSBoundParameters.
        [string]$Type
    )

    # Determine the value type: explicit -Type (validated), else $Entry.Type,
    # else inferred from the value. Never read $Type when unbound - see param note.
    $type = ''
    if ($PSBoundParameters.ContainsKey('Type')) {
        $type = [string]$PSBoundParameters['Type']
        if ($type -notin @('DWord', 'String', 'QWord', 'ExpandString', 'MultiString', 'Binary')) {
            Write-Warning "  [reg]     Invalid -Type '$type' for $($Entry.Path)\$($Entry.Name) - inferring from value instead"
            $type = ''
        }
    }
    if ([string]::IsNullOrWhiteSpace($type)) {
        if ($Entry -is [System.Collections.IDictionary]) { if ($Entry.Contains('Type')) { $type = [string]$Entry['Type'] } }
        elseif ($null -ne $Entry.PSObject.Properties['Type']) { $type = [string]$Entry.PSObject.Properties['Type'].Value }
    }
    if ([string]::IsNullOrWhiteSpace($type)) { $type = Get-WCSRegistryType $Entry.Value }
    $newValue = ConvertTo-WCSRegistryData -Value $Entry.Value -Kind $type

    $current = Get-WCSRegistryValue -Entry $Entry
    if ($current.Exists -and $current.Type -eq $type -and (Test-WCSRegistryDataEqual $current.Value $newValue)) {
        Write-Host "  [reg]     Already set: $($Entry.Path)\$($Entry.Name) = $($Entry.Value)"
        return
    }

    if (-not $PSCmdlet.ShouldProcess("$($Entry.Path)\$($Entry.Name)", "Set $($Entry.Name) = $($Entry.Value) - $($Entry.Reason)")) {
        Write-Host "  [reg]     Would set: $($Entry.Path)\$($Entry.Name) = $($Entry.Value) - $($Entry.Reason)"
        return
    }
    if ($Entry.Path -match '^HKLM:|HKEY_LOCAL_MACHINE|HKEY_USERS' -and -not (Test-SuiteMayWrite)) {
        Write-Host "  [reg]     Skipped (Admin): $($Entry.Path)\$($Entry.Name) - $($Entry.Reason)"
        return
    }

    $oldValue = $current.Value
    if ($oldValue -is [byte[]]) { $oldValue = [Convert]::ToBase64String($oldValue) }
    try {
        $createdKey = New-WCSRegistryKey -Path $Entry.Path
        $fileName = "reg_$(Get-SuiteSafeFileName "$($Entry.Path)\$($Entry.Name)").txt"
        New-SuiteBackupFile -BackupRoot $BackupRoot -FileName $fileName -Record @{
            Type = 'Registry'; Path = $Entry.Path; Name = $Entry.Name
            OldExists = [bool]$current.Exists; OldValue = $oldValue; OldType = $current.Type
            NewValue = $Entry.Value; CreatedKey = $createdKey; Reason = $Entry.Reason
        } | Out-Null
        Set-ItemProperty -LiteralPath $Entry.Path -Name $Entry.Name -Value $newValue -Type $type -ErrorAction Stop
        Write-Host "  [reg]     Set: $($Entry.Path)\$($Entry.Name) = $($Entry.Value) ($type)"
    } catch {
        Write-Error "  [reg]     Failed: $($Entry.Path)\$($Entry.Name) - $($_.Exception.Message)"
    }
}

function Get-SuiteBackupReview {
    <#
        Enumerates Backups\<Cleanup>\** and returns one review row per backup record:
        Cleanup, File (relative to BackupRoot), Type, Name, Detail (one-liner).
        Used by Tools\Review-WCSBackup.ps1 to show what a restore would undo.
    #>
    param(
        [string]$BackupRoot = '',
        [string]$Cleanup = ''    # optional: only this cleanup subfolder
    )
    if ([string]::IsNullOrWhiteSpace($BackupRoot)) { $BackupRoot = Join-Path (Get-SuiteRoot) 'Backups' }
    $rows = @()
    if (-not (Test-Path -LiteralPath $BackupRoot)) { return $rows }

    $dirs = @(Get-ChildItem -Path $BackupRoot -Directory -ErrorAction SilentlyContinue)
    if ($Cleanup) { $dirs = @($dirs | Where-Object { $_.Name -eq $Cleanup }) }

    foreach ($dir in $dirs) {
        $files = @(Get-ChildItem -Path $dir.FullName -Recurse -File -Include '*.json', '*.txt' -ErrorAction SilentlyContinue)
        foreach ($file in $files) {
            $content = $null
            try { $content = Get-Content -Raw -LiteralPath $file.FullName -ErrorAction Stop } catch { continue }
            if ([string]::IsNullOrWhiteSpace($content)) { continue }
            $records = $null
            try { $records = @(ConvertFrom-Json -InputObject $content -ErrorAction Stop) } catch { continue }

            foreach ($rec in $records) {
                if ($null -eq $rec) { continue }
                $props = @($rec.PSObject.Properties.Name)
                $type = if ($props -contains 'Type' -and $rec.Type) { [string]$rec.Type } else { 'Unknown' }

                $name = ''
                foreach ($cand in @('Name', 'DisplayName', 'TaskName')) {
                    if ($props -contains $cand -and $rec.$cand) { $name = [string]$rec.$cand; break }
                }
                $path = ''
                if ($props -contains 'Path' -and $rec.Path) { $path = [string]$rec.Path }
                elseif ($props -contains 'RegistryKey' -and $rec.RegistryKey) { $path = [string]$rec.RegistryKey }
                elseif ($props -contains 'TaskPath' -and $rec.TaskPath) { $path = [string]$rec.TaskPath }
                $reason = if ($props -contains 'Reason') { [string]$rec.Reason } else { '' }

                $detail = switch ($type) {
                    'Registry' {
                        $old = '<absent>'
                        if ($props -contains 'OldExists' -and $rec.OldExists) { $old = "$($rec.OldValue)" }
                        elseif ($props -contains 'HadPrevious' -and $rec.HadPrevious) { $old = "$($rec.PreviousValue)" }
                        $new = ''
                        if ($props -contains 'NewValue') { $new = "$($rec.NewValue)" }
                        elseif ($props -contains 'Value') { $new = "$($rec.Value)" }
                        "$path\$name : $old -> $new"
                    }
                    'Service'    { "$name : StartType=$($rec.StartType)" }
                    'Task'       { "$path\$name : State=$($rec.State) Enabled=$($rec.Enabled)" }
                    'Win32'      { "$name : uninstall string recorded" }
                    'UwpRemoved' { "$name : $($rec.PackageFullName) ($($rec.Scope))" }
                    'UwpProvisioned' { "$name (provisioned package)" }
                    'StartupApproved' { "$path\$name" }
                    'AppModelStartup' { "$path\$name : State=$($rec.State)" }
                    { $_ -in @('RunAutorun', 'RunEntry') } { "$path\$name : $($rec.Value)" }
                    default      { if ($reason) { $reason } else { $name } }
                }

                $rel = $file.FullName
                if ($rel.StartsWith($BackupRoot, [StringComparison]::OrdinalIgnoreCase)) {
                    $rel = $rel.Substring($BackupRoot.Length).TrimStart('\', '/')
                } else {
                    $rel = Split-Path -Leaf $file.FullName
                }

                $rows += [pscustomobject]@{
                    Cleanup = $dir.Name
                    File    = $rel
                    Type    = $type
                    Name    = $name
                    Detail  = $detail
                }
            }
        }
    }
    return $rows
}
