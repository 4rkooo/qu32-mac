#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/local"
swiftc -parse-as-library -target arm64-apple-macosx13.0 -module-cache-path "$out/cache" -I "$out" -L "$out" \
    -lDeskKit -lQuLink -lQuAudio -lMixCore \
    Sources/QuDesk/{WindowModel,Strip,Surface,USBView,DeskWindow}.swift Tests/RenderTests/main.swift -o "$out/render"
"$out/render" "${1:-$out/preview}"
