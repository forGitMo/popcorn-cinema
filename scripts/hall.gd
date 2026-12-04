class_name Hall
extends Node3D
## Ein Kinosaal: Boden, Wände, Leinwand, Sitzreihen, Mülleimer.
## Lässt während der Vorstellung laufend neues Popcorn auf den Boden fallen.
## Maße sind Parameter, damit später größere Säle aus demselben Skript entstehen.

@export var width := 18.0
@export var depth := 22.0
@export var wall_height := 6.0
@export var rows := 6
@export var seats_per_side := 5
@export var start_popcorn := 30

## Kommen aus dem Zuschauer-Upgrade (GameState).
var max_popcorn := 80
## Sekunden zwischen zwei neuen Popcorn.
var spawn_interval := 1.0

const POPCORN_SCENE := preload("res://scenes/popcorn.tscn")
const ROW_SPACING := 1.9
const SEAT_WIDTH := 0.7
const AISLE_WIDTH := 1.8
const FIRST_ROW_Z := -3.0

var _spawn_timer := 0.0
var _popcorn_counter := 0
## Alle Popcorn hängen hier drunter; der Spawner repliziert sie an die Clients.
var popcorn_root: Node3D
var _screen_mat: StandardMaterial3D
## Bereiche (x_min, z_min, x_max, z_max), in denen Popcorn landen kann.
var _spawn_zones: Array[Rect2] = []


func _ready() -> void:
	add_to_group("hall")
	_build_room()
	_build_screen()
	_build_seats()
	_build_trash_cans()
	_build_shop()
	_build_lights()
	_build_popcorn_root()
	GameState.upgrades_changed.connect(_apply_audience)
	_apply_audience()
	if multiplayer.is_server():
		for i in start_popcorn:
			spawn_popcorn()


func _build_popcorn_root() -> void:
	popcorn_root = Node3D.new()
	popcorn_root.name = "Popcorn"
	add_child(popcorn_root)
	var spawner := MultiplayerSpawner.new()
	spawner.name = "PopcornSpawner"
	add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(popcorn_root)
	spawner.add_spawnable_scene(POPCORN_SCENE.resource_path)


func _process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_spawn_timer += delta
	if _spawn_timer >= spawn_interval:
		_spawn_timer = 0.0
		if get_tree().get_nodes_in_group("popcorn").size() < max_popcorn:
			spawn_popcorn()


func _apply_audience() -> void:
	var audience := GameState.current("audience")
	spawn_interval = audience.spawn_interval
	max_popcorn = audience.max_popcorn


func player_spawn_point() -> Vector3:
	return Vector3(0, 0.1, depth / 2.0 - 2.5)


## Nur auf dem Host: neues Popcorn irgendwo in den Gängen fallen lassen.
func spawn_popcorn() -> Popcorn:
	var zone: Rect2 = _spawn_zones[randi() % _spawn_zones.size()]
	return add_popcorn(Vector3(
		randf_range(zone.position.x, zone.end.x),
		randf_range(0.3, 0.8),
		randf_range(zone.position.y, zone.end.y)))


## Nur auf dem Host: Popcorn an einer Stelle (im Saal-Koordinatensystem) erzeugen.
func add_popcorn(pos: Vector3, velocity := Vector3.ZERO) -> Popcorn:
	var popcorn: Popcorn = POPCORN_SCENE.instantiate()
	_popcorn_counter += 1
	popcorn.name = "P%d" % _popcorn_counter
	popcorn.position = pos
	popcorn.linear_velocity = velocity
	popcorn_root.add_child(popcorn)
	return popcorn


func _build_room() -> void:
	var carpet := Color(0.45, 0.12, 0.22)
	var wall := Color(0.28, 0.18, 0.35)
	Toon.solid_box(self, Vector3(width, 0.2, depth), carpet, Vector3(0, -0.1, 0))
	var hw := width / 2.0
	var hd := depth / 2.0
	var y := wall_height / 2.0
	Toon.solid_box(self, Vector3(width, wall_height, 0.3), wall, Vector3(0, y, -hd))
	Toon.solid_box(self, Vector3(width, wall_height, 0.3), wall, Vector3(0, y, hd))
	Toon.solid_box(self, Vector3(0.3, wall_height, depth), wall, Vector3(-hw, y, 0))
	Toon.solid_box(self, Vector3(0.3, wall_height, depth), wall, Vector3(hw, y, 0))
	# Bühne vor der Leinwand und Ausgangstür hinten.
	Toon.solid_box(self, Vector3(width - 2.0, 0.5, 2.0), Color(0.35, 0.22, 0.15), Vector3(0, 0.25, -hd + 1.15))
	Toon.box(self, Vector3(2.0, 2.6, 0.1), Color(0.55, 0.35, 0.2), Vector3(hw - 2.5, 1.3, hd - 0.2))
	var exit_sign := Label3D.new()
	exit_sign.text = "AUSGANG"
	exit_sign.modulate = Color(0.3, 1.0, 0.4)
	exit_sign.font_size = 64
	exit_sign.position = Vector3(hw - 2.5, 2.9, hd - 0.2)
	exit_sign.rotation.y = PI
	add_child(exit_sign)


