extends Node
## Koop-Test mit zwei echten Prozessen über ENet auf localhost.
## Wird von tests/run_multiplayer_test.sh gestartet:
##   godot --headless res://tests/mp_check.tscn -- role=host
##   godot --headless res://tests/mp_check.tscn -- role=client

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Hall := preload("res://scripts/hall.gd")
const _HallMachines := preload("res://scripts/hall_machines.gd")
const _Lobby := preload("res://scripts/lobby.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Player := preload("res://scripts/player.gd")
const _Popcorn := preload("res://scripts/popcorn.gd")
const _StaffRoom := preload("res://scripts/staff_room.gd")
const _TrashCan := preload("res://scripts/trash_can.gd")

const PORT := 24699

var _failures := 0
var _role := ""
var main: Node3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("role="):
			_role = a.substr(5)
	get_tree().create_timer(40.0).timeout.connect(func():
		print("[%s] FEHLGESCHLAGEN: Zeitüberschreitung" % _role)
		get_tree().quit(1))
	if _role == "host":
		Net.player_name = "Host"
		Net.configure(Net.Mode.HOST, "127.0.0.1", PORT)
	else:
		Net.player_name = "Gast"
		Net.configure(Net.Mode.CLIENT, "127.0.0.1", PORT)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	(_host if _role == "host" else _client).call_deferred()


func _host() -> void:
	await _until(func(): return main.players_root and main.players_root.get_child_count() == 2, 15.0)
	_check(main.players_root.get_child_count() == 2, "Host sieht 2 Spieler")
	_check(Net.player_names.values().has("Gast"), "Name des Gasts ist angekommen")
	_check(main.location is _StaffRoom, "Host startet im Mitarbeiterraum")
	var guest: _Player = main.players_root.get_children().filter(func(p): return not p.is_local())[0]
	await _until(func(): return guest.appearance.hat == 3 and guest.appearance.body == 4 and guest.appearance.eyes == 3, 10.0)
	_check(guest.appearance.hat == 3 and guest.appearance.body == 4, "Aussehen des Gasts kommt beim Host an (%s)" % [guest.appearance])
	# Open World: der Gast geht allein in Saal 1, der Host bleibt, wo er ist.
	await _until(func(): return main.halls.has(0), 10.0)
	_check(main.halls.has(0) and GameState.active_halls == [0], "Saal des Gasts ist beim Host geladen")
	_check(main.location is _StaffRoom and main.hall == null, "Host bleibt im Mitarbeiterraum")
	await _seconds(0.5)
	GameState.add_money(60)
	# Warten, bis der Gast eingekauft und Popcorn abgegeben hat.
	await _until(func(): return GameState.levels.container == 1 and GameState.total_popcorn >= 1, 20.0)
	_check(GameState.levels.container == 1, "Kauf des Gasts kam beim Host an")
	_check(GameState.total_popcorn >= 1, "Popcorn des Gasts brachte Geld")
	# Saal 1 komplett leeren (Abkürzung), sobald der Gast nichts mehr trägt.
	await _seconds(1.0)
	var hall: _Hall = main.halls[0]
	var trash: _TrashCan = null
	for t in get_tree().get_nodes_in_group("trash_can"):
		if hall.is_ancestor_of(t):
			trash = t
	for p in hall.popcorn_root.get_children():
		p.collect(trash)
	hall.carpet.sweep(Vector2.ZERO, 1000.0, 1.0e9)
	await _until(func(): return GameState.is_hall_clean(0), 10.0)
	_check(GameState.is_hall_clean(0), "Leerer Saal 1 gilt als sauber")
	# Der Gast geht weiter in Saal 2.
	await _until(func(): return main.halls.has(1), 15.0)
	_check(main.halls.has(1), "Gast wechselt in Saal 2, Host lädt ihn")
	var built: Array = main.halls[0].machines.to_list() if main.halls.has(0) else GameState.hall_states.get(0, {}).get("machines", [])
	_check(built.size() == 1, "Förderband des Gasts steht beim Host in Saal 1")
	# Warten, bis der Gast fertig ist und geht.
	await _until(func(): return main.players_root.get_child_count() == 1, 15.0)
	_check(main.players_root.get_child_count() == 1, "Figur des Gasts verschwindet nach dem Verlassen")
	_finish()


func _client() -> void:
	await _until(func(): return main.player != null, 15.0)
	_check(main.player != null, "Eigene Figur wurde vom Host gespawnt")
	await _until(func(): return main.players_root.has_node("1"), 5.0)
	_check(main.players_root.has_node("1"), "Figur des Hosts ist sichtbar")
	var host_player: _Player = main.players_root.get_node("1")
	_check(not host_player.is_local() and main.player.is_local(), "Nur die eigene Figur ist lokal")
	_check(main.location is _StaffRoom, "Gast startet im Mitarbeiterraum")
	main.player.request_appearance({"body": 4, "hat": 3, "hat_color": 1, "eyes": 3, "extra": 1})
	await _seconds(0.3)
	main.player.travel(_Locations.LOBBY)
	await _until(func(): return main.location is _Lobby, 5.0)
	_check(main.location is _Lobby and main.player.zone == _Locations.LOBBY, "Tür führt ins Foyer")
	main.player.travel(0)
	await _until(func(): return main.hall != null and get_tree().get_nodes_in_group("popcorn").size() >= 150, 10.0)
	_check(main.hall != null and main.hall.location_index == 0, "Foyer-Tür führt in Saal 1")
	_check(get_tree().get_nodes_in_group("popcorn").size() >= 150, "Voller Saal vom Host repliziert (%d)" % get_tree().get_nodes_in_group("popcorn").size())

	await _until(func(): return GameState.money >= 30, 10.0)
	_check(GameState.money >= 30, "Geld vom Host synchronisiert")
	GameState.request_buy("container")
	await _until(func(): return main.player.hand_capacity == 20, 10.0)
	_check(GameState.levels.container == 1 and main.player.hand_capacity == 20, "Eimer gekauft, gilt beim Gast")
	var money_after_buy := GameState.money

	var player: _Player = main.player
	var popcorn: _Popcorn = get_tree().get_nodes_in_group("popcorn").filter(func(p): return p.global_position.y < 0.3)[0]
	player.global_position = popcorn.global_position + Vector3(0, 0.1, 0.6)
	player.rotation = Vector3.ZERO
	await _seconds(0.4)
	player._grab_cooldown = 0.0
	player.try_grab()
	await _until(func(): return player.carried == 1, 5.0)
	_check(player.carried == 1, "Aufheben über den Host klappt")

	var trash: _TrashCan = null
	for t in get_tree().get_nodes_in_group("trash_can"):
		if main.hall.is_ancestor_of(t):
			trash = t
	player.global_position = trash.global_position + Vector3(1.0, 0.1, 0)
	await _seconds(0.4)
	_check(player.dump_into_trash(), "Ausleeren angefragt")
	await _until(func(): return GameState.money > money_after_buy, 5.0)
	_check(GameState.total_popcorn == 1 and player.carried == 0, "Ausgeleertes Popcorn beim Gast verbucht")

	# Fegen: Gast zieht eine Bahn, der Host leert die Zellen und schickt sie zurück.
	var carpet = main.hall.carpet
	var cells_before: int = carpet.remaining_count
	player.global_position = main.hall.player_spawn_point() + Vector3(0, 0, -3)
	player.rotation = Vector3.ZERO
	await _seconds(0.3)
	for i in 20:
		player._sweep_cooldown = 0.0
		player.try_sweep()
		player.global_position += Vector3(0, 0, -0.08)
		await get_tree().physics_frame
	await _until(func(): return player.carried > 0 and carpet.remaining_count < cells_before, 5.0)
	_check(carpet.remaining_count < cells_before and player.carried > 0, "Gefegte Bahn kommt beim Gast an (%d Zellen)" % (cells_before - carpet.remaining_count))
	player.global_position = trash.global_position + Vector3(1.0, 0.1, 0)
	await _seconds(0.4)
	player.dump_into_trash()
	await _until(func(): return player.carried == 0, 5.0)
	_check(player.carried == 0, "Gefegtes Popcorn ausgeleert")

	# Bauen: Gast stellt ein Förderband auf, der Host baut es und schickt es zurück.
	var machines: _HallMachines = main.hall.machines
	var spot := Vector2i(0, 0)
	for k in 40:
		spot = Vector2i(k % 8 - 4, k / 8 + 2)
		if machines.can_build(spot):
			break
	machines.request_build(_HallMachines.Kind.BELT, spot, 1)
	await _until(func(): return machines.cells.has(spot), 5.0)
	_check(machines.cells.has(spot), "Gast baut ein Förderband (kommt vom Host zurück)")

	await _until(func(): return GameState.is_hall_clean(0), 10.0)
	_check(GameState.is_hall_clean(0), "Gast sieht „Saal sauber“")
	_check(player.zone == 0 and main.hall != null, "Gast bleibt im sauberen Saal")
	main.player.travel(_Locations.LOBBY)
	await _until(func(): return main.location is _Lobby, 5.0)
	main.player.travel(1)
	await _until(func(): return main.hall != null and main.hall.location_index == 1, 10.0)
	_check(main.hall != null and main.hall.location_index == 1, "Gast geht weiter in Saal 2")
	await _until(func(): return main.hall.popcorn_count() >= 250, 10.0)
	_check(main.hall.popcorn_count() >= 250, "Voller Saal 2 kommt beim Gast an (%d)" % main.hall.popcorn_count())
	_check(player.global_position.distance_to(main.hall.arrival_point(_Locations.LOBBY)) < 4.0, "Gast steht im neuen Saal am Eingang")
	await _seconds(0.3)
	_finish()


func _finish() -> void:
	print("[%s] %s: %d Fehler" % [_role, "OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	Net.stop()
	get_tree().quit(1 if _failures > 0 else 0)


func _check(cond: bool, what: String) -> void:
	print("[%s] %s %s" % [_role, "✓" if cond else "✗", what])
	if not cond:
		_failures += 1


func _seconds(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _until(cond: Callable, timeout: float) -> void:
	var waited := 0.0
	while not cond.call() and waited < timeout:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
