#!/usr/bin/env sh
# Startet alle automatischen Tests ohne Fenster.
# Aufruf: GODOT=/pfad/zu/godot ./run_tests.sh   (Standard: "godot" im PATH)
GODOT="${GODOT:-godot}"
status=0
for t in tests/test_*.tscn; do
	echo "== $t"
	"$GODOT" --headless --path "$(dirname "$0")" "res://$t" 2>&1 | grep -E "✓|✗|OK:|FEHLGESCHLAGEN|SCRIPT ERROR" || status=1
	"$GODOT" --headless --path "$(dirname "$0")" "res://$t" >/dev/null 2>&1 || status=1
done
exit $status
