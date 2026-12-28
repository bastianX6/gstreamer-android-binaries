# Recipe — 1.28.10.5-mtv.1 (both MTV overlays from merged mtv-gstreamer-plugins main)

Baseline: published 1.28.10.4-mtv.1 artifacts (see RECIPE-1.28.10.4-mtv.1.md).
This release relinks all three ABIs with both static overlays
(`mtvandroidmedia` + `mtvamcsink`) rebuilt from the merged
mtv-gstreamer-plugins `origin/main`, so `libgstreamer_android.so` carries
the MR 4 `mtvamcsink` fixes (discard unmatched codec outputs, release
orphaned frames) that were already in the tested local tree at 9e9a375.
The GPL prune of `a52dec`/`dtsdec` from 1.28.10.3-mtv.1 is retained.
No `scripts/download_gstreamer_sdk.sh` was run; the existing SDK,
including the custom OpenSSL 3.5.10 `sdk/armv7/lib/libcrypto.a`, is reused
(see OpenSSL below). `scripts/build_gstreamer_so.sh` and
`config/plugins.mk` are unchanged from 1.28.10.4-mtv.1 (MTV_OVERLAY_LIBS
loop and GPL prune already in place); only `VERSION` and this recipe change.

Plugin provenance: mtv-gstreamer-plugins MR 4
(`feature/mtvamcsink-android-1.28.10` into `main`, merge commit
`d3da0a6dad89c821611a1e3b01a079822824b8fe`) is merged:
`git merge-base --is-ancestor origin/feature/mtvamcsink-android-1.28.10
origin/main` succeeds, and
`git diff 9e9a375 origin/main -- android/plugins/mtvamcsink/src` is empty
(tested code = merged code). Annotated tag
`mtvamcsink-1.28.10-mtv.1` (tag object
`ed54d2e0a8c9f44ee8189f8e69c3a3a38ce34df9`, pointing at `d3da0a6`) was
created on `origin/main` HEAD and pushed as the only push to that repo
(`git ls-remote origin refs/tags/mtvamcsink-1.28.10-mtv.1^{}` ->
`d3da0a6dad89c821611a1e3b01a079822824b8fe`). The plugins were built from a
detached checkout of `origin/main` at `d3da0a6`; the local `main` branch
was left untouched at `9e9a375` (old, pre-merge history).

Published 1.28.10.4-mtv.1 .so sha256s (from RECIPE-1.28.10.4-mtv.1.md):
- arm64-v8a 84461b4f11910ad3bf7d68762bb116be8956f9e0cf85c9e0a554e1ce4adb7673
- armeabi-v7a d32226f650908181c28c56829e28ac673b04a2d65990cef452f73b796021a39b
- x86_64 e938cd26351a91bfda3faa0b3927da901fd0ced6142aa61fe9a4991d413a46ad

The pre-rebuild `artifacts/` tree (backed up to
`$TMPDIR/opencode/bin1/backup/artifacts` before cleaning; not the
published .4 zip) hashed to arm64-v8a
`4fc957e1a6e182d8359ab5ba15d6fdadd20f7bb76a91d0d63db18cbc6fb11f44`,
armeabi-v7a `9c66c85764e84c18873df68425e7d475c8baf690cf729a80bdc9b8d811760df9`,
x86_64 `f35ee4913c2b50008fb7c59602911c5bfbd29f6f610fa3f234ea46af0eeede90`.

New .so sha256s (1.28.10.5-mtv.1):
- arm64-v8a 56e2caebc57a8668ee38429f7c301b9fb8740190174c061c7869b3fc05937b83 (35145944 bytes)
- armeabi-v7a 9c66c85764e84c18873df68425e7d475c8baf690cf729a80bdc9b8d811760df9 (28859376 bytes)
- x86_64 11a0b4758c0498a82a549cf7fe0cfcbb702285a3bf1596ef4d973f62ea3d8a6f (38748000 bytes)

