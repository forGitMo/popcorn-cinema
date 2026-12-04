extends Node
## Koop-Test mit zwei echten Prozessen über ENet auf localhost.
## Wird von tests/run_multiplayer_test.sh gestartet:
##   godot --headless res://tests/mp_check.tscn -- role=host
##   godot --headless res://tests/mp_check.tscn -- role=client

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Factory := preload("res://scripts/factory.gd")
const _Laundry := preload("res://scripts/laundry.gd")
const _Machines := preload("res://scripts/machines.gd")
const _Player := preload("res://scripts/player.gd")

const PORT := 24699
const INTAKE := Vector2i(-4, 3)
const SINK := Vector2i(-1, 0)
const OUTPUT := Vector2i(3, 3)
const BELT_SPOT := Vector2i(0, -3)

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
	Net.use_save = false
	if _role == "host":
		Net.player_name = "Host"
		Net.configure(Net.Mode.HOST, "127.0.0.1", PORT)
	else:
		Net.player_name = "Gast"
		Net.configure(Net.Mode.CLIENT, "127.0.0.1", PORT)
	main = load("res://scenes/main.tscn").instantiate()
	main.open_creator_on_start = false
	get_tree().root.add_child.call_deferred(main)
	(_host if _role == "host" else _client).call_deferred()


func _host() -> void:
	await _until(func(): return main.players_root and main.players_root.get_child_count() == 2, 15.0)
	_check(main.players_root.get_child_count() == 2, "Host sieht 2 Spieler")
	_check(Net.player_names.values().has("Gast"), "Name des Gasts ist angekommen")
	var guest: _Player = main.players_root.get_children().filter(func(p): return not p.is_local())[0]
	await _until(func(): return guest.appearance.hat == 3 and guest.appearance.body == 4, 10.0)
	_check(guest.appearance.hat == 3 and guest.appearance.body == 4, "Aussehen des Gasts kommt beim Host an")
	# Kundschaft bringt sofort Wäsche, damit der Gast etwas zu tun hat.
	var f: _Factory = main.factory
	f.buildings[INTAKE].timer = 100.0
	await _seconds(0.2)
	f.buildings[INTAKE].timer = 100.0
	await _until(func(): return GameState.items_sold >= 1, 20.0)
	_check(GameState.items_sold >= 1 and GameState.money > 0, "Wäsche des Gasts verkauft: %d $" % GameState.money)
	GameState.add_money(500)
	await _until(func(): return GameState.levels.korb == 1, 10.0)
	_check(GameState.levels.korb == 1, "Kauf des Gasts kam beim Host an")
	await _until(func(): return f.kind_at(BELT_SPOT) == _Machines.Kind.BELT, 10.0)
	_check(f.kind_at(BELT_SPOT) == _Machines.Kind.BELT, "Förderband des Gasts steht beim Host")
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
	var f: _Factory = main.factory
	_check(f.kind_at(INTAKE) == _Machines.Kind.INTAKE and f.kind_at(SINK) == _Machines.Kind.SINK, "Aufbau der Wäscherei kam vom Host")
	main.player.request_appearance({"body": 4, "hat": 3, "hat_color": 1, "eyes": 3, "extra": 1})

	var player: _Player = main.player
	await _until(func(): return f.buildings[INTAKE].items.size() >= 2, 10.0)
	_check(f.buildings[INTAKE].items.size() >= 2, "Wäsche an der Annahme wird zum Gast übertragen")
	_stand_near(player, f, INTAKE)
	await _seconds(0.3)
	player.aim_at(INTAKE)
	player.use_target()
	await _until(func(): return player.carried.size() == 2, 5.0)
	_check(player.carried.size() == 2, "Nehmen über den Host klappt")

	_stand_near(player, f, SINK)
	await _seconds(0.3)
	player.aim_at(SINK)
	player.use_target()
	await _until(func(): return player.carried.size() == 1 and f.buildings[SINK].items.size() == 1, 5.0)
	_check(f.buildings[SINK].items.size() == 1, "Ins Waschbecken gelegt (beim Gast sichtbar)")
	for i in 60:
		player.aim_at(SINK)
		player._work_cooldown = 0.0
		player.try_work()
		await get_tree().physics_frame
		if f.buildings[SINK].items.size() == 1 and f.buildings[SINK].items[0][1] >= 1.0:
			break
	await _until(func(): return f.buildings[SINK].items.size() == 1 and f.buildings[SINK].items[0][1] >= 1.0, 5.0)
	_check(f.buildings[SINK].items.size() == 1 and f.buildings[SINK].items[0][1] >= 1.0, "Schrubben beim Host angekommen")
	player.aim_at(SINK)
	player.take_target()
	await _until(func(): return player.carried.size() == 2, 5.0)
	_check(player.carried.size() == 2 and _Laundry.state_of(player.carried[1]) == _Laundry.State.WASHED, "Gewaschenes Stück genommen")

	_stand_near(player, f, OUTPUT)
	await _seconds(0.3)
	player.aim_at(OUTPUT)
	player.use_target()
	await _until(func(): return GameState.money > 0, 5.0)
	_check(GameState.money > 0 and GameState.items_sold == 1, "Verkauf beim Gast verbucht")

	await _until(func(): return GameState.money >= 40, 10.0)
	GameState.request_buy("korb")
	await _until(func(): return player.capacity == 5, 10.0)
	_check(GameState.levels.korb == 1 and player.capacity == 5, "Wäschekorb gekauft, gilt beim Gast")

	f.request_build(_Machines.Kind.BELT, BELT_SPOT, 1)
	await _until(func(): return f.kind_at(BELT_SPOT) == _Machines.Kind.BELT, 5.0)
	_check(f.kind_at(BELT_SPOT) == _Machines.Kind.BELT, "Gast baut ein Förderband (kommt vom Host zurück)")
	await _seconds(0.5)
	_finish()


func _stand_near(player: _Player, f: _Factory, cell: Vector2i) -> void:
	player.global_position = f.to_global(_Factory.cell_center(cell)) + Vector3(0, 0.1, -1.4)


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
