class_name HallMachines
extends Node3D
## Selbst gebaute Automatik im Saal (wie Factorio, nur im Kleinen): Förderbänder,
## Saugrohre und zusätzliche Mülleimer auf einem 1-m-Raster am Boden.
## - Saugrohr: saugt Popcorn-Teppich und einzelne Stücke im Umkreis ein und gibt es
##   vorne aufs Band (oder direkt in einen Mülleimer).
## - Förderband: schiebt Popcorn Feld für Feld in seine Richtung.
## - Mülleimer: nimmt alles an, was ein Band hineinschiebt (auch die normalen
##   Mülleimer des Saals). Mit Fabrik geht es von dort weiter in den Keller.
## Der Host rechnet alles; Clients bekommen Bauten und Füllstand per RPC.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Hall := preload("res://scripts/hall.gd")
const _Toon := preload("res://scripts/toon.gd")
const _TrashCan := preload("res://scripts/trash_can.gd")

enum Kind { BELT, SUCKER, BIN }

const KINDS := {
	Kind.BELT: {"name": "Förderband", "cost": 25, "desc": "Schiebt Popcorn in Pfeilrichtung."},
	Kind.SUCKER: {"name": "Saugrohr", "cost": 400, "desc": "Saugt Popcorn im Umkreis ein und gibt es vorne aus."},
	Kind.BIN: {"name": "Mülleimer", "cost": 150, "desc": "Ziel für Bänder, auch zum Ausleeren."},
}
const BUILD_ORDER := [Kind.BELT, Kind.SUCKER, Kind.BIN]
## Abreißen gibt die Hälfte zurück.
const REFUND := 0.5
const TICK := 0.2
const BELT_CAPACITY := 4
const SUCKER_CAPACITY := 30
const SUCKER_RADIUS := 1.6
## Popcorn pro Sekunde, die ein Saugrohr schafft.
const SUCKER_RATE := 8.0
## Richtungen: 0 = Norden (-Z, zur Leinwand), 1 = Osten, 2 = Süden, 3 = Westen.
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const SYNC_INTERVAL := 0.25

## Zelle (Vector2i) → {kind, dir, items, acc}
var cells := {}
var _hall: _Hall
var _tick := 0.0
var _sync_timer := 0.0
var _items_dirty := false
var _visuals := {}
var _belt_mesh: MultiMeshInstance3D
var _item_mesh: MultiMeshInstance3D
var _phase := 0.0


func _ready() -> void:
	_hall = get_parent()
	_build_meshes()
	if not multiplayer.is_server():
		_request_state.rpc_id.call_deferred(1)


static func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0, cell.y + 0.5)


static func cell_at(local: Vector3) -> Vector2i:
	return Vector2i(floori(local.x), floori(local.z))


## Popcorn, das gerade auf Bändern und in Saugrohren steckt (zählt zum Saal dazu).
func item_count() -> int:
	var n := 0
	for c in cells:
		n += cells[c].items
	return n


## Darf hier gebaut werden? (Boden, frei, nicht an Mülleimer/Shop/Ausgang.)
func can_build(cell: Vector2i) -> bool:
	if cells.has(cell):
		return false
	var center := cell_center(cell)
	for off in [Vector2(0.15, 0.15), Vector2(0.85, 0.15), Vector2(0.15, 0.85), Vector2(0.85, 0.85)]:
		var x: float = cell.x + off.x
		var z: float = cell.y + off.y
		if absf(x) > _hall.width / 2.0 - 0.3 or absf(z) > _hall.depth / 2.0 - 0.3:
			return false
		if _hall._surface_height(x, z) != 0.0:
			return false
	for t in _hall_trash():
		var p: Vector3 = _hall.to_local(t.global_position)
		if Vector2(p.x - center.x, p.z - center.z).length() < 0.6:
			return false
	return true


# --- Bauen und Abreißen (Anfragen gehen an den Host) ---------------------------

