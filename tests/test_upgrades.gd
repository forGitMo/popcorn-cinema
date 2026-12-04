extends Node
## Tests für Upgrades und Shop:
##   godot --headless res://tests/test_upgrades.tscn

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Hall := preload("res://scripts/hall.gd")
const _Player := preload("res://scripts/player.gd")
const _ShopKiosk := preload("res://scripts/shop_kiosk.gd")
const _TrashCan := preload("res://scripts/trash_can.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")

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
	await _frames(10)
	var player: _Player = main.player
	main.travel(player, 0)
	await _frames(5)
	var hall: _Hall = main.hall

	_check(player.hand_capacity == 5, "Start: Hände fassen 5")
	_check(not GameState.buy("container"), "Ohne Geld kein Eimer")

	GameState.add_money(30)
	_check(GameState.buy("container"), "Eimer für 30 $ gekauft")
	_check(GameState.money == 0, "Geld wurde abgezogen")
	_check(player.hand_capacity == 20, "Eimer fasst 20")

	GameState.add_money(40)
	_check(GameState.buy("tool"), "Besen gekauft")
	_check(player._pickup_shape.radius > 2.0, "Besen hat größere Reichweite")
	_check(player.grab_interval < 0.1, "Besen sammelt schneller")

	_check(not GameState.buy("hall"), "Säle kann man nicht kaufen")

	# Schneller ausleeren.
	var trash: _TrashCan = get_tree().get_nodes_in_group("trash_can")[0]
	player.global_position = trash.global_position + Vector3(1.0, 0.1, 0)
	await _physics_frames(3)
	player.carried = 20
	var t0 := Time.get_ticks_msec()
	player.dump_into_trash()
	await _until(func(): return player.carried == 0, 5.0)
	var slow_ms := Time.get_ticks_msec() - t0
	_check(player.carried == 0 and slow_ms > 1500, "Ohne Upgrade dauert der Eimer (%d ms)" % slow_ms)
	GameState.add_money(_Upgrades.DUMPERS[1].cost)
	_check(GameState.buy("dump"), "Schnellkipper gekauft")
	_check(player.dump_rate > _Upgrades.DUMPERS[0].rate, "Ausleeren ist schneller")
	player.carried = 20
	t0 = Time.get_ticks_msec()
	player.dump_into_trash()
	await _until(func(): return player.carried == 0, 5.0)
	var fast_ms := Time.get_ticks_msec() - t0
	_check(player.carried == 0 and fast_ms < slow_ms / 2, "Mit Upgrade viel schneller (%d ms)" % fast_ms)
	GameState.money = 0

	GameState.add_money(100000)
	while GameState.buy("tool") or GameState.buy("container") or GameState.buy("dump") or GameState.buy("drones"):
		pass
	_check(GameState.next_upgrade("tool").is_empty(), "Werkzeug ausgereizt")
	_check(not GameState.buy("tool"), "Über Maximum kann man nicht kaufen")
	_check(player.hand_capacity == _Upgrades.CONTAINERS[-1].capacity, "Größter Behälter gilt")
	player.carried = 500
	player.dump_into_trash()
	await _physics_frames(2)
	_check(player.carried == 0, "Sofort-Entleerer leert alles auf einmal")

	# Shop an der Theke öffnen.
	var opened := [false]
	player.shop_requested.connect(func(_lines, _title): opened[0] = true)
	var shop: _ShopKiosk = main.hall.get_node("Shop")
	player.global_position = shop.global_position + Vector3(0, 0.1, -1.6)
	await _physics_frames(3)
	player.interact()
	_check(opened[0], "E an der Theke öffnet den Shop")
	main._open_shop()
	_check(main.shop_ui.visible and not player.input_enabled, "Shop offen, Spieler pausiert")
	main.shop_ui.close_shop()
	_check(not main.shop_ui.visible and player.input_enabled, "Shop zu, Spieler läuft wieder")

	# Mit dem Staubsauger viel auf einmal einsammeln.
	player.carried = 0
	var spot := Vector3(0, 0.1, 0)
	player.global_position = hall.to_global(spot)
	player.rotation = Vector3.ZERO
	for i in 10:
		hall.add_popcorn(spot + Vector3(randf_range(-1.5, 1.5), 0.2, -1.0 - randf()))
	await _physics_frames(20)
	var grabbed := 0
	for i in 40:
		if player.try_grab():
			grabbed += 1
		player._grab_cooldown = 0.0
	_check(grabbed >= 10, "Staubsauger sammelt alles im Umkreis (%d)" % grabbed)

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
