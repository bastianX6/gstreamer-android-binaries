#!/usr/bin/env bash
# build_openssl_armv7_3.5.10.sh — clean official OpenSSL 3.5.10 ARM32 static build.
#
# Reproducible replacement for the armeabi-v7a libcrypto.a/libssl.a shipped in
# the official GStreamer 1.28.9 Android SDK (OpenSSL 3.5.0). Engines are NOT
# disabled. Used for the 1.28.9.2-mtv.2 armeabi-v7a relink only; arm64-v8a and
# x86_64 keep their published-baseline bytes.
#
# Usage:
#   OPENSSL_TARBALL=/path/openssl-3.5.10.tar.gz scripts/build_openssl_armv7_3.5.10.sh <workdir> [prefix]
# Requires: NDK 30.0.16248370 (ANDROID_HOME or ANDROID_NDK_HOME), API 29.
# Verifies the tarball sha256 before configuring. No network in this script.
set -euo pipefail
OPENSSL_SHA256="809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03"
NDK_VERSION_PIN="30.0.16248370"
WORKDIR="${1:?workdir required}"
PREFIX="${2:-$WORKDIR/openssl-armv7-install}"
TARBALL="${OPENSSL_TARBALL:?set OPENSSL_TARBALL to official openssl-3.5.10.tar.gz}"
NDK="${ANDROID_NDK_HOME:-${ANDROID_HOME:+$ANDROID_HOME/ndk/$NDK_VERSION_PIN}}"
[[ -n "$NDK" && -d "$NDK" ]] || { echo "NDK $NDK_VERSION_PIN not found; set ANDROID_HOME/ANDROID_NDK_HOME" >&2; exit 1; }
echo "809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03  $TARBALL" | shasum -a 256 -c -
mkdir -p "$WORKDIR"
rm -rf "$WORKDIR/openssl-3.5.10" "$PREFIX"
tar -xzf "$TARBALL" -C "$WORKDIR"
export ANDROID_NDK_ROOT="$NDK"
export PATH="$NDK/toolchains/llvm/prebuilt/darwin-x86_64/bin:$PATH"
cd "$WORKDIR/openssl-3.5.10"
unset CC CXX AR RANLIB || true
./Configure android-arm --prefix="$PREFIX" --openssldir="$PREFIX/ssl" -D__ANDROID_API__=29 no-shared no-tests
make -j"$(sysctl -n hw.ncpu 2>/dev/null || echo 4)" build_sw
make install_sw
grep -E 'OPENSSL_VERSION_STR|OPENSSL_FULL_VERSION_STR' "$PREFIX/include/openssl/opensslv.h"
shasum -a 256 "$PREFIX/lib/libcrypto.a" "$PREFIX/lib/libssl.a"
