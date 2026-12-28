#!/usr/bin/env bash
# build_gstreamer_so.sh — Build libgstreamer_android.so for all target ABIs.
#
# Generates libgstreamer_android.so for each ABI defined in config/gstreamer.env,
# strips debug symbols, and saves output to artifacts/<abi>/.
#
# Usage:
#   scripts/build_gstreamer_so.sh                 # all ABIs from config
#   scripts/build_gstreamer_so.sh --force         # rebuild even if artifacts exist
#   scripts/build_gstreamer_so.sh --force --abi arm64-v8a
#   scripts/build_gstreamer_so.sh --abi arm64-v8a,armeabi-v7a
#
# Options:
#   --force          Rebuild even if artifacts/<abi>/libgstreamer_android.so exists.
#   --abi <abi>      Build only the given ABI (repeatable; comma-separated lists
#                    allowed, e.g. --abi arm64-v8a,armeabi-v7a). The ABIS
#                    environment variable overrides config/gstreamer.env the same
#                    way. Default: all ABIs from config/gstreamer.env.
#
# Optional MTV plugin overlay. An overlay build IS publishable when
# MTV_PLUGINS_OVERLAY_ROOT points at a clean checkout of mtv-gstreamer-plugins
# at a pinned tag (e.g. mtvandroidmedia-1.28.9-mtv.1; clean = clean git working
# tree at that tag) and versions.txt records the plugin tag/SHA (the script
# appends `git rev-parse HEAD` of the overlay checkout when not already
# recorded). Any other overlay build (dirty tree, unpinned HEAD, build output
# from a checkout that is not at a tag) is for local testing only — never bump
# VERSION for it (see AGENTS.md: a new VERSION must be published):
#   MTV_PLUGINS_OVERLAY_ROOT  Root dir containing <abi>/ subdirs, e.g.
#                             ~/DEV/personal/mtv-gstreamer-plugins/build/android.
#                             Each <abi>/ must provide
#                             lib/gstreamer-1.0/libgstmtvandroidmedia.{a,la} and
#                             share/gst-android/ndk-build/<plugin>/*.java.
#   MTV_EXTRA_PLUGINS         Extra GSTREAMER_PLUGINS entries appended after
#                             config/plugins.mk (default: "mtvandroidmedia" when
#                             MTV_PLUGINS_OVERLAY_ROOT is set, empty otherwise).
#                             When set, per ABI the overlay .a/.la must exist
#                             (fatal otherwise), -L<overlay>/lib/gstreamer-1.0 is
#                             appended to GSTREAMER_EXTRA_LIBS so libtool finds
#                             libgstmtvandroidmedia.la (only -L flags go there:
#                             GSTREAMER_EXTRA_LIBS also feeds WHOLE_AR), and the
#                             overlay Java sources are copied into the generated
#                             java tree before harvesting into artifacts/java.
#                             When unset, the build is exactly as before.
#
# Prerequisites:
#   - sdk/ must exist (run scripts/download_gstreamer_sdk.sh first)
#   - ANDROID_HOME must point to the Android SDK

set -euo pipefail

# ---------------------------------------------------------------------------
# Colors and helpers
# ---------------------------------------------------------------------------
info()  { printf "\033[1;34m==>\033[0m %s\n" "$*"; }
warn()  { printf "\033[1;33mWARN:\033[0m %s\n" "$*"; }
error() { printf "\033[1;31mERROR:\033[0m %s\n" "$*" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONFIG_FILE="${REPO_ROOT}/config/gstreamer.env"
PLUGINS_MK="${REPO_ROOT}/config/plugins.mk"
APPLICATION_MK="${REPO_ROOT}/config/Application.mk"

[[ -f "$CONFIG_FILE" ]] || error "Config file not found: $CONFIG_FILE"
[[ -f "$PLUGINS_MK" ]] || error "Plugins file not found: $PLUGINS_MK"
[[ -f "$APPLICATION_MK" ]] || error "Application.mk not found: $APPLICATION_MK"

# Env ABIS override wins over config/gstreamer.env (captured before sourcing).
ABIS_ENV_OVERRIDE="${ABIS:-}"

source "$CONFIG_FILE"

if [[ -n "$ABIS_ENV_OVERRIDE" ]]; then
    ABIS="$ABIS_ENV_OVERRIDE"
fi

# MTV plugin overlay defaults: extra plugins default to "mtvandroidmedia" only
# when an overlay root is set; otherwise empty (build is exactly as before).
MTV_PLUGINS_OVERLAY_ROOT="${MTV_PLUGINS_OVERLAY_ROOT:-}"
if [[ -n "$MTV_PLUGINS_OVERLAY_ROOT" && -z "${MTV_EXTRA_PLUGINS:-}" ]]; then
    MTV_EXTRA_PLUGINS="mtvandroidmedia mtvamcsink"
else
    MTV_EXTRA_PLUGINS="${MTV_EXTRA_PLUGINS:-}"
fi

GST_DIR="${REPO_ROOT}/sdk"
ARTIFACTS_DIR="${REPO_ROOT}/artifacts"
BUILD_DIR="${REPO_ROOT}/.build-tmp"

FORCE=false
ABI_FILTER=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --force) FORCE=true; shift ;;
        --abi)
            [[ $# -ge 2 ]] || error "--abi requires an argument"
            ABI_FILTER+=("$2"); shift 2 ;;
        --abi=*)
            ABI_FILTER+=("${1#--abi=}"); shift ;;
        -h|--help)
            echo "Usage: $0 [--force] [--abi <abi>]"
            echo "  --abi is repeatable and accepts comma-separated lists."
            echo "  ABIS env var also overrides config/gstreamer.env."
            exit 0 ;;
        *) error "Unknown option: $1" ;;
    esac
