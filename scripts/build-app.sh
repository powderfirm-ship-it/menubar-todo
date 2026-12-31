#!/usr/bin/env bash
# Builds "build/Menubar Todo.app" from the Swift package.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
BUNDLE="build/Menubar Todo.app"

swift build -c "$CONFIG" --product MenubarTodo
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"
cp "$BIN_DIR/MenubarTodo" "$BUNDLE/Contents/MacOS/MenubarTodo"
cp Resources/Info.plist "$BUNDLE/Contents/Info.plist"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$BUNDLE/Contents/Resources/AppIcon.icns"

# Ad-hoc signature so macOS will launch it and allow Launch at Login.
codesign --force --sign - --timestamp=none "$BUNDLE" >/dev/null
echo "Built $BUNDLE"
