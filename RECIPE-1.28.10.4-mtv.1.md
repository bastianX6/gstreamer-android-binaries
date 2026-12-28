# Recipe — 1.28.10.4-mtv.1 (mtvamcsink overlay, distinct mvsink_ prefix)

Baseline: published 1.28.10.3-mtv.1 artifacts (`/tmp/baseline-1.28.10.3.sha256`).
This release adds the `mtvamcsink` overlay plugin (factory `amcvideosink`,
register symbol `gst_plugin_mtvamcsink_register`, library
`libgstmtvamcsink`, LGPL) alongside the existing `mtvandroidmedia` overlay,
relinking all three ABIs. The GPL prune of `a52dec`/`dtsdec` from
1.28.10.3-mtv.1 is retained. No `scripts/download_gstreamer_sdk.sh` was run;
the existing SDK, including the custom OpenSSL 3.5.10
`sdk/armv7/lib/libcrypto.a`, is reused.

Distinct prefix fix: mtvamcsink previously renamed its hevz-derived globals
with the same `mtv_` prefix as mtvandroidmedia (`mtv_gst_amc_*`,
`mtv_*_profile_*`, GTypes `MtvGstAmc*`), causing a 91-symbol duplicate-symbol
collision at link time when both overlays are linked into
`libgstreamer_android.so`. For this release mtvamcsink was given a DISTINCT
prefix, applied consistently in
`mtv-gstreamer-plugins/android/plugins/mtvamcsink/src/` (all sources),
`src/mtvamcsink-symbols.h` (all 108 `#define` renames) and
`imports/0001-rename-plugin-and-elements.patch`:
- functions: `mtv_gst_amc_*` -> `mvsink_gst_amc_*`
- profile helpers: `mtv_*_profile_*` -> `mvsink_*_profile_*`
  (`mvsink_avc_profile_to_string`, `mvsink_h263_profile_to_gst_id`,
  `mvsink_hevc_profile_to_string`, `mvsink_mpeg4_profile_to_string`)
- GTypes (in source): `MtvGstAmc*` -> `MvsinkGstAmc*`

Plugin name `mtvamcsink`, element factory `amcvideosink`, and register
symbol `gst_plugin_mtvamcsink_register` are unchanged. mtvandroidmedia
(its `mtv_` prefix) is UNTOUCHED.

Baseline .so sha256s (1.28.10.3-mtv.1, from /tmp/baseline-1.28.10.3.sha256):
- arm64-v8a 07b41b8372302e134ac6cfd931f6b299df54baff45275843ed8542d172990c3b
- armeabi-v7a 6b7d72da5f14a15ca654f5145dca57d63f0f5d665f3e92008b47abd83710d9da
- x86_64 38f6a2341efc4c5cd01545285749d0290b5d1fa501fb0d510fc010dd1cff3467

New .so sha256s (1.28.10.4-mtv.1) — all three differ from baseline:
- arm64-v8a 84461b4f11910ad3bf7d68762bb116be8956f9e0cf85c9e0a554e1ce4adb7673
- armeabi-v7a d32226f650908181c28c56829e28ac673b04a2d65990cef452f73b796021a39b
- x86_64 e938cd26351a91bfda3faa0b3927da901fd0ced6142aa61fe9a4991d413a46ad

Zip sha256:
- Candidate zip (pre-publish verify):
  9a4059f641124259d0828c5d99d20c4b6152a1494e4660c3a3d3706f27addb88
  (`dist/gstreamer-android-1.28.10.4-mtv.1.zip`)
- Re-packaged final zip (GitHub Release asset / Maven upload):
  9a4059f641124259d0828c5d99d20c4b6152a1494e4660c3a3d3706f27addb88
  `scripts/publish_github_release.sh` re-ran `package_release.sh`; the
  sha256 is unchanged and the extracted trees of the candidate and final
  zips are content-identical (`diff -r` clean), and the three .so hashes
  above match both extracts and `artifacts/`.

SDK: existing official GStreamer 1.28.10 Android universal SDK at `sdk/`
(GSTREAMER_VERSION=1.28.10). OpenSSL: custom 3.5.10 static build already in
`sdk/armv7/lib/` (`libcrypto.a` present before the rebuild; the 3.5.10
tarball/build is documented in RECIPE-1.28.10.2-mtv.1.md); no download run.
Overlays (mtv-gstreamer-plugins, build/android, version 1.28.10-mtv.1):
- mtvandroidmedia: library `libgstmtvandroidmedia`, register
  `gst_plugin_mtvandroidmedia_register` (mtv_ prefix, untouched).
