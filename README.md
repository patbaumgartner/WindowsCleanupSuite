# WindowsCleanupSuite

[![CI](https://github.com/patbaumgartner/WindowsCleanupSuite/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/patbaumgartner/WindowsCleanupSuite/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/patbaumgartner/WindowsCleanupSuite)](https://github.com/patbaumgartner/WindowsCleanupSuite/releases/latest)
[![PowerShell 5.1 and 7](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-blue.svg)](https://learn.microsoft.com/powershell/)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Turns off the background services, startup apps, telemetry, ads and AI features you do not
want on Windows 10 and 11. You pick how thorough it is and what it covers, see a preview
first, and can undo the settings afterwards.

## Quick start

Open PowerShell and run:

```powershell
irm https://raw.githubusercontent.com/patbaumgartner/WindowsCleanupSuite/main/Launcher.ps1 | iex
```

This downloads the latest release, checks its SHA-256 checksum, installs it to
`%LOCALAPPDATA%\WindowsCleanupSuite` and opens the menu. Run the same line again to update;
your backups and settings stay.

1. Choose a **level**. Start with Safe.
2. Choose the **topics**, or press Enter for the defaults.
3. Run **Preview**. It changes nothing and needs no administrator rights.
4. Run **Apply** when you are happy with the list. Windows asks for administrator rights.

Applying creates a System Restore point first and stops if that is not possible, so System
Protection must be on for the system drive.

## Levels

| Level | What you get |
|---|---|
| **1 Safe** (recommended) | Startup apps, unneeded services, telemetry, ads and temp files. Removes only promotional and discontinued apps. |
| **2 Balanced** | Safe, plus Copilot, Recall and other AI features off, and OneDrive no longer starts with Windows. |
| **3 Aggressive** | More services on demand. Also removes inbox and OEM apps many people use: Mail, Media Player, Phone Link, Sticky Notes, Spotify and others. Clears prefetch, setup logs and event logs. |
| **4 Extreme** | Aggressive, plus the App Readiness, Store broker and SMS routing services disabled, and hanging apps are closed at shutdown without asking. |

## Topics

| Topic | On by default | What it does |
|---|---|---|
| `ServicesTasks` | from level 1 | Startup apps, services (set to Manual, so they still start when needed), scheduled tasks, animations, preinstalled apps |
| `Privacy` | from level 1 | Telemetry, advertising ID, activity history, ads and suggestions in Start, Settings and Explorer |
| `PrivacySettings` | from level 1 | Personal switches such as tailored experiences and typing data |
| `Browsers` | from level 1 | Background mode, ads and promotions in Edge, Chrome, Firefox and Brave |
| `Network` | from level 1 | LLMNR and Delivery Optimization off |
| `WindowsUpdates` | from level 1 | No restart while you are signed in, no driver updates. Updates keep working |
| `PowerPlan` | from level 1 | Ultimate Performance plan and hibernation off. Battery-powered PCs keep both until level 3 |
| `DNS` | from level 1 | Flushes the DNS cache, sets the default TCP options |
| `Maintenance` | from level 1 | Temp files older than a day, browser and shader caches, Disk Cleanup, drive optimization |
| `AI` | from level 2 | Copilot, Recall, Click to Do, and AI features in Edge, Chrome, Office, Paint and Notepad |
| `OneDrive` | from level 2 | OneDrive autostart off. Your files stay |
| `ExtremeExtras` | level 4 | The three extra services listed above |
| `Desktop` | never, opt in | File extensions visible, "End task" on the taskbar, no promotions in Start; level 3: classic right-click menu |
| `Gaming` | never, opt in | Game Bar capture and background recording off |

Some items can break things people rely on: disabling the print spooler or push
notifications, static DNS servers, a full network reset. They only run with `-AllowRisky`.

## Undo

Every changed setting is saved in `Backups\` with its original value. Later runs never
overwrite that first record. Use **Undo** in the menu, or:

```powershell
.\Tools\Restore-WCSBackup.ps1 -WhatIf               # show what would be restored
.\Tools\Restore-WCSBackup.ps1                       # restore everything
.\Tools\Restore-WCSBackup.ps1 -Cleanup OneDrive     # restore one area
.\Tools\Restore-WCSBackup.ps1 -Latest               # Windows System Restore, restarts the PC
```

**What cannot be undone:**

- Removed Store apps. Reinstall them from the Microsoft Store; the restore lists their names.
- Deleted temp files, caches and event logs.
- The network reset you get with `-AllowRisky`.

## Protect what you need

Names listed under `Protect` in `Config\UserPreferences.json` are never touched. Wildcards work:

```json
{
  "Level": "Balanced",
  "Topics": ["ServicesTasks", "Privacy", "AI"],
  "Protect": ["Spotify*", "DbxSvc"],
  "AutoReRunDays": 7
}
```

Protected out of the box, at every level:

- **VPN:** FortiClient, Cisco Secure Client, other common clients and the Windows VPN services
- **Sign-in:** PIN, fingerprint, face, smart card, work and Microsoft accounts
- **Driver updates:** Intel Driver & Support Assistant, Dell Command | Update and Dell SupportAssist
- Microsoft Teams, and the notification service that tray icons depend on

Carry a setup to another PC with `-ExportConfig my-pc.json` and `-Config my-pc.json`. A
configuration file cannot switch on risky items.

## Command line

Run these from the install folder. Without `-NonInteractive` the menu opens.

```powershell
.\Runners\Run-Menu.ps1 -NonInteractive -Level 2                         # preview
.\Runners\Run-Menu.ps1 -NonInteractive -Level 2 -Topics 'AI,Privacy'    # preview two topics
.\Runners\Run-Menu.ps1 -NonInteractive -Level 2 -Apply                  # apply, asks for YES
.\Runners\Run-Menu.ps1 -NonInteractive -Level 2 -Apply -AutoApprove     # apply, no questions
```

| Option | Meaning |
|---|---|
| `-Quick` | Faster preview without the slow scans |
| `-ShowAll` | Also list what is already as it should be |
| `-AllowRisky` | Include the risky items |
| `-SavePreferences` | Remember level and topics |
| `-Config`, `-ExportConfig` | Use or write a configuration file |
| `-ScheduleDays N` | Repeat every N days; `0` stops it |
| `-ReviewBackups` | List the backup records |
| `-NoParallel`, `-MaxParallel N` | Control how many preview scans run at once |

The exit code is 0 on success and 1 when something failed. Each apply writes a log to `Logs\`.

**Scheduled runs** use your saved level and topics. The task is called
`WindowsCleanupSuite_ReRun` and runs elevated in your account while you are signed in.

**App updates:** menu action 3 updates your apps with winget or Chocolatey and then applies
the cleanup, because updates like to bring autostart entries back.

## How it compares

Checked in January 2027 against the projects' documentation and source code.

| | WindowsCleanupSuite | [Win11Debloat](https://github.com/Raphire/Win11Debloat) | [WinUtil](https://github.com/ChrisTitusTech/winutil) |
|---|---|---|---|
| Focus | Startup apps, services, privacy, upkeep | App removal and interface settings | All-round tool with app installer |
| Interface | Console menu | Graphical window | Graphical window |
| Undo | Original values, per area | Registry backup | Undo per tweak |
| WSL disk cleanup | Yes | No | No |
| Installs apps, builds Windows images | No | No | Yes |

Choose one of the others if you want a graphical interface or an app installer.

## WSL maintenance tools

Two standalone tools keep a WSL2 workstation from slowly filling the host disk. Both
support `-WhatIf`; neither is part of the Level 1-4 cleanup profile.

```powershell
# 1. Free space INSIDE a distro (regenerable caches, manifest-driven)
& '.\Tools\Clear-WSLCaches.ps1' -WhatIf          # sizes only, no deletes
& '.\Tools\Clear-WSLCaches.ps1' -List            # show every category
& '.\Tools\Clear-WSLCaches.ps1' -Category GradleCaches,npmCache
& '.\Tools\Clear-WSLCaches.ps1' -All             # include opt-in categories

# 2. Shrink the host VHDX files after deleting files inside WSL
& '.\Tools\Compact-WSLVHDX.ps1' -WhatIf          # list disks, no shutdown
& '.\Tools\Compact-WSLVHDX.ps1'                  # UAC prompt, then compact
& '.\Tools\Compact-WSLVHDX.ps1' -Distro Ubuntu -SetSparse
```

`Clear-WSLCaches` reads `Tools\WSL-Caches.psd1`: add a category there (name, description,
`DefaultOn`, and `Paths` or `Command`, plus a `PreviewCommand` for any `Command`) to
support another regenerable cache without touching code. Opt-in categories are things
that can be rebuilt but are expensive to regenerate (Android system images, downloaded
Playwright browsers). The manifest is validated on every run: paths must stay under
`$HOME`, wildcards may only appear in the final segment, duplicate names and custom
manifests are checked, and globs are expanded with `find` rather than shell word
splitting. Installed toolchains, downloaded binaries, build outputs, `node_modules`
folders, installed VS Code server extensions, Docker Desktop/buildx configuration and
workspace-specific caches are rejected by
the validator and can never be removed.

`Compact-WSLVHDX` discovers WSL2 disks from the registry, shuts WSL down, stops
`com.docker.service` while it works, compacts each VHDX with retries, and removes
orphaned `swap.vhdx` files. It asks for Administrator through UAC when needed and
relaunches itself detached if you invoke it from inside WSL (otherwise terminating
the distro would kill the script). Logs go to `Logs\WSLVHDX-*.log`.

Typical routine: clear caches first, then compact. Run the cache tool on a quiet
machine - deleting caches can slow the next build.

## Teams uses too much CPU

Start a call, share your screen, and run:

```powershell
.\Tools\Measure-Teams.ps1
```

It shows what Teams costs, what else is busy, and what is worth trying on that computer.
Measuring changes nothing. On laptops with two GPUs, compare both and keep the better one:

```powershell
.\Tools\Measure-Teams.ps1 -Gpu PowerSaving        # or HighPerformance, Default
.\Tools\Restore-WCSBackup.ps1 -Cleanup TeamsPerformance
```

On a laptop, prefer level 1 or 2. From level 3 the Ultimate Performance plan is used, which
makes more heat, and a hot laptop slows down.

## Audits

```powershell
.\Audit\Audit-State.ps1                  # what is still active
.\Audit\Audit-InstalledSoftware.ps1      # installed programs
.\Audit\Audit-RunningServices.ps1        # running services
.\Audit\Perf-Snapshot.ps1 -Phase Before  # performance snapshot for a before/after comparison
.\Audit\Check-SystemHealth.ps1 -WhatIf   # DISM and SFC; without -WhatIf they repair Windows
```

The audit inventories describe your PC. They are ignored by git and left out of release archives.

## Troubleshooting

- **"No System Restore point could be created"**: turn on System Protection for drive C
  (Start, "Create a restore point", Configure).
- **An app no longer starts with Windows**: that is intended. Turn it on again in Task Manager
  under Startup apps, or restore with `-Cleanup StartupBloat`.
- **The kDrive tray icon is missing**: the service `WpnUserService` must not be disabled. This
  suite leaves it on; after re-enabling it, sign out and in once.
- **"Some settings are managed by your organization"**: the privacy and update settings are
  policies, and Windows shows this note for them.

## Development

```
Launcher.ps1       download, verify, install, start
Runners\           Run-Menu.ps1, the entry point
Core\              engine (registry, services, backups), catalog, menu, UI, scheduler, updates
Cleanups\<Name>\   Manifest.psd1 (the data) + one script to apply + one to restore
Tools\             restore, backup review, archive builder, WSL tools
Audit\             reports
Tests\             structural, unit and smoke tests
```

To change what a cleanup does, edit its `Manifest.psd1`. Each entry has a reason that is shown
in the preview. Topics and levels are defined in `Core\WCS.Catalog.ps1`.

```powershell
.\Tests\Invoke-AllTests.ps1     # all suites at once; previews only, changes nothing
```

Scripts must run on Windows PowerShell 5.1 and PowerShell 7 and stay plain ASCII. To release,
update `VERSION` and `CHANGELOG.md` and push a tag `vX.Y.Z`.

## Credits

Ideas and data come from [Win11Debloat](https://github.com/Raphire/Win11Debloat) (MIT),
[WinUtil](https://github.com/ChrisTitusTech/winutil) (MIT),
[debloat-windows](https://github.com/JonathanFerraz/debloat-windows) (MIT),
[Sparkle](https://github.com/thedogecraft/sparkle),
[O&O ShutUp10++](https://www.oo-software.com/en/shutup10), Chainski's WindowsCleanerUtility,
Marvin700 and LeDragoX.

License: [MIT](LICENSE)
