# Recipe — 1.28.10.1-mtv.1 (GStreamer 1.28.10, all ABIs relinked)

Full relink of all three ABIs (unlike 1.28.9.2-mtv.2, which relinked only
armeabi-v7a). Published artifact:
`cl.multiviewtv.gstreamer:gstreamer-android-prebuilt:1.28.10.1-mtv.1:zip`
on `maven.pkg.github.com/bastianX6/gstreamer-android-binaries`.
Zip: `gstreamer-android-1.28.10.1-mtv.1.zip` sha256
83129bcdbd3f166ba5595005c27fe0e031082a4a01819e18d39aa616cbea9874.

SDK: official GStreamer 1.28.10 Android universal SDK at `sdk/`
(GST_VERSION_MICRO=10), configured by `config/gstreamer.env`
(GSTREAMER_VERSION=1.28.10, ABIs arm64-v8a armeabi-v7a x86_64,
APP_STL=c++_shared, APP_PLATFORM=android-29, G_IO_MODULES=openssl).
NDK: 30.0.16248370 for all ABIs
(`/Volumes/ExtDerivedData/Android/sdk/ndk/30.0.16248370`).

Overlay: mtvandroidmedia 1.28.10-mtv.1, tag
`mtvandroidmedia-1.28.10-mtv.1` @ dea0f72a1686c5a5d952eb72cb5384ec383aa553
in mtv-gstreamer-plugins (branch release/1.28.10-android). Patch series
0001-0004. Archive sha256s from build/android/MANIFEST.txt:
- arm64-v8a libgstmtvandroidmedia.a (1443066 bytes)
  d35f2693ca476c71383ac6f2cfc7f91fa16a5907de8058d5eb9e84f3e22607d5
- armeabi-v7a libgstmtvandroidmedia.a (849470 bytes)
  d486333c6d70100be051a7458e8180d4712fec71dce8373be23aaae3ea3229a6
- x86_64 libgstmtvandroidmedia.a (1430330 bytes)
  2fddc7f2572edd537d5edf9da60c71495a00f49c6e4ddecf4fd2724bcc71e46c

Build commands:

```
# in mtv-gstreamer-plugins (P), tag first:
git tag mtvandroidmedia-1.28.10-mtv.1 dea0f72
android/scripts/build-android.sh --sdk /Users/bastian/DEV/personal/gstreamer-android-binaries/sdk --clean

# in gstreamer-android-binaries (A):
MTV_PLUGINS_OVERLAY_ROOT=/Users/bastian/DEV/personal/mtv-gstreamer-plugins/build/android \
  scripts/build_gstreamer_so.sh --force
scripts/package_release.sh
```

16KB page-size check (llvm-readelf from NDK 30.0.16248370,
`toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-readelf -lW`):
every LOAD segment in all three ABIs has Align 0x4000 (>= 0x4000), so
the .so files are 16KB-compatible.

`artifacts/versions.txt` excerpt:

```
GStreamer: 1.28.10
NDK: 30.0.16248370
APP_PLATFORM: android-29
APP_STL: c++_shared
ABIs: arm64-v8a armeabi-v7a x86_64
G_IO_MODULES: openssl
MTV plugins overlay version: 1.28.10-mtv.1
MTV plugins overlay git SHA: dea0f72a1686c5a5d952eb72cb5384ec383aa553
MTV plugins overlay git tag: mtvandroidmedia-1.28.10-mtv.1
```

Publishing order: Maven package first
(`scripts/publish_maven_package.sh --skip-build`), then GitHub Release
zip as fallback.
