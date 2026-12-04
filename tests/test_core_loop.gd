extends Node
## Automatischer Rauchtest für den Core Loop (ohne Fenster):
##   godot --headless res://tests/test_core_loop.tscn
## Prüft: Start im Mitarbeiterraum, Charakter-Editor, Tür in den Saal, Popcorn liegt herum, Aufheben, Ausleeren am Mülleimer, Wurf in den Mülleimer.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Appearance := preload("res://scripts/appearance.gd")
const _Hall := preload("res://scripts/hall.gd")
const _Lobby := preload("res://scripts/lobby.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Player := preload("res://scripts/player.gd")
const _Popcorn := preload("res://scripts/popcorn.gd")
const _StaffRoom := preload("res://scripts/staff_room.gd")
const _TrashCan := preload("res://scripts/trash_can.gd")
const _Wardrobe := preload("res://scripts/wardrobe.gd")
const _ZoneDoor := preload("res://scripts/zone_door.gd")

var _failures := 0


func _ready() -> void:
	# Notbremse: hängt ein Test (z. B. nach einem Skriptfehler), gilt er als fehlgeschlagen.
	get_tree().create_timer(30.0).timeout.connect(func():
		print("FEHLGESCHLAGEN: Zeitüberschreitung")
		get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(30)
	var player: _Player = main.player

	# Spielstart im Mitarbeiterraum.
	_check(main.location is _StaffRoom and main.hall == null, "Spiel startet im Mitarbeiterraum")
	var door: _ZoneDoor = main.location.get_node("Door")
	var wardrobe: _Wardrobe = main.location.get_node("Wardrobe")
	_check(door != null and wardrobe != null and main.location.has_node("Shop"), "Tür, Garderobe und Shop sind da")

	# Charakter-Editor an der Garderobe.
	var opened := [false]
	player.wardrobe_requested.connect(func(): opened[0] = true)
	player.global_position = wardrobe.global_position + wardrobe.global_basis.z * -1.5
	await _physics_frames(3)
	player.interact()
	_check(opened[0], "E an der Garderobe öffnet den Charakter-Editor")
	main._open_creator()
	_check(main.creator.visible and not player.input_enabled, "Editor offen, Spieler pausiert")
	var hat_before: int = player.appearance.hat
	main.creator.cycle("hat", 1)
	_check(player.appearance.hat == (hat_before + 1) % _Appearance.OPTIONS.hat.size(), "Hut gewechselt")
	var body_before: int = player.appearance.body
	main.creator.cycle("body", -1)
	_check(player.appearance.body == posmod(body_before - 1, _Appearance.COLORS.size()), "Farbe rückwärts mit Umlauf")
	main.creator.close_creator()
	_check(not main.creator.visible and player.input_enabled, "Editor zu, Spieler läuft wieder")
	_check(Settings.appearance == player.appearance, "Aussehen wird gemerkt")
	_check(_Appearance.sanitize({"hat": 99, "eyes": -3}).hat == _Appearance.OPTIONS.hat.size() - 1, "Ungültiges Aussehen wird repariert")

	# Durch die Tür ins Foyer und von dort in einen Saal nach Wahl.
	player.global_position = door.arrival_point()
	await _physics_frames(3)
	player.interact()
	await _frames(5)
	_check(main.location is _Lobby and player.zone == _Locations.LOBBY, "Tür führt ins Foyer")
	_check(get_tree().get_nodes_in_group("zone_door").filter(func(d): return d.home_zone == _Locations.LOBBY and d.target_zone >= 0).size() == _Locations.HALLS.size(), "Im Foyer gibt es eine Tür zu jedem Saal")
	player.global_position = main.lobby.door_to(0).arrival_point()
	await _physics_frames(3)
	_check(player._near is _ZoneDoor and player._near.target_zone == 0, "Spieler steht vor der Tür zu Saal 1")
	player.interact()
	await _frames(10)
	var hall: _Hall = main.hall
	_check(hall != null and hall.location_index == 0 and GameState.active_halls == [0], "Tür führt in Saal 1, nur er ist geladen")
	_check(player.zone == 0 and player.global_position.distance_to(hall.arrival_point(_Locations.LOBBY)) < 2.0, "Spieler steht im Saal am Ausgang")

	_check(hall.popcorn_count() >= 150, "Saal ist voller Popcorn (%d)" % hall.popcorn_count())
	var on_seats := get_tree().get_nodes_in_group("popcorn").filter(func(p): return p.global_position.y > 0.5).size()
	_check(on_seats > 10, "Auch auf den Sitzen liegt Popcorn (%d)" % on_seats)
	_check(get_tree().get_nodes_in_group("trash_can").size() == 2, "Zwei Mülleimer stehen im Saal")
	_check(hall.carpet.remaining_popcorn() == _Locations.HALLS[0].popcorn, "Boden ist komplett mit Popcorn-Teppich bedeckt (%d)" % hall.carpet.remaining_popcorn())
	_check(hall.carpet.full_count > 3000, "Teppich hat genug Fläche (%d Zellen)" % hall.carpet.full_count)

	# Fegen zieht eine Bahn in den Teppich und füllt die Hände.
	player.global_position = hall.player_spawn_point() + Vector3(0, 0, -3)
	player.rotation = Vector3.ZERO
	player.carried = 0
	await _physics_frames(3)
	var cells_before: int = hall.carpet.remaining_count
	for i in 30:
		player._sweep_cooldown = 0.0
		player.try_sweep()
		player.global_position += Vector3(0, 0, -0.08)
		await _physics_frames(1)
	_check(hall.carpet.remaining_count < cells_before, "Fegen leert Teppich-Zellen (%d weg)" % (cells_before - hall.carpet.remaining_count))
	_check(player.carried > 0, "Gefegtes Popcorn landet in den Händen (%d)" % player.carried)
	_check(player.sweeping, "Figur fegt (Animation)")
	player.carried = 0

	# Aufheben: Spieler direkt neben ein Popcorn stellen.
	var target: _Popcorn = get_tree().get_nodes_in_group("popcorn").filter(func(p): return p.global_position.y < 0.3)[0]
	player.global_position = target.global_position + Vector3(0, 0, 0.6)
	player.rotation = Vector3.ZERO
	await _physics_frames(5)
	_check(player.try_grab(), "Popcorn in Reichweite wird aufgehoben")
	_check(player.carried == 1, "Hand trägt 1 Popcorn")

	# Hand ist begrenzt.
	player.carried = player.hand_capacity
	player._grab_cooldown = 0.0
	_check(not player.try_grab(), "Volle Hand hebt nichts mehr auf")

	# Ausleeren am Mülleimer gibt Geld.
	var trash: _TrashCan = get_tree().get_nodes_in_group("trash_can")[0]
	var money_before: int = GameState.money
	player.global_position = trash.global_position + Vector3(1.0, 0.1, 0)
	await _physics_frames(3)
	_check(player.dump_into_trash(), "Ausleeren am Mülleimer klappt")
	_check(player.dumping and player.carried > 0, "Ausleeren dauert einen Moment")
	await _until(func(): return player.carried == 0, 3.0)
	_check(GameState.money == money_before + player.hand_capacity, "Geld für ausgeleertes Popcorn")
	_check(player.carried == 0 and not player.dumping, "Hand ist danach leer")

	# Popcorn, das von oben in den Mülleimer fällt, zählt.
	money_before = GameState.money
	var dropped: _Popcorn = load("res://scenes/popcorn.tscn").instantiate()
	hall.add_child(dropped)
	dropped.global_position = trash.global_position + Vector3(0, 2.0, 0)
	await _physics_frames(60)
	_check(GameState.money == money_before + 1, "Wurf in den Mülleimer gibt Geld")

	# Weit weg vom Mülleimer kann man nicht ausleeren.
	player.carried = 2
	player.global_position = Vector3(0, 0.1, 0)
	await _physics_frames(3)
	_check(not player.dump_into_trash(), "Kein Ausleeren weit weg vom Mülleimer")

	# Werfen erzeugt ein fliegendes Popcorn.
	var count_before := get_tree().get_nodes_in_group("popcorn").size()
	_check(player.throw_one(), "Werfen klappt")
	_check(get_tree().get_nodes_in_group("popcorn").size() == count_before + 1, "Geworfenes Popcorn ist in der Welt")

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
		await get_tree().create_timer(0.05).timeout
		waited += 0.05


func _physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
