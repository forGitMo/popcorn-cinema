extends Node3D
## Die Wäscherei-Anlage auf dem Raster (1 Feld = 1 m, Feld (0,0) liegt bei x 0..1, z 0..1).
##
## Der Host rechnet alles: Annahme bringt schmutzige Wäsche, Förderbänder schieben sie
## weiter, Stationen waschen/trocknen/bügeln/falten, die Ausgabe verkauft. Gäste bekommen
## den Aufbau (zuverlässig, bei jeder Änderung) und den Inhalt aller Felder (10× pro
## Sekunde) und zeigen nur an. Alle Wäschestücke werden mit einer MultiMesh gezeichnet.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Laundry := preload("res://scripts/laundry.gd")
const _Layers := preload("res://scripts/layers.gd")
const _Machines := preload("res://scripts/machines.gd")

const Kind := _Machines.Kind

signal layout_changed
## Ein Stück wurde an der Ausgabe verkauft (auf allen Rechnern, für Effekte).
signal sold(cell: Vector2i, amount: int)

const BELT_GAP := 0.34
const SNAPSHOT_INTERVAL := 0.1
const PUSH_INTERVAL := 0.2
const NO_CELL := Vector2i(99999, 99999)
const MAX_DRAWN := 4000

## Feld → {"kind", "dir", "fixed", "items": [[code, p], …], "timer", "push"}
## Förderband: p = Position (0 hinten … 1 vorne), vorderstes Stück zuerst.
## Station: p = Fortschritt (1 = fertig, wartet aufs Abholen bzw. Weiterreichen).
var buildings := {}
## Felder mit Möbeln (Büro, Garderobe), dort kann nichts gebaut werden.
var blocked := {}
## Strombedarf der gerade arbeitenden Maschinen (kW), vom Host berechnet.
var power_demand := 0.0

var _models := {}
var _mm: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()
var _snapshot_timer := 0.0
var _status_timer := 0.0
var _time := 0.0


func _ready() -> void:
	add_to_group("factory")
	_rng.randomize()
	_mm = MultiMeshInstance3D.new()
	_mm.name = "Items"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	_mm.material_override = mat
	_mm.multimesh = mm
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm)
	multiplayer.peer_connected.connect(_on_peer_connected)
	sold.connect(_coin_burst)


# --- Raster ------------------------------------------------------------------

static func cell_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + 0.5, 0.0, cell.y + 0.5)


static func cell_at(local: Vector3) -> Vector2i:
	return Vector2i(floori(local.x), floori(local.z))


## Bebaubare Fläche (Gebäudegröße aus dem Upgrade „Gebäude“), zentriert um (0,0).
func bounds() -> Rect2i:
	var s: Vector2i = GameState.building_size()
	return Rect2i(-s.x / 2, -s.y / 2, s.x, s.y)


func can_build(cell: Vector2i) -> bool:
	return bounds().has_point(cell) and not buildings.has(cell) and not blocked.has(cell)


func kind_at(cell: Vector2i) -> int:
	return buildings[cell].kind if buildings.has(cell) else -1


func count_kind(kind: int) -> int:
	var n := 0
	for c in buildings:
		if buildings[c].kind == kind:
			n += 1
	return n


# --- Aufbau ------------------------------------------------------------------

## Start eines neuen Spiels: Annahme, Waschbecken, Ausgabe.
func setup_default() -> void:
	clear()
	_place(Kind.INTAKE, Vector2i(-4, 3), 0, true)
	_place(Kind.SINK, Vector2i(-1, 0), 2, false)
	_place(Kind.OUTPUT, Vector2i(3, 3), 2, true)
	layout_changed.emit()


func clear() -> void:
	for c in buildings.keys():
		_remove_cell(c)


## Für Spielstand und Netzwerk: [[kind, x, y, dir, fixed, [code, p*1000, …]], …]
func to_list() -> Array:
	var out := []
	for c in buildings:
		var b: Dictionary = buildings[c]
		var flat := []
		for it in b.items:
			flat.append(it[0])
			flat.append(int(it[1] * 1000.0))
		out.append([b.kind, c.x, c.y, b.dir, 1 if b.fixed else 0, flat])
	return out


