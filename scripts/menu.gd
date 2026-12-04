extends Control
## Hauptmenü: Allein spielen, Koop hosten oder einem Koop-Spiel beitreten.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _SettingsPanel := preload("res://scripts/settings_panel.gd")
const UI := preload("res://scripts/ui_style.gd")

const GAME_SCENE := "res://scenes/main.tscn"

var _name_edit: LineEdit
var _address_edit: LineEdit
var _message: Label
var _settings: _SettingsPanel


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.1, 0.19)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_bubbles(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 18)
	center.add_child(outer)

	var title := UI.outlined(ProjectSettings.get_setting("application/config/name"), 60, UI.GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)
	var sub := _label("Vom Waschbecken zum Wäscherei-Imperium: Bis die ganze Welt saubere Klamotten hat!", 24, UI.MUTED)
	sub.custom_minimum_size.x = 1100
	outer.add_child(sub)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.panel(UI.BG, 20, UI.BORDER, 2, 26))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	outer.add_child(card)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 600
	box.add_theme_constant_override("separation", 14)
	card.add_child(box)

	box.add_child(_label("Dein Name", 22, UI.MUTED, false))
	_name_edit = _line_edit(Net.player_name if Net.player_name != "Spieler" else "")
	_name_edit.placeholder_text = "Spieler"
	box.add_child(_name_edit)

	var has_save := GameState.has_save()
	var solo := _button("Allein spielen" + (" (Spielstand fortsetzen)" if has_save else ""), _start.bind(Net.Mode.OFFLINE))
	var green := UI.panel(Color(0.18, 0.6, 0.32), 12, Color(0.6, 1.0, 0.7, 0.7), 2, 12)
	var green_h := green.duplicate()
	green_h.bg_color = Color(0.24, 0.72, 0.4)
	solo.add_theme_stylebox_override("normal", green)
	solo.add_theme_stylebox_override("hover", green_h)
	box.add_child(solo)
	box.add_child(_button("Koop hosten (bis %d Spieler)" % Net.MAX_PLAYERS, _start.bind(Net.Mode.HOST)))
	if has_save:
		box.add_child(_button("Neues Spiel (Spielstand löschen)", _new_game))

	box.add_child(_label("IP-Adresse des Hosts", 22, UI.MUTED, false))
	_address_edit = _line_edit(Net.address)
	box.add_child(_address_edit)
	box.add_child(_button("Beitreten", _start.bind(Net.Mode.CLIENT)))

	_message = _label(str(get_tree().root.get_meta("menu_message", "")), 24, Color(1.0, 0.5, 0.4))
	if get_tree().root.has_meta("menu_message"):
		get_tree().root.remove_meta("menu_message")
	_message.visible = _message.text != ""
	box.add_child(_message)
	box.add_child(_label("Host-Port: %d (UDP). Im LAN die IP des Host-Rechners eintragen." % Net.DEFAULT_PORT, 17, UI.MUTED))
	var settings_toggle := _button("Einstellungen", func(): _settings.visible = not _settings.visible)
	box.add_child(settings_toggle)
	_settings = _SettingsPanel.new()
	_settings.visible = false
	box.add_child(_settings)
	box.add_child(_button("Beenden", get_tree().quit))
	var version := _label("Version %s" % ProjectSettings.get_setting("application/config/version", "?"), 16, UI.MUTED)
	outer.add_child(version)


## Langsam aufsteigende Seifenblasen im Hintergrund.
func _bubbles(parent: Control) -> void:
	for i in 26:
		var b := Panel.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.6, 0.85, 1.0, 0.06)
		s.border_color = Color(0.7, 0.9, 1.0, 0.25)
		s.set_border_width_all(2)
		var r := randf_range(16.0, 70.0)
		s.set_corner_radius_all(int(r))
		b.add_theme_stylebox_override("panel", s)
		b.size = Vector2(r, r)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.position = Vector2(randf() * 1920.0, randf() * 1080.0)
		parent.add_child(b)
		var t := b.create_tween().set_loops()
		var dur := randf_range(10.0, 22.0)
		t.tween_property(b, "position:y", -120.0, dur)
		t.tween_callback(func(): b.position = Vector2(randf() * 1920.0, 1100.0))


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
	edit.custom_minimum_size.y = 50
	edit.add_theme_font_size_override("font_size", 24)
	return edit


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 56
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(action)
	return button
