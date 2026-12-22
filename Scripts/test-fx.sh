#!/bin/bash
# Synthetic FX settings only. No audio graph or mixer connection.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/.build/fx"
mkdir -p "$out"
flags=(-target arm64-apple-macosx13.0 -swift-version 5 -module-cache-path "$out/cache" -I "$out" -L "$out")
swiftc "${flags[@]}" -parse-as-library -emit-module -emit-module-path "$out/MixCore.swiftmodule" \
    -emit-library -static -module-name MixCore Sources/MixCore/*.swift -o "$out/libMixCore.a"
swiftc "${flags[@]}" -lMixCore Tests/FXTests/main.swift -o "$out/fx-tests"
"$out/fx-tests"
