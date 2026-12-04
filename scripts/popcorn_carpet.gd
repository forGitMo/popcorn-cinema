extends Node3D
## Popcorn-Teppich: bedeckt den ganzen Saalboden mit Popcorn. Technisch ein flaches
## Raster aus Zellen (je CELL Meter) plus ein Shader, der daraus dichtes Popcorn
## zeichnet. Wer fegt, leert Zellen; im Shader werden daraus sichtbare Streifen.
##
## Wird vom Saal gebaut (ohne class_name, der Saal lädt es per preload).
## Der Host entscheidet, welche Zellen geleert werden, und schickt sie an alle.

const CELL := 0.2
## Zellen am Rand, die keiner mehr erreicht, zählen nicht: Ab so wenig Rest gilt der
## Teppich als sauber.
const DONE_FRACTION := 0.004
const TEXTURE_INTERVAL := 0.05
const SHADER := preload("res://scripts/popcorn_carpet.gdshader")

## Popcorn, das insgesamt im Teppich steckt.
var popcorn_total := 900
var size := Vector2(18, 22)
var cols := 0
var rows := 0
## 255 = voll, 0 = leer.
var cells := PackedByteArray()
var full_count := 0
var remaining_count := 0
var per_cell := 0.1

var _image: Image
var _texture: ImageTexture
var _dirty := false
var _texture_timer := 0.0


## `is_floor(x, z)` sagt, ob an einer Stelle (Saal-Koordinaten) Teppich liegt.
func setup(hall_size: Vector2, total: int, is_floor: Callable) -> void:
	size = hall_size
	popcorn_total = total
	cols = int(ceil(size.x / CELL))
	rows = int(ceil(size.y / CELL))
	cells.resize(cols * rows)
	full_count = 0
	for r in rows:
		for c in cols:
			var p := cell_center(c, r)
			var full: bool = is_floor.call(p.x, p.y)
			cells[r * cols + c] = 255 if full else 0
			if full:
				full_count += 1
	remaining_count = full_count
	per_cell = float(popcorn_total) / maxf(full_count, 1)


func _ready() -> void:
	_image = Image.create_from_data(cols, rows, false, Image.FORMAT_R8, cells)
	_texture = ImageTexture.create_from_image(_image)
	var plane := PlaneMesh.new()
	plane.size = Vector2(cols * CELL, rows * CELL)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("mask", _texture)
	mat.set_shader_parameter("size", plane.size)
	mi.material_override = mat
	# Der Plane-Mittelpunkt liegt in der Mitte des Rasters.
	mi.position = Vector3(-size.x / 2.0 + plane.size.x / 2.0, 0.012, -size.y / 2.0 + plane.size.y / 2.0)
	add_child(mi)
	_build_crumbs()


func _process(delta: float) -> void:
	_texture_timer -= delta
	if _dirty and _texture_timer <= 0.0:
		_dirty = false
		_texture_timer = TEXTURE_INTERVAL
		_image.set_data(cols, rows, false, Image.FORMAT_R8, cells)
		_texture.update(_image)


func cell_center(c: int, r: int) -> Vector2:
	return Vector2(-size.x / 2.0 + (c + 0.5) * CELL, -size.y / 2.0 + (r + 0.5) * CELL)


## Wie viel Popcorn noch im Teppich steckt (ganze Stück).
func remaining_popcorn() -> int:
	if remaining_count <= int(full_count * DONE_FRACTION):
		return 0
	return int(ceil(remaining_count * per_cell))


