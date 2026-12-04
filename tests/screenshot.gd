extends Node
## Entwickler-Werkzeug: startet das Spiel, wartet kurz und speichert ein Bildschirmfoto.
##   godot res://tests/screenshot.tscn -- out=/pfad/bild.png [tool=2] [container=1] [hall=0] [shop] [guests=3] [staff] [lobby] [cellar] [factory=3] [stock=80] [machines] [build] [creator] [stripes] [sweep]
## Ohne `staff` oder `lobby` geht es gleich in Saal `hall`.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Appearance := preload("res://scripts/appearance.gd")
const _HallMachines := preload("res://scripts/hall_machines.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Player := preload("res://scripts/player.gd")

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.open_creator_on_start = false
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.5).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player: _Player = main.player
	GameState.levels.tool = int(args.get("tool", "0"))
	GameState.levels.container = int(args.get("container", "0"))
	GameState.levels.drones = int(args.get("drones", "0"))
	GameState.levels.factory = int(args.get("factory", "0"))
	GameState.levels.belt = int(args.get("belt", "0"))
	GameState.factory_stock = int(args.get("stock", "0"))
	GameState.factory_stock_value = GameState.factory_stock
	GameState.add_money(int(args.get("money", "0")))
	GameState.upgrades_changed.emit()
	if args.has("cellar"):
		main.travel(player, _Locations.CELLAR)
	elif args.has("lobby"):
		main.travel(player, _Locations.LOBBY)
	elif not args.has("staff"):
		main.travel(player, int(args.get("hall", "0")))
	await get_tree().process_frame
	player.carried = 3
	player._update_carry_visual()
	# Platzhalter-Mitspieler (nur Optik, offline nicht steuerbar).
	for i in int(args.get("guests", "0")):
		main.spawn_player(100 + i, ["Lea", "Tom", "Mia", "Ben", "Ida"][i % 5])
		var guest: _Player = main.players_root.get_node(str(100 + i))
		guest.global_position = main.location.player_spawn_point() + Vector3(-1.5 + i * 1.6, 0, 0.8 - i * 0.5)
		guest.rotation.y = PI + 0.4 * (i - 1)
		seed(i * 7 + 3)
		guest.appearance = _Appearance.random()
	if args.has("pause"):
		main._open_pause()
	if args.has("shop"):
		main._open_shop()
	await get_tree().process_frame
	player.global_position = main.location.player_spawn_point() + Vector3(float(args.get("x", "-2.5")), 0, float(args.get("z", "-2.0")))
	player.rotation.y = deg_to_rad(float(args.get("yaw", "25")))
	if args.has("machines") and main.hall:
		# Eine kleine Anlage vor der Kamera: Saugrohr → Bänder → Mülleimer.
		var m: _HallMachines = main.hall.machines
		GameState.add_money(5000)
		var base := _HallMachines.cell_at(main.hall.to_local(player.global_position)) + Vector2i(-2, -4)
		m.request_build(_HallMachines.Kind.SUCKER, base, 1)
		for k in 4:
			m.request_build(_HallMachines.Kind.BELT, base + Vector2i(1 + k, 0), 1)
		m.request_build(_HallMachines.Kind.BELT, base + Vector2i(5, 0), 0)
		m.request_build(_HallMachines.Kind.BIN, base + Vector2i(5, -1), 0)
	if args.has("build"):
		main.build_tool.set_active(true)
	if args.has("ending"):
		GameState.total_popcorn = 7700
		GameState.play_time = 2.0 * 3600 + 17 * 60
		GameState.finale = GameState.Finale.DONE
		GameState.finale_changed.emit()
	if args.has("stripes") and main.hall:
		# Ein paar gefegte Bahnen vor der Kamera.
		var base := player.global_position
		for k in 4:
			for step in 40:
				var at := base + Vector3(-3.0 + k * 2.0 + sin(step * 0.25) * 0.4, 0, -1.0 - step * 0.15)
				main.hall.sweep_carpet(at, 0.3, 1000.0)
	if args.has("sweep"):
		player.sweeping = true
		player._sweep_hold = 999.0
		player._sweep_phase = float(args.sweep) if args.sweep != "" else 1.2
	if args.has("creator"):
		main._open_creator()
	if args.has("pitch"):
		player._camera_pivot.rotation.x = float(args.pitch)
	await get_tree().create_timer(float(args.get("wait", "2.0"))).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(args.get("out", "user://screenshot.png"))
	get_tree().quit()
