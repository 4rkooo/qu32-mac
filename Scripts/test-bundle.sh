#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="${1:-$PWD/.build/local/Qu-32.app}"
info="$app/Contents/Info.plist"
plutil -lint "$info"
read_key() { plutil -extract "$1" raw -o - "$info"; }
[[ "$(read_key CFBundleIdentifier)" == "com.4rkooo.qu32mac" ]]
[[ "$(read_key CFBundleShortVersionString)" == "0.2.0" ]]
[[ -n "$(read_key NSSpeechRecognitionUsageDescription)" && -n "$(read_key NSMicrophoneUsageDescription)" && -n "$(read_key NSLocalNetworkUsageDescription)" ]]
exe="$app/Contents/MacOS/$(read_key CFBundleExecutable)"
[[ -x "$exe" ]]
lipo "$exe" -verify_arch arm64
icon=$(read_key CFBundleIconFile)
[[ -s "$app/Contents/Resources/$icon" ]]
codesign --verify --strict "$app"
if nm "$exe" | grep -E 'connectToLoopback|IsolatedSend|SyntheticUSB|WindowMic' >/dev/null; then
    echo "Test harness linked into application" >&2
    exit 1
fi
echo "Bundle passed • Mac metadata, arm64 executable, icon and local signature"
