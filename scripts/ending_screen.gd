class_name EndingScreen
extends CanvasLayer
## Abspann, wenn der letzte Saal sauber ist: Statistik und die Wahl, weiterzuspielen oder aufzuhören.

var menu_action: Callable


func _ready() -> void:
	layer = 20
	add_to_group("open_menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.02, 0.08, 0.85)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 900
	box.add_theme_constant_override("separation", 20)
	center.add_child(box)

	box.add_child(_label("Geschafft!", 96, Color(1.0, 0.85, 0.2)))
	box.add_child(_label("Neun Säle in drei Kinos, alle blitzsauber – sogar der Riesensaal.\nAus der kleinen Putzkraft mit bloßen Händen ist das berühmteste\nPutzteam der Kinowelt geworden. Die Popcorn-Krise ist besiegt.", 30, Color.WHITE))
	var minutes := int(GameState.play_time / 60.0)
	box.add_child(_label("Popcorn weggeräumt: %d\nSpielzeit: %d h %02d min\nTeam: %s" % [
		GameState.total_popcorn, minutes / 60, minutes % 60, ", ".join(Net.player_names.values()) if Net.player_names.size() > 0 else Net.player_name,
	], 28, Color(0.85, 0.9, 1.0)))
	box.add_child(_label("ENDE", 48, Color(1.0, 0.6, 0.3)))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	box.add_child(buttons)
	buttons.add_child(_button("Weiterspielen", _continue))
	buttons.add_child(_button("Zum Menü", func(): if menu_action.is_valid(): menu_action.call()))

	# Kleine Konfetti-Animation aus Popcorn-Farben.
	for i in 60:
		var bit := ColorRect.new()
		bit.color = [Color(1, 0.95, 0.75), Color(1, 0.85, 0.3), Color(1, 0.5, 0.4)][i % 3]
		bit.size = Vector2(14, 14)
		bit.position = Vector2(randf() * 1920.0, -40.0 - randf() * 600.0)
		bit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(bit)
		var tween := bit.create_tween().set_loops()
		tween.tween_property(bit, "position:y", 1120.0, randf_range(3.0, 6.0)).from(bit.position.y)


func _continue() -> void:
	remove_from_group("open_menu")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(280, 64)
	button.add_theme_font_size_override("font_size", 28)
	button.pressed.connect(action)
	return button
