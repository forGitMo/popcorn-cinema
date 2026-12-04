extends Node
## Tests für Level (Säle), Drohnen, Ende und Spielstand:
##   godot --headless res://tests/test_progression.tscn

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _EndingScreen := preload("res://scripts/ending_screen.gd")
const _Hall := preload("res://scripts/hall.gd")
const _Lobby := preload("res://scripts/lobby.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Player := preload("res://scripts/player.gd")
const _StaffRoom := preload("res://scripts/staff_room.gd")
const _TrashCan := preload("res://scripts/trash_can.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")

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
	var player: _Player = main.player
	_check(main.location is _StaffRoom and GameState.active_halls.is_empty(), "Start im Mitarbeiterraum, kein Saal geladen")

	# Open World: direkt einen beliebigen Saal wählen.
	main.travel(player, 2)
	await _frames(5)
	var hall: _Hall = main.hall
	_check(hall != null and hall.location_index == 2 and player.zone == 2, "Saal 3 frei wählbar")
	_check(GameState.popcorn_value(2) == _Locations.HALLS[2].value, "Popcorn aus Saal 3 bringt %d $" % GameState.popcorn_value(2))
	await _frames(5)
	_check(GameState.hall_progress[2][1] == hall.carpet_popcorn + hall.loose_popcorn, "Zähler kennt die Popcorn-Menge (%d)" % GameState.hall_progress[2][1])

	# Drohne sammelt ohne Spieler (der steht weit weg im Saal).
	player.global_position = hall.to_global(Vector3(0, 0.1, hall.depth / 2.0 - 1.0))
	GameState.add_money(_Upgrades.DRONES[1].cost)
	var money_before := GameState.money - _Upgrades.DRONES[1].cost
	_check(GameState.buy("drones"), "Drohne gekauft")
	await _frames(2)
	_check(hall.drones_root.get_child_count() == 1, "Drohne fliegt im Saal")
	await _until(func(): return GameState.money > money_before, 25.0)
	_check(GameState.money > money_before, "Drohne bringt Popcorn zum Mülleimer (+%d $)" % (GameState.money - money_before))
	_check(GameState.money - money_before >= _Locations.HALLS[2].value, "Preis des Saals gilt")
	# Ohne einzelne Stücke fegt die Drohne den Teppich.
	var trash: _TrashCan = _trash(hall)
	for p in hall.popcorn_root.get_children():
		p.collect(trash)
	var carpet_before: int = hall.carpet.remaining_count
	await _until(func(): return hall.carpet.remaining_count < carpet_before, 15.0)
	_check(hall.carpet.remaining_count < carpet_before, "Drohne fegt den Popcorn-Teppich (%d Zellen)" % (carpet_before - hall.carpet.remaining_count))

	# Saal verlassen: wird entladen, Stand bleibt erhalten.
	# Drohnen kurz abschalten, damit der Teppich-Stand vergleichbar bleibt.
	GameState.levels.drones = 0
	for d in hall.drones_root.get_children():
		d.process_mode = Node.PROCESS_MODE_DISABLED
	var cells_left: int = hall.carpet.remaining_count
	main.travel(player, _Locations.LOBBY)
	await _frames(3)
	_check(main.location is _Lobby, "Raus ins Foyer")
	await _until(func(): return GameState.active_halls.is_empty(), 6.0)
	_check(GameState.active_halls.is_empty() and GameState.hall_states.has(2), "Leerer Saal wird entladen, Stand gemerkt")
	main.travel(player, 2)
	await _frames(5)
	await _until(func(): return main.hall and main.hall._started, 3.0)
	_check(main.hall.carpet.remaining_count == cells_left, "Zurück im Saal: Teppich wie verlassen (%d/%d Zellen)" % [main.hall.carpet.remaining_count, cells_left])
	_check(main.hall.loose_count() == 0, "Weggeräumte Stücke bleiben weg")
	GameState.levels.drones = 1

	# Saal leer räumen (Abkürzung): gilt als sauber, Spieler bleibt drin.
	main.player.carried = 1
	_clear_hall(main.hall)
	await _seconds(0.5)
	_check(not GameState.is_hall_clean(2), "Saal ist erst sauber, wenn alles im Mülleimer ist")
	main.player.carried = 0
	await _until(func(): return GameState.is_hall_clean(2), 5.0)
	_check(GameState.is_hall_clean(2), "Leerer Saal wird als sauber erkannt")
	_check(main.hall != null and player.zone == 2, "Man bleibt im sauberen Saal")
	_check(GameState.finale == GameState.Finale.NONE, "Ein Saal ist noch nicht das Ende")

	# Spielstand speichern und laden (ohne Datei), mit Saal-Zuständen.
	main.travel(player, _Locations.LOBBY)
	main.travel(player, 0)
	await _frames(5)
	await _until(func(): return main.hall and main.hall._started, 3.0)
	main.player.global_position = main.hall.player_spawn_point() + Vector3(0, 0, -3)
	for i in 20:
		main.player._sweep_cooldown = 0.0
		main.player.carried = 0
		main.player.try_sweep()
		main.player.global_position += Vector3(0, 0, -0.1)
		await _physics_frames(1)
	main.snapshot_halls()
	var swept: int = main.hall.carpet.remaining_count
	var saved := GameState.to_save_dict()
	var json: Dictionary = JSON.parse_string(JSON.stringify(saved))
	GameState.reset()
	_check(GameState.halls_clean.is_empty() and GameState.levels.drones == 0, "Reset setzt auf Anfang")
	GameState.from_dict(json)
	await _frames(3)
	_check(GameState.is_hall_clean(2) and GameState.levels.drones == 1, "Laden stellt saubere Säle und Drohnen wieder her")
	_check(GameState.hall_states.has(0), "Laden kennt den Stand von Saal 1")
	main.travel(main.player, 0)
	await _frames(5)
	await _until(func(): return main.hall and main.hall._started, 3.0)
	_check(main.hall.carpet.remaining_count == swept, "Gefegte Bahnen überstehen Speichern und Laden")

	# Alle Säle sauber = Spiel geschafft.
	for i in _Locations.HALLS.size():
		if i != 0:
			GameState.mark_hall_clean(i)
	_check(GameState.finale == GameState.Finale.NONE, "Acht von neun reichen nicht")
	_clear_hall(main.hall)
	await _until(func(): return GameState.finale == GameState.Finale.DONE, 10.0)
	_check(GameState.finale == GameState.Finale.DONE, "Alle Säle sauber = Spiel geschafft")
	await _frames(2)
	var ending := main.get_children().filter(func(n): return n is _EndingScreen)
	_check(ending.size() == 1, "Abspann wird gezeigt")

	print("\n%s: %d Fehler" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _trash(hall: _Hall) -> _TrashCan:
	for t in get_tree().get_nodes_in_group("trash_can"):
		if hall.is_ancestor_of(t):
			return t
	return null


func _clear_hall(hall: _Hall) -> void:
	var trash := _trash(hall)
	for d in hall.drones_root.get_children():
		d.carried = 0
		d._carpet_acc = 0.0
	for p in hall.popcorn_root.get_children():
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


func _physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
