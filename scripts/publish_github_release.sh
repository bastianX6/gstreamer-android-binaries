#!/usr/bin/env bash
# publish_github_release.sh — Publish GitHub Release with prebuilt GStreamer .so files.
#
# Usage:
#   scripts/publish_github_release.sh [--tag <tag>] [--title <title>] [--repo <owner/name>]
#                                     [--draft] [--prerelease] [--skip-build] [--dry-run]
#
# --skip-build uploads the EXISTING dist/gstreamer-android-<TAG>.zip and its
# .sha256 sidecar unchanged (verified with `shasum -c`; missing sidecar or a
# hash mismatch is fatal). It never re-runs package_release.sh / never re-zips.
# Without --skip-build the SDK/.so are built and the zip is packaged fresh.

set -euo pipefail

info()  { printf "\033[1;34m==>\033[0m %s\n" "$*"; }
warn()  { printf "\033[1;33mWARN:\033[0m %s\n" "$*"; }
error() { printf "\033[1;31mERROR:\033[0m %s\n" "$*" >&2; exit 1; }

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TAG=""
TITLE=""
REPO=""
DRAFT=false
PRERELEASE=false
SKIP_BUILD=false
DRY_RUN=false

sha256_of() {
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{ print $1 }'
    elif command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{ print $1 }'
    else
        error "No shasum/sha256sum available to verify ${1}"
    fi
}

# Verify an existing archive against its .sha256 sidecar (used with --skip-build).
verify_existing_archive() {
    local archive_path="$1" checksum_path="$2"
    [[ -f "$archive_path" ]] || error "Existing archive not found (required with --skip-build): ${archive_path}"
    [[ -f "$checksum_path" ]] || error "Checksum sidecar not found (required with --skip-build): ${checksum_path}"
    # `shasum -c` when available; fall back to sha256sum -c.
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 -c "$checksum_path" >/dev/null \
            || error "Checksum verification failed (shasum -c): ${checksum_path} does not match ${archive_path}"
    elif command -v sha256sum >/dev/null 2>&1; then
        sha256sum -c "$checksum_path" >/dev/null \
            || error "Checksum verification failed (sha256sum -c): ${checksum_path} does not match ${archive_path}"
    else
        error "No shasum/sha256sum available to verify ${checksum_path}"
    fi
    # Also compare the sidecar's recorded hash with the archive's actual hash,
    # so a sidecar naming a relative/moved path still cannot mask drift.
    local expected actual
    expected="$(awk 'NR == 1 { print $1 }' "$checksum_path")"
    actual="$(sha256_of "$archive_path")"
    [[ -n "$expected" && "$expected" == "$actual" ]] \
        || error "Checksum mismatch: sidecar records ${expected:-empty}, archive hashes to ${actual}"
    info "Verified existing archive unchanged: ${archive_path} sha256=${actual}"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --tag)        TAG="$2"; shift 2 ;;
        --title)      TITLE="$2"; shift 2 ;;
        --repo)       REPO="$2"; shift 2 ;;
        --draft)      DRAFT=true; shift ;;
        --prerelease) PRERELEASE=true; shift ;;
        --skip-build) SKIP_BUILD=true; shift ;;
        --dry-run)    DRY_RUN=true; shift ;;
        -h|--help)
            cat <<'USAGE'
Usage:
  scripts/publish_github_release.sh [--tag <tag>] [--title <title>] [--repo <owner/name>]
                                     [--draft] [--prerelease] [--skip-build] [--dry-run]

  --skip-build  Upload existing dist/gstreamer-android-<TAG>.zip + .sha256
                unchanged (verified with shasum -c; missing/mismatched sidecar
                is fatal). Never re-zips. Without it, builds and packages fresh.
  --dry-run     With --skip-build: verify the existing zip/sidecar only, then
                exit without publishing (proves preparation leaves bytes unchanged).
USAGE
            exit 0 ;;
        *) error "Unknown argument: $1" ;;
    esac
done

# Check gh CLI
command -v gh >/dev/null 2>&1 || error "GitHub CLI (gh) is required: https://cli.github.com"