func load_list(list) -> void:
	clear()
	if list is Array:
		for e in list:
			if not (e is Array) or e.size() < 5:
				continue
			var kind := int(e[0])
			if not _Machines.KINDS.has(kind):
				continue
			var cell := Vector2i(int(e[1]), int(e[2]))
			if buildings.has(cell):
				continue
			_place(kind, cell, posmod(int(e[3]), 4), int(e[4]) != 0)
			if e.size() > 5 and e[5] is Array:
				var flat: Array = e[5]
				for k in range(0, flat.size() - 1, 2):
					if _Laundry.is_valid(int(flat[k])):
						buildings[cell].items.append([int(flat[k]), clampf(float(flat[k + 1]) / 1000.0, 0.0, 1.0)])
	layout_changed.emit()


func _place(kind: int, cell: Vector2i, dir: int, fixed: bool) -> void:
	buildings[cell] = {"kind": kind, "dir": dir, "fixed": fixed, "items": [], "timer": 0.0, "push": 0.0}
	var model := _Machines.make_model(kind, dir)
	model.position = cell_center(cell)
	add_child(model)
	if kind != Kind.BELT:
		# Stationen sind fest (man läuft nicht hindurch) und lassen sich anvisieren.
		var body := StaticBody3D.new()
		body.collision_layer = _Layers.WORLD
		body.collision_mask = 0
		body.set_meta("cell", cell)
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var h: float = _Machines.KINDS[kind].height
		bs.size = Vector3(0.9, h, 0.9)
		shape.shape = bs
		shape.position.y = h / 2.0
		body.add_child(shape)
		model.add_child(body)
	_models[cell] = model


func _remove_cell(cell: Vector2i) -> void:
	buildings.erase(cell)
	if _models.has(cell):
		_models[cell].queue_free()
		_models.erase(cell)


# --- Bauen über das Netz -------------------------------------------------------

func request_build(kind: int, cell: Vector2i, dir: int) -> void:
	_server_build.rpc_id(1, kind, cell, dir)


func request_remove(cell: Vector2i) -> void:
	_server_remove.rpc_id(1, cell)


@rpc("any_peer", "call_local", "reliable")
func _server_build(kind: int, cell: Vector2i, dir: int) -> void:
	if not multiplayer.is_server() or not _Machines.BUILD_ORDER.has(kind) or not can_build(cell):
		return
	if not GameState.spend(_Machines.KINDS[kind].cost):
		return
	_place(kind, cell, posmod(dir, 4), false)
	_layout_changed()


@rpc("any_peer", "call_local", "reliable")
func _server_remove(cell: Vector2i) -> void:
	if not multiplayer.is_server() or not buildings.has(cell) or buildings[cell].fixed:
		return
	GameState.add_money(_Machines.KINDS[buildings[cell].kind].cost / 2)
	_remove_cell(cell)
	_layout_changed()


func _layout_changed() -> void:
	layout_changed.emit()
	if _online():
		_sync_layout.rpc(to_list())
	GameState.save_game()


@rpc("authority", "call_remote", "reliable")
func _sync_layout(list: Array) -> void:
	load_list(list)


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_sync_layout.rpc_id(id, to_list())


func _online() -> bool:
	return multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and multiplayer.get_peers().size() > 0


# --- Simulation (Host) ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		tick(delta)
		_snapshot_timer += delta
		if _snapshot_timer >= SNAPSHOT_INTERVAL:
			_snapshot_timer = 0.0
			if _online():
				_sync_items.rpc(_snapshot())
	else:
		# Gäste schieben die Bänder zwischen zwei Schnappschüssen weich weiter.
		var step: float = GameState.current("band").speed * delta
		for c in buildings:
			if buildings[c].kind == Kind.BELT:
				_advance_belt(buildings[c].items, step)


