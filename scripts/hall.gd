class_name Hall
extends Node3D
## Ein Kinosaal = ein Level: Boden, Wände, Leinwand, Sitzreihen, Mülleimer, Shop.
## Größe, Farben und Popcorn-Menge kommen aus Locations.HALLS (siehe `setup`).
## Der Saal startet randvoll mit Popcorn: Der Boden ist komplett mit einem
## Popcorn-Teppich bedeckt (zum Freifegen, siehe popcorn_carpet.gd), dazu liegen
## einzelne Stücke und Häufchen auf Boden, Sitzen und Bühne. Ist alles weg, jubelt
## das Team und der Saal bleibt sauber. Wer rausgeht, kommt ins Foyer; verlassene
## Säle werden entladen und ihr Stand gemerkt (siehe save_state).

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Drone := preload("res://scripts/drone.gd")
const _HallMachines := preload("res://scripts/hall_machines.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Popcorn := preload("res://scripts/popcorn.gd")
const _ShopKiosk := preload("res://scripts/shop_kiosk.gd")
const _Toon := preload("res://scripts/toon.gd")
const _TrashCan := preload("res://scripts/trash_can.gd")
const _ZoneDoor := preload("res://scripts/zone_door.gd")

const POPCORN_SCENE := preload("res://scenes/popcorn.tscn")
const DRONE_SCENE := preload("res://scenes/drone.tscn")
const CarpetScript := preload("res://scripts/popcorn_carpet.gd")
## Kein Teppich so nah an den Wänden (da kommt keiner hin).
const CARPET_WALL_MARGIN := 0.45
const ROW_SPACING := 1.9
const SEAT_WIDTH := 0.7
const AISLE_WIDTH := 1.8
## Clients brauchen einen Moment, um einen neuen Saal aufzubauen, bevor der Host
## Popcorn hineinschickt.
const START_DELAY := 1.0
## Wie oft der Host den Restzähler an alle schickt.
const PROGRESS_INTERVAL := 0.15

var location_index := 0
var width := 18.0
var depth := 22.0
var wall_height := 6.0
var rows := 6
var seats_per_side := 5
var total_popcorn := 200
## Popcorn im Teppich und als einzelne Stücke.
var carpet_popcorn := 900
var loose_popcorn := 450
var carpet: Node3D
var first_row_z := -5.0
var colors: Dictionary

var _popcorn_counter := 0
var _started := false
var _filled := false
var _clearing := false
var _progress_timer := 0.0
## Alle Popcorn hängen hier drunter; der Spawner repliziert sie an die Clients.
var popcorn_root: Node3D
var drones_root: Node3D
## Selbst gebaute Bänder, Saugrohre und Mülleimer (siehe hall_machines.gd).
var machines: _HallMachines
var _screen_mat: StandardMaterial3D
## Sperrflächen (Rect2 in x/z), auf denen kein Popcorn liegen soll.
var _blocked: Array[Rect2] = []


## Vor add_child aufrufen.
func setup(index: int) -> void:
	location_index = index
	var h: Dictionary = _Locations.HALLS[index]
	width = h.width
	depth = h.depth
	rows = h.rows
	seats_per_side = h.seats
	wall_height = 6.0 + (width - 18.0) * 0.12
	first_row_z = -depth / 2.0 + 6.0
	carpet_popcorn = h.popcorn
	loose_popcorn = h.popcorn / 2
	total_popcorn = carpet_popcorn + loose_popcorn
	colors = _Locations.CINEMAS[h.cinema]


func _ready() -> void:
	if colors.is_empty():
		setup(location_index)
	add_to_group("hall")
	_build_room()
	_build_screen()
	_build_seats()
	_build_trash_cans()
	_build_shop()
	_build_carpet()
	_build_lights()
	_build_popcorn_root()
	_build_drones_root()
	machines = _HallMachines.new()
	machines.name = "Machines"
	add_child(machines)
	GameState.upgrades_changed.connect(_on_upgrades_changed)
	if not multiplayer.is_server():
		carpet.request_state.call_deferred()
	if multiplayer.is_server():
		if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			_start()
		else:
			get_tree().create_timer(START_DELAY).timeout.connect(_start)


## Nur auf dem Host: Saal mit Popcorn füllen (oder den gespeicherten Stand
## wiederherstellen), Drohnen starten.
func _start() -> void:
	if not is_inside_tree():
		return
	_started = true
	var state: Dictionary = GameState.hall_states.get(location_index, {})
	machines.load_list(state.get("machines", []))
	machines.broadcast_cells()
	if GameState.is_hall_clean(location_index):
		carpet.clear_all()
		carpet.broadcast_state()
		_filled = true
		_clearing = true
	elif not state.is_empty():
		restore_state(state)
	else:
		fill_with_popcorn()
	_sync_drones()


## Nur auf dem Host: Stand zum Speichern, bevor der Saal entladen wird.
func save_state() -> Dictionary:
	var loose := []
	for p in popcorn_root.get_children():
		if not p.collected:
			loose.append([snappedf(p.position.x, 0.01), snappedf(p.position.y, 0.01), snappedf(p.position.z, 0.01)])
	return {
		"carpet": Marshalls.raw_to_base64(carpet.cells.compress(FileAccess.COMPRESSION_ZSTD)),
		"carpet_size": carpet.cells.size(),
		"loose": loose,
		"loose_total": loose_popcorn,
		"machines": machines.to_list(),
	}


func restore_state(state: Dictionary) -> void:
	var data := Marshalls.base64_to_raw(str(state.get("carpet", "")))
	if data.size() > 0:
		carpet.load_cells(data.decompress(int(state.get("carpet_size", 0)), FileAccess.COMPRESSION_ZSTD))
	loose_popcorn = int(state.get("loose_total", loose_popcorn))
	total_popcorn = loose_popcorn + carpet_popcorn
	for e in state.get("loose", []):
		if e is Array and e.size() == 3:
			add_popcorn(Vector3(float(e[0]), float(e[1]), float(e[2])), Vector3.ZERO, true)
	carpet.broadcast_state()
	_filled = true
	GameState.set_hall_progress(location_index, popcorn_count(), total_popcorn)


func _build_popcorn_root() -> void:
	popcorn_root = Node3D.new()
	popcorn_root.name = "Popcorn"
	add_child(popcorn_root)
	var spawner := MultiplayerSpawner.new()
	spawner.name = "PopcornSpawner"
	add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(popcorn_root)
	spawner.add_spawnable_scene(POPCORN_SCENE.resource_path)


func _build_drones_root() -> void:
	drones_root = Node3D.new()
	drones_root.name = "Drones"
	add_child(drones_root)
	var spawner := MultiplayerSpawner.new()
	spawner.name = "DroneSpawner"
	add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(drones_root)
	spawner.add_spawnable_scene(DRONE_SCENE.resource_path)


func _process(delta: float) -> void:
	if not multiplayer.is_server() or not _started or _clearing:
		return
	_progress_timer += delta
	var remaining := popcorn_count()
	if remaining == 0 and _filled and not _anyone_carrying():
		_clearing = true
		GameState.set_hall_progress(location_index, 0, total_popcorn)
		GameState.mark_hall_clean(location_index)
	elif _progress_timer >= PROGRESS_INTERVAL:
		_progress_timer = 0.0
		GameState.set_hall_progress(location_index, remaining, total_popcorn)


## Der Saal gilt erst als sauber, wenn auch niemand mehr Popcorn in der Hand hat
## (es muss in den Mülleimer).
func _anyone_carrying() -> bool:
	for p in get_tree().get_nodes_in_group("player"):
		if p.carried > 0 and p.zone == location_index:
			return true
	for d in get_tree().get_nodes_in_group("drone"):
		if d.carried > 0:
			return true
	return false


## Alles, was noch weg muss: einzelne Stücke plus Teppich.
func popcorn_count() -> int:
	return loose_count() + carpet.remaining_popcorn() + machines.item_count()


func loose_count() -> int:
	var n := 0
	for p in popcorn_root.get_children():
		if not p.collected:
			n += 1
	return n


func _build_carpet() -> void:
	carpet = CarpetScript.new()
	carpet.name = "Carpet"
	carpet.setup(Vector2(width, depth), carpet_popcorn, func(x: float, z: float) -> bool:
		if absf(x) > width / 2.0 - CARPET_WALL_MARGIN or absf(z) > depth / 2.0 - CARPET_WALL_MARGIN:
			return false
		return _surface_height(x, z) == 0.0)
	add_child(carpet)


## Nur auf dem Host: Teppich an einer Stelle (Welt-Koordinaten) freifegen.
## Gibt zurück, wie viel Popcorn dabei aufgesammelt wurde (höchstens `budget`).
func sweep_carpet(at: Vector3, radius: float, budget: float) -> float:
	var local := to_local(at)
	return carpet.sweep(Vector2(local.x, local.z), radius, budget)


func _on_upgrades_changed() -> void:
	if not is_inside_tree():
		return  # alter Saal, wird gerade abgebaut
	if multiplayer.is_server() and _started:
		_sync_drones()


## Nur auf dem Host: so viele Drohnen wie gekauft.
func _sync_drones() -> void:
	var wanted: int = GameState.current("drones").count
	while drones_root.get_child_count() < wanted:
		var drone: _Drone = DRONE_SCENE.instantiate()
		var i := drones_root.get_child_count()
		drone.name = "Drone%d" % (i + 1)
		drone.position = Vector3(-3.0 + i * 1.2, 3.0, depth / 2.0 - 4.0)
		drones_root.add_child(drone)


## Mitte hinten im Saal (Welt-Koordinaten).
func player_spawn_point() -> Vector3:
	return to_global(Vector3(0, 0.1, depth / 2.0 - 2.5))


## Ankunft (Welt-Koordinaten): vor dem Ausgang.
func arrival_point(_from_zone: int) -> Vector3:
	return $Exit.arrival_point()


## Nur auf dem Host: den ganzen Saal mit Popcorn bedecken – Boden, Sitze, Bühne.
## Liegendes Popcorn ist eingefroren (keine Physik), erst geworfenes fliegt wieder.
func fill_with_popcorn() -> void:
	var hw := width / 2.0 - 0.4
	var hd := depth / 2.0 - 0.4
	var placed := 0
	var tries := 0
	while placed < loose_popcorn and tries < loose_popcorn * 20:
		tries += 1
		var x := randf_range(-hw, hw)
		var z := randf_range(-hd + 0.3, hd)
		var y := _surface_height(x, z)
		if y < 0.0:
			continue
		# Mal einzeln, mal kleine Häufchen – sieht nach echtem Kino-Chaos aus.
		var heap := 1 if randf() < 0.6 else randi_range(3, 7)
		for i in mini(heap, loose_popcorn - placed):
			var off := Vector2.from_angle(randf() * TAU) * randf() * 0.25 * (0 if i == 0 else 1)
			var hx := x + off.x
			var hz := z + off.y
			var hy := _surface_height(hx, hz)
			if hy < 0.0:
				continue
			# Häufchen stapeln sich leicht.
			add_popcorn(Vector3(hx, hy + _Popcorn.RADIUS + (0.08 * (i % 3) if i > 0 else 0.0), hz), Vector3.ZERO, true)
			placed += 1
	_filled = true
	loose_popcorn = placed
	total_popcorn = loose_popcorn + carpet_popcorn
	GameState.set_hall_progress(location_index, popcorn_count(), total_popcorn)


## Höhe der Oberfläche an einer Stelle (Boden, Sitzfläche, Bühne) oder -1, wenn dort
## nichts liegen soll (Rückenlehnen, Mülleimer, Shop).
func _surface_height(x: float, z: float) -> float:
	var pt := Vector2(x, z)
	for r in _blocked:
		if r.has_point(pt):
			return -1.0
	if z < -depth / 2.0 + 2.15 and absf(x) < width / 2.0 - 1.0:
		return 0.5  # Bühne
	var side_width := seats_per_side * SEAT_WIDTH
	if absf(x) > AISLE_WIDTH / 2.0 and absf(x) < AISLE_WIDTH / 2.0 + side_width:
		for row in rows:
			var rz := first_row_z + row * ROW_SPACING
			if z > rz - 0.27 and z < rz + 0.24:
				return 0.58  # auf dem Sitz
			if z >= rz + 0.24 and z < rz + 0.42:
				return -1.0  # Rückenlehne
	return 0.0


## Nur auf dem Host: Popcorn an einer Stelle (im Saal-Koordinatensystem) erzeugen.
func add_popcorn(pos: Vector3, velocity := Vector3.ZERO, resting := false) -> _Popcorn:
	var popcorn: _Popcorn = POPCORN_SCENE.instantiate()
	_popcorn_counter += 1
	popcorn.name = "P%d" % _popcorn_counter
	popcorn.position = pos
	popcorn.linear_velocity = velocity
	popcorn.resting = resting
	popcorn_root.add_child(popcorn)
	return popcorn


func _build_room() -> void:
	var carpet_color: Color = colors.carpet
	var wall: Color = colors.wall
	_Toon.solid_box(self, Vector3(width, 0.2, depth), carpet_color, Vector3(0, -0.1, 0))
	var hw := width / 2.0
	var hd := depth / 2.0
	var y := wall_height / 2.0
	_Toon.solid_box(self, Vector3(width, wall_height, 0.3), wall, Vector3(0, y, -hd))
	_Toon.solid_box(self, Vector3(width, wall_height, 0.3), wall, Vector3(0, y, hd))
	_Toon.solid_box(self, Vector3(0.3, wall_height, depth), wall, Vector3(-hw, y, 0))
	_Toon.solid_box(self, Vector3(0.3, wall_height, depth), wall, Vector3(hw, y, 0))
	# Bühne vor der Leinwand und Ausgang ins Foyer hinten.
	_Toon.solid_box(self, Vector3(width - 2.0, 0.5, 2.0), Color(0.35, 0.22, 0.15), Vector3(0, 0.25, -hd + 1.15))
	var exit := _ZoneDoor.new()
	exit.name = "Exit"
	exit.home_zone = location_index
	exit.target_zone = _Locations.LOBBY
	exit.title = "AUSGANG"
	exit.position = Vector3(hw - 2.5, 0, hd - 0.2)
	add_child(exit)
	_blocked.append(Rect2(hw - 3.6, hd - 2.2, 2.2, 2.2))


func _build_screen() -> void:
	var hd := depth / 2.0
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width - 4.0, (width - 4.0) * 0.42)
	screen.mesh = quad
	_screen_mat = _Toon.mat(Color(0.25, 0.3, 0.4), 0.6)
	screen.material_override = _screen_mat
	screen.position = Vector3(0, wall_height * 0.55, -hd + 0.2)
	add_child(screen)
	# Der „Film“: die Leinwand wechselt sanft die Farbe.
	var tween := create_tween().set_loops()
	for c in [Color(0.6, 0.8, 1.0), Color(1.0, 0.75, 0.5), Color(0.6, 1.0, 0.7), Color(0.95, 0.6, 0.9)]:
		tween.tween_property(_screen_mat, "emission", c, 2.5)


