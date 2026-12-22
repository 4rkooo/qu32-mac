#!/bin/bash
# Build the isolated-send exercise separately from QuDesk.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/local"
if [[ ! -f "$out/libQuLink.a" || ! -f "$out/QuLink.swiftmodule" ]]; then
    echo 'Run Scripts/build.sh test first to compile QuLink.' >&2
    exit 1
fi
swiftc -target arm64-apple-macosx13.0 -swift-version 5 -module-cache-path .build/bench-cache \
    -I "$out" -L "$out" -lQuLink Bench/IsolatedSend.swift Bench/main.swift -o "$out/bench-tests"
"$out/bench-tests"
