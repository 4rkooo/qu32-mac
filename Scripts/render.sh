#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/local"
views=()
for file in Sources/QuDesk/*.swift; do
    if [[ "$file" != "Sources/QuDesk/QuDeskApp.swift" ]]; then views+=("$file"); fi
done
swiftc -parse-as-library -target arm64-apple-macosx13.0 -module-cache-path "$out/cache" -I "$out" -L "$out" \
    -lDeskKit -lQuLink -lQuAudio -lMixCore -lQuVoice \
    "${views[@]}" Tests/RenderTests/main.swift -o "$out/render"
"$out/render" "${1:-$out/preview}"
