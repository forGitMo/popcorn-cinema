extends Node3D
## Bau-Modus für die eigene Figur: B an/aus, 1–9/0 oder Mausrad wählt das Bauteil,
## R dreht, Linksklick baut, Rechtsklick reißt ab (halber Preis zurück). Zeigt eine
## Vorschau am Boden (grün = geht, rot = geht nicht). Gebaut wird beim Host (Factory).

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Factory := preload("res://scripts/factory.gd")
const _Machines := preload("res://scripts/machines.gd")
const _Player := preload("res://scripts/player.gd")
const _Laundry := preload("res://scripts/laundry.gd")
const UI := preload("res://scripts/ui_style.gd")

const REACH := 8.0
const NUMBER_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]

var player: _Player
var active := false
var kind: int = _Machines.Kind.BELT
var dir := 0
## Ziel unter dem Fadenkreuz (gültig, wenn has_target).
var target_cell := Vector2i.ZERO
var has_target := false

var _ghost: Node3D
var _ghost_key := ""
var _ok_mat: StandardMaterial3D
var _bad_mat: StandardMaterial3D
var _arrow: MeshInstance3D
var _panel: Control
var _layer: CanvasLayer
var _slots := {}
var _info_title: Label
var _info_desc: Label
var _info_flow: Label
var _info_cost: Label


func _ready() -> void:
	_ok_mat = _ghost_mat(Color(0.3, 1.0, 0.4, 0.45))
	_bad_mat = _ghost_mat(Color(1.0, 0.25, 0.2, 0.45))
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_build_ui()
	GameState.money_changed.connect(func(_m): _refresh_panel())


func _factory() -> _Factory:
	return get_tree().get_first_node_in_group("factory") as _Factory


func set_active(on: bool) -> void:
	active = on
	if player:
		player.building = on
	_panel.visible = on
	if not on and _ghost:
		_ghost.queue_free()
		_ghost = null
		_ghost_key = ""
	_refresh_panel()


func select(k: int) -> void:
	kind = k
	_refresh_panel()


func cycle(step: int) -> void:
	var i := _Machines.BUILD_ORDER.find(kind)
	select(_Machines.BUILD_ORDER[posmod(i + step, _Machines.BUILD_ORDER.size())])