## Faktor 0…1, wie schnell Maschinen laufen: genug Strom = 1.
func power_factor() -> float:
	if power_demand <= 0.0:
		return 1.0
	return clampf(GameState.power_capacity() / power_demand, 0.0, 1.0)


func tick(delta: float) -> void:
	# 1. Wäsche bewegen: Bänder, Annahme, Fertiges aus Stationen weiterreichen.
	var belt_step: float = GameState.current("band").speed * delta
	for c in buildings.keys():
		if not buildings.has(c):
			continue
		var b: Dictionary = buildings[c]
		match b.kind:
			Kind.BELT:
				_advance_belt(b.items, belt_step)
				if not b.items.is_empty() and b.items[0][1] >= 1.0:
					if _offer(_Machines.front(c, b.dir), b.items[0][0], c):
						b.items.remove_at(0)
			Kind.INTAKE:
				_tick_intake(c, b, delta)
			Kind.OUTPUT:
				pass
			_:
				_push_finished(c, b, delta)
	# 2. Strombedarf der Maschinen, die jetzt etwas zu tun haben.
	var demand := 0.0
	for c in buildings:
		var b: Dictionary = buildings[c]
		var p: float = _Machines.KINDS[b.kind].power
		if p > 0.0 and _is_working(b):
			demand += p
	power_demand = demand
	# 3. Maschinen arbeiten (bei zu wenig Strom langsamer).
	var mspeed: float = GameState.current("technik").speed * power_factor()
	if mspeed <= 0.0:
		return
	for c in buildings:
		var b: Dictionary = buildings[c]
		var info: Dictionary = _Machines.KINDS[b.kind]
		if info.input < 0 or info.manual:
			continue
		for it in b.items:
			if it[1] < 1.0:
				it[1] += delta * mspeed / info.time
				if it[1] >= 1.0:
					_finish(it)


func _is_working(b: Dictionary) -> bool:
	for it in b.items:
		if it[1] < 1.0:
			return true
	return false


static func _advance_belt(items: Array, step: float) -> void:
	var limit := 1.0
	for it in items:
		it[1] = minf(it[1] + step, limit)
		limit = it[1] - BELT_GAP


func _tick_intake(cell: Vector2i, b: Dictionary, delta: float) -> void:
	var interval: float = GameState.current("kunden").interval
	b.timer += delta
	if b.timer >= interval:
		if b.items.size() < _Machines.KINDS[Kind.INTAKE].slots:
			b.timer -= interval
			b.items.append([_Laundry.random_dirty(GameState.levels.kunden, _rng), 1.0])
		else:
			b.timer = interval
	b.push -= delta
	if not b.items.is_empty() and b.push <= 0.0 and _offer(_Machines.front(cell, b.dir), b.items[0][0], cell):
		b.items.remove_at(0)
		b.push = PUSH_INTERVAL


## Fertiges nach vorne weiterreichen (eins pro Takt).
func _push_finished(cell: Vector2i, b: Dictionary, delta: float) -> void:
	b.push -= delta
	if b.push > 0.0:
		return
	for i in b.items.size():
		if b.items[i][1] >= 1.0:
			if _offer(_Machines.front(cell, b.dir), b.items[i][0], cell):
				b.items.remove_at(i)
				b.push = PUSH_INTERVAL
			break


static func _finish(it: Array) -> void:
	it[1] = 1.0
	it[0] = _Laundry.next_state(it[0])