func request_build(kind: int, cell: Vector2i, dir: int) -> void:
	_server_build.rpc_id(1, kind, cell, dir)


func request_remove(cell: Vector2i) -> void:
	_server_remove.rpc_id(1, cell)


@rpc("any_peer", "call_local", "reliable")
func _server_build(kind: int, cell: Vector2i, dir: int) -> void:
	if not multiplayer.is_server() or not KINDS.has(kind) or not can_build(cell):
		return
	if not GameState.spend(KINDS[kind].cost):
		return
	cells[cell] = {"kind": kind, "dir": posmod(dir, 4), "items": 0, "acc": 0.0}
	broadcast_cells()


@rpc("any_peer", "call_local", "reliable")
func _server_remove(cell: Vector2i) -> void:
	if not multiplayer.is_server() or not cells.has(cell):
		return
	var m: Dictionary = cells[cell]
	GameState.add_money(int(KINDS[m.kind].cost * REFUND))
	# Was noch drauf war, geht zurück in den Teppich (nichts verschwindet).
	if m.items > 0:
		var p := cell_center(cell)
		for i in m.items:
			_hall.add_popcorn(p + Vector3(randf_range(-0.3, 0.3), 0.2, randf_range(-0.3, 0.3)), Vector3.ZERO, true)
	cells.erase(cell)
	broadcast_cells()


# --- Simulation (Host) ----------------------------------------------------------

func _physics_process(delta: float) -> void:
	_phase = fmod(_phase + delta * 2.5, 1.0)
	_update_items_visual()
	if not multiplayer.is_server() or cells.is_empty():
		return
	_tick += delta
	if _tick >= TICK:
		_step(_tick)
		_tick = 0.0
	_sync_timer += delta
	if _items_dirty and _sync_timer >= SYNC_INTERVAL:
		_sync_timer = 0.0
		_items_dirty = false
		if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			_items_remote.rpc(_items_list())


func _step(dt: float) -> void:
	# 1. Saugrohre saugen ein.
	for c in cells:
		var m: Dictionary = cells[c]
		if m.kind != Kind.SUCKER or m.items >= SUCKER_CAPACITY:
			continue
		var center := cell_center(c)
		m.acc += _hall.carpet.sweep(Vector2(center.x, center.z), SUCKER_RADIUS, maxf(SUCKER_RATE * dt, _hall.carpet.per_cell))
		var room: int = SUCKER_CAPACITY - m.items
		var whole := mini(int(m.acc), room)
		m.items += whole
		m.acc -= whole
		if m.items < SUCKER_CAPACITY:
			var budget := maxi(1, int(SUCKER_RATE * dt))
			for p in _hall.popcorn_root.get_children():
				if budget <= 0 or m.items >= SUCKER_CAPACITY:
					break
				if p.collected or p.linear_velocity.length() > 2.0:
					continue
				var d: Vector3 = p.position - center
				if Vector2(d.x, d.z).length() <= SUCKER_RADIUS and p.position.y < 1.0:
					p.collect(_visuals[c] if _visuals.has(c) else self)
					m.items += 1
					budget -= 1
		_items_dirty = true
	# 2. Alles schiebt ein Stück weiter (Stand vom Anfang des Schritts, damit nichts
	#    in einem Schritt über mehrere Felder springt).
	var before := {}
	for c in cells:
		before[c] = cells[c].items
	var dumped := {}
	for c in cells:
		var m: Dictionary = cells[c]
		if before[c] <= 0 or m.kind == Kind.BIN:
			continue
		var target: Vector2i = c + DIRS[m.dir]
		var trash := trash_ahead(c, m.dir)
		if trash:
			m.items -= 1
			dumped[trash] = dumped.get(trash, 0) + 1
			_items_dirty = true
		elif cells.has(target) and cells[target].kind == Kind.BELT and DIRS[cells[target].dir] != -DIRS[m.dir]:
			if cells[target].items < BELT_CAPACITY:
				m.items -= 1
				cells[target].items += 1
				_items_dirty = true
	for t in dumped:
		t.deposit(dumped[t])