Zip sha256:
- `072047472af6b3cafb1561fc001e67f81d2d38adaf3bc0e8c91a9d8de3130fdc`
  (`dist/gstreamer-android-1.28.10.5-mtv.1.zip`, 57659219 bytes).
  Candidate only — NOT published by this recipe (no GitHub Release, no
  Maven upload, no push of this repo).

SDK: existing official GStreamer 1.28.10 Android universal SDK at `sdk/`
(GSTREAMER_VERSION=1.28.10). No download run (a download would restore
stock OpenSSL 3.5.0 into `sdk/armv7/lib/`).

OpenSSL (the armv7 crash fix, RECIPE-1.28.10.2-mtv.1.md): verified in
place before the relink, no rebuild needed:
- `sdk/armv7/lib/libcrypto.a` sha256
  `84b82074fd0baeff62451a57cdd9cb189b8a0f7ddadd5dda6873779290a04650`,
  `strings` -> `OpenSSL 3.5.10 1 Dec 2026` (matches the 1.28.10.2 build).
- `sdk/armv7/lib/libssl.a` sha256
  `d75ad8b27a6532a00315e99f7985dbbcaa0b8ab2b8fa3f46ec0385104c50b179`.
- arm64/x86_64 report stock `OpenSSL 3.5.0 8 Apr 2025` in
  `sdk/arm64/lib/libcrypto.a`
  (`f005cf38d8f8fa2b7085235579e68ac2c140aea0ffa7a72e820d4e7117df1ef3`) and
  `sdk/x86_64/lib/libcrypto.a`
  (`171fc218de6b79732b1ee984a705eb14e230295b2d2181bd0ca701b157f07b3a`);
  the documented custom-OpenSSL fix is armeabi-v7a only, so those ABIs
  are intentionally left stock.
If the armv7 check fails, rebuild with
`scripts/build_openssl_armv7_3.5.10.sh` and copy
`<prefix>/lib/libcrypto.a`/`libssl.a` into `sdk/armv7/lib/` as
RECIPE-1.28.10.2-mtv.1.md describes — do not re-download the SDK.

Overlays (mtv-gstreamer-plugins `build/android`, version 1.28.10-mtv.1,
repository-commit `d3da0a6dad89c821611a1e3b01a079822824b8fe` for both):
- mtvandroidmedia: library `libgstmtvandroidmedia`, register
  `gst_plugin_mtvandroidmedia_register`; archives arm64-v8a
  `d35f2693ca476c71383ac6f2cfc7f91fa16a5907de8058d5eb9e84f3e22607d5`,
  armeabi-v7a `d486333c6d70100be051a7458e8180d4712fec71dce8373be23aaae3ea3229a6`,
  x86_64 `2fddc7f2572edd537d5edf9da60c71495a00f49c6e4ddecf4fd2724bcc71e46c`
  (build/android/MANIFEST-mtvandroidmedia.txt).
- mtvamcsink: library `libgstmtvamcsink`, register
  `gst_plugin_mtvamcsink_register`, DISTINCT `mvsink_` prefix; archives
  arm64-v8a `f6635ad0213003c78956021b0712004c3eb4a8775312740477d0a56203561165`,
  armeabi-v7a `41cf8755d1171d8bc23c9b2181adddfdce2090374123d5af90cefff2a10aefbd`,
  x86_64 `0d13140f1c339dc10f7e683342a5195c609220c1acc3dfd258c9c138aa80d4fe`
  (build/android/MANIFEST-mtvamcsink.txt). Archive hashes are unchanged
  from the pre-merge local builds because the merged `src/` is identical.

