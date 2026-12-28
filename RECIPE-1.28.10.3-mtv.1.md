# Recipe — 1.28.10.3-mtv.1 (GPL prune a52dec/dtsdec + TRUE clean rebuild, all ABIs)

Baseline: published 1.28.10.2-mtv.1 artifacts (`artifacts/*/libgstreamer_android.so`
before this rebuild; see RECIPE-1.28.10.2-mtv.1.md). This release removes the
GPL-licensed `a52dec` and `dtsdec` plugins (AC-3/DTS decoding remains covered by
the `libav` plugin) and does a TRUE clean rebuild of all three ABIs, so
arm64-v8a and x86_64 are now real GStreamer 1.28.10 relinks (in 1.28.10.2-mtv.1
they still shipped 1.28.10.1-mtv.1 baseline bytes). No `closedcaption`/`pango`
added. `scripts/download_gstreamer_sdk.sh` was NOT run; the existing SDK,
including the custom OpenSSL 3.5.10 `sdk/armv7/lib/libcrypto.a`, is reused.

Baseline .so sha256s (1.28.10.2-mtv.1):
- arm64-v8a bffb4846676f3b6c947edd20559793fbc074875b7095857c13154cf7ee15ffff
- armeabi-v7a 4d345de6524820f236e8bd9530043664e0ab8616c6278b00307e28260e3d40dd
- x86_64 85096d3a2775159e43a840502bb05f7258a533a7549c8401143be2dc04cda42d

New .so sha256s (1.28.10.3-mtv.1) — all three differ from baseline:
- arm64-v8a 07b41b8372302e134ac6cfd931f6b299df54baff45275843ed8542d172990c3b
- armeabi-v7a 6b7d72da5f14a15ca654f5145dca57d63f0f5d665f3e92008b47abd83710d9da
- x86_64 38f6a2341efc4c5cd01545285749d0290b5d1fa501fb0d510fc010dd1cff3467

Zip sha256:
- Candidate zip (pre-publish verify):
  4bdba26470aed541fe4095793ab58fc9c9330a9332af5f447dd65e5d29f09a83
  (`dist/gstreamer-android-1.28.10.3-mtv.1.zip`)
- Re-packaged final zip (GitHub Release asset / Maven upload):
  a9cf6c7094bf8f47dbb4c80eaa61a1a7f63ff16a832172aff0503a9cb47a1929
  `scripts/publish_github_release.sh` re-ran `package_release.sh`; the
  extracted trees of the candidate and final zips are content-identical
  (`diff -r` clean, identical entry list; only zip metadata differs), and
  the three .so hashes above match both extracts and `artifacts/`.

SDK: existing official GStreamer 1.28.10 Android universal SDK at `sdk/`
(GSTREAMER_VERSION=1.28.10). OpenSSL: custom 3.5.10 static build already in
`sdk/armv7/lib/` (`libcrypto.a` present before the rebuild; the 3.5.10
tarball/build is documented in RECIPE-1.28.10.2-mtv.1.md).
Overlay: mtvandroidmedia 1.28.10-mtv.1 (build/android/MANIFEST.txt
repository-commit dea0f72a1686c5a5d952eb72cb5384ec383aa553). Note versions.txt
records the mtv-gstreamer-plugins checkout git SHA/tag resolved at build time
(0d35676988e07fce53eb69f8bea9e42f7d09202f /
mtvandroidmedia-1.28.9-mtv.1-7-g0d35676), as in 1.28.10.2-mtv.1; the overlay
binary itself is the 1.28.10-mtv.1 archive from the MANIFEST above.

Changes and commands, exactly as run:
  sed -i '' '11s/a52dec dtsdec //' config/plugins.mk
  # config/plugins.mk:11 now: flac opus opusparse vorbis speex mpg123 wavpack sbc ogg
  rm -rf .build-tmp/arm64-v8a .build-tmp/armeabi-v7a .build-tmp/x86_64 \
    artifacts/arm64-v8a/libgstreamer_android.so \
    artifacts/armeabi-v7a/libgstreamer_android.so \
    artifacts/x86_64/libgstreamer_android.so \
    artifacts-debug/arm64-v8a/libgstreamer_android.so \
    artifacts-debug/armeabi-v7a/libgstreamer_android.so \
    artifacts-debug/x86_64/libgstreamer_android.so
  ANDROID_HOME=/Volumes/ExtDerivedData/Android/sdk \
  MTV_PLUGINS_OVERLAY_ROOT=/Users/bastian/DEV/personal/mtv-gstreamer-plugins/build/android \
    scripts/build_gstreamer_so.sh --force --abi arm64-v8a
  ANDROID_HOME=/Volumes/ExtDerivedData/Android/sdk \
  MTV_PLUGINS_OVERLAY_ROOT=/Users/bastian/DEV/personal/mtv-gstreamer-plugins/build/android \
    scripts/build_gstreamer_so.sh --force --abi armeabi-v7a
  ANDROID_HOME=/Volumes/ExtDerivedData/Android/sdk \
  MTV_PLUGINS_OVERLAY_ROOT=/Users/bastian/DEV/personal/mtv-gstreamer-plugins/build/android \
    scripts/build_gstreamer_so.sh --force --abi x86_64
  printf '1.28.10.3-mtv.1\n' > VERSION
  scripts/package_release.sh

versions.txt hint: sequential single-ABI builds regenerate
`artifacts/versions.txt` on each run (see RECIPE-1.28.10.2-mtv.1.md), so the
last build left `ABIs: x86_64`. The `ABIs:` line was corrected (metadata only,
.so bytes unchanged) to `ABIs: arm64-v8a armeabi-v7a x86_64` before packaging,
matching the three shipped .so files. All other lines (GStreamer: 1.28.10,
NDK 30.0.16248370, overlay provenance) are as generated.

Verification of the rebuilt .so files:
- armeabi-v7a `strings` contains `OpenSSL 3.5.10` and no `OpenSSL 3.5.0`.
- `gst_plugin_libav_register` present in all three ABIs;
  `gst_plugin_a52dec_register` and `gst_plugin_dtsdec_register` absent in all
  three ABIs (verified in `artifacts/` and in both zip extracts).
- 16KB page-size check (llvm-readelf from NDK 30.0.16248370,
  `toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-readelf -lW`): all LOAD
  segments in all three ABIs have Align 0x4000.

Publishing order for this release: GitHub Release first, then Maven (so Maven
uploads the exact re-packaged zip published to GitHub):
  scripts/publish_github_release.sh --tag 1.28.10.3-mtv.1 --skip-build
  GITHUB_ACTOR=bastianX6 scripts/publish_maven_package.sh \
    --version 1.28.10.3-mtv.1 --skip-build
Maven: cl.multiviewtv.gstreamer:gstreamer-android-prebuilt:1.28.10.3-mtv.1
(BUILD SUCCESS). GitHub:
https://github.com/bastianX6/gstreamer-android-binaries/releases/tag/1.28.10.3-mtv.1
