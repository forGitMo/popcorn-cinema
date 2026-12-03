extends Node
## Tests für Säle, Drohnen, Finale und Spielstand:
##   godot --headless res://tests/test_progression.tscn

var _failures := 0


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func():
		print("FEHLGESCHLAGEN: Zeitüberschreitung")
		get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(10)
	var first_hall: Hall = main.hall
	var first_width := first_hall.width
	_check(first_hall.location_index == 0 and GameState.popcorn_value() == 1, "Start im ersten Saal, 1 $ pro Popcorn")

	# Umzug in den nächsten Saal.
	GameState.add_money(Locations.HALLS[1].cost)
	_check(GameState.buy("hall"), "Umzug in Saal 2 gekauft")
	await _frames(5)
	_check(main.hall.location_index == 1, "Neuer Saal wurde gebaut")
	_check(main.hall.width > first_width, "Neuer Saal ist größer")
	_check(GameState.popcorn_value() == 2, "Popcorn bringt jetzt 2 $")
	_check(main.player.global_position.distance_to(main.hall.player_spawn_point()) < 3.0, "Spieler steht im neuen Saal")
	_check(main.hall.popcorn_count() > 0, "Im neuen Saal liegt Popcorn")

	# Drohne sammelt ohne Spieler.
	main.player.global_position = Vector3(100, 0, 100)  # außer Reichweite
	var money_before := GameState.money
	GameState.add_money(Upgrades.DRONES[1].cost)
	money_before = GameState.money - Upgrades.DRONES[1].cost
	_check(GameState.buy("drones"), "Drohne gekauft")
	await _frames(2)
	_check(get_tree().get_nodes_in_group("drone").size() == 1, "Drohne fliegt im Saal")
	await _until(func(): return GameState.money > money_before, 25.0)
	_check(GameState.money > money_before, "Drohne bringt Popcorn zum Mülleimer (+%d $)" % (GameState.money - money_before))

	# Spielstand speichern und laden (ohne Datei).
	var saved := GameState.to_dict()
	GameState.reset()
	_check(GameState.levels.hall == 0, "Reset setzt auf Anfang")
	GameState.from_dict(saved)
	await _frames(3)
	_check(GameState.levels.hall == 1 and GameState.levels.drones == 1, "Laden stellt Saal und Drohnen wieder her")

	# Finale im letzten Saal.
	GameState.levels.hall = Locations.HALLS.size() - 1
	GameState.upgrades_changed.emit()
	await _frames(5)
	_check(Locations.is_last(main.hall.location_index), "Letzter Saal erreicht")
	_check(GameState.finale_available(), "Finale ist kaufbar")
	GameState.add_money(Locations.FINALE_COST)
	GameState.request_finale()
	_check(GameState.finale == GameState.Finale.RUNNING, "Gala-Premiere läuft")
	await _seconds(1.2)
	_check(main.hall.popcorn_count() > 0, "Popcorn regnet von der Decke")
	# Abkürzung für den Test: alles Popcorn sofort einsammeln lassen.
	await _until(func():
		for p in get_tree().get_nodes_in_group("popcorn"):
			p.collect(main.hall)
		return GameState.finale == GameState.Finale.DONE, 40.0)
	_check(GameState.finale == GameState.Finale.DONE, "Finale geschafft, wenn alles sauber ist")
	await _frames(2)
	var ending := main.get_children().filter(func(n): return n is EndingScreen)
	_check(ending.size() == 1, "Abspann wird gezeigt")
	_check(not GameState.finale_available(), "Finale kein zweites Mal")

	print("\n%s: %d Fehler" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _check(cond: bool, what: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + what)
	if not cond:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _until(cond: Callable, timeout: float) -> void:
	var waited := 0.0
	while not cond.call() and waited < timeout:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
