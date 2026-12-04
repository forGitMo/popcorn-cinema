#!/usr/bin/env sh
# Startet alle automatischen Tests ohne Fenster.
# Aufruf: GODOT=/pfad/zu/godot ./run_tests.sh   (Standard: "godot" im PATH)
GODOT="${GODOT:-godot}"
DIR="$(cd "$(dirname "$0")" && pwd)"
status=0
for t in "$DIR"/tests/test_*.tscn; do
	name="tests/$(basename "$t")"
	echo "== $name"
	out="$("$GODOT" --headless --path "$DIR" "res://$name" 2>&1)" || status=1
	echo "$out" | grep -E "✓|✗|OK:|FEHLGESCHLAGEN|SCRIPT ERROR" || status=1
	echo "$out" | grep -q "SCRIPT ERROR" && status=1
done
echo "== Koop (Host + Gast)"
GODOT="$GODOT" "$DIR/tests/run_multiplayer_test.sh" || status=1
exit $status