func rotate_dir() -> void:
	dir = (dir + 1) % 4
	_refresh_panel()


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not player.input_enabled:
		return
	if event.is_action_pressed("build"):
		set_active(not active)
		get_viewport().set_input_as_handled()
	elif not active:
		return
	elif event.is_action_pressed("rotate"):
		rotate_dir()
	elif event is InputEventKey and event.pressed and not event.echo and NUMBER_KEYS.has(event.physical_keycode):
		var i := NUMBER_KEYS.find(event.physical_keycode)
		if i < _Machines.BUILD_ORDER.size():
			select(_Machines.BUILD_ORDER[i])
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		cycle(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event.is_action_pressed("work") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		place()
	elif event.is_action_pressed("take") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		remove()


## Am Ziel bauen (Anfrage an den Host).
func place() -> bool:
	var factory := _factory()
	if factory == null or not has_target or not factory.can_build(target_cell):
		Sfx.play("deny")
		return false
	if not GameState.can_afford(_Machines.KINDS[kind].cost):
		Sfx.play("deny")
		return false
	Sfx.play("buy")
	factory.request_build(kind, target_cell, dir)
	return true


func remove() -> bool:
	var factory := _factory()
	if factory == null or not has_target or not factory.buildings.has(target_cell) or factory.buildings[target_cell].fixed:
		Sfx.play("deny")
		return false
	Sfx.play("move")
	factory.request_remove(target_cell)
	return true


func _process(_delta: float) -> void:
	if not active or _factory() == null:
		return
	_update_target()
	_update_ghost()


func _update_target() -> void:
	has_target = false
	var factory := _factory()
	var cam := player.camera
	var from := cam.global_position
	var ray := -cam.global_basis.z
	if ray.y > -0.05:
		return
	var t := (factory.global_position.y - from.y) / ray.y
	if t <= 0.0 or t > REACH:
		return
	target_cell = _Factory.cell_at(factory.to_local(from + ray * t))
	has_target = true


func _update_ghost() -> void:
	var factory := _factory()
	var removing := has_target and factory.buildings.has(target_cell)
	var key := "%d/%d/%s" % [kind, dir, removing]
	if key != _ghost_key or _ghost == null:
		if _ghost:
			_ghost.queue_free()
		if removing:
			_ghost = Node3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(1.04, 1.6, 1.04)
			var mi := MeshInstance3D.new()
			mi.mesh = b
			mi.position.y = 0.8
			_ghost.add_child(mi)
		else:
			_ghost = _Machines.make_model(kind, dir, true)
			# Pfeil: Wohin wird weitergereicht?
			var arrow := BoxMesh.new()
			arrow.size = Vector3(0.15, 0.02, 0.6)
			var ami := MeshInstance3D.new()
			ami.mesh = arrow
			ami.position = Vector3(_Machines.DIRS[dir].x * 0.75, 0.03, _Machines.DIRS[dir].y * 0.75)
			ami.rotation.y = -dir * PI / 2.0
			_ghost.add_child(ami)
		add_child(_ghost)
		_ghost_key = key
	_ghost.visible = has_target
	if not has_target:
		return
	_ghost.global_position = factory.to_global(_Factory.cell_center(target_cell)) + Vector3.UP * 0.01
	var ok := false
	if removing:
		ok = not factory.buildings[target_cell].fixed
	else:
		ok = factory.can_build(target_cell) and GameState.can_afford(_Machines.KINDS[kind].cost)
	_apply_mat(_ghost, _ok_mat if ok else _bad_mat)


func _build_ui() -> void:
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.theme = UI.theme()
	_panel.visible = false
	_layer.add_child(_panel)

	# Oben: Abzeichen „Bau-Modus“.
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.panel(Color(0.95, 0.65, 0.15, 0.95), 12, Color(1, 0.9, 0.6), 2, 10))
	badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	badge.offset_top = 100
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(badge)
	var bl := UI.label("BAU-MODUS", 22, Color(0.2, 0.1, 0.0), true)
	badge.add_child(bl)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.offset_bottom = -16
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(col)

	# Info zum gewählten Teil.
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", UI.panel(UI.BG, 14, UI.BORDER, 2, 14))
	info.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(info)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 6)
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(iv)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.add_child(head)
	_info_title = UI.label("", 26, UI.TEXT, true)
	head.add_child(_info_title)
	_info_cost = UI.label("", 22, UI.GOLD, true)
	_info_cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_info_cost)
	_info_desc = UI.label("", 19, UI.MUTED)
	iv.add_child(_info_desc)
	_info_flow = UI.label("", 19, UI.ACCENT, true)
	iv.add_child(_info_flow)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 8)
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.add_child(keys)
	for k in [["Linksklick", "bauen"], ["Rechtsklick", "abreißen (½ zurück)"], ["R", "drehen"], ["B", "fertig"]]:
		keys.add_child(UI.keycap(k[0], 15))
		var l := UI.label(k[1] + "   ", 17, UI.TEXT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		keys.add_child(l)

	# Leiste mit allen Bauteilen.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)
	for i in _Machines.BUILD_ORDER.size():
		var k: int = _Machines.BUILD_ORDER[i]
		var info_k: Dictionary = _Machines.KINDS[k]
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(112, 70)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(v)
		var num := UI.label(str((i + 1) % 10) if i < 10 else "Rad", 14, UI.MUTED, true)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(num)
		var name := UI.label(info_k.name, 14 if info_k.name.length() <= 11 else 12, UI.TEXT, true)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(name)
		var cost := UI.label("%s $" % UI.money(info_k.cost), 15, UI.GOLD, true)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cost)
		bar.add_child(slot)
		_slots[k] = [slot, cost]


func _refresh_panel() -> void:
	if _info_title == null:
		return
	for k in _slots:
		var slot: PanelContainer = _slots[k][0]
		var cost: Label = _slots[k][1]
		var sel: bool = k == kind
		var afford := GameState.can_afford(_Machines.KINDS[k].cost)
		var style := UI.panel(UI.BG_LIGHT if sel else UI.BG, 12, UI.GOLD if sel else UI.BORDER, 3 if sel else 2, 6)
		if sel:
			style.bg_color = Color(0.2, 0.35, 0.6, 0.97)
		slot.add_theme_stylebox_override("panel", style)
		slot.modulate.a = 1.0 if sel or afford else 0.6
		cost.add_theme_color_override("font_color", UI.GOLD if afford else UI.BAD)
	var info: Dictionary = _Machines.KINDS[kind]
	_info_title.text = info.name
	_info_cost.text = "%s $" % UI.money(info.cost)
	_info_cost.add_theme_color_override("font_color", UI.GOLD if GameState.can_afford(info.cost) else UI.BAD)
	_info_desc.text = info.desc
	var flow := ""
	if info.input >= 0:
		flow = "nimmt %s → macht %s" % [_Laundry.STATE_NAMES[info.input], _Laundry.STATE_NAMES[info.input + 1]]
		flow += "  ·  %s Stück" % info.slots
		flow += "  ·  %s kW Strom" % UI.num(info.power) if info.power > 0.0 else "  ·  kein Strom nötig"
		if info.manual:
			flow += "  ·  Handarbeit"
	flow += "  ·  Ausgang %s" % _Machines.ARROWS[dir]
	_info_flow.text = flow.trim_prefix("  ·  ")


static func _ghost_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _apply_mat(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		node.material_override = mat
	for c in node.get_children():
		_apply_mat(c, mat)
