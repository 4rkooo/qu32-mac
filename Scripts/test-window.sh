#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
out="$PWD/.build/local"
swiftc -target arm64-apple-macosx13.0 -module-cache-path "$out/cache" -I "$out" -L "$out" -lDeskKit -lQuAudio -lQuLink -lMixCore -lQuVoice Sources/QuDesk/{WindowModel,Strip,ProfileStore,DeskReport}.swift Tests/WindowTests/main.swift -o "$out/window-tests"
"$out/window-tests"
