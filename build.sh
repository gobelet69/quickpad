#!/bin/bash
set -euo pipefail

APP="QuickPad"
BUNDLE="${APP_BUNDLE:-${APP}.app}"
BUILD_CONFIG="${1:-release}"
UNIVERSAL="${UNIVERSAL:-0}"


echo "▸ Staging source files in /tmp to prevent iCloud coordination locks…"
BUILD_STAGE="$(mktemp -d /tmp/QuickPadBuildStage.XXXXXX)"
trap 'rm -rf "${BUILD_STAGE}"' EXIT
OUTPUT_BIN="${BUILD_STAGE}/${APP}"
cp -R Sources "${BUILD_STAGE}/"

echo "▸ Compiling ${APP} (${BUILD_CONFIG}, Universal=${UNIVERSAL})…"
cd "${BUILD_STAGE}"
SWIFT_FILES=$(find Sources/QuickPad -name "*.swift")

SDK_PATH=$(xcrun --show-sdk-path)

if [ "$UNIVERSAL" = "1" ]; then
    echo "  • Compiling Apple Silicon (arm64)..."
    swiftc -O -target arm64-apple-macos13.0 -sdk "${SDK_PATH}" -framework AppKit -framework WebKit ${SWIFT_FILES} -o "${OUTPUT_BIN}_arm64"
    echo "  • Compiling Intel (x86_64)..."
    swiftc -O -target x86_64-apple-macos13.0 -sdk "${SDK_PATH}" -framework AppKit -framework WebKit ${SWIFT_FILES} -o "${OUTPUT_BIN}_x86_64"
    echo "  • Merging Universal 2 binary with lipo..."
    lipo -create "${OUTPUT_BIN}_arm64" "${OUTPUT_BIN}_x86_64" -output "${OUTPUT_BIN}"
    file "${OUTPUT_BIN}"
elif [ "$BUILD_CONFIG" = "release" ]; then
    swiftc -O -target arm64-apple-macos13.0 -sdk "${SDK_PATH}" -framework AppKit -framework WebKit ${SWIFT_FILES} -o "${OUTPUT_BIN}"
else
    swiftc -g -Onone -target arm64-apple-macos13.0 -sdk "${SDK_PATH}" -framework AppKit -framework WebKit ${SWIFT_FILES} -o "${OUTPUT_BIN}"
fi

cd - >/dev/null

echo "▸ Packaging ${BUNDLE}…"
rm -rf "${BUNDLE}"
mkdir -p "${BUNDLE}/Contents/MacOS"
mkdir -p "${BUNDLE}/Contents/Resources"

cp "${OUTPUT_BIN}" "${BUNDLE}/Contents/MacOS/${APP}"
chmod +x "${BUNDLE}/Contents/MacOS/${APP}"

# Icon Composer is available with the macOS 26 SDK and later.
# Older toolchains still package the checked-in default rendition.
SDK_VERSION="$(xcrun --sdk macosx --show-sdk-version)"
ICON_NAME=""
if [ "${SDK_VERSION%%.*}" -ge 26 ]; then
    ICON_OUTPUT="${BUILD_STAGE}/icon"
    mkdir -p "$ICON_OUTPUT"
    xcrun actool "$(pwd -P)/Resources/AppIcon.icon" --compile "$ICON_OUTPUT" --platform macosx \
        --minimum-deployment-target 13.0 --app-icon AppIcon \
        --output-partial-info-plist "$ICON_OUTPUT/partial.plist" \
        --output-format human-readable-text --warnings --errors
    test -s "$ICON_OUTPUT/Assets.car" && test -s "$ICON_OUTPUT/AppIcon.icns" || {
        echo "Icon Composer output is incomplete" >&2
        exit 1
    }
    cp "$ICON_OUTPUT/Assets.car" "$ICON_OUTPUT/AppIcon.icns" "${BUNDLE}/Contents/Resources/"
    ICON_NAME="AppIcon"
else
    cp "Resources/AppIcon.icns" "${BUNDLE}/Contents/Resources/AppIcon.icns"
fi

cat > "${BUNDLE}/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>QuickPad</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>org.111iridescence.quickpad</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>QuickPad</string>
    <key>CFBundleDisplayName</key>
    <string>QuickPad</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.2.0</string>
    <key>CFBundleVersion</key>
    <string>5</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Plain Text</string>
            <key>CFBundleTypeRole</key>
            <string>Editor</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.text</string>
                <string>public.plain-text</string>
                <string>public.data</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
PLIST

if [ -n "$ICON_NAME" ]; then
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconName string $ICON_NAME" "${BUNDLE}/Contents/Info.plist"
fi

echo "▸ Stripping extended attributes and signing ${BUNDLE}…"
xattr -cr "${BUNDLE}"
codesign --force --deep --sign - "${BUNDLE}"
codesign --verify --deep --strict --verbose=1 "${BUNDLE}"

echo "✓ Successfully built and signed ${BUNDLE}!"
