class_name BuildTool
extends Node3D
## Bau-Modus für die eigene Figur (nur in Sälen): B an/aus, 1–3 Bauteil wählen,
## R drehen, Linksklick bauen, Rechtsklick abreißen. Zeigt eine Vorschau am Boden
## (grün = geht, rot = geht nicht). Gebaut wird beim Host (HallMachines).

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Hall := preload("res://scripts/hall.gd")
const _HallMachines := preload("res://scripts/hall_machines.gd")
const _Player := preload("res://scripts/player.gd")

const REACH := 7.0

var player: _Player
var active := false
var kind: int = _HallMachines.Kind.BELT
var dir := 0
## Ziel unter dem Fadenkreuz (gültig, wenn has_target).
var target_cell := Vector2i.ZERO
var has_target := false

var _ghost: Node3D
var _ghost_key := ""
var _ok_mat: StandardMaterial3D
var _bad_mat: StandardMaterial3D
var _panel: Label
var _layer: CanvasLayer


func _ready() -> void:
	_ok_mat = _ghost_mat(Color(0.3, 1.0, 0.4, 0.45))
	_bad_mat = _ghost_mat(Color(1.0, 0.25, 0.2, 0.45))
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_panel = Label.new()
	_panel.add_theme_font_size_override("font_size", 22)
	_panel.add_theme_color_override("font_outline_color", Color.BLACK)
	_panel.add_theme_constant_override("outline_size", 8)
	_panel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.position = Vector2(-600, -150)
	_panel.size = Vector2(1200, 90)
	_panel.visible = false
	_layer.add_child(_panel)


func _hall() -> _Hall:
	return player._hall() if player else null


func set_active(on: bool) -> void:
	on = on and _hall() != null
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
	elif event.is_action_pressed("slot_1"):
		select(_HallMachines.BUILD_ORDER[0])
	elif event.is_action_pressed("slot_2"):
		select(_HallMachines.BUILD_ORDER[1])
	elif event.is_action_pressed("slot_3"):
		select(_HallMachines.BUILD_ORDER[2])
	elif event.is_action_pressed("grab") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		place()
	elif event.is_action_pressed("throw") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		remove()


## Am Ziel bauen (Anfrage an den Host).
func place() -> bool:
	var hall := _hall()
	if hall == null or not has_target or not hall.machines.can_build(target_cell):
		Sfx.play("deny")
		return false
	if not GameState.can_afford(_HallMachines.KINDS[kind].cost):
		Sfx.play("deny")
		return false
	Sfx.play("buy")
	hall.machines.request_build(kind, target_cell, dir)
	return true


func remove() -> bool:
	var hall := _hall()
	if hall == null or not has_target or not hall.machines.cells.has(target_cell):
		return false
	Sfx.play("move")
	hall.machines.request_remove(target_cell)
	return true


func _process(_delta: float) -> void:
	if active and _hall() == null:
		set_active(false)
	if not active:
		return
	_update_target()
	_update_ghost()


func _update_target() -> void:
	has_target = false
	var hall := _hall()
	var cam := player.camera
	var from := cam.global_position
	var ray := -cam.global_basis.z
	var floor_y := hall.global_position.y
	if ray.y > -0.05:
		return
	var t := (floor_y - from.y) / ray.y
	if t <= 0.0 or t > REACH:
		return
	var local := hall.to_local(from + ray * t)
	target_cell = _HallMachines.cell_at(local)
	has_target = true


func _update_ghost() -> void:
	var hall := _hall()
	var removing := has_target and hall.machines.cells.has(target_cell)
	var key := "%d/%d/%s" % [kind, dir, removing]
	if key != _ghost_key or _ghost == null:
		if _ghost:
			_ghost.queue_free()
		_ghost = _HallMachines.make_model(_HallMachines.Kind.BELT if removing else kind, 0 if removing else dir, true)
		if removing:
			_ghost.scale = Vector3(1.05, 4.0, 1.05)
		add_child(_ghost)
		_ghost_key = key
	_ghost.visible = has_target
	if not has_target:
		return
	_ghost.global_position = hall.to_global(_HallMachines.cell_center(target_cell)) + Vector3.UP * 0.01
	var ok := not removing and hall.machines.can_build(target_cell) and GameState.can_afford(_HallMachines.KINDS[kind].cost)
	_apply_mat(_ghost, _ok_mat if ok else _bad_mat)


func _refresh_panel() -> void:
	var parts := []
	for i in _HallMachines.BUILD_ORDER.size():
		var k: int = _HallMachines.BUILD_ORDER[i]
		var info: Dictionary = _HallMachines.KINDS[k]
		var text := "%d: %s (%d $)" % [i + 1, info.name, info.cost]
		parts.append("[ %s ]" % text if k == kind else text)
	var arrows := ["↑", "→", "↓", "←"]
	_panel.text = "BAU-MODUS   %s\nR: drehen (%s)  ·  Linksklick: bauen  ·  Rechtsklick: abreißen (½ zurück)  ·  B: fertig" % ["   ".join(parts), arrows[dir]]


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
