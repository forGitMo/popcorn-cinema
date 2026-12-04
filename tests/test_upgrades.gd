extends Node
## Tests für Upgrades und Shop:
##   godot --headless res://tests/test_upgrades.tscn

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
	var player: Player = main.player
	var hall: Hall = main.hall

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

	GameState.add_money(60)
	_check(GameState.buy("audience"), "Voller Saal gekauft")
	_check(is_equal_approx(hall.spawn_interval, 0.6), "Popcorn fällt schneller nach")

	GameState.add_money(100000)
	while GameState.buy("tool") or GameState.buy("container") or GameState.buy("audience"):
		pass
	_check(GameState.next_upgrade("tool").is_empty(), "Werkzeug ausgereizt")
	_check(not GameState.buy("tool"), "Über Maximum kann man nicht kaufen")
	_check(player.hand_capacity == Upgrades.CONTAINERS[-1].capacity, "Größter Behälter gilt")

	# Shop an der Theke öffnen.
	var opened := [false]
	player.shop_requested.connect(func(): opened[0] = true)
	var shop: ShopKiosk = get_tree().get_nodes_in_group("shop")[0]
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
	player.global_position = Vector3(0, 0.1, 0)
	for i in 10:
		var p: Popcorn = load("res://scenes/popcorn.tscn").instantiate()
		hall.add_child(p)
		p.global_position = player.global_position + Vector3(randf_range(-1.5, 1.5), 0.2, -1.0 - randf())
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


func _physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
