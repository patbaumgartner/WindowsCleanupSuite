# Roadmap and handover

Open work after 1.5.0, written for whoever continues, including an agent session that
starts without any history. State: 2027-01-02, merged to `main`,
not released. Check the facts
below against the code before relying on them, and delete an item when it is done.

## Rules to keep

- **Never run an apply on a real PC without the owner's explicit go-ahead.** Use previews
  (no `-Apply`, or `-WhatIf`) or a virtual machine.
- **VPN, sign-in and driver updates must keep working** at every level: FortiClient, Cisco,
  the Windows VPN, Windows Hello, smart cards, Intel DSA, Dell Command Update, Dell
  SupportAssist. The list is `Get-SuiteEssentialPatterns` in `Core/CleanupEngine.ps1`; the
  "Essential" checks in `Tests/Invoke-UnitTests.ps1` enforce it. Extend both together.
- Microsoft Teams stays installed, and applying must not close it.
- Every change needs a backup and a restore. Use `Set-WCSRegistryEntry`,
  `Invoke-SuiteRegistryEntry` and `Invoke-SuiteServiceEntry`, which do that.
- Code must run on Windows PowerShell 5.1 and PowerShell 7. Script files: ASCII, LF, no BOM.
- Keep the CI job named `validate`: branch protection on `main` requires it.
- No machine inventories, user names or personal settings in the repository. It is public.

## How to work on it

