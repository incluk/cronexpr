#!/usr/bin/env bash
set -euo pipefail

moon build --target js --release
cp _build/js/release/build/cmd/web_bridge/web_bridge.js web/cronexpr_engine.js
echo "Built web/cronexpr_engine.js successfully."
