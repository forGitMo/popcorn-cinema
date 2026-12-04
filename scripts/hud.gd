class_name Hud
extends CanvasLayer
## Anzeige: Geld, Popcorn in der Hand, Fadenkreuz und Steuerungshinweise.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Cellar := preload("res://scripts/cellar.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Player := preload("res://scripts/player.gd")

var _money_label: Label
var _carry_label: Label
var _context_label: Label
var _location_label: Label
var _banner: Label
var _player: _Player
var _zone := _Locations.STAFF
var _progress: ProgressBar
var _progress_label: Label


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_money_label = _label(root, 56, Color(1.0, 0.85, 0.2))
	_money_label.position = Vector2(32, 20)
	_carry_label = _label(root, 32, Color.WHITE)
	_carry_label.position = Vector2(36, 100)
	_location_label = _label(root, 24, Color(0.85, 0.85, 1.0))
	_location_label.position = Vector2(36, 146)

	# Fortschritt im Saal oben in der Mitte.
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_progress.offset_left = -300
	_progress.offset_right = 300
	_progress.offset_top = 28
	_progress.offset_bottom = 52
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.8, 0.2)
	fill.set_corner_radius_all(8)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bg.set_corner_radius_all(8)
	_progress.add_theme_stylebox_override("fill", fill)
	_progress.add_theme_stylebox_override("background", bg)
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_progress)
	_progress_label = _label(root, 24, Color.WHITE)
	_progress_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_progress_label.offset_top = 56
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.grow_horizontal = Control.GROW_DIRECTION_BOTH

	_banner = _label(root, 96, Color(1.0, 0.85, 0.2))
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.offset_top = -220
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.visible = false

	var crosshair := _label(root, 32, Color.WHITE)
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_context_label = _label(root, 30, Color(0.6, 1.0, 0.6))
	_context_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_context_label.offset_top = -140
	_context_label.offset_bottom = -100
	_context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context_label.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var help := _label(root, 20, Color(1, 1, 1, 0.8))
	help.text = "WASD laufen · Maus umsehen · Leertaste springen · Linksklick halten: aufsammeln · Rechtsklick: werfen · E: benutzen · B: bauen (im Saal) · Esc: Pause"
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	help.offset_top = -50
	help.offset_bottom = -20
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.grow_horizontal = Control.GROW_DIRECTION_BOTH

	GameState.money_changed.connect(_on_money_changed)
	GameState.upgrades_changed.connect(_refresh_info)
	GameState.hall_progress_changed.connect(_refresh_progress)
	GameState.hall_cleaned.connect(_on_hall_cleaned)
	_on_money_changed(GameState.money)
	_refresh_info()
	_refresh_progress()


func bind_player(player: _Player) -> void:
	_player = player
	player.carried_changed.connect(_on_carried_changed)
	player.interact_hint_changed.connect(_on_interact_hint_changed)
	_on_carried_changed(player.carried, player.hand_capacity)


func _label(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(4, size / 6))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _on_money_changed(amount: int) -> void:
	_money_label.text = "%d $" % amount


func _on_carried_changed(count: int, capacity: int) -> void:
	_carry_label.text = "%s: %d / %d Popcorn" % [GameState.current("container").name, count, capacity]
	_carry_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4) if count >= capacity else Color.WHITE)


func _on_interact_hint_changed(text: String) -> void:
	_context_label.text = text


func _process(_delta: float) -> void:
	# Ort der eigenen Figur kann sich jederzeit ändern (Türen).
	var zone := _player.zone if _player else _Locations.STAFF
	if zone != _zone:
		_zone = zone
		_refresh_info()
		_refresh_progress()


func _refresh_info() -> void:
	if _zone >= 0:
		_location_label.text = "%s  ·  %d $ pro Popcorn" % [_Locations.hall_title(_zone), GameState.popcorn_value(_zone)]
		if GameState.factory_active():
			_location_label.text += "  ·  Fabrik ×%s" % _Cellar._fmt_mult(GameState.factory_multiplier())
	else:
		_location_label.text = "%s  ·  Säle sauber: %d / %d" % [_Locations.zone_name(_zone), GameState.halls_clean.size(), _Locations.HALLS.size()]


func _refresh_progress() -> void:
	var p: Array = GameState.hall_progress.get(_zone, [])
	_progress.visible = _zone >= 0 and p.size() == 2 and p[1] > 0
	_progress_label.visible = _progress.visible
	if _progress.visible:
		_progress.max_value = p[1]
		_progress.value = p[1] - p[0]
		_progress_label.text = "Saal sauber!" if GameState.is_hall_clean(_zone) else "Noch %d Popcorn im Saal" % p[0]
	if _zone < 0:
		_refresh_info()


func _on_hall_cleaned(index: int) -> void:
	_banner.text = "Saal sauber!" if index == _zone else "%s ist sauber!" % _Locations.HALLS[index].hall
	if GameState.halls_clean.size() >= _Locations.HALLS.size():
		_banner.text = "Alles sauber!"
	_banner.visible = true
	_banner.scale = Vector2.ONE * 0.3
	_banner.pivot_offset = _banner.size / 2.0
	var tween := _banner.create_tween()
	tween.tween_property(_banner, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(2.5)
	tween.tween_callback(func(): _banner.visible = false)
	Sfx.play("move")
