extends CanvasLayer
## Anzeige: Geld, getragene Wäsche, Strom, Welt-Sauberkeit, Fadenkreuz und Hinweise.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Factory := preload("res://scripts/factory.gd")
const _Laundry := preload("res://scripts/laundry.gd")
const _Player := preload("res://scripts/player.gd")

var _money_label: Label
var _carry_label: Label
var _info_label: Label
var _context_label: Label
var _banner: Label
var _progress: ProgressBar
var _progress_label: Label
var _popups: Control
var _player: _Player
var _factory: _Factory
var _info_timer := 0.0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_money_label = _label(root, 56, Color(1.0, 0.85, 0.2))
	_money_label.position = Vector2(32, 20)
	_carry_label = _label(root, 26, Color.WHITE)
	_carry_label.position = Vector2(36, 100)
	_info_label = _label(root, 24, Color(0.85, 0.9, 1.0))
	_info_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_info_label.offset_left = -900
	_info_label.offset_right = -32
	_info_label.offset_top = 24
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Welt-Sauberkeit oben in der Mitte: 100 % = alles gemaxed = Ende.
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_progress.offset_left = -300
	_progress.offset_right = 300
	_progress.offset_top = 28
	_progress.offset_bottom = 52
	_progress.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.35, 0.8, 1.0)
	fill.set_corner_radius_all(8)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bg.set_corner_radius_all(8)
	_progress.add_theme_stylebox_override("fill", fill)
	_progress.add_theme_stylebox_override("background", bg)
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_progress)
	_progress_label = _label(root, 22, Color.WHITE)
	_progress_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_progress_label.offset_top = 56
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.grow_horizontal = Control.GROW_DIRECTION_BOTH

	_banner = _label(root, 80, Color(1.0, 0.85, 0.2))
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

	_popups = Control.new()
	_popups.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_popups)

	_context_label = _label(root, 28, Color(0.6, 1.0, 0.6))
	_context_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_context_label.offset_top = -140
	_context_label.offset_bottom = -100
	_context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context_label.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var help := _label(root, 20, Color(1, 1, 1, 0.8))
	help.text = "WASD laufen · Maus umsehen · E: hineinlegen/benutzen · Rechtsklick: nehmen · Linksklick halten: schrubben/bügeln/falten · B: bauen · Esc: Pause"
	help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	help.offset_top = -50
	help.offset_bottom = -20
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.grow_horizontal = Control.GROW_DIRECTION_BOTH

	GameState.money_changed.connect(_on_money_changed)
	GameState.upgrades_changed.connect(_on_upgrades_changed)
	_on_money_changed(GameState.money)
	_refresh_progress()


func bind_player(player: _Player) -> void:
	_player = player
	player.carried_changed.connect(_on_carried_changed)
	player.interact_hint_changed.connect(_on_interact_hint_changed)
	_on_carried_changed(player.carried, player.capacity)


func bind_factory(factory: _Factory) -> void:
	_factory = factory
	factory.sold.connect(_on_sold)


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


func _on_carried_changed(items: PackedInt32Array, capacity: int) -> void:
	var text := "%s: %d / %d" % [GameState.current("korb").name, items.size(), capacity]
	# Gleiche Stücke zusammenfassen: „2× Socke (schmutzig)“.
	var counts := {}
	var order := []
	for code in items:
		if not counts.has(code):
			order.append(code)
		counts[code] = counts.get(code, 0) + 1
	for code in order.slice(0, 4):
		text += "\n  %d× %s" % [counts[code], _Laundry.describe(code)]
	if order.size() > 4:
		text += "\n  …"
	_carry_label.text = text
	_carry_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4) if items.size() >= capacity else Color.WHITE)


func _on_interact_hint_changed(text: String) -> void:
	_context_label.text = text


func _process(delta: float) -> void:
	_info_timer -= delta
	if _info_timer <= 0.0:
		_info_timer = 0.25
		_refresh_info()


func _refresh_info() -> void:
	var cap := GameState.power_capacity()
	var demand := _factory.power_demand if _factory else 0.0
	var power := "Strom: %s / %s kW" % [_fmt(demand), _fmt(cap)]
	if demand > cap:
		power += "  (zu wenig!)" if cap > 0.0 else "  (kein Anschluss!)"
	_info_label.text = "%s\n%s\nKundschaft alle %s s · Bänder ×%s · Maschinen ×%s" % [
		power, GameState.current("gebaeude").name, _fmt(GameState.current("kunden").interval),
		_fmt(GameState.current("band").speed), _fmt(GameState.current("technik").speed)]
	_info_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.45) if demand > cap else Color(0.85, 0.9, 1.0))


static func _fmt(v: float) -> String:
	if is_equal_approx(v, round(v)):
		return str(int(round(v)))
	return ("%.1f" % v).replace(".", ",")


func _refresh_progress() -> void:
	var p := GameState.world_progress()
	_progress.value = p
	_progress_label.text = "Saubere Klamotten für die Welt: %d %%" % int(round(p * 100.0))


func _on_upgrades_changed() -> void:
	_refresh_progress()
	_refresh_info()
	if _player:
		_on_carried_changed(_player.carried, _player.capacity)


## Kurze Einblendung in der Mitte (z. B. nach einem Kauf).
func show_banner(text: String) -> void:
	_banner.text = text
	_banner.visible = true
	_banner.scale = Vector2.ONE * 0.3
	_banner.pivot_offset = _banner.size / 2.0
	var tween := _banner.create_tween()
	tween.tween_property(_banner, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(2.0)
	tween.tween_callback(func(): _banner.visible = false)


## „+12 $“ über der Ausgabe, wenn sie in Sichtweite ist.
func _on_sold(cell: Vector2i, amount: int) -> void:
	Sfx.play("pay")
	if _player == null or _player.camera == null or _factory == null:
		return
	var world := _factory.to_global(_Factory.cell_center(cell) + Vector3(0, 1.4, 0))
	var cam := _player.camera
	if not cam.is_inside_tree() or cam.is_position_behind(world) or world.distance_to(cam.global_position) > 14.0:
		return
	var label := _label(_popups, 34, Color(0.5, 1.0, 0.5))
	label.text = "+%d $" % amount
	var pos := cam.unproject_position(world)
	label.position = pos - Vector2(40, 20)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", pos.y - 120.0, 1.0)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.0)
	tween.tween_callback(label.queue_free)
