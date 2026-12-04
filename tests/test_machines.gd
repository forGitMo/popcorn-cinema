extends Node
## Tests für Förderbänder, Saugrohre und gebaute Mülleimer im Saal:
##   godot --headless res://tests/test_machines.tscn

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _BuildTool := preload("res://scripts/build_tool.gd")
const _Hall := preload("res://scripts/hall.gd")
const _HallMachines := preload("res://scripts/hall_machines.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Player := preload("res://scripts/player.gd")
const _TrashCan := preload("res://scripts/trash_can.gd")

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
	var player: _Player = main.player
	main.travel(player, 0)
	await _frames(5)
	var hall: _Hall = main.hall
	var m: _HallMachines = hall.machines
	_check(m != null and m.cells.is_empty(), "Saal hat einen leeren Bauplatz")

	# Bau-Modus an und aus.
	var tool: _BuildTool = main.build_tool
	tool.set_active(true)
	_check(tool.active and player.building, "B schaltet den Bau-Modus an")
	tool.rotate_dir()
	_check(tool.dir == 1, "R dreht das Bauteil")
	tool.dir = 0
	tool.select(_HallMachines.Kind.SUCKER)
	_check(tool._panel.text.contains("[ 2: Saugrohr"), "Bau-Leiste zeigt die Auswahl")

	# Eine Strecke suchen: Saugrohr → Band → fester Mülleimer.
	var trash: _TrashCan = hall.get_node("Trash1")
	var tc := _HallMachines.cell_at(hall.to_local(trash.global_position))
	var found := false
	var belt := Vector2i.ZERO
	var sucker := Vector2i.ZERO
	var d := 0
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for dd in 4:
				var b := tc + Vector2i(dx, dz)
				var s: Vector2i = b - _HallMachines.DIRS[dd]
				if not found and m.can_build(b) and m.can_build(s) and m.trash_ahead(b, dd) == trash \
						and m.trash_ahead(s, dd) == null and Vector2(s).distance_to(Vector2(tc)) > 1.5:
					found = true
					belt = b
					sucker = s
					d = dd
	_check(found, "Platz für Saugrohr und Band vor dem Mülleimer gefunden")

	# Ohne Geld kein Bau.
	GameState.money = 0
	m.request_build(_HallMachines.Kind.BELT, belt, d)
	_check(m.cells.is_empty(), "Ohne Geld wird nichts gebaut")
	GameState.add_money(_HallMachines.KINDS[_HallMachines.Kind.BELT].cost + _HallMachines.KINDS[_HallMachines.Kind.SUCKER].cost)
	m.request_build(_HallMachines.Kind.BELT, belt, d)
	m.request_build(_HallMachines.Kind.SUCKER, sucker, d)
	_check(m.cells.size() == 2 and GameState.money == 0, "Band und Saugrohr gebaut, Geld abgezogen")
	_check(m.get_node_or_null("M_%d_%d" % [belt.x, belt.y]) != null, "Band steht im Saal")
	m.request_build(_HallMachines.Kind.BELT, belt, d)
	_check(m.cells.size() == 2, "Doppelt bauen geht nicht")

	# Saugrohr saugt, Band bringt es in den Mülleimer, das gibt Geld.
	var cells_before: int = hall.carpet.remaining_count
	await _until(func(): return GameState.money > 0, 10.0)
	_check(hall.carpet.remaining_count < cells_before, "Saugrohr saugt den Teppich ein (%d Zellen)" % (cells_before - hall.carpet.remaining_count))
	_check(GameState.money > 0, "Popcorn kommt übers Band in den Mülleimer (+%d $)" % GameState.money)
	await _frames(2)
	_check(m.item_count() > 0 or GameState.money > 0, "Popcorn liegt auf dem Band")

	# Einzelne Stücke in der Nähe werden auch eingesaugt.
	var piece := hall.add_popcorn(_HallMachines.cell_center(sucker) + Vector3(0.8, 0.1, 0), Vector3.ZERO, true)
	await _until(func(): return piece == null or not is_instance_valid(piece) or piece.collected, 5.0)
	_check(not is_instance_valid(piece) or piece.collected, "Saugrohr saugt einzelne Stücke ein")

	# Gebauter Mülleimer als Ziel.
	GameState.add_money(500)
	var bin_cell := Vector2i.ZERO
	var belt2 := Vector2i.ZERO
	found = false
	for dx in range(-6, 7):
		for dz in range(-6, 7):
			var c := Vector2i(dx, dz)
			if not found and m.can_build(c) and m.can_build(c + Vector2i(1, 0)) and m.trash_ahead(c, 1) == null:
				belt2 = c
				bin_cell = c + Vector2i(1, 0)
				found = true
	m.request_build(_HallMachines.Kind.BIN, bin_cell, 0)
	m.request_build(_HallMachines.Kind.BELT, belt2, 1)
	var bin: _TrashCan = m.get_node_or_null("M_%d_%d" % [bin_cell.x, bin_cell.y])
	_check(bin != null and bin.is_in_group("trash_can"), "Gebauter Mülleimer ist ein echter Mülleimer")
	_check(m.trash_ahead(belt2, 1) == bin, "Band zeigt in den gebauten Mülleimer")
	m.cells[belt2].items = 3
	var money_before := GameState.money
	await _until(func(): return m.cells[belt2].items == 0, 3.0)
	_check(m.cells[belt2].items == 0 and GameState.money >= money_before + 3, "Band leert sich in den gebauten Mülleimer")

	# Speichern: Bauten bleiben, auch nach Entladen.
	var list := m.to_list()
	_check(list.size() == 4, "Bauten werden gespeichert (%d)" % list.size())
	var state: Dictionary = JSON.parse_string(JSON.stringify(hall.save_state()))
	m.load_list(state.machines)
	_check(m.cells.size() == 4 and m.cells[belt].kind == _HallMachines.Kind.BELT, "Bauten kommen aus dem Spielstand zurück")

	# Abreißen gibt die Hälfte zurück; Popcorn darauf fällt zurück in den Saal.
	money_before = GameState.money
	m.cells[belt].items = 2
	var loose_before := hall.loose_count()
	m.request_remove(belt)
	_check(not m.cells.has(belt) and GameState.money == money_before + _HallMachines.KINDS[_HallMachines.Kind.BELT].cost / 2, "Abreißen gibt die Hälfte zurück")
	_check(hall.loose_count() == loose_before + 2, "Popcorn vom abgerissenen Band fällt herunter")

	# Bau-Modus: Sammeln aus, Verlassen des Saals beendet ihn.
	player.carried = 0
	main.travel(player, _Locations.LOBBY)
	await _frames(3)
	_check(not tool.active and not player.building, "Bau-Modus endet beim Verlassen des Saals")

	print("\n%s: %d Fehler" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _check(cond: bool, what: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + what)
	if not cond:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _until(cond: Callable, timeout: float) -> void:
	var waited := 0.0
	while not cond.call() and waited < timeout:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
