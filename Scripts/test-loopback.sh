#!/bin/bash
# Standalone TCP integration test. The app build never compiles QU_TESTING.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/loopback"
mkdir -p "$out"
flags=(-target arm64-apple-macosx13.0 -swift-version 5 -module-cache-path "$out/cache" -I "$out" -L "$out")
swiftc "${flags[@]}" -DQU_TESTING -parse-as-library -emit-module -emit-module-path "$out/QuLink.swiftmodule" \
    -emit-library -static -module-name QuLink Sources/QuLink/*.swift -o "$out/libQuLink.a"
swiftc "${flags[@]}" -lQuLink Tests/LoopbackTests/main.swift -o "$out/loopback-tests"
"$out/loopback-tests"
