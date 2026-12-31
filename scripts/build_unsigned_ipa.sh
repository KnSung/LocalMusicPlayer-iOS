#!/usr/bin/env bash
# Build an unsigned IPA from the local-music-player Xcode project.
# Run on a Mac with Xcode installed:
#   chmod +x scripts/build_unsigned_ipa.sh
#   ./scripts/build_unsigned_ipa.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/MusicApp.xcodeproj"
TARGET="MusicApp"
CONFIGURATION="Release"
BUILD_DIR="$ROOT/.build"
ARCHIVE_DIR="$BUILD_DIR/archive"
STAGING_DIR="$BUILD_DIR/ipa-staging"
DIST_DIR="$ROOT/dist"
IPA_NAME="LocalMusicPlayer-unsigned.ipa"
IPA_PATH="$DIST_DIR/$IPA_NAME"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This script must run on macOS with Xcode. Current OS: $(uname -s)" >&2
  exit 1
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "xcodebuild not found. Install Xcode from the App Store and run: sudo xcode-select --install" >&2
  exit 1
fi

echo "==> Cleaning build directories"
rm -rf "$ARCHIVE_DIR" "$STAGING_DIR" "$DIST_DIR"
mkdir -p "$ARCHIVE_DIR" "$STAGING_DIR/Payload" "$DIST_DIR"

echo "==> Archiving $TARGET ($CONFIGURATION, unsigned)"
xcodebuild archive \
  -project "$PROJECT" \
  -scheme "MusicApp" \
  -configuration "$CONFIGURATION" \
  -destination "generic/platform=iOS" \
  -archivePath "$ARCHIVE_DIR/$TARGET.xcarchive" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  CODE_SIGN_STYLE=Manual

APP_PATH="$ARCHIVE_DIR/$TARGET.xcarchive/Products/Applications/$TARGET.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "Expected app bundle not found: $APP_PATH" >&2
  exit 1
fi

echo "==> Assembling Payload/$TARGET.app"
cp -a "$APP_PATH" "$STAGING_DIR/Payload/"

echo "==> Creating $IPA_NAME"
(
  cd "$STAGING_DIR"
  zip -q -r -y "$IPA_PATH" Payload
)

echo "==> Done"
shasum -a 256 "$IPA_PATH"
echo "IPA: $IPA_PATH"
echo "Note: this IPA is unsigned. Sign/install it with 全能签, Sideloadly, or another local signing tool."
