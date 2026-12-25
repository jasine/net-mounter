#!/bin/bash
set -euo pipefail

# Configuration
APP_NAME="NetMounter"
VERSION="${1:-1.4.5}"
SIGNING_IDENTITY="${NETMOUNTER_SIGNING_IDENTITY:--}"
BUILD_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
BINARY_PATH="$BUILD_DIR/$APP_NAME"
RESOURCE_BUNDLE_PATH="$BUILD_DIR/${APP_NAME}_${APP_NAME}.bundle"
OUTPUT_DIR="."
APP_BUNDLE="$OUTPUT_DIR/$APP_NAME.app"

# SwiftPM places the linked binary target's frameworks next to the executable
# inside the build products directory. The Sparkle.framework produced from
# the .binaryTarget (Sparkle-for-Swift-Package-Manager.zip) is already a
# universal arm64+x86_64 bundle ready to ship.
SPARKLE_FRAMEWORK_PATH="$BUILD_DIR/Sparkle.framework"
if [ ! -d "$SPARKLE_FRAMEWORK_PATH" ]; then
    echo "Sparkle.framework not found at $SPARKLE_FRAMEWORK_PATH. Run 'swift build -c release --arch arm64 --arch x86_64' first." >&2
    exit 1
fi
SPARKLE_VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$SPARKLE_FRAMEWORK_PATH/Resources/Info.plist" 2>/dev/null || echo "unknown")"
echo "Bundling Sparkle.framework ($SPARKLE_VERSION) from: $SPARKLE_FRAMEWORK_PATH"

# Ensure release build exists
if [ ! -f "$BINARY_PATH" ]; then
    echo "Release binary not found. Building..."
    swift build -c release --arch arm64 --arch x86_64
fi

# SwiftPM resources must travel with the executable; Bundle.module traps without them.
# Check before replacing an existing app.
if [ ! -d "$RESOURCE_BUNDLE_PATH" ]; then
    echo "Resource bundle not found: $RESOURCE_BUNDLE_PATH. Rebuild the release before packaging." >&2
    exit 1
fi

# Create App Bundle Structure
echo "Creating App Bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy Binary
cp "$BINARY_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
# Remove build-path debug maps only from the distributed copy. Preserve UUIDs and the original dSYM.
xcrun strip -S "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp -R "$RESOURCE_BUNDLE_PATH" "$APP_BUNDLE/Contents/Resources/"

# Bundle Sparkle.framework into Contents/Frameworks so the @rpath reference
# resolves at launch. The xcframework ships the framework at
# .../macos-arm64_x86_64/Sparkle.framework; copy the whole framework (which
# carries its own versioned binaries, XPC services, and Updater app).
mkdir -p "$APP_BUNDLE/Contents/Frameworks"
cp -R "$SPARKLE_FRAMEWORK_PATH" "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework"
# Strip any local-only dSYM copy that travelled with the framework (we keep the
# build product's dSYM separately for symbolication).
rm -rf "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework.dSYM"
rm -rf "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework/Versions/B/Sparkle.dSYM" 2>/dev/null || true

# Process Icon
if [ -f "app_icon.png" ]; then
    echo "Processing App Icon..."
    chmod +x generate_icns.sh
    ./generate_icns.sh "app_icon.png" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
else
    echo "Warning: app_icon.png not found, skipping icon generation."
fi

# Create Info.plist
echo "Creating Info.plist..."
cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.netmounter.app</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/> <!-- This makes it a menu bar app (hidden from dock) if desired, set to false if you want dock icon -->
    <key>NSHighResolutionCapable</key>
    <true/>
    <!-- Sparkle: SUFeedURL is left empty until the first signed release ships.
         UpdateService.start() detects this and silently disables auto-update,
         so the integration can land before the feed is published. -->
    <key>SUFeedURL</key>
    <string></string>
    <key>SUPublicEDKey</key>
    <string>ksVZkuYkXFtSjvA5DjuNOIuhlhSXsEBNU8v5dneGij4=</string>
    <key>SUEnableAutomaticChecks</key>
    <false/>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>netmounter</string>
            </array>
            <key>CFBundleURLName</key>
            <string>com.netmounter.app</string>
        </dict>
    </array>
</dict>
</plist>
EOF

# Copy Icon (If available, otherwise skip)
# if [ -f "AppIcon.icns" ]; then
#     cp "AppIcon.icns" "$APP_BUNDLE/Contents/Resources/"
# fi

# An explicit, stable identity preserves Keychain application trust across releases.
# Default remains ad-hoc for local development; never auto-select a user's certificate.
echo "Signing App..."
# Sparkle ships with bundled XPC services and an Updater.app; sign each before
# the outer --deep so hardened-runtime + notarisation can verify the chain.
sign_one() {
    local target="$1"
    if [ "$SIGNING_IDENTITY" = "-" ]; then
        codesign --force --sign - "$target"
    else
        codesign --force --options runtime --timestamp --sign "$SIGNING_IDENTITY" "$target"
    fi
}
if [ -d "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework/XPCServices" ]; then
    while IFS= read -r -d "" xpc; do
        sign_one "$xpc"
    done < <(find "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework/XPCServices" -maxdepth 2 -name "*.xpc" -print0)
fi
if [ -d "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework/Versions/B/Updater.app" ]; then
    sign_one "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework/Versions/B/Updater.app"
fi
if [ -d "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework" ]; then
    sign_one "$APP_BUNDLE/Contents/Frameworks/Sparkle.framework"
fi
if [ "$SIGNING_IDENTITY" = "-" ]; then
    codesign --force --deep --sign - "$APP_BUNDLE"
else
    codesign --force --deep --options runtime --timestamp --sign "$SIGNING_IDENTITY" "$APP_BUNDLE"
fi

echo "Done! App created at $APP_BUNDLE"
echo "You can move this to /Applications to install it."