done

# --abi wins over ABIS (env or config). Default unchanged when not given.
if [[ ${#ABI_FILTER[@]} -gt 0 ]]; then
    ABIS_SELECTED=()
    for abi_arg in "${ABI_FILTER[@]}"; do
        IFS=',' read -ra ABI_PARTS <<< "$abi_arg"
        for abi_part in "${ABI_PARTS[@]}"; do
            abi_part="$(echo "$abi_part" | xargs)"
            [[ -n "$abi_part" ]] && ABIS_SELECTED+=("$abi_part")
        done
    done
    [[ ${#ABIS_SELECTED[@]} -gt 0 ]] || error "--abi given but no ABI parsed"
    ABIS="${ABIS_SELECTED[*]}"
fi

if [[ -n "$MTV_PLUGINS_OVERLAY_ROOT" ]]; then
    [[ -d "$MTV_PLUGINS_OVERLAY_ROOT" ]] || error "MTV overlay root not found: $MTV_PLUGINS_OVERLAY_ROOT"
    info "MTV plugins overlay: ${MTV_PLUGINS_OVERLAY_ROOT} (extra plugins: ${MTV_EXTRA_PLUGINS:-<none>})"
fi

# ---------------------------------------------------------------------------
# Map NDK ABI to GStreamer SDK directory
# ---------------------------------------------------------------------------
abi_to_gst_dir() {
    case "$1" in
        arm64-v8a)   echo "arm64" ;;
        armeabi-v7a) echo "armv7" ;;
        x86_64)      echo "x86_64" ;;
        x86)         echo "x86" ;;
        *)           error "Unknown ABI: $1" ;;
    esac
}

# ---------------------------------------------------------------------------
# Find NDK
# ---------------------------------------------------------------------------
find_ndk() {
    NDK_DIR=""

    # Try specific version first
    if [[ -n "${ANDROID_HOME:-}" ]] && [[ -d "${ANDROID_HOME}/ndk/${NDK_VERSION}" ]]; then
        NDK_DIR="${ANDROID_HOME}/ndk/${NDK_VERSION}"
    elif [[ -n "${ANDROID_NDK_HOME:-}" ]] && [[ -d "$ANDROID_NDK_HOME" ]]; then
        NDK_DIR="$ANDROID_NDK_HOME"
    elif [[ -n "${ANDROID_HOME:-}" ]] && [[ -d "${ANDROID_HOME}/ndk" ]]; then
        # Fallback: highest version
        NDK_DIR="$(ls -d "${ANDROID_HOME}/ndk"/*/ 2>/dev/null | sort -V | tail -1)"
        NDK_DIR="${NDK_DIR%/}"
    fi

    if [[ -z "$NDK_DIR" ]] || [[ ! -f "${NDK_DIR}/ndk-build" ]]; then
        command -v ndk-build >/dev/null 2>&1 && NDK_DIR="$(dirname "$(command -v ndk-build)")" || \
            error "Cannot find NDK. Set ANDROID_HOME or ANDROID_NDK_HOME."
    fi

    NDK_BUILD="${NDK_DIR}/ndk-build"
    local actual_version
    actual_version="$(grep 'Pkg.Revision' "${NDK_DIR}/source.properties" 2>/dev/null | cut -d= -f2 | tr -d ' ')" || true
    info "NDK: ${NDK_DIR} (version ${actual_version:-unknown})"
}

# ---------------------------------------------------------------------------
# Build .so for one ABI
# ---------------------------------------------------------------------------
build_so_for_abi() {
    local abi="$1"
    local gst_dir
    gst_dir=$(abi_to_gst_dir "$abi")
    local gst_root="${GST_DIR}/${gst_dir}"
    local out_dir="${ARTIFACTS_DIR}/${abi}"
    local out_so="${out_dir}/libgstreamer_android.so"

    [[ -d "$gst_root" ]] || error "GStreamer SDK not found at ${gst_root}. Run scripts/download_gstreamer_sdk.sh first."

    # MTV overlay: verify per-ABI static lib + libtool file exist (fail clearly).
    overlay_extra_lib_path=""
    if [[ -n "${MTV_PLUGINS_OVERLAY_ROOT:-}" ]]; then
        overlay_extra_lib_path="${MTV_PLUGINS_OVERLAY_ROOT}/${abi}/lib/gstreamer-1.0"
        local overlay_lib
        for overlay_lib in ${MTV_OVERLAY_LIBS:-gstmtvandroidmedia gstmtvamcsink}; do
            [[ -f "${overlay_extra_lib_path}/lib${overlay_lib}.a" ]] || \
                error "[${abi}] MTV overlay static lib missing: ${overlay_extra_lib_path}/lib${overlay_lib}.a"
            [[ -f "${overlay_extra_lib_path}/lib${overlay_lib}.la" ]] || \
                error "[${abi}] MTV overlay libtool file missing: ${overlay_extra_lib_path}/lib${overlay_lib}.la"
        done
    fi

    if [[ -f "$out_so" ]] && [[ "$FORCE" == false ]]; then
        info "[${abi}] Already built ($(du -h "$out_so" | cut -f1)). Use --force to rebuild."
        return 0
    fi

    info "[${abi}] Building libgstreamer_android.so..."

    # Create temporary Android.mk that includes our plugins config
    local tmp_dir="${BUILD_DIR}/${abi}"
    mkdir -p "$tmp_dir"

    local tmp_android_mk="${tmp_dir}/Android.mk"
    local gst_ndk_build_path="${gst_root}/share/gst-android/ndk-build"

    # Read plugins list from config/plugins.mk
    local plugins_list
    plugins_list=$(grep -E '^GSTREAMER_PLUGINS|^[[:space:]]' "$PLUGINS_MK" | \
        grep -v '\\$' | tr -d '\\' | tr '\n' ' ' | \
        sed 's/GSTREAMER_PLUGINS *:=//g' | tr -s ' ' | xargs)

    cat > "$tmp_android_mk" <<ANDROID_MK
LOCAL_PATH := \$(call my-dir)

include \$(CLEAR_VARS)
LOCAL_MODULE    := gstreamer_android_dummy
LOCAL_SRC_FILES :=
include \$(BUILD_SHARED_LIBRARY)

ifndef GSTREAMER_ROOT_ANDROID
\$(error GSTREAMER_ROOT_ANDROID is not defined!)
endif

ifeq (\$(TARGET_ARCH_ABI),arm64-v8a)
GSTREAMER_ABI_DIR := arm64
else ifeq (\$(TARGET_ARCH_ABI),armeabi-v7a)
GSTREAMER_ABI_DIR := armv7
else ifeq (\$(TARGET_ARCH_ABI),x86_64)
GSTREAMER_ABI_DIR := x86_64
else ifeq (\$(TARGET_ARCH_ABI),x86)
GSTREAMER_ABI_DIR := x86
endif

GSTREAMER_ROOT            := \$(GSTREAMER_ROOT_ANDROID)/\$(GSTREAMER_ABI_DIR)
GSTREAMER_NDK_BUILD_PATH  := \$(GSTREAMER_ROOT)/share/gst-android/ndk-build/

include \$(GSTREAMER_NDK_BUILD_PATH)/plugins.mk
ANDROID_MK

    # Append the full plugins.mk content
    cat "$PLUGINS_MK" >> "$tmp_android_mk"

    # MTV overlay: extra plugins appended AFTER config/plugins.mk so the stock
    # list is untouched. -L only (GSTREAMER_EXTRA_LIBS also feeds WHOLE_AR).
    if [[ -n "${MTV_EXTRA_PLUGINS:-}" ]]; then
        printf '\nGSTREAMER_PLUGINS += %s\n' "${MTV_EXTRA_PLUGINS}" >> "$tmp_android_mk"
    fi

    # NOTE: overlay_extra_lib_path is empty when no overlay is set, keeping
    # GSTREAMER_EXTRA_LIBS byte-for-byte as before in that case.
    local overlay_extra_libs=""
    if [[ -n "$overlay_extra_lib_path" ]]; then
        overlay_extra_libs=" -L${overlay_extra_lib_path}"
    fi

    cat >> "$tmp_android_mk" <<ANDROID_MK

G_IO_MODULES         := ${G_IO_MODULES}
GSTREAMER_EXTRA_DEPS := ${GSTREAMER_EXTRA_DEPS}
GSTREAMER_EXTRA_LIBS := ${GSTREAMER_EXTRA_LIBS}${overlay_extra_libs}

GSTREAMER_JAVA_SRC_DIR    := ${tmp_dir}/java
GSTREAMER_ASSETS_DIR      := ${tmp_dir}/assets

include \$(GSTREAMER_NDK_BUILD_PATH)/gstreamer-1.0.mk
ANDROID_MK

    mkdir -p "${tmp_dir}/java" "${tmp_dir}/assets"

    local libs_out="${tmp_dir}/libs"
    mkdir -p "$libs_out"

    # NOTE: APP_LDFLAGS in config/Application.mk is NOT sufficient on its own:
    # GStreamer's gstreamer-1.0.mk links via $(TARGET_CXX) $(GLOBAL_LDFLAGS)
    # $(TARGET_LDFLAGS), bypassing NDK_APP_LDFLAGS (where APP_LDFLAGS ends up
    # for standard modules). Pass TARGET_LDFLAGS explicitly so every ABI gets
    # 16KB pages (LOAD Align 0x4000). Verified: without this, armeabi-v7a
    # stays at 0x1000 even with APP_LDFLAGS set.
    info "[${abi}] Running ndk-build..."
    "$NDK_BUILD" \
        NDK_PROJECT_PATH="$tmp_dir" \
        NDK_APPLICATION_MK="$APPLICATION_MK" \
        NDK_LIBS_OUT="$libs_out" \
        APP_ABI="$abi" \
        APP_BUILD_SCRIPT="$tmp_android_mk" \
        TARGET_LDFLAGS="-Wl,-z,max-page-size=16384" \
        GSTREAMER_ROOT_ANDROID="${GST_DIR}" \
        V=0 \
        -j"$(sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 4)" \
        2>&1

    # Find generated .so
    local generated_so
    generated_so=$(find "$libs_out" -name "libgstreamer_android.so" 2>/dev/null | head -1)
    if [[ -z "$generated_so" ]]; then
        generated_so=$(find "$tmp_dir" -name "libgstreamer_android.so" 2>/dev/null | head -1)
    fi
    [[ -n "$generated_so" ]] || error "[${abi}] libgstreamer_android.so not found after build!"

    local raw_size
    raw_size=$(du -h "$generated_so" | cut -f1)
    info "[${abi}] Generated .so: ${raw_size} (unstripped)"

    mkdir -p "$out_dir"
    cp "$generated_so" "$out_so"

    # Unstripped debug copy (before stripping below mutates $out_so in place).
    local debug_dir="${REPO_ROOT}/artifacts-debug/${abi}"
    mkdir -p "$debug_dir"
    cp "$generated_so" "${debug_dir}/libgstreamer_android.so"
    info "[${abi}] Saved unstripped debug copy: ${debug_dir}/libgstreamer_android.so"

    # Strip — try llvm-objcopy first (tolerant of malformed ELF sections)
    local objcopy_tool="${NDK_DIR}/toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-objcopy"
    local strip_tool="${NDK_DIR}/toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-strip"
    [[ -f "$objcopy_tool" ]] || objcopy_tool="${NDK_DIR}/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-objcopy"
    [[ -f "$strip_tool" ]]   || strip_tool="${NDK_DIR}/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"

    if [[ -f "$objcopy_tool" ]] && "$objcopy_tool" --strip-debug "$out_so" 2>/dev/null; then
        info "[${abi}] Stripped with llvm-objcopy --strip-debug"
    elif [[ -f "$strip_tool" ]] && "$strip_tool" --strip-unneeded "$out_so" 2>/dev/null; then
        info "[${abi}] Stripped with llvm-strip --strip-unneeded"
    else
        warn "[${abi}] Strip failed — keeping unstripped .so"
    fi

    local final_size
    final_size=$(du -h "$out_so" | cut -f1)
    info "[${abi}] Saved: ${out_so} (${final_size})"

    # MTV overlay Java: GSTREAMER_PLUGINS_CLASSES only wildcards single
    # $(GSTREAMER_NDK_BUILD_PATH)/$(plugin)/*.java dirs, so overlay sources are
    # copied into the generated java tree BEFORE harvesting into artifacts/java.
    if [[ -n "${MTV_PLUGINS_OVERLAY_ROOT:-}" && -n "${MTV_EXTRA_PLUGINS:-}" ]]; then
        local overlay_java_dir mtv_plugin
        for mtv_plugin in ${MTV_EXTRA_PLUGINS}; do
            overlay_java_dir="${MTV_PLUGINS_OVERLAY_ROOT}/${abi}/share/gst-android/ndk-build/${mtv_plugin}"
            if ls "$overlay_java_dir"/*.java >/dev/null 2>&1; then
                mkdir -p "${tmp_dir}/java/org/freedesktop/gstreamer/${mtv_plugin}"
                cp "$overlay_java_dir"/*.java "${tmp_dir}/java/org/freedesktop/gstreamer/${mtv_plugin}/"
                info "[${abi}] Copied overlay java for ${mtv_plugin}"
            else
                warn "[${abi}] Overlay java not found: ${overlay_java_dir}/*.java"
            fi
        done
    fi

    # Copy Java sources and assets
    if [[ -d "${tmp_dir}/java" ]] && [[ "$(ls -A "${tmp_dir}/java" 2>/dev/null)" ]]; then
        mkdir -p "${ARTIFACTS_DIR}/java"
        cp -R "${tmp_dir}/java"/* "${ARTIFACTS_DIR}/java/" 2>/dev/null || true
    fi

    for asset_subdir in ssl fontconfig; do
        if [[ -d "${tmp_dir}/assets/${asset_subdir}" ]]; then
            mkdir -p "${ARTIFACTS_DIR}/assets/${asset_subdir}"
            cp -R "${tmp_dir}/assets/${asset_subdir}"/* "${ARTIFACTS_DIR}/assets/${asset_subdir}/" 2>/dev/null || true
        fi
    done
}

# ---------------------------------------------------------------------------
# Generate versions.txt
# ---------------------------------------------------------------------------
generate_versions_txt() {
    local versions_file="${ARTIFACTS_DIR}/versions.txt"
    cat > "$versions_file" <<EOF
GStreamer: ${GSTREAMER_VERSION}
NDK: ${NDK_VERSION}
APP_PLATFORM: ${APP_PLATFORM}
APP_STL: ${APP_STL}
ABIs: ${ABIS}
G_IO_MODULES: ${G_IO_MODULES}
BuildDate: $(date -u '+%Y-%m-%dT%H:%M:%SZ')
EOF

    # Record overlay provenance in versions.txt. An overlay build is
    # publishable only from a clean mtv-gstreamer-plugins checkout at a
    # pinned tag with the plugin tag/SHA recorded below; otherwise it is a
    # local-testing build and VERSION must stay untouched.
    if [[ -n "${MTV_PLUGINS_OVERLAY_ROOT:-}" ]]; then
        local overlay_manifest="${MTV_PLUGINS_OVERLAY_ROOT}/MANIFEST.txt"
        local overlay_version="unknown"
        if [[ -f "$overlay_manifest" ]]; then
            overlay_version="$(grep -E '^version:' "$overlay_manifest" | head -1 | sed 's/^version:[[:space:]]*//')"
            [[ -n "$overlay_version" ]] || overlay_version="unknown"
        fi
        cat >> "$versions_file" <<EOF
MTV plugins overlay: ${MTV_PLUGINS_OVERLAY_ROOT}
MTV plugins overlay version: ${overlay_version}
EOF
        # Append the plugin checkout SHA/tag if not already recorded.
        # `git -C` searches upward from the overlay root, so this also works
        # when the root is a build/ subdir inside the plugin checkout.
        if ! grep -q '^MTV plugins overlay git SHA:' "$versions_file"; then
            local overlay_sha="unknown"
            local overlay_tag="unknown"
            overlay_sha="$(git -C "${MTV_PLUGINS_OVERLAY_ROOT}" rev-parse HEAD 2>/dev/null || echo unknown)"
            overlay_tag="$(git -C "${MTV_PLUGINS_OVERLAY_ROOT}" describe --tags --exact-match HEAD 2>/dev/null || git -C "${MTV_PLUGINS_OVERLAY_ROOT}" describe --tags --always 2>/dev/null || echo unknown)"
            cat >> "$versions_file" <<EOF
MTV plugins overlay git SHA: ${overlay_sha}
MTV plugins overlay git tag: ${overlay_tag}
EOF
        fi
        info "Recorded MTV overlay provenance (${overlay_version}) in versions.txt"
    fi

    # Copy headers (architecture-independent, single copy from arm64).
    # NOTE: public headers under sdk/<abi>/include are arch-independent, so a
    # single copy serves all ABIs. Verified: sdk/arm64 glibconfig ==
    # sdk/x86_64 (both LP64, same sha256), so arm64 headers are also valid for
    # x86_64; only 32-bit ABIs differ (ILP32 vs LP64, see per-ABI glibconfig
    # below) — full per-ABI include trees are intentionally out of scope.
    if [[ -d "${GST_DIR}/arm64/include" ]]; then
        info "Copying headers from sdk/arm64/include..."
        rm -rf "${ARTIFACTS_DIR}/include"
        cp -R "${GST_DIR}/arm64/include" "${ARTIFACTS_DIR}/include"
        info "Headers: $(find "${ARTIFACTS_DIR}/include" -name '*.h' | wc -l) .h files"
    fi

    # Shared glibconfig.h kept for backward compatibility (from arm64: correct
    # for arm64-v8a/x86_64, WRONG for armeabi-v7a). Per-ABI copies below are
    # authoritative — v7a consumers MUST use artifacts/armeabi-v7a/glibconfig.h.
    local glibconfig_src="${GST_DIR}/arm64/lib/glib-2.0/include/glibconfig.h"
    if [[ -f "$glibconfig_src" ]]; then
        mkdir -p "${ARTIFACTS_DIR}/include/glib-2.0/include"
        cp "$glibconfig_src" "${ARTIFACTS_DIR}/include/glib-2.0/include/glibconfig.h"
        info "Copied glibconfig.h (shared, arm64)"
    fi

    # Copy glibconfig.h per ABI: arch-dependent (LP64 arm64/x86_64 vs ILP32
    # armv7: gint64/gsize widths, GINT64 modifiers, GPOINTER_TO_INT). Minimal
    # layout: one file per ABI next to its .so; consumers add
    # artifacts/<abi>/ to their include path or copy it over the shared one.
    local abi gst_dir glibconfig_abi_src
    IFS=' ' read -ra ABI_LIST <<< "${ABIS:-arm64-v8a armeabi-v7a x86_64}"
    for abi in "${ABI_LIST[@]}"; do
        gst_dir=$(abi_to_gst_dir "$abi")
        glibconfig_abi_src="${GST_DIR}/${gst_dir}/lib/glib-2.0/include/glibconfig.h"
        if [[ -f "$glibconfig_abi_src" ]]; then
            mkdir -p "${ARTIFACTS_DIR}/${abi}"
            cp "$glibconfig_abi_src" "${ARTIFACTS_DIR}/${abi}/glibconfig.h"
            info "[${abi}] Copied glibconfig.h"
        else
            warn "[${abi}] glibconfig.h not found at ${glibconfig_abi_src}"
        fi
    done

    info "Generated versions.txt"
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
    info "GStreamer Android .so builder"
    echo ""

    [[ -d "$GST_DIR" ]] || error "GStreamer SDK not found at ${GST_DIR}. Run scripts/download_gstreamer_sdk.sh first."

    find_ndk
    echo ""

    mkdir -p "$ARTIFACTS_DIR"

    IFS=' ' read -ra ABI_LIST <<< "$ABIS"
    for abi in "${ABI_LIST[@]}"; do
        build_so_for_abi "$abi"
        echo ""
    done

    generate_versions_txt

    info "All ABIs built. Output in ${ARTIFACTS_DIR}/"
    for abi in "${ABI_LIST[@]}"; do
        local so="${ARTIFACTS_DIR}/${abi}/libgstreamer_android.so"
        if [[ -f "$so" ]]; then
            info "  ${abi}: $(du -h "$so" | cut -f1)"
        fi
    done
}

main "$@"