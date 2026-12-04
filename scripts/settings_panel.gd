class_name SettingsPanel
extends VBoxContainer
## Einstellungen zum Einbetten (Hauptmenü und Pausenmenü). Speichert sofort.


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_slider("Maus-Empfindlichkeit", 0.2, 3.0, Settings.mouse_sensitivity, func(v): Settings.mouse_sensitivity = v)
	_slider("Lautstärke", 0.0, 1.0, Settings.master_volume, func(v): Settings.master_volume = v)
	_check("Vollbild", Settings.fullscreen, func(on): Settings.fullscreen = on)
	_check("VSync", Settings.vsync, func(on): Settings.vsync = on)


func _slider(text: String, min_v: float, max_v: float, value: float, setter: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 300
	label.add_theme_font_size_override("font_size", 24)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.x = 300
	slider.value_changed.connect(func(v):
		setter.call(v)
		Settings.apply()
		Settings.save_settings())
	row.add_child(slider)
	add_child(row)


func _check(text: String, value: bool, setter: Callable) -> void:
	var box := CheckBox.new()
	box.text = text
	box.button_pressed = value
	box.add_theme_font_size_override("font_size", 24)
	box.toggled.connect(func(on):
		setter.call(on)
		Settings.apply()
		Settings.save_settings())
	add_child(box)
