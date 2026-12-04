#!/usr/bin/env bash
# Startprüfung vor jedem Update: Import wie im Editor, echter Start des Spiels und ein
# Durchlauf Menü → Mitarbeiterraum → Saal. Schlägt fehl bei jeder Fehlermeldung oder
# Warnung von Godot (außer fehlendem Audiogerät / V-Sync auf Servern ohne Grafikkarte).
# Aufruf: GODOT=/pfad/zu/godot ./tests/check_start.sh
# Ohne Bildschirm (Server/CI): xvfb-run -a ./tests/check_start.sh
# GODOT_ARGS="--headless" prüft ohne Fenster (z. B. auf GitHub).
GODOT="${GODOT:-godot}"
read -r -a EXTRA <<< "${GODOT_ARGS:-}"
DIR="$(cd "$(dirname "$0")/.." && pwd)"
status=0
# Nur Rauschen von Rechnern ohne Soundkarte/echte Grafik ignorieren.
IGNORE='ALSA|audio_driver|All audio drivers failed|audio_server.cpp|V-Sync|gl_manager|set_use_vsync|vulkan_context|pulseaudio'

check() {
	local title="$1"; shift
	echo "== $title"
	local out
	out="$("$GODOT" --path "$DIR" "${EXTRA[@]}" "$@" 2>&1)"
	local code=$?
	local problems
	# Godot schreibt die Herkunft eines Fehlers in die Zeile danach ("at: …"):
	# beide zusammen prüfen, damit Audio-Rauschen erkannt wird.
	problems="$(echo "$out" | awk '/^(ERROR|WARNING|SCRIPT ERROR|USER ERROR|USER WARNING)/ {prev=$0; next} prev!="" {print prev " | " $0; prev=""; next} {print}' \
		| grep -E "ERROR|WARNING|Parse Error|FEHLGESCHLAGEN|✗" | grep -Ev "$IGNORE")"
	echo "$out" | grep -E "✓|OK:" || true
	if [ -n "$problems" ] || [ $code -ne 0 ]; then
		echo "$out" | grep -Ev "$IGNORE" | tail -40
		echo "!! $title: Probleme gefunden (Exit-Code $code)"
		status=1
	else
		echo "   sauber"
	fi
}

EXTRA_SAVE=("${EXTRA[@]}"); EXTRA=()
check "Import (wie im Editor)" --headless --import
EXTRA=("${EXTRA_SAVE[@]}")
check "Echter Start, 120 Frames im Menü" --quit-after 120
check "Durchlauf Menü → Mitarbeiterraum → Saal" res://tests/smoke_flow.tscn
exit $status