## Mülleimer direkt vor der Vorderkante eines Feldes: ein gebauter Mülleimer auf
## dem nächsten Feld oder einer der festen Mülleimer des Saals.
func trash_ahead(cell: Vector2i, dir: int) -> _TrashCan:
	var target: Vector2i = cell + DIRS[dir]
	if cells.has(target) and cells[target].kind == Kind.BIN:
		return _visuals.get(target)
	var front := cell_center(cell) + Vector3(DIRS[dir].x, 0, DIRS[dir].y) * 0.5
	for t in _hall_trash():
		var p: Vector3 = _hall.to_local(t.global_position)
		if Vector2(p.x - front.x, p.z - front.z).length() < 1.15:
			return t
	return null


func _hall_trash() -> Array:
	var out := []
	for t in get_tree().get_nodes_in_group("trash_can"):
		if _hall.is_ancestor_of(t) and not is_ancestor_of(t):
			out.append(t)
	return out


# --- Speichern und Netzwerk ------------------------------------------------------

## [[kind, x, z, dir, items], …] für Spielstand und Netzwerk.
func to_list() -> Array:
	var out := []
	for c in cells:
		var m: Dictionary = cells[c]
		out.append([m.kind, c.x, c.y, m.dir, m.items])
	return out


func load_list(list) -> void:
	cells.clear()
	if list is Array:
		for e in list:
			if e is Array and e.size() == 5 and KINDS.has(int(e[0])):
				var cap := SUCKER_CAPACITY if int(e[0]) == Kind.SUCKER else BELT_CAPACITY
				cells[Vector2i(int(e[1]), int(e[2]))] = {"kind": int(e[0]), "dir": posmod(int(e[3]), 4),
					"items": clampi(int(e[4]), 0, cap), "acc": 0.0}
	_rebuild_visuals()


func broadcast_cells() -> void:
	_rebuild_visuals()
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_cells_remote.rpc(to_list())


@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		_cells_remote.rpc_id(multiplayer.get_remote_sender_id(), to_list())


@rpc("authority", "call_remote", "reliable")
func _cells_remote(list: Array) -> void:
	load_list(list)


func _items_list() -> PackedInt32Array:
	var out := PackedInt32Array()
	for c in cells:
		out.append_array([c.x, c.y, cells[c].items])
	return out


@rpc("authority", "call_remote", "unreliable_ordered")
func _items_remote(list: PackedInt32Array) -> void:
	for i in range(0, list.size() - 2, 3):
		var c := Vector2i(list[i], list[i + 1])
		if cells.has(c):
			cells[c].items = list[i + 2]


# --- Optik -----------------------------------------------------------------------

func _build_meshes() -> void:
	var item := SphereMesh.new()
	item.radius = 0.09
	item.height = 0.15
	item.radial_segments = 8
	item.rings = 4
	_item_mesh = _multimesh(item, Color(1.0, 0.93, 0.7))


