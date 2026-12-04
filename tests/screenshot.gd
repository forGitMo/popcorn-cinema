extends Node
## Entwickler-Werkzeug: startet das Spiel, wartet kurz und speichert ein Bildschirmfoto.
##   godot res://tests/screenshot.tscn -- out=/pfad/bild.png [setup=throw]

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
	player.carried = 3
	player._update_hand_pile()
	player.global_position = Vector3(-2.5, 0.1, 6.5)
	player.rotation.y = deg_to_rad(25)
	await get_tree().create_timer(2.0).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(args.get("out", "user://screenshot.png"))
	get_tree().quit()
