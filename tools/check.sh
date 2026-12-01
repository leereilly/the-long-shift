#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
mkdir -p build
touch build/.gdignore
"$GODOT_BIN" --headless --path . --editor --import > build/import.log 2>&1
if grep -E 'SCRIPT ERROR:|^ERROR:' build/import.log; then
  exit 1
fi
"$GODOT_BIN" --headless --path . --script res://tests/run.gd > build/tests.log 2>&1
cat build/tests.log
if grep -E 'SCRIPT ERROR:|^ERROR:' build/tests.log; then
  exit 1
fi
"$GODOT_BIN" --headless --path . --script res://tests/engagement.gd > build/engagement-tests.log 2>&1
cat build/engagement-tests.log
if grep -E 'SCRIPT ERROR:|^ERROR:' build/engagement-tests.log; then
  exit 1
fi
"$GODOT_BIN" --headless --path . --script res://tests/crash_messages.gd > build/crash-messages-tests.log 2>&1
cat build/crash-messages-tests.log
if grep -E 'SCRIPT ERROR:|^ERROR:' build/crash-messages-tests.log; then
  exit 1
fi
"$GODOT_BIN" --headless --path . --script res://tests/scores.gd > build/scores-tests.log 2>&1
cat build/scores-tests.log
if grep -E 'SCRIPT ERROR:|^ERROR:' build/scores-tests.log; then
  exit 1
fi
"$GODOT_BIN" --headless --path . --script res://tests/festival.gd > build/festival-tests.log 2>&1
cat build/festival-tests.log
if grep -E 'SCRIPT ERROR:|^ERROR:' build/festival-tests.log; then
  exit 1
fi
"$GODOT_BIN" --headless --path . --script res://tests/reentry.gd > build/reentry-tests.log 2>&1
cat build/reentry-tests.log
if grep -E 'SCRIPT ERROR:|^ERROR:' build/reentry-tests.log; then
  exit 1
fi