func _multimesh(mesh: Mesh, color: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 0
	mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _Toon.mat(color)
	add_child(mmi)
	return mmi


func _rebuild_visuals() -> void:
	for c in _visuals.keys():
		if not cells.has(c) or _visuals[c].get_meta("kind") != cells[c].kind or _visuals[c].get_meta("dir") != cells[c].dir:
			var old: Node = _visuals[c]
			_visuals.erase(c)
			remove_child(old)
			old.queue_free()
	for c in cells:
		if _visuals.has(c):
			continue
		var m: Dictionary = cells[c]
		var node: Node3D = make_model(m.kind, m.dir)
		node.name = "M_%d_%d" % [c.x, c.y]
		if node is _TrashCan:
			node.hall_index = _hall.location_index
		node.position = cell_center(c)
		add_child(node)
		_visuals[c] = node
	var count := 0
	for c in cells:
		count += SUCKER_CAPACITY if cells[c].kind == Kind.SUCKER else BELT_CAPACITY
	_item_mesh.multimesh.instance_count = count
	_item_mesh.multimesh.visible_instance_count = 0


## Modell eines Bauteils (auch für die Bau-Vorschau). Mülleimer sind echte
## Mülleimer, in die man auch selbst ausleeren kann.
static func make_model(kind: int, dir: int, preview := false) -> Node3D:
	var node: Node3D
	if kind == Kind.BIN and not preview:
		node = _TrashCan.new()
	else:
		node = Node3D.new()
	node.set_meta("kind", kind)
	node.set_meta("dir", dir)
	node.rotation.y = -dir * PI / 2.0
	match kind:
		Kind.BIN:
			if preview:
				var can := CylinderMesh.new()
				can.top_radius = 0.45
				can.bottom_radius = 0.37
				can.height = 1.0
				_Toon.mesh(node, can, Color.WHITE, Vector3(0, 0.5, 0))
		Kind.BELT:
			_Toon.box(node, Vector3(0.9, 0.1, 0.96), Color(0.2, 0.2, 0.22), Vector3(0, 0.06, 0))
			_Toon.box(node, Vector3(0.06, 0.16, 1.0), Color(1.0, 0.75, 0.15), Vector3(-0.46, 0.08, 0))
			_Toon.box(node, Vector3(0.06, 0.16, 1.0), Color(1.0, 0.75, 0.15), Vector3(0.46, 0.08, 0))
			# Pfeil in Laufrichtung (-Z vor der Drehung).
			var arrow := _Toon.box(node, Vector3(0.12, 0.02, 0.45), Color(0.9, 0.9, 0.9), Vector3(0, 0.12, 0.05))
			arrow.material_override = _Toon.mat(Color(0.95, 0.95, 0.95), 0.6)
			_Toon.box(node, Vector3(0.36, 0.02, 0.1), Color(0.95, 0.95, 0.95), Vector3(0, 0.12, -0.2)).material_override = arrow.material_override
		Kind.SUCKER:
			var base := CylinderMesh.new()
			base.top_radius = 0.38
			base.bottom_radius = 0.42
			base.height = 0.5
			_Toon.mesh(node, base, Color(0.35, 0.6, 0.95), Vector3(0, 0.25, 0))
			var pipe := CylinderMesh.new()
			pipe.top_radius = 0.1
			pipe.bottom_radius = 0.1
			pipe.height = 0.6
			_Toon.mesh(node, pipe, Color(0.8, 0.8, 0.85), Vector3(0, 0.8, 0))
			var funnel := CylinderMesh.new()
			funnel.top_radius = 0.08
			funnel.bottom_radius = 0.32
			funnel.height = 0.25
			_Toon.mesh(node, funnel, Color(0.8, 0.8, 0.85), Vector3(0, 1.2, 0)).rotation.x = PI
			_Toon.box(node, Vector3(0.3, 0.25, 0.4), Color(1.0, 0.75, 0.15), Vector3(0, 0.2, -0.45))
	return node


## Popcorn-Stücke wandern sichtbar über die Bänder.
func _update_items_visual() -> void:
	var mm := _item_mesh.multimesh
	var n := 0
	for c in cells:
		var m: Dictionary = cells[c]
		if m.items <= 0 or m.kind == Kind.BIN:
			continue
		var center := cell_center(c)
		var dir := Vector3(DIRS[m.dir].x, 0, DIRS[m.dir].y)
		var shown := mini(m.items, BELT_CAPACITY if m.kind == Kind.BELT else 3)
		for i in shown:
			if n >= mm.instance_count:
				break
			var pos: Vector3
			if m.kind == Kind.BELT:
				var t := fmod(_phase + float(i) / BELT_CAPACITY, 1.0) - 0.5
				pos = center + dir * t + Vector3(0, 0.2, 0)
			else:
				pos = center + Vector3(sin(i * 2.1) * 0.15, 0.55 + i * 0.12, cos(i * 2.1) * 0.15)
			mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, pos))
			n += 1
	mm.visible_instance_count = n