Changes and commands, exactly as run:
  cd /Users/bastian/DEV/personal/mtv-gstreamer-plugins
  git fetch origin
  git checkout --detach origin/main   # d3da0a6; local main untouched
  git tag -a mtvamcsink-1.28.10-mtv.1 -m "..." && git push origin mtvamcsink-1.28.10-mtv.1
  ANDROID_HOME=/Volumes/ExtDerivedData/Android/sdk \
  NDK_VERSION=30.0.16248370 \
  GSTREAMER_ANDROID_SDK=/Users/bastian/DEV/personal/gstreamer-android-binaries/sdk \
    bash android/scripts/build-android.sh --plugin mtvamcsink --abi all --api 29
  # OK per ABI, warnings=0 (NM gate: no intersection with stock
  # libgstandroidmedia.a), DONE warnings total: 0
  ANDROID_HOME=/Volumes/ExtDerivedData/Android/sdk \
  NDK_VERSION=30.0.16248370 \
  GSTREAMER_ANDROID_SDK=/Users/bastian/DEV/personal/gstreamer-android-binaries/sdk \
    bash android/scripts/build-android.sh --plugin mtvandroidmedia --abi all --api 29
  # OK per ABI, warnings=0, DONE warnings total: 0
  cd /Users/bastian/DEV/personal/gstreamer-android-binaries
  cp -R artifacts "$TMPDIR/opencode/bin1/backup/"
  printf '1.28.10.5-mtv.1\n' > VERSION
  rm -rf .build-tmp/arm64-v8a .build-tmp/armeabi-v7a .build-tmp/x86_64 \
    artifacts/arm64-v8a/libgstreamer_android.so \
    artifacts/armeabi-v7a/libgstreamer_android.so \
    artifacts/x86_64/libgstreamer_android.so \
    artifacts-debug/arm64-v8a/libgstreamer_android.so \
    artifacts-debug/armeabi-v7a/libgstreamer_android.so \
    artifacts-debug/x86_64/libgstreamer_android.so
  ANDROID_HOME=/Volumes/ExtDerivedData/Android/sdk \
  MTV_EXTRA_PLUGINS="mtvandroidmedia mtvamcsink" \
  MTV_OVERLAY_LIBS="gstmtvandroidmedia gstmtvamcsink" \
  MTV_PLUGINS_OVERLAY_ROOT=/Users/bastian/DEV/personal/mtv-gstreamer-plugins/build/android \
    scripts/build_gstreamer_so.sh --force
  scripts/package_release.sh

Verification of the rebuilt .so files (all gates pass):
- `llvm-nm -D`: `gst_plugin_mtvamcsink_register` AND
  `gst_plugin_mtvandroidmedia_register` present in all three ABIs.
- `strings`: `amcvideosink` (1 per ABI) and `discarding unmatched`
  (1 per ABI, the MR 4 fix from gst-amc-video-decoder.c:1073) present in
  all three ABIs; `a52dec`/`dtsdec` strings and
  `gst_plugin_a52dec_register`/`gst_plugin_dtsdec_register` absent (0)
  in all three ABIs (GPL prune retained).
- armeabi-v7a `strings`: `OpenSSL 3.5.10 1 Dec 2026`, no `OpenSSL 3.5.0`.
  arm64-v8a/x86_64 `strings`: stock `OpenSSL 3.5.0 8 Apr 2025` (expected;
  fix is armv7 only).
- 16KB page-size check (llvm-readelf from NDK 30.0.16248370):
  all 4 LOAD segments in all three ABIs have Align 0x4000.
- artifacts/versions.txt: `GStreamer: 1.28.10`,
  `ABIs: arm64-v8a armeabi-v7a x86_64`,
  `MTV plugins overlay git SHA: d3da0a6dad89c821611a1e3b01a079822824b8fe`,
  `MTV plugins overlay git tag: mtvamcsink-1.28.10-mtv.1`.
- Zip: `shasum -a 256 -c` of the `.sha256` sidecar OK; extracted zip tree
  is content-identical to `artifacts/` (`diff -r` clean) and each .so
  sha256 matches artifacts/.

Not done here (publishing is a separate, explicit step): no GitHub
Release, no Maven upload, no push of this repo. Per AGENTS.md a new
VERSION must be published (Maven + GitHub Release) before consumers use
it; the commit for this recipe is local only.