func _build_seats() -> void:
	var seat_color: Color = colors.seat
	var side_width := seats_per_side * SEAT_WIDTH
	for row in rows:
		var z := first_row_z + row * ROW_SPACING
		for side in [-1, 1]:
			var center_x: float = side * (AISLE_WIDTH / 2.0 + side_width / 2.0)
			# Eine Kollision pro Reihenhälfte reicht.
			var block := _Toon.solid_box(self, Vector3(side_width, 0.45, 0.55), seat_color.darkened(0.3), Vector3(center_x, 0.225, z))
			_Toon.solid_box(self, Vector3(side_width, 0.75, 0.15), seat_color.darkened(0.2), Vector3(center_x, 0.6, z + 0.32))
			for s in seats_per_side:
				var x := center_x - side_width / 2.0 + SEAT_WIDTH * (s + 0.5)
				_Toon.box(block, Vector3(SEAT_WIDTH - 0.1, 0.15, 0.5), seat_color, Vector3(x - center_x, 0.28, 0))
				_Toon.box(block, Vector3(0.08, 0.3, 0.55), Color(0.2, 0.12, 0.12), Vector3(x - center_x - SEAT_WIDTH / 2.0, 0.3, 0))


func _build_trash_cans() -> void:
	var hw := width / 2.0
	var hd := depth / 2.0
	var mid_z := first_row_z + (rows - 1) * ROW_SPACING / 2.0
	var candidates := [
		Vector3(-hw + 1.2, 0, hd - 3.5), Vector3(hw - 1.2, 0, first_row_z - 1.5),
		Vector3(-hw + 1.2, 0, first_row_z - 1.5), Vector3(hw - 1.2, 0, hd - 3.5),
		Vector3(-hw + 1.2, 0, mid_z), Vector3(hw - 1.2, 0, mid_z),
	]
	# Größere Säle bekommen mehr Mülleimer (2 bis 6).
	var count := mini(candidates.size(), 2 + location_index / 2)
	var positions := candidates.slice(0, count)
	for i in positions.size():
		var pos: Vector3 = positions[i]
		var trash := _TrashCan.new()
		# Feste Namen, damit RPCs auf allen Rechnern denselben Knoten treffen.
		trash.name = "Trash%d" % (i + 1)
		trash.hall_index = location_index
		add_child(trash)
		_blocked.append(Rect2(pos.x - 0.7, pos.z - 0.7, 1.4, 1.4))
		trash.position = pos


