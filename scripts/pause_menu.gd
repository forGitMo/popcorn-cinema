extends CanvasLayer
## Esc-Menü im Spiel. Das Spiel läuft weiter (Koop!), nur die eigene Figur steht still.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _SettingsPanel := preload("res://scripts/settings_panel.gd")
const UI := preload("res://scripts/ui_style.gd")

signal closed

var leave_action: Callable
var _settings: _SettingsPanel


func _ready() -> void:
	layer = 15
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.03, 0.08, 0.6)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = UI.theme()
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.panel(Color(0.07, 0.11, 0.19, 0.97), 22, UI.BORDER, 2, 28))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 560
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var title := UI.label("Pause", 44, UI.TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
