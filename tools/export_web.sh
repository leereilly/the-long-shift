#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
mkdir -p build/web
touch build/.gdignore
"$GODOT_BIN" --headless --path . --export-release Web build/web/index.html > build/export.log 2>&1
if grep -E 'SCRIPT ERROR:|^ERROR:' build/export.log; then
  exit 1
fi
touch build/web/.nojekyll
rm -f build/web/index.png.import build/web/index.icon.png.import build/web/index.apple-touch-icon.png.import
printf 'Web build: %s/build/web/index.html\n' "$PWD"