func _build_shop() -> void:
	var shop := _ShopKiosk.new()
	shop.name = "Shop"
	add_child(shop)
	_blocked.append(Rect2(-width / 2.0 + 2.5 - 1.4, depth / 2.0 - 1.0 - 0.7, 2.8, 1.4))
	shop.position = Vector3(-width / 2.0 + 2.5, 0, depth / 2.0 - 1.0)
	shop.rotation.y = PI


func _build_lights() -> void:
	var nx := maxi(2, roundi(width / 9.0))
	var nz := maxi(2, roundi(depth / 11.0))
	for ix in nx:
		for iz in nz:
			var x := -width / 2.0 + width * (ix + 0.5) / nx
			var z := -depth / 2.0 + depth * (iz + 0.5) / nz
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.85, 0.65)
			light.light_energy = 1.4
			light.omni_range = 12.0 + wall_height
			light.position = Vector3(x, wall_height - 0.5, z)
			add_child(light)
	var screen_light := SpotLight3D.new()
	screen_light.light_color = Color(0.7, 0.8, 1.0)
	screen_light.light_energy = 2.0
	screen_light.spot_range = depth
	screen_light.spot_angle = 50.0
	screen_light.position = Vector3(0, wall_height * 0.55, -depth / 2.0 + 0.5)
	screen_light.rotation.x = deg_to_rad(-10)
	screen_light.rotation.y = PI
	add_child(screen_light)
