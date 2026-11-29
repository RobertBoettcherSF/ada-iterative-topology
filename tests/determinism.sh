#!/bin/sh
# Native (contracts on) and WebAssembly (-gnatp) builds must print the same
# table and the same traced views, digit for digit (64-bit float policy).
# Needs bin/it (make all), obj/wasm/it.wasm (./build.sh) and node.
set -e
cd "$(dirname "$0")/.."
./bin/it raw > obj/native-raw.txt
node tests/wasm_raw.js obj/wasm/it.wasm > obj/wasm-raw.txt
if cmp -s obj/native-raw.txt obj/wasm-raw.txt; then
  echo "determinism: native and wasm identical ($(wc -l < obj/native-raw.txt) lines)"
else
  diff obj/native-raw.txt obj/wasm-raw.txt | head -20
  echo "determinism: native and wasm DIFFER"
  exit 1
fi
