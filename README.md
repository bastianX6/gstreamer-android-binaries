# gstreamer-android-binaries

Pre-built `libgstreamer_android.so` for Android, packaged for use as a GitHub Release asset.

## Overview

This repository builds and publishes `libgstreamer_android.so` for three Android ABIs:
- `arm64-v8a`
- `armeabi-v7a`
- `x86_64`

The binaries avoid building GStreamer from source on every CI run.

## Versions

| Component | Version |
|---|---|
| GStreamer | 1.28.10 |
| Android NDK | 30.0.16248370 (all ABIs relinked for 1.28.10.5-mtv.1) — see `RECIPE-1.28.10.5-mtv.1.md` |
| APP_PLATFORM | android-29 |
| APP_STL | c++_shared |

## Usage

Download the latest release asset and extract it. The zip contains:
- `arm64-v8a/libgstreamer_android.so`
- `armeabi-v7a/libgstreamer_android.so`
- `x86_64/libgstreamer_android.so`
- `java/` — GStreamer Java sources
- `assets/` — SSL certs, fontconfig
- `versions.txt` — Build metadata

## Android consumption

### Option A — Maven (recommended)

Add the GitHub Packages repository and the prebuilt dependency:

**Kotlin DSL (`build.gradle.kts`):**

```kotlin
repositories {
    maven {
        url = uri("https://maven.pkg.github.com/bastianX6/gstreamer-android-binaries")
        credentials {
            username = System.getenv("GITHUB_ACTOR")
            password = System.getenv("GITHUB_TOKEN")
        }
    }
}

dependencies {
    implementation("cl.multiviewtv.gstreamer:gstreamer-android-prebuilt:1.28.10.5-mtv.1@zip")
}
```

**Groovy (`build.gradle`):**

```groovy
repositories {
    maven {
        url 'https://maven.pkg.github.com/bastianX6/gstreamer-android-binaries'
        credentials {
            username = System.getenv('GITHUB_ACTOR')
            password = System.getenv('GITHUB_TOKEN')
        }
    }
}

dependencies {
    implementation 'cl.multiviewtv.gstreamer:gstreamer-android-prebuilt:1.28.10.5-mtv.1@zip'
}
```

> **Note:** GitHub Packages requires authentication with `read:packages` scope even for public repositories (requests without a token fail with 401/403). Never commit tokens to the repo — use `gradle.properties`, environment variables, or CI secrets instead.

To publish the package, run `scripts/publish_maven_package.sh --version <VERSION> --skip-build` with `GITHUB_TOKEN` (or `GH_PACKAGES_TOKEN`) set — after the GitHub Release, per the canonical flow in `AGENTS.md`.

### Option B — Release zip (fallback)

Manual download is deprecated in favor of Maven but remains valid: grab the `gstreamer-android-1.28.10.5-mtv.1.zip` asset plus its `.sha256` from the `1.28.10.5-mtv.1` release, then extract it as described in [Usage](#usage).

## Building

```bash
# 1. Download and patch the GStreamer SDK (~970 MB)
scripts/download_gstreamer_sdk.sh

# 2. Build .so for all 3 ABIs
scripts/build_gstreamer_so.sh

# 2a. Build with the MTV plugin overlay. An overlay build IS publishable when
#     MTV_PLUGINS_OVERLAY_ROOT points at a clean checkout of
#     mtv-gstreamer-plugins at a pinned tag (e.g. mtvandroidmedia-1.28.9-mtv.1)
#     and versions.txt records the plugin tag/SHA (the build script appends
#     `git rev-parse HEAD` when missing). Any other overlay build is local
#     testing only — VERSION untouched:
#   MTV_PLUGINS_OVERLAY_ROOT=$HOME/DEV/personal/mtv-gstreamer-plugins/build/android \
#     scripts/build_gstreamer_so.sh --force --abi arm64-v8a,armeabi-v7a
# Optional envs: MTV_PLUGINS_OVERLAY_ROOT (<abi>/ overlay root),
# MTV_EXTRA_PLUGINS (default "mtvandroidmedia" when the overlay root is set),
# ABIS (override the ABI list from config/gstreamer.env).

# 3. Package into zip (exactly once — record the SHA256 from the sidecar;
#    never re-package afterwards, each re-zip changes the hash)
scripts/package_release.sh
shasum -a 256 -c dist/gstreamer-android-<VERSION>.zip.sha256

# 4. Publish GitHub Release FIRST (deletable/recreatable). --skip-build uploads
#    the existing dist zip + .sha256 sidecar unchanged (verified, never re-zipped)
scripts/publish_github_release.sh --tag <VERSION> --skip-build

# 5. Publish the Maven package SECOND (immutable — a version can never be
#    reused or overwritten). Then compare local sidecar, GitHub asset digest
#    and the Maven-downloaded zip/sha256: all three hashes must be equal.
scripts/publish_maven_package.sh --version <VERSION> --skip-build
```

See `AGENTS.md` ("Canonical publish flow") for the full procedure.

## Structure

```
gstreamer-android-binaries/
  VERSION                   # e.g. "1.28.9.1"
  config/
    gstreamer.env           # Pinned versions
    plugins.mk              # GStreamer plugin list
    Application.mk          # APP_STL, APP_PLATFORM
  scripts/
    download_gstreamer_sdk.sh
    build_gstreamer_so.sh
    package_release.sh
    publish_github_release.sh
  artifacts/                # Build output (gitignored)
  dist/                     # Release zip (gitignored)
  sdk/                      # GStreamer SDK (gitignored)
```