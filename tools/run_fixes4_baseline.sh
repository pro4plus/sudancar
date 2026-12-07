#!/bin/bash
# Run street 8s autotest + test track for all nine vehicles, parse results.
# Usage: run_baseline.sh <tag>  — writes results to /tmp/mishwar-<tag>.txt
# Serialized with the shared godot lock (other workers run godot too).
set -u
TAG="${1:-run}"
OUT="/tmp/mishwar-${TAG}.txt"
GODOT="$HOME/workspace/tools-godot/godot"
cd "$HOME/workspace/mishwar-sudan" || exit 1
: > "$OUT"
for v in hilux hilux80 hilux82 hilux83 hilux84 hyundai bluevan rosa lorry; do
  echo "=== STREET $v ===" >> "$OUT"
  flock -w 900 /tmp/mishwar-godot.lock "$GODOT" --headless --path . \
    res://scenes/gameplay/main.tscn -- --autotest --autotest-vehicle="$v" \
    2>&1 | grep -E "AUTOTEST\] DONE|AIR-TEST" >> "$OUT"
  echo "=== TRACK $v ===" >> "$OUT"
  flock -w 900 /tmp/mishwar-godot.lock "$GODOT" --headless --path . \
    res://scenes/test/test_track.tscn -- --test-track --test-vehicle="$v" \
    2>&1 | grep -E "TRACK\] SUMMARY" >> "$OUT"
done
cat "$OUT"
