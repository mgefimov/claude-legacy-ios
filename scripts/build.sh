#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="ClaudeLegacy.xcodeproj"
SCHEME="ClaudeLegacy"
BUILD_DIR="${PROJECT_DIR}/build"
ARCHIVE_PATH="${BUILD_DIR}/ClaudeLegacy.xcarchive"
OUTPUT_DIR="${BUILD_DIR}/output"
IPA_NAME="ClaudeLegacy.ipa"

if [ "$#" -gt 1 ] || { [ "$#" -eq 1 ] && [ "$1" != "--serve" ]; }; then
    echo "Usage: $0 [--serve]" >&2
    exit 2
fi

echo "=== ClaudeLegacy IPA Builder ==="

# Initialize only missing dependencies; do not reset a developer's submodule edits.
if [ ! -d "${PROJECT_DIR}/packages/Polyfills/layout/Library/Application Support/Polyfills/scripts" ]; then
    git -C "${PROJECT_DIR}" submodule update --init --recursive -- packages/Polyfills
fi
if [ ! -f "${PROJECT_DIR}/packages/legacy-transpiler/src/index.ts" ]; then
    git -C "${PROJECT_DIR}" submodule update --init --recursive -- packages/legacy-transpiler
fi

# Clean previous build
rm -rf "${BUILD_DIR}"
mkdir -p "${OUTPUT_DIR}"

# Build archive (no codesigning)
echo ">> Archiving..."
xcodebuild archive \
    -project "${PROJECT_DIR}/${PROJECT}" \
    -scheme "${SCHEME}" \
    -destination "generic/platform=iOS" \
    -archivePath "${ARCHIVE_PATH}" \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGNING_ALLOWED=NO \
    AD_HOC_CODE_SIGNING_ALLOWED=YES \
    CODE_SIGN_ENTITLEMENTS="" \
    DEVELOPMENT_TEAM="" \
    PROVISIONING_PROFILE_SPECIFIER="" \
    | tail -5

# Package IPA from archive
echo ">> Packaging IPA..."
APP_PATH="${ARCHIVE_PATH}/Products/Applications/ClaudeLegacy.app"

if [ ! -d "${APP_PATH}" ]; then
    echo "ERROR: .app not found at ${APP_PATH}"
    echo "Searching archive for .app..."
    find "${ARCHIVE_PATH}" -name "*.app" -type d
    exit 1
fi

# Remove code signature directories
find "${APP_PATH}" -name "_CodeSignature" -type d -exec rm -rf {} + 2>/dev/null || true

# Build Payload structure
PAYLOAD_DIR="${OUTPUT_DIR}/Payload"
mkdir -p "${PAYLOAD_DIR}"
cp -R "${APP_PATH}" "${PAYLOAD_DIR}/"

# Create IPA
cd "${OUTPUT_DIR}"
zip -qr "${IPA_NAME}" Payload
rm -rf Payload

echo ""
echo "=== Done ==="
echo "IPA: ${OUTPUT_DIR}/${IPA_NAME}"
echo "Size: $(du -h "${OUTPUT_DIR}/${IPA_NAME}" | cut -f1)"

if [ "${1:-}" = "--serve" ]; then
    exec python3 "${PROJECT_DIR}/scripts/serve-ipa.py"
fi
