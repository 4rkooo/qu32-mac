#!/bin/bash
# Reproducible build for Apple silicon with Command Line Tools alone.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/local"
mkdir -p "$out"
flags=(-target arm64-apple-macosx13.0 -swift-version 5 -module-cache-path "$out/cache" -I "$out" -L "$out")
modules=(DeskKit MixCore QuLink QuAudio QuVoice)
libs=()
for m in "${modules[@]}"; do
    src=(Sources/"$m"/*.swift)
    swiftc "${flags[@]}" -parse-as-library -emit-module -emit-module-path "$out/$m.swiftmodule" -emit-library -static -module-name "$m" "${src[@]}" -o "$out/lib$m.a"
    swiftc "${flags[@]}" -l"$m" "Tests/${m}Tests/main.swift" -o "$out/${m}Tests"
    "$out/${m}Tests"
    libs+=("-l$m")
done
for suite in GroupTests FXTests; do
    swiftc "${flags[@]}" -lMixCore "Tests/$suite/main.swift" -o "$out/$suite"
    "$out/$suite"
done
Scripts/test-bench.sh
Scripts/test-window.sh
if [[ ${1:-} == test ]]; then exit; fi
app="$out/Qu-32.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/QuDesk.icns "$app/Contents/Resources/"
cp Resources/Info.plist "$app/Contents/"
swiftc "${flags[@]}" -parse-as-library -module-name QuDesk Sources/QuDesk/*.swift "${libs[@]}" -o "$app/Contents/MacOS/QuDesk"
codesign --force --sign - "$app"
Scripts/test-bundle.sh "$app"
echo "$app"
