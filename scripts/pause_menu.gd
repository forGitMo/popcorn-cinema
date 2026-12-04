class_name PauseMenu
extends CanvasLayer
## Esc-Menü im Spiel. Das Spiel läuft weiter (Koop!), nur die eigene Figur steht still.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _SettingsPanel := preload("res://scripts/settings_panel.gd")

signal closed

var leave_action: Callable
var _settings: _SettingsPanel


func _ready() -> void:
	layer = 15
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.1, 0.22)
	style.border_color = Color(1.0, 0.8, 0.2)
	style.set_border_width_all(4)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 640
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Pause"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	box.add_child(title)
	box.add_child(_button("Weiter (Esc)", close_menu))
	_settings = _SettingsPanel.new()
	box.add_child(_settings)
	box.add_child(_button("Zurück zum Menü", func(): if leave_action.is_valid(): leave_action.call()))


func open_menu() -> void:
	visible = true
	add_to_group("open_menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_menu() -> void:
	if not visible:
		return
	visible = false
	remove_from_group("open_menu")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_menu()


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 56
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(action)
	return b
