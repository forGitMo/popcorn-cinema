class_name CharacterCreator
extends CanvasLayer
## Charakter-Editor: links das Menü, rechts sieht man die eigene Figur von vorne.
## Öffnet sich beim Spielstart und an der Garderobe im Mitarbeiterraum.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Appearance := preload("res://scripts/appearance.gd")
const _Player := preload("res://scripts/player.gd")

signal closed

var player: _Player
var _values := {}
var _current := {}


func _ready() -> void:
	layer = 10
	visible = false
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.1, 0.22, 0.95)
	style.border_color = Color(1.0, 0.8, 0.2)
	style.set_border_width_all(4)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 40
	panel.offset_top = 40
	panel.offset_bottom = -40
	panel.offset_right = 40 + 560
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)
	vbox.add_child(_label("Dein Charakter", 46, Color(1.0, 0.85, 0.2)))
	vbox.add_child(_label("So sieht dich dein Team beim Putzen.", 22, Color(0.85, 0.85, 0.9)))

	for key in _Appearance.ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := _label(_Appearance.LABELS[key], 26, Color.WHITE)
		name_label.custom_minimum_size.x = 150
		row.add_child(name_label)
		row.add_child(_arrow("◀", key, -1))
		var value := _label("", 26, Color(1.0, 0.92, 0.65))
		value.custom_minimum_size.x = 220
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(value)
		row.add_child(_arrow("▶", key, 1))
		vbox.add_child(row)
		_values[key] = value

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)
	var random := _button("Zufällig")
	random.pressed.connect(func():
		Sfx.play("pop")
		_apply(_Appearance.random()))
	vbox.add_child(random)
	var done := _button("Fertig")
	done.pressed.connect(close_creator)
	vbox.add_child(done)


func open_creator(p: _Player) -> void:
	player = p
	_current = p.appearance.duplicate()
	visible = true
	add_to_group("open_menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.set_preview(true)
	_refresh()


func close_creator() -> void:
	if not visible:
		return
	visible = false
	remove_from_group("open_menu")
	Settings.appearance = _current.duplicate()
	Settings.save_settings()
	if player:
		player.set_preview(false)
	Sfx.play("buy")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


## Eine Option um `step` weiterschalten (mit Umlauf).
func cycle(key: String, step: int) -> void:
	var a := _current.duplicate()
	var count: int = _Appearance.OPTIONS[key].size()
	a[key] = posmod(int(a[key]) + step, count)
	_apply(a)


func _apply(a: Dictionary) -> void:
	_current = _Appearance.sanitize(a, player.color_index if player else 0)
	if player:
		player.request_appearance(_current)
	_refresh()


func _refresh() -> void:
	for key in _Appearance.ORDER:
		_values[key].text = _Appearance.OPTIONS[key][int(_current.get(key, 0))]


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_creator()


func _arrow(text: String, key: String, step: int) -> Button:
	var b := _button(text)
	b.custom_minimum_size = Vector2(56, 52)
	b.pressed.connect(func():
		Sfx.play("pop")
		cycle(key, step))
	return b


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_size_override("font_size", 26)
	return b


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
