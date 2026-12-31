#!/usr/bin/env bash
set -euo pipefail

CONF=${1:-release}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

source "$ROOT/version.env"

# Validate values before constructing paths or embedding metadata in XML.
[[ "$CONF" == "debug" || "$CONF" == "release" ]] || { echo "Expected debug or release" >&2; exit 1; }
[[ "$APP_NAME" == "sony_for_mac" ]] || { echo "Unexpected app name" >&2; exit 1; }
[[ "$BUNDLE_ID" =~ ^[A-Za-z0-9.-]+$ ]] || exit 1
[[ "$MARKETING_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
[[ "$BUILD_NUMBER" =~ ^[0-9]+$ ]] || exit 1
[[ "$MACOS_MIN_VERSION" =~ ^[0-9]+\.[0-9]+$ ]] || exit 1

has_swiftui_macros() {
  [[ -e "$1/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" \
    || -e "$1/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" ]]
}

# Newer macOS SDKs implement SwiftUI's @State as a macro whose plugin ships only with
# Xcode, not the Command Line Tools. Prefer an installed Xcode when the active
# developer directory lacks it; an explicit DEVELOPER_DIR is always respected.
if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  ACTIVE_DEV=$(xcode-select -p 2>/dev/null || true)
  if [[ -z "$ACTIVE_DEV" ]] || ! has_swiftui_macros "$ACTIVE_DEV"; then
    for XCODE in /Applications/Xcode.app /Applications/Xcode*.app "$HOME"/Applications/Xcode*.app; do
      if [[ -d "$XCODE/Contents/Developer" ]] && has_swiftui_macros "$XCODE/Contents/Developer"; then
        export DEVELOPER_DIR="$XCODE/Contents/Developer"
        echo "Using toolchain from $XCODE (active developer directory lacks the SwiftUI macro plugin)"
        break
      fi
    done
  fi
fi

ARCH_LIST=( ${ARCHES:-} )
if [[ ${#ARCH_LIST[@]} -eq 0 ]]; then
  ARCH_LIST=("$(uname -m)")
fi

for ARCH in "${ARCH_LIST[@]}"; do
  [[ "$ARCH" == "arm64" || "$ARCH" == "x86_64" ]] || { echo "Unsupported architecture" >&2; exit 1; }
  swift build -c "$CONF" --arch "$ARCH"
done

STAGING=$(mktemp -d "$ROOT/.package.XXXXXX")
trap 'rm -rf "$STAGING"' EXIT
APP="$STAGING/${APP_NAME}.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

BUILD_TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
GIT_COMMIT=$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo "unknown")

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key><string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleExecutable</key><string>${APP_NAME}</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleShortVersionString</key><string>${MARKETING_VERSION}</string>
    <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key><string>${MACOS_MIN_VERSION}</string>
    <key>LSUIElement</key><true/>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key><string>${BUNDLE_ID}</string>
            <key>CFBundleURLSchemes</key><array><string>sonyformac</string></array>
        </dict>
    </array>
    <key>NSBluetoothAlwaysUsageDescription</key>
        <string>sony_for_mac talks to your Sony headphones over Bluetooth to control noise cancelling, the equalizer, and other playback settings.</string>
    <key>BuildTimestamp</key><string>${BUILD_TIMESTAMP}</string>
    <key>GitCommit</key><string>${GIT_COMMIT}</string>
</dict>
</plist>
PLIST

# Ask SwiftPM where it put the product: the layout differs between toolchains
# (e.g. .build/<arch>-apple-macosx/<conf> vs .build/out/Products/<Conf>), and a
# guessed path can silently pick up a stale binary from an older toolchain.
build_product_path() {
  local name="$1"
  local arch="$2"
  local bin_dir
  bin_dir=$(swift build -c "$CONF" --arch "$arch" --show-bin-path)
  [[ -x "$bin_dir/$name" ]] || { echo "Built product not found: $bin_dir/$name" >&2; exit 1; }
  echo "$bin_dir/$name"
}

install_binary() {
  local name="$1"
  local dest="$2"
  local binaries=()
  for arch in "${ARCH_LIST[@]}"; do
    binaries+=("$(build_product_path "$name" "$arch")")
  done
  if [[ ${#ARCH_LIST[@]} -gt 1 ]]; then
    lipo -create "${binaries[@]}" -output "$dest"
  else
    cp "${binaries[0]}" "$dest"
  fi
  chmod +x "$dest"
}

install_binary "$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/Resources/sony-xm5.scn" "$APP/Contents/Resources/sony-xm5.scn"
mkdir "$APP/Contents/Resources/Art"
cp "$ROOT"/Resources/Art/{orchard,off,near,mid,far}.jpg "$APP/Contents/Resources/Art/"

# Ensure contents are writable before stripping attributes and signing.
chmod -R u+w "$APP"

# Remove Finder metadata that interferes with code sealing, preserving quarantine.
xattr -dr com.apple.FinderInfo "$APP" 2>/dev/null || true
xattr -dr com.apple.ResourceFork "$APP" 2>/dev/null || true
find "$APP" -name '._*' -delete

# Local development signature with hardened runtime; no permissive entitlements.
codesign --force --sign - --options runtime "$APP"
codesign --verify --strict "$APP"
plutil -lint "$APP/Contents/Info.plist"

# Replace the previous build only after the new bundle has passed verification.
rm -rf "$ROOT/${APP_NAME}.app"
mv "$APP" "$ROOT/${APP_NAME}.app"

echo "Created $ROOT/${APP_NAME}.app"