- mtvamcsink: library `libgstmtvamcsink`, register
  `gst_plugin_mtvamcsink_register`; hevz upstream commit
  bbd396cfe2f2928e68d8cb77c38c3f8ce2a5c1c7, LGPL-2.1-or-later, DISTINCT
  `mvsink_` prefix (see above). Overlay archives rebuilt for this release:
  arm64-v8a 3a3b4fce46c526987a46488bc712c8ad02f38a7adea182bd8b6d0d9eafc3dd6f,
  armeabi-v7a 0eba4d59c0e13cd0643cd95d4fb7ad03655f47510dc72b854d9cbc54f58a854f,
  x86_64 daedb5ceb0001afa415c0b89e0455e249396c4a06261d121e7728cb7d5b63e21
  (build/android/MANIFEST-mtvamcsink.txt). Note versions.txt records the
  mtv-gstreamer-plugins checkout git SHA/tag resolved at build time
  (0d35676988e07fce53eb69f8bea9e42f7d09202f /
  mtvandroidmedia-1.28.9-mtv.1-7-g0d35676), as in 1.28.10.2/3-mtv.1.

Changes and commands, exactly as run:
  # mtvamcsink distinct prefix: in mtv-gstreamer-plugins/android/plugins/mtvamcsink/
  #   src/*.c src/*.h src/mtvamcsink-symbols.h and
  #   imports/0001-rename-plugin-and-elements.patch:
  #   MtvGstAmc -> MvsinkGstAmc, mtv_gst_amc_ -> mvsink_gst_amc_,
  #   mtv_<avc|h263|hevc|mpeg4>_profile -> mvsink_<...>_profile
  # (mtvandroidmedia untouched; plugin/factory/register names unchanged)
  cd /Users/bastian/DEV/personal/mtv-gstreamer-plugins
  ANDROID_HOME=/Volumes/ExtDerivedData/Android/sdk \
  NDK_VERSION=30.0.16248370 \
  GSTREAMER_ANDROID_SDK=/Users/bastian/DEV/personal/gstreamer-android-binaries/sdk \
    bash android/scripts/build-android.sh --plugin mtvamcsink --abi all --api 29
  # NM gates on libgstmtvamcsink.a per ABI (llvm-nm -g --defined-only):
  #   gst_plugin_mtvamcsink_register present; 0 unprefixed gst_amc_/gst_jni_
  #   defined; 0 defined-symbol intersection with BOTH stock
  #   libgstandroidmedia.a AND libgstmtvandroidmedia.a; 108 mvsink_-prefixed
  #   defined symbols, 0 old mtv_-prefixed symbols. (all 3 ABIs OK)
  cd /Users/bastian/DEV/personal/gstreamer-android-binaries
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

Verification of the rebuilt .so files:
- `llvm-nm -D` (dynamic symbols; the stripped .so has no symtab):
  `gst_plugin_mtvamcsink_register` AND `gst_plugin_mtvandroidmedia_register`
  present in all three ABIs; `strings` contains `amcvideosink` in all three.
- `gst_plugin_a52dec_register`/`gst_plugin_dtsdec_register` absent and
  `a52dec`/`dtsdec` strings absent (count 0) in all three ABIs (GPL prune
  retained from 1.28.10.3-mtv.1).
- armeabi-v7a `strings` contains `OpenSSL 3.5.10` and no `OpenSSL 3.5.0`.
- All three .so sha256s differ from /tmp/baseline-1.28.10.3.sha256.
- 16KB page-size check (llvm-readelf from NDK 30.0.16248370,
  `toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-readelf -lW`): all 4 LOAD
  segments in all three ABIs have Align 0x4000.
- artifacts/versions.txt: `GStreamer: 1.28.10`,
  `ABIs: arm64-v8a armeabi-v7a x86_64`.
- Zip extract verified: 3 .so sha256s match artifacts/, `amcvideosink` and
  both register strings present, `a52dec`/`dtsdec` absent.

Publishing order for this release: GitHub Release first, then Maven (so Maven
uploads the exact re-packaged zip published to GitHub):
  scripts/publish_github_release.sh --tag 1.28.10.4-mtv.1 --skip-build
  GITHUB_ACTOR=bastianX6 scripts/publish_maven_package.sh \
    --version 1.28.10.4-mtv.1 --skip-build
Maven: cl.multiviewtv.gstreamer:gstreamer-android-prebuilt:1.28.10.4-mtv.1
(BUILD SUCCESS). GitHub:
https://github.com/bastianX6/gstreamer-android-binaries/releases/tag/1.28.10.4-mtv.1