## Nur auf dem Host: Zellen im Kreis leeren (nächste zuerst), höchstens `budget`
## Popcorn. Gibt die Menge Popcorn zurück und schickt die Zellen an alle.
func sweep(center: Vector2, radius: float, budget: float) -> float:
	var max_cells := int(floor(budget / per_cell + 0.0001))
	if max_cells <= 0 or remaining_count == 0:
		return 0.0
	var found: Array = []
	var c0 := maxi(0, int((center.x - radius + size.x / 2.0) / CELL))
	var c1 := mini(cols - 1, int((center.x + radius + size.x / 2.0) / CELL))
	var r0 := maxi(0, int((center.y - radius + size.y / 2.0) / CELL))
	var r1 := mini(rows - 1, int((center.y + radius + size.y / 2.0) / CELL))
	for r in range(r0, r1 + 1):
		for c in range(c0, c1 + 1):
			var i := r * cols + c
			if cells[i] == 0:
				continue
			var d := cell_center(c, r).distance_to(center)
			if d <= radius:
				found.append([d, i])
	if found.is_empty():
		return 0.0
	found.sort_custom(func(a, b): return a[0] < b[0])
	var cleared := PackedInt32Array()
	for k in mini(max_cells, found.size()):
		cleared.append(found[k][1])
	_apply(cleared)
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_cleared_remote.rpc(cleared)
	return cleared.size() * per_cell


## Nur auf dem Host: nächste volle Zelle (für Drohnen), in Saal-Koordinaten.
## Vector2.INF, wenn nichts mehr liegt.
func nearest_full(from: Vector2) -> Vector2:
	if remaining_popcorn() == 0:
		return Vector2.INF
	var best := Vector2.INF
	var best_d := INF
	# Grob suchen (jede 3. Zelle) reicht für ein Flugziel.
	for r in range(0, rows, 3):
		for c in range(0, cols, 3):
			if cells[r * cols + c] == 0:
				continue
			var p := cell_center(c, r)
			var d := p.distance_squared_to(from)
			if d < best_d:
				best_d = d
				best = p
	if best == Vector2.INF:
		for i in cells.size():
			if cells[i] != 0:
				return cell_center(i % cols, i / cols)
	return best


## Alles leer (sauberer Saal).
func clear_all() -> void:
	cells.fill(0)
	remaining_count = 0
	_dirty = true


## Gespeicherten Stand übernehmen (gleiches Raster).
func load_cells(data: PackedByteArray) -> void:
	if data.size() != cells.size():
		return
	cells = data
	remaining_count = 0
	for v in cells:
		if v != 0:
			remaining_count += 1
	_dirty = true


func _apply(cleared: PackedInt32Array) -> void:
	var sum := Vector2.ZERO
	for i in cleared:
		if cells[i] != 0:
			cells[i] = 0
			remaining_count -= 1
		sum += cell_center(i % cols, i / cols)
	_dirty = true
	if cleared.size() > 0:
		_puff(sum / cleared.size(), cleared.size())


@rpc("authority", "call_remote", "reliable")
func _cleared_remote(cleared: PackedInt32Array) -> void:
	_apply(cleared)


## Nur auf dem Host: aktuellen Stand an alle schicken (nach dem Wiederherstellen).
func broadcast_state() -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_state.rpc(cells.compress(FileAccess.COMPRESSION_ZSTD), cells.size())


## Gast mit frisch gebautem Saal fragt nach dem aktuellen Stand.
func request_state() -> void:
	_request_state.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _request_state() -> void:
	if multiplayer.is_server():
		_state.rpc_id(multiplayer.get_remote_sender_id(), cells.compress(FileAccess.COMPRESSION_ZSTD), cells.size())


@rpc("authority", "call_remote", "reliable")
func _state(data: PackedByteArray, length: int) -> void:
	load_cells(data.decompress(length, FileAccess.COMPRESSION_ZSTD))


# --- Krümel, die beim Fegen hochfliegen ---------------------------------------

var _crumb_mesh: SphereMesh
var _puff_cooldown := 0.0


func _build_crumbs() -> void:
	_crumb_mesh = SphereMesh.new()
	_crumb_mesh.radius = 0.035
	_crumb_mesh.height = 0.07
	_crumb_mesh.radial_segments = 6
	_crumb_mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.92, 0.65)
	_crumb_mesh.material = mat


## Ein kleiner Schwall Krümel (höchstens ~12 pro Sekunde, nur mit Bildschirm).
func _puff(at: Vector2, count: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _puff_cooldown:
		return
	_puff_cooldown = now + 0.08
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = clampi(count, 4, 14)
	p.lifetime = 0.55
	p.mesh = _crumb_mesh
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	p.position = Vector3(at.x, 0.06, at.y)
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