Run all tests (about a minute or two, changes no Windows settings), once per shell:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File Tests\Invoke-AllTests.ps1
pwsh       -NoProfile -ExecutionPolicy Bypass -File Tests\Invoke-AllTests.ps1
```

CI runs on pull requests and on `main`. For another branch:
`gh workflow run ci.yml --ref <branch>`.

To add a cleanup, copy `Cleanups/Gaming` (the smallest complete example), then update:

1. `Get-SuiteCleanupNames` in `Core/CleanupEngine.ps1` (order of applying; undo is reversed)
2. the topic in `Core/WCS.Catalog.ps1`
3. `$expectedCleanups` and `$entriesKey` in `Tests/Invoke-SuiteTests.ps1`
4. the topic list in `Tests/Invoke-SmokeTests.ps1`
5. the topic table in `README.md`, and `CHANGELOG.md`

## What has not been verified

The tests cover structure, unit behavior and previews. These have never run for real:

- applying a level, and undoing it, on a whole system
- the administrator prompt, creating a restore point, registering the scheduled task
- removing apps, Disk Cleanup
- `Tools/Measure-Teams.ps1` during an actual Teams call (the measuring was tried on other
  programs, and setting and undoing a value was tried on a test registry key)

## Open work, most important first

### 1. Test apply and undo on a real system

**Why:** the largest remaining risk. Everything else is less urgent.

**How:** use a Windows 11 virtual machine with a snapshot, and later a laptop.

1. Record services (name, start type, state), scheduled tasks (path, state), Run keys,
   installed apps and the registry values named in the manifests.
2. Apply level 1: `Runners\Run-Menu.ps1 -NonInteractive -Level 1 -Apply -AutoApprove`
   in an elevated shell. Restart. Record again.
3. Apply a second time. It should report nothing left to change.
4. Undo with `Tools\Restore-WCSBackup.ps1`. Restart. Record again and compare with step 1.
5. Repeat for levels 2, 3 and 4, each from a clean snapshot.

Check by hand after each apply: VPN connects, PIN and fingerprint sign-in, Wi-Fi, sound,
printing, Windows Update search, Intel and Dell update tools, a Teams call with sharing.

**Done when:** levels 1 and 2 come back identical after undo, apart from listed exceptions
(removed apps, deleted temp files), and the exceptions are in the README.

**Then automate it:** a `workflow_dispatch` job on `windows-latest` can apply and undo
registry-only topics such as `Gaming`, `Desktop` and `Browsers`, because the runner is
discarded afterwards. Do not make it part of `validate` until it is reliable.

### 2. Lower the cost of Teams screen sharing on laptops

**Why:** the owner's biggest complaint. No official fix was found, so measure first.

**How:** share the screen in a call and run `Tools\Measure-Teams.ps1 -Seconds 60` once per
row. Change one thing at a time and restart Teams after a GPU change.

| Run | Change |
| --- | --- |
| A | Nothing (baseline, run it twice to see the normal variation) |
| B | One window shared instead of the whole screen |
| C | Background effects and incoming video off |
| D | `-Gpu PowerSaving`, if there are two GPUs |
| E | `-Gpu HighPerformance`, if there are two GPUs |
| F | External monitor disconnected, or a lower resolution |
| G | Teams in the browser instead of the app |

Open questions:

- **Does `-Gpu` have any effect?** It writes `<PackageFamilyName>!MSTeams` to
  `HKCU:\Software\Microsoft\DirectX\UserGpuPreferences`. Teams draws through
  `msedgewebview2.exe`, which may ignore that entry. Look at the "GPU engine" column in Task
  Manager. If it has no effect, test an entry for the full path of `msedgewebview2.exe`. That
  path contains a version number and the entry affects every app that uses WebView2. If
  neither works, remove the parameter.
- **Is the load in Teams at all?** If `dwm`, an antivirus or a VPN process is the busiest,
  Teams settings will not help. Measure with and without the VPN. Run the tool elevated:
  without administrator rights, Windows hides the CPU time of some processes.
- **Is the GPU encoding the video?** A `VideoEncode` line suggests hardware encoding. If it
  is missing, check the graphics driver first.

**Done when:** the README names only the steps that made a measured difference, with numbers.
Add a `Teams` topic only if a setting proves itself. It must be opt-in and off at all levels.

### 3. Do not block driver updates on PCs without a vendor tool

**Why:** the `WindowsUpdates` topic is on by default from level 1 and stops drivers from
Windows Update. Without Intel DSA or a Dell tool, such a PC gets no driver updates.

**How:** the three entries are `ExcludeWUDriversInQualityUpdate`, `ExcludeWUDrivers` and
`SearchOrderConfig` in `Cleanups/WindowsUpdates/Manifest.psd1`. Simplest option: raise them
to `Level = 3`. Alternative: apply them only when a vendor tool is installed.

**Done when:** a level 1 preview no longer lists them (or only with a vendor tool), a test
covers it, and the topic description in the catalog and README matches.

### 4. Smaller items

- **Misleading undo message.** `Restore-WCSBackup.ps1 -Cleanup TeamsPerformance` works but
  prints "no longer part of the suite", because every backup folder that is not a cleanup is
  treated as a leftover. Give tools' backups their own wording.
- **Backups live inside the suite folder.** Someone who unpacks a zip by hand and later
  deletes the folder loses the undo data. Consider one fixed place such as
  `%LOCALAPPDATA%\WindowsCleanupSuite\Backups`, and move existing backups there.
  `Get-SuiteBackupRoot` is the main place, but `Tools/Restore-WCSBackup.ps1` also builds the
  path itself; search for `Backups` before changing it.
- **Duplicate protection lists.** Several patterns in `Cleanups/*/Manifest.psd1` now repeat
  the built-in list. Remove only those that `Get-SuiteEssentialPatterns` covers; the unit
  tests show whether something was lost.
- **Linter warnings.** CI fails only on PSScriptAnalyzer errors. Review the warnings, fix
  the useful ones, and exclude the rest in a settings file with a reason for each.

### 5. Optional: a graphical window

Only if the owner wants it. Build it with WPF from PowerShell, so nothing has to be
installed. Read levels and topics from `Core/WCS.Catalog.ps1` and start
`Runners/Run-Menu.ps1 -NonInteractive` as a separate process. Do not put cleanup logic in the
window. Start with preview only.

## Releasing 1.5.0

Blocked on the owner's laptop test (item 1, levels 1 and 2).

1. In a pull request, replace "Unreleased" with the date in the `## [1.5.0]` heading of `CHANGELOG.md`. Keep the
   version in the heading: `release.yml` reads that section and compares the tag to `VERSION`.
   Wait for `validate`. The repository allows rebase merges only.
2. After the merge, push the tag `v1.5.0`. This publishes the release.
3. Run the one-line launcher from the README and check that it installs 1.5.0.

**Decision for the owner:** two machine inventories (`Audit/*-20261120.csv`) were deleted, but
they remain in the git history and under the tag `v1.4.0`. Removing them means rewriting
public history and replacing that release. Do not do this without being asked.
