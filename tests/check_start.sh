#!/usr/bin/env bash
# Startprüfung vor jedem Update: Import wie im Editor, echter Start des Spiels und ein
# Durchlauf Menü → Waschsalon → Wäsche schrubben. Schlägt fehl bei jeder Fehlermeldung oder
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
	# Hängt das Spiel (z. B. graues Fenster nach einem Skriptfehler), gilt das als Fehler.
	out="$(timeout 300 "$GODOT" --path "$DIR" "${EXTRA[@]}" "$@" 2>&1)"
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
check "Durchlauf Menü → Waschsalon → Waschbecken" res://tests/smoke_flow.tscn

# Veralteter Klassen-Cache: Wer ein Update zieht, hat oft noch den .godot-Ordner der
# alten Version. Das Spiel muss trotzdem bis ins Menü starten. Dazu den Klassen-Cache
# einer älteren Version (Standard: origin/main, sonst CACHE_REF) in eine Kopie legen.
CACHE_REF="${CACHE_REF:-origin/main}"
if git -C "$DIR" rev-parse --verify -q "$CACHE_REF" >/dev/null; then
	TMP="$(mktemp -d)"
	git -C "$DIR" archive "$CACHE_REF" | tar -x -C "$TMP/" --one-top-level=old
	"$GODOT" --headless --path "$TMP/old" --import >/dev/null 2>&1
	mkdir -p "$TMP/new"
	(cd "$DIR" && tar -c --exclude=.git --exclude=.godot .) | tar -x -C "$TMP/new"
	"$GODOT" --headless --path "$TMP/new" --import >/dev/null 2>&1
	cp "$TMP/old/.godot/global_script_class_cache.cfg" "$TMP/new/.godot/"
	SAVE_DIR="$DIR"; DIR="$TMP/new"
	check "Start mit altem Klassen-Cache ($CACHE_REF)" --quit-after 120
	check "Durchlauf mit altem Klassen-Cache ($CACHE_REF)" res://tests/smoke_flow.tscn
	# Härtester Fall: ein Klassen-Cache, der gar keine Klassen kennt (älter als jedes
	# Release). Kein Skript darf von globalen Klassennamen abhängen.
	printf 'list=[]\n' > "$TMP/new/.godot/global_script_class_cache.cfg"
	check "Start mit leerem Klassen-Cache" --quit-after 120
	printf 'list=[]\n' > "$TMP/new/.godot/global_script_class_cache.cfg"
	check "Durchlauf mit leerem Klassen-Cache" res://tests/smoke_flow.tscn
	DIR="$SAVE_DIR"
	rm -rf "$TMP"
else
	echo "== Start mit altem Klassen-Cache: übersprungen ($CACHE_REF nicht gefunden)"
fi
exit $status
