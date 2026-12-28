# AGENTS.md

## Sync rule

Any change that produces a new `VERSION` requires publishing the Maven package
(`cl.multiviewtv.gstreamer:gstreamer-android-prebuilt:<VERSION>@zip`).
The GitHub Release zip remains valid as a fallback, but the derived prebuilt
must never drift out of sync with `VERSION`.

- Registry: `https://maven.pkg.github.com/bastianX6/gstreamer-android-binaries`
- New `VERSION` => run the full flow below and publish both artifacts.

## Canonical publish flow (one place — follow exactly)

Publishing to Maven is **irreversible**: a published version can never be
overwritten or reused. A GitHub Release, by contrast, can be deleted and
recreated. So: **GitHub Release first, Maven second**, and never re-package
between them.

1. **Package once and verify.** Build, then package exactly once:

   ```bash
   scripts/download_gstreamer_sdk.sh
   scripts/build_gstreamer_so.sh
   scripts/package_release.sh
   shasum -a 256 -c dist/gstreamer-android-<VERSION>.zip.sha256
   ```

   Record the resulting hash. From here on the zip in `dist/` is frozen:
   do not re-run `package_release.sh` (each re-zip changes the bytes/hash).

2. **GitHub Release first (deletable/recreatable):**

   ```bash
   scripts/publish_github_release.sh --tag <VERSION> --skip-build
   ```

   `--skip-build` uploads the existing `dist/` zip + `.sha256` sidecar
   unchanged (verified with `shasum -c`; missing/mismatched sidecar aborts).
   Use `--skip-build --dry-run` to prove the preparation steps leave the
   zip hash unchanged before publishing for real.

3. **Maven second (immutable):**

   ```bash
   scripts/publish_maven_package.sh --version <VERSION> --skip-build
   ```

   Same `--skip-build` contract: existing zip + sidecar uploaded unchanged.

4. **Compare all three hashes — they must be equal:**

   - local sidecar: `dist/gstreamer-android-<VERSION>.zip.sha256`
   - GitHub Release asset digest (`gh api` on the release assets,
     `digest` field, `sha256:<hash>`)
   - Maven download: the published zip (and its `sha256` classifier file)
     fetched from `https://maven.pkg.github.com/bastianX6/gstreamer-android-binaries`

   If any differ, stop: never reuse that `VERSION` — bump `VERSION`, go to
   step 1, and publish under the new version only.

## Security and derived outputs

- Never commit tokens. Publish with `GITHUB_TOKEN` (or `GH_PACKAGES_TOKEN`)
  with `write:packages` scope, provided via environment or CI secrets.
  Consumers only need `read:packages`.
- Never commit derived outputs: `artifacts/`, `dist/`, `sdk/`.
