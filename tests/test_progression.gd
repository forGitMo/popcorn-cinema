extends Node
## Tests für Level (Säle), Drohnen, Ende und Spielstand:
##   godot --headless res://tests/test_progression.tscn

var _failures := 0


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(func():
		print("FEHLGESCHLAGEN: Zeitüberschreitung")
		get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(10)
	_check(main.location is StaffRoom, "Start im Mitarbeiterraum")
	GameState.request_start_shift()
	await _frames(5)
	var hall: Hall = main.hall
	var first_width := hall.width
	_check(hall.location_index == 0 and GameState.popcorn_value() == 1, "Start im ersten Saal, 1 $ pro Popcorn")
	_check(GameState.hall_total == hall.carpet_popcorn + hall.loose_popcorn and hall.carpet_popcorn == Locations.HALLS[0].popcorn, "Zähler kennt die Popcorn-Menge (%d)" % GameState.hall_total)

	# Drohne sammelt ohne Spieler.
	main.player.global_position = Vector3(100, 0, 100)  # außer Reichweite
	GameState.add_money(Upgrades.DRONES[1].cost)
	var money_before := GameState.money - Upgrades.DRONES[1].cost
	_check(GameState.buy("drones"), "Drohne gekauft")
	await _frames(2)
	_check(get_tree().get_nodes_in_group("drone").size() == 1, "Drohne fliegt im Saal")
	await _until(func(): return GameState.money > money_before, 25.0)
	_check(GameState.money > money_before, "Drohne bringt Popcorn zum Mülleimer (+%d $)" % (GameState.money - money_before))
	await _seconds(0.3)
	_check(GameState.hall_remaining < GameState.hall_total, "Restzähler sinkt (%d/%d)" % [GameState.hall_remaining, GameState.hall_total])
	# Ohne einzelne Stücke fegt die Drohne den Teppich.
	var trash: TrashCan = get_tree().get_nodes_in_group("trash_can")[0]
	for p in get_tree().get_nodes_in_group("popcorn"):
		p.collect(trash)
	var carpet_before: int = hall.carpet.remaining_count
	await _until(func(): return hall.carpet.remaining_count < carpet_before, 15.0)
	_check(hall.carpet.remaining_count < carpet_before, "Drohne fegt den Popcorn-Teppich (%d Zellen)" % (carpet_before - hall.carpet.remaining_count))

	# Saal leer räumen (Abkürzung: alles direkt in den Mülleimer).
	_clear_hall(main.hall)
	await _until(func(): return GameState.hall_cleared, 10.0)
	_check(GameState.hall_cleared, "Leerer Saal wird als sauber erkannt")
	await _until(func(): return GameState.in_staff_room, 10.0)
	_check(main.location is StaffRoom and GameState.levels.hall == 1, "Danach zurück in den Mitarbeiterraum, Saal 2 ist dran")
	_check(main.player.global_position.distance_to(main.location.player_spawn_point()) < 4.0, "Spieler steht im Mitarbeiterraum")
	GameState.request_start_shift()
	await _frames(5)
	_check(main.hall.location_index == 1, "Durch die Tür geht es in Saal 2")
	_check(main.hall.width > first_width, "Saal 2 ist größer")
	_check(GameState.popcorn_value() == 2, "Popcorn bringt jetzt 2 $")
	_check(main.hall.popcorn_count() >= Locations.HALLS[1].popcorn * 0.9, "Saal 2 ist wieder voll")
	_check(not GameState.hall_cleared, "Neuer Saal ist nicht mehr „sauber“")
	_check(main.player.global_position.distance_to(main.hall.player_spawn_point()) < 4.0, "Spieler steht im neuen Saal")

	# Wer noch Popcorn in der Hand hat, hält den Saal „schmutzig“.
	main.player.carried = 1
	_clear_hall(main.hall)
	await _seconds(0.5)
	_check(not GameState.hall_cleared, "Saal ist erst sauber, wenn alles im Mülleimer ist")
	main.player.carried = 0
	await _until(func(): return GameState.hall_cleared, 5.0)
	_check(GameState.hall_cleared, "… dann aber schon")
	await _until(func(): return GameState.in_staff_room, 10.0)
	_check(GameState.levels.hall == 2, "Saal 3 ist dran")

	# Spielstand speichern und laden (ohne Datei).
	var saved := GameState.to_dict()
	GameState.reset()
	_check(GameState.levels.hall == 0, "Reset setzt auf Anfang")
	GameState.from_dict(saved)
	await _frames(3)
	_check(GameState.levels.hall == 2 and GameState.levels.drones == 1, "Laden stellt Saal und Drohnen wieder her")
	_check(main.location is StaffRoom, "Nach dem Laden geht es im Mitarbeiterraum los")

	# Letzter Saal: sauber = Spiel geschafft.
	GameState.levels.hall = Locations.HALLS.size() - 1
	GameState.upgrades_changed.emit()
	GameState.request_start_shift()
	await _frames(5)
	_check(Locations.is_last(main.hall.location_index), "Letzter Saal erreicht")
	_clear_hall(main.hall)
	await _until(func(): return GameState.finale == GameState.Finale.DONE, 10.0)
	_check(GameState.finale == GameState.Finale.DONE, "Letzter Saal sauber = Spiel geschafft")
	await _frames(2)
	var ending := main.get_children().filter(func(n): return n is EndingScreen)
	_check(ending.size() == 1, "Abspann wird gezeigt")

	print("\n%s: %d Fehler" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _clear_hall(hall: Hall) -> void:
	var trash: TrashCan = get_tree().get_nodes_in_group("trash_can")[0]
	for d in get_tree().get_nodes_in_group("drone"):
		d.carried = 0
	for p in get_tree().get_nodes_in_group("popcorn"):
		p.collect(trash)
	hall.carpet.sweep(Vector2.ZERO, 1000.0, 1.0e9)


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