# Warn about env tokens
if [[ -n "${GH_TOKEN:-}" || -n "${GITHUB_TOKEN:-}" ]]; then
    warn "GH_TOKEN/GITHUB_TOKEN is set. Ensure it has repo+workflow scopes."
fi

# Verify OAuth scopes
oauth_scopes="$(gh api -i /user --silent 2>&1 | awk 'BEGIN { IGNORECASE = 1 } /^X-Oauth-Scopes:/ { print $0 }')"
if [[ "$oauth_scopes" != *repo* || "$oauth_scopes" != *workflow* ]]; then
    warn "Token may lack repo/workflow scopes. Observed: ${oauth_scopes:-unknown}"
    warn "Run: gh auth refresh -h github.com -s repo -s workflow"
fi

[[ "$DRY_RUN" != true || "$SKIP_BUILD" == true ]] \
    || error "--dry-run requires --skip-build (it verifies the existing dist zip without packaging or publishing)."

if [[ "$SKIP_BUILD" == true ]]; then
    # Upload the already-packaged zip unchanged; never re-package/re-zip.
    if [[ -z "$TAG" ]]; then
        [[ -f "${ROOT_DIR}/VERSION" ]] || error "Cannot determine tag. Pass --tag or ensure VERSION file exists."
        TAG="$(awk 'NF { print $1; exit }' "${ROOT_DIR}/VERSION")"
    fi
    archive_path="${ROOT_DIR}/dist/gstreamer-android-${TAG}.zip"
    checksum_path="${archive_path}.sha256"
    verify_existing_archive "$archive_path" "$checksum_path"
    if [[ "$DRY_RUN" == true ]]; then
        info "[dry-run] Would publish existing ${archive_path} + ${checksum_path} unchanged as release ${TAG}."
        exit 0
    fi
else
    # Build if needed
    info "Running download_gstreamer_sdk.sh..."
    "${ROOT_DIR}/scripts/download_gstreamer_sdk.sh"
    info "Running build_gstreamer_so.sh..."
    "${ROOT_DIR}/scripts/build_gstreamer_so.sh"

    # Package
    info "Running package_release.sh..."
    package_output="$("${ROOT_DIR}/scripts/package_release.sh")"
    archive_path="$(printf '%s\n' "$package_output" | sed -n '1p')"
    checksum_path="$(printf '%s\n' "$package_output" | sed -n '2p')"

    [[ -n "$archive_path" && -f "$archive_path" ]] || error "Archive not found: ${archive_path}"
    [[ -n "$checksum_path" && -f "$checksum_path" ]] || error "Checksum not found: ${checksum_path}"
fi

# Determine tag
if [[ -z "$TAG" ]]; then
    if [[ -f "${ROOT_DIR}/artifacts/versions.txt" ]]; then
        TAG="$(awk '/^GStreamer:/ { print $2 }' "${ROOT_DIR}/artifacts/versions.txt")"
    fi
    if [[ -z "$TAG" ]] && [[ -f "${ROOT_DIR}/VERSION" ]]; then
        TAG="$(awk 'NF { print $1; exit }' "${ROOT_DIR}/VERSION")"
    fi
    [[ -n "$TAG" ]] || error "Cannot determine tag. Pass --tag or ensure VERSION file exists."
fi

[[ -z "$TITLE" ]] && TITLE="GStreamer Android ${TAG}"

# Release notes
release_notes="$(mktemp)"
trap 'rm -f "$release_notes"' EXIT
cat > "$release_notes" <<NOTES
Pre-built GStreamer Android binaries.

$(cat "${ROOT_DIR}/artifacts/versions.txt" 2>/dev/null || echo "No versions.txt found")
NOTES

info "Publishing GitHub Release ${TAG}..."
gh_args=(release create "$TAG" "$archive_path" "$checksum_path" \
    --title "$TITLE" \
    --notes-file "$release_notes")

[[ -n "$REPO" ]] && gh_args+=(--repo "$REPO")
[[ "$DRAFT" == true ]] && gh_args+=(--draft)
[[ "$PRERELEASE" == true ]] && gh_args+=(--prerelease)

gh "${gh_args[@]}"
info "Release published: ${TAG}"