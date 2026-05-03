#!/bin/bash
# =============================================================================
# build_app - 编译 AppleScript UI 为 macOS .app
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="股票软件控制台.app"
OUTPUT_DIR="$HOME/Applications"
OUTPUT_APP="$OUTPUT_DIR/$APP_NAME"
BUILD_SCRIPT="$SCRIPT_DIR/.console_ui.build.js"
SOURCE_ICON_ICNS="$SCRIPT_DIR/console.icns"

mkdir -p "$OUTPUT_DIR"

sed "s#__CONSOLE_DIR__#$SCRIPT_DIR#g" "$SCRIPT_DIR/console_ui.js" > "$BUILD_SCRIPT"
osacompile -l JavaScript -o "$OUTPUT_APP" "$BUILD_SCRIPT"
rm -f "$BUILD_SCRIPT"

if [ -f "$SOURCE_ICON_ICNS" ]; then
    cp "$SOURCE_ICON_ICNS" "$OUTPUT_APP/Contents/Resources/applet.icns"
fi

echo "已生成: $OUTPUT_APP"
echo "可直接打开:"
echo "  open \"$OUTPUT_APP\""
