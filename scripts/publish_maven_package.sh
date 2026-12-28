#!/usr/bin/env bash
# publish_maven_package.sh — Publish prebuilt GStreamer zip to GitHub Packages (Maven).
#
# Usage:
#   scripts/publish_maven_package.sh [--version <v>] [--file <path>] [--repo <owner/name>]
#                                    [--repo-url <url>] [--skip-build] [--dry-run] [--via mvn|curl]
#
# Auth via environment (never commit tokens):
#   GITHUB_TOKEN | GH_PACKAGES_TOKEN | GH_TOKEN (token, required unless --dry-run)
#   GITHUB_ACTOR | GITHUB_USER (username, default: github)
#
# --skip-build uploads the EXISTING dist zip and its .sha256 sidecar unchanged
# (verified with `shasum -c`; missing sidecar or a hash mismatch is fatal, and
# a sidecar is never generated in this mode). It never re-runs
# package_release.sh / never re-zips.

set -euo pipefail

info()  { printf "\033[1;34m==>\033[0m %s\n" "$*"; }
warn()  { printf "\033[1;33mWARN:\033[0m %s\n" "$*"; }
error() { printf "\033[1;31mERROR:\033[0m %s\n" "$*" >&2; exit 1; }

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

GROUP_ID="cl.multiviewtv.gstreamer"
ARTIFACT_ID="gstreamer-android-prebuilt"
PACKAGING="zip"
REPO="bastianX6/gstreamer-android-binaries"
REPO_URL="https://maven.pkg.github.com/bastianX6/gstreamer-android-binaries"
REPO_ID="github"

VERSION=""
FILE=""
VIA="mvn"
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
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 -c "$checksum_path" >/dev/null \
            || error "Checksum verification failed (shasum -c): ${checksum_path} does not match ${archive_path}"
    elif command -v sha256sum >/dev/null 2>&1; then
        sha256sum -c "$checksum_path" >/dev/null \
            || error "Checksum verification failed (sha256sum -c): ${checksum_path} does not match ${archive_path}"
    else
        error "No shasum/sha256sum available to verify ${checksum_path}"
    fi
    local expected actual
    expected="$(awk 'NR == 1 { print $1 }' "$checksum_path")"
    actual="$(sha256_of "$archive_path")"
    [[ -n "$expected" && "$expected" == "$actual" ]] \
        || error "Checksum mismatch: sidecar records ${expected:-empty}, archive hashes to ${actual}"
    info "Verified existing archive unchanged: ${archive_path} sha256=${actual}"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --version)  VERSION="$2"; shift 2 ;;
        --file)     FILE="$2"; shift 2 ;;
        --repo)     REPO="$2"; shift 2
                    REPO_URL="https://maven.pkg.github.com/${REPO}" ;;
        --repo-url) REPO_URL="$2"; shift 2 ;;
        --skip-build) SKIP_BUILD=true; shift ;;
        --dry-run)  DRY_RUN=true; shift ;;
        --via)      VIA="$2"; shift 2 ;;
        -h|--help)
            cat <<'USAGE'
Usage:
  scripts/publish_maven_package.sh [--version <v>] [--file <path>] [--repo <owner/name>]
                                   [--repo-url <url>] [--skip-build] [--dry-run] [--via mvn|curl]

Defaults:
  VERSION from VERSION file, FILE dist/gstreamer-android-<VERSION>.zip,
  repo bastianX6/gstreamer-android-binaries, --via mvn.

  --skip-build  Upload the existing dist zip + .sha256 sidecar unchanged
                (verified with shasum -c; missing/mismatched sidecar is fatal
                and no sidecar is generated). Never re-zips. Without it,
                package_release.sh runs first.
  --dry-run     Resolve and (with --skip-build) verify the existing zip/sidecar,
                then exit without publishing (no auth required).

Auth (env only, never commit tokens):
  GITHUB_TOKEN | GH_PACKAGES_TOKEN | GH_TOKEN, user GITHUB_ACTOR | GITHUB_USER (default github).
USAGE
            exit 0 ;;
        *) error "Unknown argument: $1" ;;
    esac
done

[[ "$VIA" == "mvn" || "$VIA" == "curl" ]] || error "--via must be mvn or curl (got: ${VIA})"

# Determine version
if [[ -z "$VERSION" ]]; then
    [[ -f "${ROOT_DIR}/VERSION" ]] || error "Cannot determine version. Pass --version or ensure VERSION file exists."
    VERSION="$(awk 'NF { print $1; exit }' "${ROOT_DIR}/VERSION")"
fi
[[ -n "$VERSION" ]] || error "Cannot determine version. Pass --version."

# Build + package unless skipped (package_release.sh only; never rebuild SDK here)
if [[ "$SKIP_BUILD" != true ]]; then
    info "Running package_release.sh..."
    "${ROOT_DIR}/scripts/package_release.sh" >/dev/null
fi

# Resolve artifact file
if [[ -z "$FILE" ]]; then
    if [[ -f "${ROOT_DIR}/dist/gstreamer-android-${VERSION}.zip" ]]; then
        FILE="${ROOT_DIR}/dist/gstreamer-android-${VERSION}.zip"
    else
        shopt -s nullglob
        candidates=("${ROOT_DIR}"/dist/gstreamer-android-*.zip)
        shopt -u nullglob
        if [[ "${#candidates[@]}" -eq 1 ]]; then
            FILE="${candidates[0]}"
            warn "Using discovered artifact: ${FILE}"
        elif [[ "${#candidates[@]}" -gt 1 ]]; then
            error "Multiple artifacts in dist/. Pass --file explicitly."
        elif [[ "$DRY_RUN" == true && "$SKIP_BUILD" != true ]]; then
            FILE="${ROOT_DIR}/dist/gstreamer-android-${VERSION}.zip"
            warn "No artifact in dist/ (dry-run continues anyway): ${FILE}"
        else
            error "Artifact not found: dist/gstreamer-android-${VERSION}.zip. Pass --file or run without --skip-build."
        fi
    fi
