extends Node
## Entwickler-Werkzeug: Bildschirmfoto vom Hauptmenü.
##   godot res://tests/menu_shot.tscn -- out=/pfad/bild.png


func _ready() -> void:
	var out := "user://menu.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	get_tree().root.add_child.call_deferred(menu)
	await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
