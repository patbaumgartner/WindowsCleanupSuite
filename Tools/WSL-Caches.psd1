# WSL cache categories used by Tools\Clear-WSLCaches.ps1.
#
# Each category has:
#   Name          unique identifier (-Category accepts these, comma-separated)
#   Description   one-line explanation shown by -List and during a run
#   DefaultOn     $true = included by default, $false = only with -All/-Category
#   Paths         shell paths or globs under the distro's $HOME (POSIX shell)
#   Command       optional shell snippet for cases a path list cannot express
#   PreviewCommand  optional -WhatIf version of Command (should only measure)
#
# User data is deliberately absent: SDKMAN candidates (installed JDKs), Android
# debug.keystore/AVD configs, VS Code User settings, opencode/kilo state DBs and
# sandboxes are NOT caches and must never be added here.
#
# Never add installed toolchains, downloaded binaries, build outputs,
# node_modules folders, installed VS Code server extensions, Docker Desktop or
# buildx configuration, or workspace-specific caches (for example the Synology
# hermes-agent uv cache) here. They are expensive or impossible to recreate and
# must never be removed by this tool, not even via -All or -Category.

@{
    Version = 1

    Categories = @(
        @{
            Name = 'GradleCaches'
            Description = 'Gradle dependency/build caches, Kotlin DSL scripts, wrapper distributions'
            DefaultOn = $true
            Paths = @(
                '$HOME/.gradle/caches',
                '$HOME/.gradle/wrapper/dists',
                '$HOME/.gradle/native-build-tools',
                '$HOME/.gradle/native',
                '$HOME/.gradle/.tmp',
                '$HOME/.gradle/kotlin-profile',
                '$HOME/.gradle/notifications',
                '$HOME/.gradle/undefined-build'
            )
        }
        @{
            Name = 'GradleDaemonLogs'
            Description = 'Gradle daemon logs (skip while a build is running)'
            DefaultOn = $true
            Paths = @('$HOME/.gradle/daemon')
        }
        @{
            Name = 'KotlinCaches'
            Description = 'Kotlin daemon/profile metadata and global cache folders'
            DefaultOn = $true
            Paths = @(
                '$HOME/.kotlin',
                '$HOME/.local/share/kotlin',
                '$HOME/.cache/kotlin*'
            )
        }
        @{
            Name = 'MavenCaches'
            Description = 'Maven local repository and wrapper distributions'
            DefaultOn = $true
            Paths = @('$HOME/.m2/repository', '$HOME/.m2/wrapper')
        }
        @{
            Name = 'npmCache'
            Description = 'npm content cache, npx cache, logs and node-gyp headers'
            DefaultOn = $true
            Paths = @(
                '$HOME/.npm/_cacache',
                '$HOME/.npm/_npx',
                '$HOME/.npm/_logs',
                '$HOME/.npm/_prebuilds',
                '$HOME/.npm/node-sass',
                '$HOME/.cache/node-gyp'
            )
        }
        @{
            Name = 'BunCache'
            Description = 'Bun package install cache'
            DefaultOn = $true
            Paths = @('$HOME/.bun/install/cache')
        }
        @{
            Name = 'YarnPnpmCorepack'
            Description = 'Yarn/Corepack downloads and pnpm store (config kept)'
            DefaultOn = $true
            Paths = @(
                '$HOME/.cache/node/corepack/v1/yarn',
                '$HOME/.cache/yarn',
                '$HOME/.local/share/pnpm/store'
            )
        }
        @{
            Name = 'SdkmanInstallers'
            Description = 'Stale SDKMAN download archives and temp files (installed versions kept)'
            DefaultOn = $true
            Paths = @('$HOME/.sdkman/tmp', '$HOME/.sdkman/archives')
        }
        @{
            Name = 'CargoCaches'
            Description = 'Rust/Cargo registry sources, index and git checkouts'
            DefaultOn = $true
            Paths = @('$HOME/.cargo/registry', '$HOME/.cargo/git', '$HOME/.cargo/.global-cache')
        }
        @{
            Name = 'GoCaches'
            Description = 'Go build cache and downloaded module cache (go/bin kept)'
            DefaultOn = $true
            Paths = @('$HOME/.cache/go-build', '$HOME/go/pkg/mod/cache')
        }
        @{
            Name = 'NugetCache'
            Description = 'NuGet global package folder (NuGet config kept)'
            DefaultOn = $true
            Paths = @('$HOME/.nuget/packages')
        }
        @{
            Name = 'UvCache'
            Description = 'uv wheel/sdist/index caches under the standard cache location'
            DefaultOn = $true
            Paths = @('$HOME/.cache/uv', '$HOME/.local/share/uv/cache')
        }
        @{
            Name = 'PipPipxMetadata'
            Description = 'pip and pipx HTTP caches (venvs themselves kept)'
            DefaultOn = $true
            Paths = @('$HOME/.cache/pip', '$HOME/.cache/pipx')
        }
        @{
            Name = 'AndroidCaches'
            Description = 'Android build/cache folders only (SDK platforms, NDK and AVDs kept)'
            DefaultOn = $true
            Paths = @('$HOME/.android/cache', '$HOME/.android/build-cache', '$HOME/.android/.temp')
        }
        @{
            Name = 'VSCodeServerCache'
            Description = 'VS Code server VSIX, profile and log caches (User data/extensions kept)'
            DefaultOn = $true
            Paths = @(
                '$HOME/.vscode-server/data/CachedExtensionVSIXs',
                '$HOME/.vscode-server/data/CachedProfilesData',
                '$HOME/.vscode-server/data/logs'
            )
        }
        @{
            Name = 'PlatformIOCache'
            Description = 'PlatformIO internal cache (platform packages/toolchains kept)'
            DefaultOn = $true
            Paths = @('$HOME/.platformio/.cache')
        }
        @{
            Name = 'MiscCaches'
            Description = 'Copilot package, browser, TypeScript, font, gh and Java index caches'
            DefaultOn = $true
            Paths = @(
                '$HOME/.cache/copilot/pkg',
                '$HOME/.cache/google-chrome-headless',
                '$HOME/.cache/typescript',
                '$HOME/.cache/fontconfig',
                '$HOME/.cache/gh',
                '$HOME/.pdfbox.cache',
                '$HOME/.sts-jandex'
            )
        }
        @{
            Name = 'PythonBytecode'
            Description = 'Python __pycache__ folders under GitHub repositories'
            DefaultOn = $true
            Command = 'find "$HOME" -type d -name __pycache__ -prune -exec rm -rf -- {} +'
            PreviewCommand = 'find "$HOME" -type d -name __pycache__ -prune -exec du -sh -- {} +'
        }
        @{
            Name = 'AndroidSystemImages'
            Description = 'Opt-in: Android emulator system images (expensive to redownload)'
            DefaultOn = $false
            Paths = @('$HOME/Android/Sdk/system-images')
        }
        @{
            Name = 'PlaywrightCache'
            Description = 'Opt-in: downloaded Playwright browser revisions (may be version-pinned)'
            DefaultOn = $false
            Paths = @('$HOME/.cache/ms-playwright')
        }
    )
}