## Nimmt `cell` ein Stück an? `from` = Feld, von dem es kommt (NO_CELL: von Hand).
func accepts(cell: Vector2i, code: int, from: Vector2i = NO_CELL) -> bool:
	if not buildings.has(cell):
		return false
	var b: Dictionary = buildings[cell]
	match b.kind:
		Kind.BELT:
			if from == _Machines.front(cell, b.dir):
				return false
			return b.items.size() < _Machines.KINDS[Kind.BELT].slots and (b.items.is_empty() or b.items.back()[1] >= BELT_GAP)
		Kind.INTAKE:
			# Nur von Hand (Q): schmutzige Wäsche zurücklegen, wenn man sich vergriffen hat.
			return from == NO_CELL and _Laundry.state_of(code) == _Laundry.State.DIRTY and b.items.size() < _Machines.KINDS[Kind.INTAKE].slots
		Kind.OUTPUT:
			return _Laundry.state_of(code) > _Laundry.State.DIRTY
	var info: Dictionary = _Machines.KINDS[b.kind]
	return _Laundry.state_of(code) == info.input and b.items.size() < info.slots


func _offer(cell: Vector2i, code: int, from: Vector2i) -> bool:
	if not accepts(cell, code, from):
		return false
	_insert(cell, code)
	return true


func _insert(cell: Vector2i, code: int) -> void:
	var b: Dictionary = buildings[cell]
	if b.kind == Kind.OUTPUT:
		_sell(cell, code)
	else:
		b.items.append([code, 1.0 if b.kind == Kind.INTAKE else 0.0])


func _sell(cell: Vector2i, code: int) -> void:
	var amount: int = GameState.sell(code)
	sold.emit(cell, amount)
	if _online():
		_sold_remote.rpc(cell, amount)


@rpc("authority", "call_remote", "unreliable")
func _sold_remote(cell: Vector2i, amount: int) -> void:
	sold.emit(cell, amount)


# --- Spieler-Aktionen (Host, vom Spieler aufgerufen) ------------------------------

## E an Feld `cell` mit den Stücken `carried`. Gibt die neue Hand zurück.
## - Ausgabe: alles Verkaufbare abgeben.
## - Annahme: schmutzige Wäsche nehmen, so viel Platz ist.
## - Band: ein passendes Stück drauflegen, sonst herunternehmen.
## - Station: Fertiges herausnehmen UND Neues hineinlegen in einem Zug. Das klappt auch
##   mit vollen Händen (tauschen); was nicht mehr in die Hände passt, bleibt drin.
func player_use(cell: Vector2i, carried: PackedInt32Array, capacity: int) -> PackedInt32Array:
	var items := carried.duplicate()
	if not buildings.has(cell):
		return items
	var b: Dictionary = buildings[cell]
	match b.kind:
		Kind.OUTPUT:
			for i in range(items.size() - 1, -1, -1):
				if accepts(cell, items[i]):
					_sell(cell, items[i])
					items.remove_at(i)
			return items
		Kind.INTAKE:
			for code in player_take(cell, capacity - items.size()):
				items.append(code)
			return items
		Kind.BELT:
			for i in items.size():
				if accepts(cell, items[i]):
					_insert(cell, items[i])
					items.remove_at(i)
					return items
			for code in player_take(cell, capacity - items.size()):
				items.append(code)
			return items
	# Station: erst Fertiges heraus (macht Platz), dann hineinlegen, was passt.
	var done := []
	var i := 0
	while i < b.items.size():
		if b.items[i][1] >= 1.0:
			done.append(b.items[i][0])
			b.items.remove_at(i)
		else:
			i += 1
	var k := 0
	while k < items.size():
		if accepts(cell, items[k]):
			_insert(cell, items[k])
			items.remove_at(k)
		else:
			k += 1
	var room := capacity - items.size()
	for j in done.size():
		if j < room:
			items.append(done[j])
		else:
			b.items.append([done[j], 1.0])
	return items


## Q: das zuletzt aufgenommene passende Stück zurücklegen (auch zurück in die Annahme).
## Gibt den Index des abgelegten Stücks zurück oder -1.
func player_drop(cell: Vector2i, carried: PackedInt32Array) -> int:
	for i in range(carried.size() - 1, -1, -1):
		if accepts(cell, carried[i]):
			_insert(cell, carried[i])
			return i
	return -1


