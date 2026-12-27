#!/usr/bin/env bash
set -euo pipefail

moon build --target wasm-gc --release
moon build --target js --release
cp _build/wasm-gc/release/build/cmd/web_bridge/web_bridge.wasm web/cronexpr.wasm
cp _build/js/release/build/cmd/web_bridge/web_bridge.js web/cronexpr_engine.js
echo "Built web/cronexpr.wasm (wasm-gc) and web/cronexpr_engine.js (js fallback) successfully."
