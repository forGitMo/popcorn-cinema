extends Control
## Hauptmenü: Allein spielen, Koop hosten oder einem Koop-Spiel beitreten.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _SettingsPanel := preload("res://scripts/settings_panel.gd")

const GAME_SCENE := "res://scenes/main.tscn"

var _name_edit: LineEdit
var _address_edit: LineEdit
var _message: Label
var _settings: _SettingsPanel


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.16, 0.28)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 640
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)

	var title := _label(ProjectSettings.get_setting("application/config/name"), 64, Color(0.55, 0.85, 1.0))
	box.add_child(title)
	box.add_child(_label("Vom Waschbecken zum Wäscherei-Imperium: Bis die ganze Welt saubere Klamotten hat!", 26, Color(0.9, 0.85, 0.95)))

	box.add_child(_label("Dein Name", 24, Color.WHITE, false))
	_name_edit = _line_edit(Net.player_name if Net.player_name != "Spieler" else "")
	_name_edit.placeholder_text = "Spieler"
	box.add_child(_name_edit)

	var has_save := GameState.has_save()
	box.add_child(_button("Allein spielen" + (" (Spielstand fortsetzen)" if has_save else ""), _start.bind(Net.Mode.OFFLINE)))
	box.add_child(_button("Koop hosten (bis %d Spieler)" % Net.MAX_PLAYERS, _start.bind(Net.Mode.HOST)))
	if has_save:
		box.add_child(_button("Neues Spiel (Spielstand löschen)", _new_game))

	box.add_child(_label("IP-Adresse des Hosts", 24, Color.WHITE, false))
	_address_edit = _line_edit(Net.address)
	box.add_child(_address_edit)
	box.add_child(_button("Beitreten", _start.bind(Net.Mode.CLIENT)))

	_message = _label(str(get_tree().root.get_meta("menu_message", "")), 24, Color(1.0, 0.5, 0.4))
	if get_tree().root.has_meta("menu_message"):
		get_tree().root.remove_meta("menu_message")
	box.add_child(_message)
	box.add_child(_label("Host-Port: %d (UDP). Im LAN die IP des Host-Rechners eintragen." % Net.DEFAULT_PORT, 18, Color(0.7, 0.7, 0.75)))
	var settings_toggle := _button("Einstellungen", func(): _settings.visible = not _settings.visible)
	box.add_child(settings_toggle)
	_settings = _SettingsPanel.new()
	_settings.visible = false
	box.add_child(_settings)
	box.add_child(_button("Beenden", get_tree().quit))
	var version := _label("Version %s" % ProjectSettings.get_setting("application/config/version", "?"), 16, Color(0.5, 0.5, 0.55))
	box.add_child(version)


func _new_game() -> void:
	GameState.delete_save()
	get_tree().reload_current_scene()


func _start(mode: Net.Mode) -> void:
	Net.use_save = mode != Net.Mode.CLIENT
	Net.new_game = false
	var player_name := _name_edit.text.strip_edges()
	Net.player_name = player_name if player_name != "" else "Spieler"
	Net.configure(mode, _address_edit.text.strip_edges())
	get_tree().change_scene_to_file(GAME_SCENE)


func _label(text: String, size: int, color: Color, centered := true) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _line_edit(text: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.custom_minimum_size.y = 52
	edit.add_theme_font_size_override("font_size", 26)
	return edit


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 60
	button.add_theme_font_size_override("font_size", 28)
	button.pressed.connect(action)
	return button
