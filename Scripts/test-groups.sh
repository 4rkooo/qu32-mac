#!/bin/bash
# Exercise rehearsal group management without opening a window or a desk connection.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/groups"
mkdir -p "$out"
flags=(-target arm64-apple-macosx13.0 -swift-version 5 -module-cache-path "$out/cache" -I "$out" -L "$out")
swiftc "${flags[@]}" -parse-as-library -emit-module -emit-module-path "$out/MixCore.swiftmodule" \
    -emit-library -static -module-name MixCore Sources/MixCore/*.swift -o "$out/libMixCore.a"
swiftc "${flags[@]}" -lMixCore Tests/GroupTests/main.swift -o "$out/group-tests"
"$out/group-tests"
