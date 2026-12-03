#!/usr/bin/env sh
# Koop-Test: startet Host und Gast als zwei Godot-Prozesse auf diesem Rechner.
# Aufruf: GODOT=/pfad/zu/godot tests/run_multiplayer_test.sh
GODOT="${GODOT:-godot}"
DIR="$(cd "$(dirname "$0")/.." && pwd)"
TMP="${MP_LOG_DIR:-$(mktemp -d)}"
"$GODOT" --headless --path "$DIR" res://tests/mp_check.tscn -- role=host > "$TMP/host.log" 2>&1 &
HOST=$!
sleep 2
"$GODOT" --headless --path "$DIR" res://tests/mp_check.tscn -- role=client > "$TMP/client.log" 2>&1
CLIENT_STATUS=$?
wait $HOST
HOST_STATUS=$?
grep -hE "^\[(host|client)\]|SCRIPT ERROR" "$TMP/host.log" "$TMP/client.log"
if grep -q "SCRIPT ERROR" "$TMP/host.log" "$TMP/client.log"; then exit 1; fi
[ $CLIENT_STATUS -eq 0 ] && [ $HOST_STATUS -eq 0 ]