## Nimmt bis zu `room` Stücke heraus: an der Annahme schmutzige Wäsche, vom Band alles,
## aus Stationen nur Fertiges.
func player_take(cell: Vector2i, room: int) -> Array:
	var got := []
	if not buildings.has(cell) or room <= 0:
		return got
	var b: Dictionary = buildings[cell]
	var i := 0
	while i < b.items.size() and got.size() < room:
		if b.kind == Kind.BELT or b.kind == Kind.INTAKE or b.items[i][1] >= 1.0:
			got.append(b.items[i][0])
			b.items.remove_at(i)
		else:
			i += 1
	return got


## Handarbeit an Station `cell` (Schrubben, Bügeln, Falten). Gibt true zurück, wenn
## es etwas zu tun gab.
func work(cell: Vector2i, seconds: float) -> bool:
	if not buildings.has(cell):
		return false
	var b: Dictionary = buildings[cell]
	var info: Dictionary = _Machines.KINDS[b.kind]
	if not info.get("manual", false):
		return false
	for it in b.items:
		if it[1] < 1.0:
			it[1] += seconds / info.time
			if it[1] >= 1.0:
				_finish(it)
			return true
	return false


func needs_work(cell: Vector2i) -> bool:
	if not buildings.has(cell) or not _Machines.KINDS[buildings[cell].kind].get("manual", false):
		return false
	return _is_working(buildings[cell])


# --- Netz: Inhalte ---------------------------------------------------------------

## [Strombedarf*100, dann je Feld mit Inhalt: x, y, n, (code, p*1000)*n]
func _snapshot() -> PackedInt32Array:
	var out := PackedInt32Array([int(power_demand * 100.0)])
	for c in buildings:
		var items: Array = buildings[c].items
		if items.is_empty():
			continue
		out.append(c.x)
		out.append(c.y)
		out.append(items.size())
		for it in items:
			out.append(it[0])
			out.append(int(it[1] * 1000.0))
	return out


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_items(data: PackedInt32Array) -> void:
	if data.is_empty():
		return
	power_demand = data[0] / 100.0
	for c in buildings:
		buildings[c].items.clear()
	var k := 1
	while k + 2 < data.size():
		var cell := Vector2i(data[k], data[k + 1])
		var n := data[k + 2]
		k += 3
		for j in n:
			if k + 1 >= data.size():
				break
			if buildings.has(cell):
				buildings[cell].items.append([data[k], data[k + 1] / 1000.0])
			k += 2


