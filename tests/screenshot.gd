extends Node
## Entwickler-Werkzeug: startet das Spiel, wartet kurz und speichert ein Bildschirmfoto.
##   godot res://tests/screenshot.tscn -- out=/pfad/bild.png [tool=2] [container=1] [shop] [guests=3]

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.5).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player: Player = main.player
	GameState.levels.tool = int(args.get("tool", "0"))
	GameState.levels.container = int(args.get("container", "0"))
	GameState.levels.hall = int(args.get("hall", "0"))
	GameState.levels.drones = int(args.get("drones", "0"))
	GameState.add_money(int(args.get("money", "0")))
	GameState.upgrades_changed.emit()
	player.carried = 3
	player._update_carry_visual()
	# Platzhalter-Mitspieler (nur Optik, offline nicht steuerbar).
	for i in int(args.get("guests", "0")):
		main.spawn_player(100 + i, ["Lea", "Tom", "Mia", "Ben", "Ida"][i % 5])
		var guest: Player = main.players_root.get_node(str(100 + i))
		guest.position = Vector3(-1.5 + i * 1.6, 0.1, 2.8 - i * 0.5)
		guest.rotation.y = PI + 0.4 * (i - 1)
	if args.has("pause"):
		main._open_pause()
	if args.has("shop"):
		main._open_shop()
	await get_tree().process_frame
	player.global_position = main.hall.player_spawn_point() + Vector3(-2.5, 0, -2.0)
	player.rotation.y = deg_to_rad(25)
	if args.has("finale"):
		GameState.levels.hall = Locations.HALLS.size() - 1
		GameState.upgrades_changed.emit()
		await get_tree().process_frame
		GameState.add_money(Locations.FINALE_COST)
		GameState.request_finale()
	if args.has("ending"):
		GameState.total_popcorn = 48213
		GameState.play_time = 2.0 * 3600 + 17 * 60
		GameState.set_finale(GameState.Finale.DONE)
	await get_tree().create_timer(float(args.get("wait", "2.0"))).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(args.get("out", "user://screenshot.png"))
	get_tree().quit()
