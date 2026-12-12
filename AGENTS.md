# AGENTS.md

## Sync rule

Any change that produces a new `VERSION` requires publishing the Maven package
(`cl.multiviewtv.gstreamer:gstreamer-android-prebuilt:<VERSION>@zip`).
The GitHub Release zip remains valid as a fallback, but the derived prebuilt
must never drift out of sync with `VERSION`.

- Registry: `https://maven.pkg.github.com/bastianX6/gstreamer-android-binaries`
- New `VERSION` => run the full flow and publish (Maven first, Release zip as fallback).

## Build / publish flow

Run in order:

```bash
scripts/download_gstreamer_sdk.sh
scripts/build_gstreamer_so.sh
scripts/package_release.sh
scripts/publish_github_release.sh
```

Publish the Maven package with `scripts/publish_maven_package.sh`.

## Security and derived outputs

- Never commit tokens. Publish with `GITHUB_TOKEN` (or `GH_PACKAGES_TOKEN`)
  with `write:packages` scope, provided via environment or CI secrets.
  Consumers only need `read:packages`.
- Never commit derived outputs: `artifacts/`, `dist/`, `sdk/`.