# --- Anzeige ----------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_draw_items()
	_status_timer -= delta
	var refresh := _status_timer <= 0.0
	if refresh:
		_status_timer = 0.15
	var pf := power_factor()
	for c in _models:
		var b: Dictionary = buildings.get(c, {})
		if b.is_empty():
			continue
		var model: Node3D = _models[c]
		var info: Dictionary = _Machines.KINDS[b.kind]
		var working := _is_working(b)
		var running: bool = working and not info.manual and info.input >= 0 and (info.power <= 0.0 or pf > 0.0)
		var drum := model.get_node_or_null("Body/Drum")
		if drum and running:
			drum.rotate_object_local(Vector3.BACK, delta * 8.0 * maxf(pf, 0.2))
		var lid := model.get_node_or_null("Body/Lid") as Node3D
		if lid:
			lid.position.y = (1.12 if b.kind == Kind.PRESS else 1.05) + (sin(_time * 8.0) * 0.08 if running else 0.0)
		var fx := model.get_node_or_null("Fx") as CPUParticles3D
		if fx and fx.emitting != running:
			fx.emitting = running
		# Kleiner Hüpfer, wenn etwas hinein- oder herauskommt.
		var count: int = b.items.size()
		if model.get_meta("count", count) != count and b.kind != Kind.BELT:
			var body := model.get_node("Body") as Node3D
			body.scale = Vector3(1.08, 0.92, 1.08)
			model.create_tween().tween_property(body, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		model.set_meta("count", count)
		if refresh:
			_update_status(model, b, info, pf)


func _update_status(model: Node3D, b: Dictionary, info: Dictionary, pf: float) -> void:
	var label := model.get_node_or_null("Status") as Label3D
	var bar := model.get_node_or_null("Bar") as GeometryInstance3D
	if label == null:
		return
	var state := ""
	var color := Color(0.85, 0.9, 1.0)
	var progress := -1.0
	var fill := Color(0.38, 0.78, 1.0)
	if b.kind == Kind.INTAKE:
		state = "%d wartet" % b.items.size() if b.items.size() == 1 else "%d warten" % b.items.size()
		if b.items.size() >= info.slots:
			state = "voll – bitte abholen!"
			color = Color(1.0, 0.75, 0.3)
	elif b.kind == Kind.OUTPUT:
		state = "fertige Wäsche hier abgeben"
	elif info.input >= 0:
		var done := 0
		var best := 0.0
		for it in b.items:
			if it[1] >= 1.0:
				done += 1
			else:
				best = maxf(best, it[1])
		if b.items.is_empty():
			state = "leer · nimmt %s" % _Laundry.STATE_NAMES[info.input]
			color = Color(0.7, 0.76, 0.85)
		elif done == b.items.size():
			state = "FERTIG – abholen!"
			color = Color(0.5, 1.0, 0.55)
			progress = 1.0
			fill = Color(0.42, 0.9, 0.5)
		else:
			progress = best
			if info.manual:
				state = "Linksklick halten: %s" % info.verb
				fill = Color(1.0, 0.82, 0.3)
			elif info.power > 0.0 and pf <= 0.0:
				state = "KEIN STROM"
				color = Color(1.0, 0.45, 0.4)
				fill = Color(1.0, 0.45, 0.4)
			elif info.power > 0.0 and pf < 1.0:
				state = "zu wenig Strom"
				color = Color(1.0, 0.75, 0.3)
				fill = Color(1.0, 0.75, 0.3)
			else:
				state = "läuft"
			if done > 0:
				state += " · %d fertig" % done
	label.text = "%s\n%s" % [info.name, state]
	label.modulate = color
	if bar:
		bar.visible = progress >= 0.0
		bar.set_instance_shader_parameter("progress", maxf(progress, 0.0))
		bar.set_instance_shader_parameter("fill_color", fill)


## Münzen fliegen aus der Ausgabe (auf allen Rechnern).
func _coin_burst(cell: Vector2i, _amount: int) -> void:
	if not _models.has(cell):
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 12
	p.lifetime = 0.9
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.2
	var coin := CylinderMesh.new()
	coin.top_radius = 0.06
	coin.bottom_radius = 0.06
	coin.height = 0.015
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.82, 0.25)
	m.metallic = 0.6
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.2)
	m.emission_energy_multiplier = 0.4
	coin.material = m
	p.mesh = coin
	p.position = cell_center(cell) + Vector3(0, 1.1, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func _draw_items() -> void:
	var mm := _mm.multimesh
	var total := 0
	for c in buildings:
		total += buildings[c].items.size()
	total = mini(total, MAX_DRAWN)
	if mm.instance_count < total or mm.instance_count > total + 256:
		mm.instance_count = total + 64
	var n := 0
	for c in buildings:
		var b: Dictionary = buildings[c]
		var rot := Basis(Vector3.UP, -b.dir * PI / 2.0)
		var center := cell_center(c)
		var items: Array = b.items
		for i in items.size():
			if n >= total:
				break
			var it: Array = items[i]
			var code: int = it[0]
			var t := _Machines.slot_transform(b.kind, i, it[1], _time + c.x * 0.37 + c.y * 0.71)
			var basis := rot * t.basis * Basis.from_scale(_Laundry.size(code))
			mm.set_instance_transform(n, Transform3D(basis, center + rot * t.origin))
			mm.set_instance_color(n, _Laundry.color(code))
			n += 1
	mm.visible_instance_count = n


# --- Hinweise für den Spieler -----------------------------------------------------

## Was passiert hier mit diesen Stücken in der Hand? Für den Hinweis unten in der Mitte:
## {"title": Name, "status": Zustand, "actions": [[Taste, Text, möglich], …], "warn": Text}
func describe_use(cell: Vector2i, carried: PackedInt32Array, capacity: int) -> Dictionary:
	var out := {"title": "", "status": "", "actions": [], "warn": ""}
	if not buildings.has(cell):
		return out
	var b: Dictionary = buildings[cell]
	var info: Dictionary = _Machines.KINDS[b.kind]
	var room := capacity - carried.size()
	out.title = info.name
	var actions: Array = out.actions
	match b.kind:
		Kind.OUTPUT:
			var n := 0
			var sum := 0
			for code in carried:
				if _Laundry.state_of(code) > _Laundry.State.DIRTY:
					n += 1
					sum += _Laundry.value(code, GameState.current("kunden").base)
			out.status = "Kundschaft holt hier fertige Wäsche ab"
			if n > 0:
				actions.append(["E", "%d Stück abgeben  +%s $" % [n, _ui_money(sum)], true])
			elif carried.size() > 0:
				out.warn = "Schmutzige Wäsche nimmt hier keiner zurück – erst waschen!"
			else:
				actions.append(["E", "Wäsche abgeben (Hände sind leer)", false])
		Kind.INTAKE:
			out.status = "%d Stück warten" % b.items.size()
			if b.items.is_empty():
				out.status = "Gleich kommt Kundschaft …"
			elif room > 0:
				actions.append(["E", "%d schmutzige Stücke nehmen" % mini(room, b.items.size()), true])
			else:
				out.warn = "Hände voll – erst etwas ablegen"
			if _has_dirty(carried) and b.items.size() < info.slots:
				actions.append(["Q", "schmutziges Stück zurücklegen", true])
		Kind.BELT:
			out.status = "Richtung %s · %d Stück drauf" % [_Machines.ARROWS[b.dir], b.items.size()]
			var can_put := false
			for code in carried:
				if accepts(cell, code):
					can_put = true
					actions.append(["E", "%s drauflegen" % _Laundry.describe(code), true])
					break
			if not b.items.is_empty() and not can_put:
				actions.append(["E", "%d herunternehmen" % mini(room, b.items.size()), room > 0])
		_:
			var done := 0
			var waiting := 0
			for it in b.items:
				if it[1] >= 1.0:
					done += 1
				else:
					waiting += 1
			out.status = "nimmt %s · %d/%d belegt" % [_Laundry.STATE_NAMES[info.input], b.items.size(), info.slots]
			var put := 0
			var free: int = info.slots - waiting
			var put_name := ""
			for code in carried:
				if put < free and _Laundry.state_of(code) == info.input:
					put += 1
					put_name = _Laundry.KINDS[_Laundry.kind_of(code)].name
			if put > 0:
				actions.append(["E", ("%s hineinlegen" % put_name) if put == 1 else ("%d Stück hineinlegen" % put), true])
			if done > 0:
				var can_take := mini(done, room + put)
				if can_take > 0:
					actions.append(["E" if put == 0 else "+", "%d fertig herausnehmen" % can_take, true])
				else:
					out.warn = "Fertig! Aber die Hände sind voll."
			if info.manual and waiting > 0:
				actions.append(["Linksklick halten", info.verb, true])
			if actions.is_empty() and waiting > 0 and not info.manual:
				actions.append(["E", "arbeitet noch – gleich fertig", false])
			if actions.is_empty() and carried.size() > 0 and b.items.size() < info.slots:
				out.warn = "Hier passt nur Wäsche, die %s ist." % _Laundry.STATE_NAMES[info.input]
			if info.power > 0.0 and GameState.power_capacity() <= 0.0:
				out.warn = "Kein Strom! Im Büro einen Hausanschluss kaufen."
	return out


static func _has_dirty(carried: PackedInt32Array) -> bool:
	for code in carried:
		if _Laundry.state_of(code) == _Laundry.State.DIRTY:
			return true
	return false


static func _ui_money(v: int) -> String:
	var s := str(v)
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out
