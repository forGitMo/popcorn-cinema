extends Node
## Test für Upgrades, Welt-Fortschritt und Ende (ohne Fenster):
##   godot --headless res://tests/test_progression.tscn
## Alle Linien kaufen → Ende → Abschluss-Video → Abspann → weiterspielen. Dazu Spielstand.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Cutscene := preload("res://scripts/cutscene.gd")
const _EndingScreen := preload("res://scripts/ending_screen.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")

var _failures := 0


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func():
		print("FEHLGESCHLAGEN: Zeitüberschreitung")
		get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	# Werte-Tabellen sind sinnvoll: Preise steigen, Werte werden besser.
	var tables_ok := true
	for line in _Upgrades.LINE_ORDER:
		var stages: Array = _Upgrades.LINES[line]
		for i in range(1, stages.size()):
			if stages[i].cost <= stages[i - 1].cost:
				tables_ok = false
	_check(tables_ok, "Upgrade-Preise steigen in jeder Linie")

	Net.use_save = false
	Net.configure(Net.Mode.OFFLINE)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.open_creator_on_start = false
	get_tree().root.add_child(main)
	await _until(func(): return main.player != null, 5.0)
	_check(GameState.world_progress() == 0.0 and not GameState.all_maxed(), "Neues Spiel: Welt 0 % sauber")

	# Alles bis auf die letzte Stufe kaufen.
	GameState.add_money(100000000)
	var last := ""
	for line in _Upgrades.LINE_ORDER:
		while GameState.next_upgrade(line).size() > 0:
			if line == "gebaeude" and GameState.levels[line] == _Upgrades.LINES[line].size() - 2:
				break
			_check_silent(GameState.buy(line))
	last = "gebaeude"
	_check(GameState.world_progress() > 0.9 and GameState.finale == GameState.Finale.NONE, "Fast alles gemaxed (%d %%), noch kein Ende" % int(GameState.world_progress() * 100))
	_check(main.cutscene == null, "Noch kein Abschluss-Video")
	_check(main.player.capacity == 20, "Rollcontainer trägt 20")

	GameState.buy(last)
	_check(GameState.all_maxed() and GameState.finale == GameState.Finale.DONE, "Alles gemaxed: Spiel geschafft")
	_check(main.factory.bounds().size == Vector2i(40, 26), "Größtes Gebäude: 40 × 26")
	await get_tree().process_frame
	_check(main.cutscene is _Cutscene and not main.player.input_enabled and not main.hud.visible, "Abschluss-Video läuft, Steuerung aus")
	await get_tree().create_timer(2.0).timeout
	_check(main.cutscene != null, "Video läuft noch nach 2 s")
	main.cutscene.finish()
	await get_tree().process_frame
	var ending: Node = null
	for c in main.get_children():
		if c is _EndingScreen:
			ending = c
	_check(ending != null, "Danach kommt der Abspann")
	_check(get_tree().get_nodes_in_group("cutscene").is_empty(), "Video ist weg")
	if ending:
		ending._continue()
	await get_tree().process_frame
	_check(main.player.input_enabled and main.hud.visible and main.player.camera.current, "Weiterspielen: Steuerung und HUD wieder da")

	# Video komplett durchlaufen lassen (läuft nicht ins Leere, keine Fehler).
	var cs := _Cutscene.new()
	main.add_child(cs)
	var done := [false]
	cs.finished.connect(func(): done[0] = true)
	await _until(func(): return done[0], _Cutscene.LENGTH + 4.0)
	_check(done[0], "Abschluss-Video läuft bis zum Ende durch")
	main.player.camera.current = true

	# Spielstand: alles wieder da.
	var saved := GameState.to_save_dict()
	var json: Variant = JSON.parse_string(JSON.stringify(saved))
	GameState.reset()
	_check(GameState.levels.korb == 0 and GameState.finale == GameState.Finale.NONE, "Reset: neues Spiel")
	GameState.from_dict(json)
	_check(GameState.all_maxed() and GameState.finale == GameState.Finale.DONE and GameState.money == saved.money, "Spielstand laden stellt alles wieder her")
	GameState.from_dict({"version": 1, "money": 999, "levels": {"tool": 3}})
	_check(GameState.money == 0, "Alter Popcorn-Spielstand wird nicht übernommen")

	print("\n%s: %d Fehler" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _check_silent(cond: bool) -> void:
	if not cond:
		_check(false, "Kauf fehlgeschlagen")


func _check(cond: bool, what: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + what)
	if not cond:
		_failures += 1


func _until(cond: Callable, timeout: float) -> void:
	var waited := 0.0
	while not cond.call() and waited < timeout:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