fi
[[ -f "$FILE" ]] || {
    if [[ "$DRY_RUN" == true && "$SKIP_BUILD" != true ]]; then
        warn "File not found (dry-run continues anyway): ${FILE}"
        CHECKSUM_FILE="${FILE}.sha256"
    else
        error "File not found: ${FILE}"
    fi
}

# Checksum sidecar
if [[ -z "${CHECKSUM_FILE:-}" ]]; then
    CHECKSUM_FILE="${FILE}.sha256"
fi
if [[ "$SKIP_BUILD" == true ]]; then
    # Never (re)generate or alter the sidecar: the existing zip + sidecar go up
    # byte-for-byte, or publishing stops here.
    verify_existing_archive "$FILE" "$CHECKSUM_FILE"
elif [[ ! -f "$CHECKSUM_FILE" ]]; then
    if [[ "$DRY_RUN" == true && ! -f "$FILE" ]]; then
        warn "Skipping checksum generation in dry-run (no artifact present)."
    elif command -v shasum >/dev/null 2>&1; then
        (cd "$(dirname "$FILE")" && shasum -a 256 "$(basename "$FILE")" > "${CHECKSUM_FILE}")
    elif command -v sha256sum >/dev/null 2>&1; then
        (cd "$(dirname "$FILE")" && sha256sum "$(basename "$FILE")" > "${CHECKSUM_FILE}")
    else
        error "No shasum/sha256sum available to generate ${CHECKSUM_FILE}"
    fi
fi

GROUP_PATH="${GROUP_ID//.//}"

info "Group:    ${GROUP_ID}"
info "Artifact: ${ARTIFACT_ID}"
info "Version:  ${VERSION}"
info "File:     ${FILE}"
info "Repo URL: ${REPO_URL}"

if [[ "$DRY_RUN" == true ]]; then
    info "[dry-run] Would publish ${ARTIFACT_ID}-${VERSION}.zip + .sha256 via ${VIA} (no auth required)."
    exit 0
fi

# Auth (never print the token)
TOKEN="${GITHUB_TOKEN:-${GH_PACKAGES_TOKEN:-${GH_TOKEN:-}}}"
[[ -n "$TOKEN" ]] || error "Missing token. Set GITHUB_TOKEN (or GH_PACKAGES_TOKEN/GH_TOKEN) in the environment."
GH_USER="${GITHUB_ACTOR:-${GITHUB_USER:-github}}"

if [[ "$VIA" == "mvn" ]]; then
    command -v mvn >/dev/null 2>&1 || error "Maven (mvn) is required: brew install maven"

    SETTINGS_FILE="$(mktemp)"
    trap 'rm -f "$SETTINGS_FILE"' EXIT
    cat > "$SETTINGS_FILE" <<SETTINGS
<settings>
  <servers>
    <server>
      <id>${REPO_ID}</id>
      <username>${GH_USER}</username>
      <password>\${env.GH_PACKAGES_DEPLOY_TOKEN}</password>
    </server>
  </servers>
</settings>
SETTINGS

    info "Deploying ${ARTIFACT_ID}-${VERSION}.zip via Maven..."
    GH_PACKAGES_DEPLOY_TOKEN="$TOKEN" mvn --batch-mode -s "$SETTINGS_FILE" \
        org.apache.maven.plugins:maven-deploy-plugin:3.1.2:deploy-file \
        "-Durl=${REPO_URL}" \
        "-DrepositoryId=${REPO_ID}" \
        "-DgroupId=${GROUP_ID}" \
        "-DartifactId=${ARTIFACT_ID}" \
        "-Dversion=${VERSION}" \
        "-Dpackaging=${PACKAGING}" \
        "-Dfile=${FILE}" \
        -DgeneratePom=true

    info "Deploying sha256 checksum..."
    GH_PACKAGES_DEPLOY_TOKEN="$TOKEN" mvn --batch-mode -s "$SETTINGS_FILE" \
        org.apache.maven.plugins:maven-deploy-plugin:3.1.2:deploy-file \
        "-Durl=${REPO_URL}" \
        "-DrepositoryId=${REPO_ID}" \
        "-DgroupId=${GROUP_ID}" \
        "-DartifactId=${ARTIFACT_ID}" \
        "-Dversion=${VERSION}" \
        "-Dpackaging=txt" \
        "-Dfile=${CHECKSUM_FILE}" \
        -Dclassifier=sha256 \
        -DgeneratePom=false
else
    command -v curl >/dev/null 2>&1 || error "curl is required for --via curl"
    BASE_URL="${REPO_URL}/${GROUP_PATH}/${ARTIFACT_ID}/${VERSION}"
    info "Uploading via curl..."
    curl --fail --show-error -sS -u "${GH_USER}:${TOKEN}" -X PUT \
        --upload-file "$FILE" \
        "${BASE_URL}/${ARTIFACT_ID}-${VERSION}.zip"
    curl --fail --show-error -sS -u "${GH_USER}:${TOKEN}" -X PUT \
        --upload-file "$CHECKSUM_FILE" \
        "${BASE_URL}/${ARTIFACT_ID}-${VERSION}.zip.sha256"
fi

info "Published ${GROUP_ID}:${ARTIFACT_ID}:${VERSION} to ${REPO_URL}"
