# Recipe — 1.28.10.2-mtv.1 (armeabi-v7a OpenSSL dependency update to 3.5.10)

Baseline: published 1.28.10.1-mtv.1 zip sha256
83129bcdbd3f166ba5595005c27fe0e031082a4a01819e18d39aa616cbea9874
(`dist/gstreamer-android-1.28.10.1-mtv.1.zip`, see
RECIPE-1.28.10.1-mtv.1.md). Only armeabi-v7a libgstreamer_android.so is
relinked; arm64-v8a/x86_64, headers, java/assets and the MTV overlay
archives stay byte-identical to the baseline. Per-ABI glibconfig.h files
are carried from the baseline (verified byte-identical to the official
SDK copies).

Candidate zip sha256 (produced here, not yet published):
d462544ba808f3b8376b4248a1740266f2e6bf62cd472f6d67e114a8afb10534
(`dist/gstreamer-android-1.28.10.2-mtv.1.zip`). Full entry-hash diff of
the candidate zip against the baseline zip: 2080 entries in both, no
entries added/removed, and the only differing entries are
`artifacts/armeabi-v7a/libgstreamer_android.so` and
`artifacts/versions.txt`; the remaining 2078 entries are byte-identical.

Baseline .so sha256s (from `artifacts/*/libgstreamer_android.so` before
the relink):
- arm64-v8a bffb4846676f3b6c947edd20559793fbc074875b7095857c13154cf7ee15ffff
- armeabi-v7a c8738c1d51e6e52bcc384ec7db829ddc580401d6719e3e2a57d18cbbc5c2dd4f
- x86_64 85096d3a2775159e43a840502bb05f7258a533a7549c8401143be2dc04cda42d

New armeabi-v7a sha256:
4d345de6524820f236e8bd9530043664e0ab8616c6278b00307e28260e3d40dd.
arm64-v8a and x86_64 after the relink still hash to the baseline values
above (verified with `shasum -a 256 -c` against the pre-relink hashes).

Provenance: NDK 30.0.16248370 (`/Volumes/ExtDerivedData/Android/sdk`)
was used only for the armeabi-v7a relink (and the OpenSSL build below);
arm64-v8a/x86_64 ship the baseline bytes built for 1.28.10.1-mtv.1. Do
not rebuild those ABIs to reproduce mtv.2.
Preserve the baseline: keep the 1.28.10.1-mtv.1 artifacts tree / zip
(sha256 above) as the starting tree; the candidate differs from it only
in `armeabi-v7a/libgstreamer_android.so` and `versions.txt` (see hint
about versions.txt below).

SDK: the existing official GStreamer 1.28.10 Android universal SDK at
`sdk/` (GSTREAMER_VERSION=1.28.10 per RECIPE-1.28.10.1-mtv.1.md).
`scripts/download_gstreamer_sdk.sh` was NOT run for this release.
Overlay: mtvandroidmedia 1.28.10-mtv.1 (build/android/MANIFEST.txt
repository-commit dea0f72a1686c5a5d952eb72cb5384ec383aa553);
armeabi-v7a libgstmtvandroidmedia.a sha256
d486333c6d70100be051a7458e8180d4712fec71dce8373be23aaae3ea3229a6
(849470 bytes) — identical to the archive used for 1.28.10.1-mtv.1.

OpenSSL: official 3.5.10 tarball sha256
809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03, built
static android-arm API29 with engines by
scripts/build_openssl_armv7_3.5.10.sh (NDK 30.0.16248370). This is a
fresh clean build (not a reused install); it produced libcrypto.a
84b82074fd0baeff62451a57cdd9cb189b8a0f7ddadd5dda6873779290a04650 and
libssl.a d75ad8b27a6532a00315e99f7985dbbcaa0b8ab2b8fa3f46ec0385104c50b179
(libssl matches the previously verified static install from
1.28.9.2-mtv.2; libcrypto differs from that earlier build):
  OPENSSL_TARBALL=<official openssl-3.5.10.tar.gz> \
    scripts/build_openssl_armv7_3.5.10.sh <workdir> <prefix>
(The script requires ANDROID_HOME/ANDROID_NDK_HOME pointing at an SDK
with ndk/30.0.16248370; the tarball sha256 is verified by the script.)

Relink (the build script supports --abi, verified in its header) and
packaging, exactly as run:
  cp <prefix>/lib/libcrypto.a <prefix>/lib/libssl.a sdk/armv7/lib/
  rm -rf .build-tmp/armeabi-v7a artifacts/armeabi-v7a/libgstreamer_android.so \
         artifacts-debug/armeabi-v7a/libgstreamer_android.so
  ANDROID_HOME=<sdk with ndk/30.0.16248370> \
  MTV_PLUGINS_OVERLAY_ROOT=/Users/bastian/DEV/personal/mtv-gstreamer-plugins/build/android \
    scripts/build_gstreamer_so.sh --force --abi armeabi-v7a
  printf '1.28.10.2-mtv.1\n' > VERSION
  scripts/package_release.sh

Verification of the relinked armeabi-v7a .so:
- `strings` contains `OpenSSL 3.5.10 1 Dec 2026` and no `OpenSSL 3.5.0`.
- 16KB page-size check (llvm-readelf from NDK 30.0.16248370,
  `toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-readelf -lW`):
  all 4 LOAD segments have Align 0x4000 (>= 0x4000), so the .so is
  16KB-compatible.

versions.txt hint: unlike 1.28.9.2-mtv.2 (where versions.txt was only
appended to), the single-ABI relink regenerates `artifacts/versions.txt`
via scripts/build_gstreamer_so.sh: `ABIs:` now lists only armeabi-v7a,
`BuildDate:` is the relink date, and the overlay git SHA/tag lines are
resolved by `git -C` in the current mtv-gstreamer-plugins checkout
(0d35676988e07fce53eb69f8bea9e42f7d09202f /
mtvandroidmedia-1.28.9-mtv.1-7-g0d35676 at build time) rather than the
MANIFEST repository-commit above. The overlay binary itself is the
1.28.10-mtv.1 archive (sha256 above), so this affects provenance text
only, not code.

Two-run relink bit-reproducibility is not claimed for mtv.2 (one relink
run); `scripts/package_release.sh` zips the candidate artifacts tree as
`dist/gstreamer-android-1.28.10.2-mtv.1.zip` (+ `.sha256` sidecar).

Publishing order (per AGENTS.md): Maven package first, then the GitHub
Release zip as fallback. (Not done for this candidate.)
