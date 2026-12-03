extends Node
## Koop-Test mit zwei echten Prozessen über ENet auf localhost.
## Wird von tests/run_multiplayer_test.sh gestartet:
##   godot --headless res://tests/mp_check.tscn -- role=host
##   godot --headless res://tests/mp_check.tscn -- role=client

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
	await _seconds(0.5)
	GameState.add_money(30)
	# Warten, bis der Gast eingekauft und Popcorn abgegeben hat.
	await _until(func(): return GameState.levels.container == 1 and GameState.money >= 1, 20.0)
	_check(GameState.levels.container == 1, "Kauf des Gasts kam beim Host an")
	_check(GameState.money >= 1, "Popcorn des Gasts brachte Geld")
	GameState.add_money(Locations.HALLS[1].cost)
	await _until(func(): return main.hall.location_index == 1, 10.0)
	_check(main.hall.location_index == 1, "Umzug des Gasts: Host baut Saal 2")
	# Warten, bis der Gast fertig ist und geht.
	await _until(func(): return main.players_root.get_child_count() == 1, 15.0)
	_check(main.players_root.get_child_count() == 1, "Figur des Gasts verschwindet nach dem Verlassen")
	_finish()


func _client() -> void:
	await _until(func(): return main.player != null, 15.0)
	_check(main.player != null, "Eigene Figur wurde vom Host gespawnt")
	await _until(func(): return main.players_root.has_node("1"), 5.0)
	_check(main.players_root.has_node("1"), "Figur des Hosts ist sichtbar")
	var host_player: Player = main.players_root.get_node("1")
	_check(not host_player.is_local() and main.player.is_local(), "Nur die eigene Figur ist lokal")
	_check(get_tree().get_nodes_in_group("popcorn").size() >= 20, "Popcorn vom Host repliziert")

	await _until(func(): return GameState.money >= 30, 10.0)
	_check(GameState.money >= 30, "Geld vom Host synchronisiert")
	GameState.request_buy("container")
	await _until(func(): return main.player.hand_capacity == 20, 10.0)
	_check(GameState.levels.container == 1 and main.player.hand_capacity == 20, "Eimer gekauft, gilt beim Gast")
	var money_after_buy := GameState.money

	var player: Player = main.player
	var popcorn: Popcorn = get_tree().get_nodes_in_group("popcorn")[0]
	player.global_position = popcorn.global_position + Vector3(0, 0.1, 0.6)
	player.rotation = Vector3.ZERO
	await _seconds(0.4)
	player._grab_cooldown = 0.0
	player.try_grab()
	await _until(func(): return player.carried == 1, 5.0)
	_check(player.carried == 1, "Aufheben über den Host klappt")

	var trash: TrashCan = get_tree().get_nodes_in_group("trash_can")[0]
	player.global_position = trash.global_position + Vector3(1.0, 0.1, 0)
	await _seconds(0.4)
	_check(player.dump_into_trash(), "Ausleeren angefragt")
	await _until(func(): return GameState.money > money_after_buy, 5.0)
	_check(GameState.total_popcorn == 1 and player.carried == 0, "Ausgeleertes Popcorn beim Gast verbucht")

	await _until(func(): return GameState.money >= Locations.HALLS[1].cost, 10.0)
	GameState.request_buy("hall")
	await _until(func(): return main.hall.location_index == 1, 10.0)
	_check(main.hall.location_index == 1, "Gast ist mit umgezogen")
	await _until(func(): return main.hall.popcorn_count() > 10, 10.0)
	_check(main.hall.popcorn_count() > 10, "Popcorn im neuen Saal kommt beim Gast an")
	_check(player.global_position.distance_to(main.hall.player_spawn_point()) < 4.0, "Gast steht im neuen Saal")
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