func _build_screen() -> void:
	var hd := depth / 2.0
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width - 4.0, (width - 4.0) * 0.42)
	screen.mesh = quad
	_screen_mat = Toon.mat(Color(0.25, 0.3, 0.4), 0.6)
	screen.material_override = _screen_mat
	screen.position = Vector3(0, wall_height * 0.55, -hd + 0.2)
	add_child(screen)
	# Der „Film“: die Leinwand wechselt sanft die Farbe.
	var tween := create_tween().set_loops()
	for c in [Color(0.6, 0.8, 1.0), Color(1.0, 0.75, 0.5), Color(0.6, 1.0, 0.7), Color(0.95, 0.6, 0.9)]:
		tween.tween_property(_screen_mat, "emission", c, 2.5)


func _build_seats() -> void:
	var seat_color := Color(0.8, 0.1, 0.15)
	var side_width := seats_per_side * SEAT_WIDTH
	var seat_left := -AISLE_WIDTH / 2.0 - side_width
	for row in rows:
		var z := FIRST_ROW_Z + row * ROW_SPACING
		for side in [-1, 1]:
			var center_x: float = side * (AISLE_WIDTH / 2.0 + side_width / 2.0)
			# Eine Kollision pro Reihenhälfte reicht.
			var block := Toon.solid_box(self, Vector3(side_width, 0.45, 0.55), seat_color.darkened(0.3), Vector3(center_x, 0.225, z))
			Toon.solid_box(self, Vector3(side_width, 0.75, 0.15), seat_color.darkened(0.2), Vector3(center_x, 0.6, z + 0.32))
			for s in seats_per_side:
				var x := center_x - side_width / 2.0 + SEAT_WIDTH * (s + 0.5)
				Toon.box(block, Vector3(SEAT_WIDTH - 0.1, 0.15, 0.5), seat_color, Vector3(x - center_x, 0.28, 0))
				Toon.box(block, Vector3(0.08, 0.3, 0.55), Color(0.2, 0.12, 0.12), Vector3(x - center_x - SEAT_WIDTH / 2.0, 0.3, 0))
		# Popcorn fällt in den Gang vor jeder Reihe.
		_spawn_zones.append(Rect2(seat_left, z - 1.4, side_width * 2.0 + AISLE_WIDTH, 0.9))
	# Mittelgang und Bereich hinter der letzten Reihe.
	var last_z := FIRST_ROW_Z + (rows - 1) * ROW_SPACING
	_spawn_zones.append(Rect2(-AISLE_WIDTH / 2.0 + 0.2, FIRST_ROW_Z, AISLE_WIDTH - 0.4, last_z - FIRST_ROW_Z))
	_spawn_zones.append(Rect2(seat_left, last_z + 0.8, side_width * 2.0 + AISLE_WIDTH, 1.2))


func _build_trash_cans() -> void:
	var hw := width / 2.0
	var hd := depth / 2.0
	var positions := [Vector3(-hw + 1.2, 0, hd - 3.5), Vector3(hw - 1.2, 0, FIRST_ROW_Z - 1.5)]
	for i in positions.size():
		var pos: Vector3 = positions[i]
		var trash := TrashCan.new()
		# Feste Namen, damit RPCs auf allen Rechnern denselben Knoten treffen.
		trash.name = "Trash%d" % (i + 1)
		add_child(trash)
		trash.position = pos


func _build_shop() -> void:
	var shop := ShopKiosk.new()
	shop.name = "Shop"
	add_child(shop)
	shop.position = Vector3(-width / 2.0 + 2.5, 0, depth / 2.0 - 1.0)
	shop.rotation.y = PI


func _build_lights() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.03, 0.08)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.45, 0.6)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.4
	env.environment = e
	add_child(env)
	for x in [-width / 4.0, width / 4.0]:
		for z in [-depth / 4.0, depth / 4.0]:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.85, 0.65)
			light.light_energy = 1.4
			light.omni_range = 12.0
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
