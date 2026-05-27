#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$PROJECT_DIR/.build"
APP_NAME="VoltGuard"
APP_BUNDLE="$PROJECT_DIR/build/$APP_NAME.app"

echo "Building $APP_NAME..."
swift build -c release

BINARY="$BUILD_DIR/release/$APP_NAME"

echo "Creating .app bundle at $APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BINARY" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$PROJECT_DIR/$APP_NAME/Info.plist" "$APP_BUNDLE/Contents/"

# Copy resources if any exist
if [ -d "$PROJECT_DIR/$APP_NAME/Resources" ]; then
    cp -R "$PROJECT_DIR/$APP_NAME/Resources/" "$APP_BUNDLE/Contents/Resources/"
fi

# Copy app icon if exists
if [ -f "$PROJECT_DIR/$APP_NAME/Resources/AppIcon.icns" ]; then
    cp "$PROJECT_DIR/$APP_NAME/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/"
fi

echo "✅ $APP_NAME.app created at: $APP_BUNDLE"
echo "Run with: open $APP_BUNDLE"
