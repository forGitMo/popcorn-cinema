class_name Player
extends CharacterBody3D
## Spielfigur in der dritten Person.
## Linksklick halten: Popcorn in der Nähe aufheben. Rechtsklick: eins werfen.
## E am Mülleimer: ganze Hand ausleeren.

signal carried_changed(count: int, capacity: int)
signal near_trash_changed(is_near: bool)

const WALK_SPEED := 5.5
const ACCELERATION := 40.0
const JUMP_VELOCITY := 4.8
const MOUSE_SENSITIVITY := 0.0025
const GRAB_INTERVAL := 0.12
const GRAB_RADIUS := 1.4
const THROW_SPEED := 10.0
const POPCORN_SCENE := preload("res://scenes/popcorn.tscn")

## Wie viel Popcorn auf einmal getragen werden kann (Hand = 5, Upgrades erhöhen das).
@export var hand_capacity := 5
@export var body_color := Color(0.3, 0.6, 1.0)

var carried := 0
var _grab_cooldown := 0.0
var _near_trash: TrashCan = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var camera: Camera3D
var _hand: Node3D
var _hand_pile: Array[Node3D] = []
var _pickup_area: Area3D


func _ready() -> void:
	add_to_group("player")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD
	_build_body()
	_build_camera()
	_build_pickup_area()
	_update_hand_pile()


func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)

	var body := Node3D.new()
	body.name = "Body"
	add_child(body)
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.4
	capsule_mesh.height = 1.6
	Toon.mesh(body, capsule_mesh, body_color, Vector3(0, 0.8, 0))
	# Große Cartoon-Augen schauen nach vorne (-Z).
	for side in [-1, 1]:
		Toon.sphere(body, 0.12, Color.WHITE, Vector3(0.15 * side, 1.3, -0.32))
		Toon.sphere(body, 0.06, Color.BLACK, Vector3(0.15 * side, 1.3, -0.43))
	# Kinomitarbeiter-Mütze.
	var cap := CylinderMesh.new()
	cap.top_radius = 0.3
	cap.bottom_radius = 0.36
	cap.height = 0.2
	Toon.mesh(body, cap, Color(0.85, 0.15, 0.2), Vector3(0, 1.62, 0))
	Toon.box(body, Vector3(0.5, 0.04, 0.25), Color(0.85, 0.15, 0.2), Vector3(0, 1.54, -0.4))

	_hand = Node3D.new()
	_hand.name = "Hand"
	_hand.position = Vector3(0.45, 0.95, -0.35)
	body.add_child(_hand)
	Toon.sphere(_hand, 0.12, Color(1.0, 0.8, 0.65))


func _build_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.position.y = 1.6
	_camera_pivot.rotation.x = -0.35
	add_child(_camera_pivot)
	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = 4.0
	_spring_arm.margin = 0.2
	_spring_arm.collision_mask = Layers.WORLD
	_spring_arm.position.x = 0.5
	_spring_arm.add_excluded_object(get_rid())
	_camera_pivot.add_child(_spring_arm)
	camera = Camera3D.new()
	camera.fov = 70.0
	_spring_arm.add_child(camera)


func _build_pickup_area() -> void:
	_pickup_area = Area3D.new()
	_pickup_area.collision_layer = 0
	_pickup_area.collision_mask = Layers.POPCORN
	_pickup_area.position = Vector3(0, 0.4, -0.5)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = GRAB_RADIUS
	shape.shape = sphere
	_pickup_area.add_child(shape)
	add_child(_pickup_area)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		_camera_pivot.rotation.x = clampf(_camera_pivot.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.2, 0.5)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("throw"):
		throw_one()
	elif event.is_action_pressed("dump"):
		dump_into_trash()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var target := direction * WALK_SPEED
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * delta)
	move_and_slide()

	_grab_cooldown -= delta
	if Input.is_action_pressed("grab") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		try_grab()
	_update_near_trash()


## Hebt das nächstgelegene Popcorn auf, falls Platz in der Hand ist.
func try_grab() -> bool:
	if _grab_cooldown > 0.0 or carried >= hand_capacity:
		return false
	var best: Popcorn = null
	var best_dist := INF
	for body in _pickup_area.get_overlapping_bodies():
		if body is Popcorn and not body.collected:
			var d := body.global_position.distance_squared_to(_pickup_area.global_position)
			if d < best_dist:
				best_dist = d
				best = body
	if best == null:
		return false
	best.collect(_hand)
	carried += 1
	_grab_cooldown = GRAB_INTERVAL
	_update_hand_pile()
	return true


## Wirft ein Popcorn dorthin, wo die Kamera hinschaut.
func throw_one() -> bool:
	if carried <= 0:
		return false
	carried -= 1
	_update_hand_pile()
	var popcorn: Popcorn = POPCORN_SCENE.instantiate()
	get_parent().add_child(popcorn)
	var start := _hand.global_position + Vector3.UP * 0.2
	popcorn.global_position = start
	popcorn.linear_velocity = _aim_direction(start) * THROW_SPEED + Vector3.UP * 1.5
	return true


## Leert die ganze Hand in den Mülleimer, wenn man nah genug dran steht.
func dump_into_trash() -> bool:
	if carried <= 0 or _near_trash == null:
		return false
	_near_trash.deposit(carried)
	carried = 0
	_update_hand_pile()
	return true


func _aim_direction(from: Vector3) -> Vector3:
	var ray_from := camera.global_position
	var ray_dir := -camera.global_basis.z
	var target := ray_from + ray_dir * 60.0
	var query := PhysicsRayQueryParameters3D.create(ray_from, target, Layers.WORLD)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		target = hit.position
	return (target - from).normalized()


func _update_near_trash() -> void:
	var nearest: TrashCan = null
	for trash in get_tree().get_nodes_in_group("trash_can"):
		var flat: Vector3 = trash.global_position - global_position
		flat.y = 0
		if flat.length() <= TrashCan.DUMP_DISTANCE:
			nearest = trash
			break
	if nearest != _near_trash:
		_near_trash = nearest
		near_trash_changed.emit(nearest != null)


## Zeigt so viele Mini-Popcorn in der Hand an, wie getragen werden.
func _update_hand_pile() -> void:
	while _hand_pile.size() < hand_capacity:
		var piece := Toon.sphere(_hand, 0.06, Color(1.0, 0.95, 0.75))
		var i := _hand_pile.size()
		piece.position = Vector3(cos(i * 2.4) * 0.08, 0.1 + i * 0.035, sin(i * 2.4) * 0.08)
		_hand_pile.append(piece)
	for i in _hand_pile.size():
		_hand_pile[i].visible = i < carried
	carried_changed.emit(carried, hand_capacity)
