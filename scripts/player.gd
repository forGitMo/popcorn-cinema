class_name Player
extends CharacterBody3D
## Spielfigur in der dritten Person.
## Linksklick halten: Popcorn in der Nähe aufheben. Rechtsklick (halten): werfen.
## E: am Mülleimer ausleeren bzw. am Shop einkaufen.
## Werkzeug und Behälter kommen aus den Upgrades (GameState).
##
## Koop: Der Knoten heißt wie die Peer-ID seines Spielers. Dieser Spieler steuert
## Bewegung und Blickrichtung (MoveSync). Alles, was zählt (aufheben, werfen,
## ausleeren), geht als Anfrage an den Host, der prüft und `carried` setzt (StateSync).

signal carried_changed(count: int, capacity: int)
## Text für den Hinweis unten in der Mitte ("" = nichts in der Nähe).
signal interact_hint_changed(text: String)
signal shop_requested
signal pause_requested

const WALK_SPEED := 5.5
const ACCELERATION := 40.0
const JUMP_VELOCITY := 4.8
const MOUSE_SENSITIVITY := 0.0025
const THROW_INTERVAL := 0.15
const THROW_SPEED := 10.0
const INTERACT_DISTANCE := 1.9

## Eine Farbe pro Spieler (bis zu 6).
const PLAYER_COLORS := [
	Color(0.3, 0.6, 1.0), Color(0.35, 0.85, 0.4), Color(0.7, 0.45, 1.0),
	Color(1.0, 0.8, 0.2), Color(1.0, 0.45, 0.7), Color(0.3, 0.9, 0.9),
]
## Toleranz für Netzwerk-Verzögerung bei Reichweiten-Prüfungen auf dem Host.
const SERVER_REACH_SLACK := 1.5

var color_index := 0
var display_name := "Spieler"

## Vom Host gesetzt und an alle synchronisiert.
var carried := 0:
	set(value):
		carried = value
		if is_node_ready():
			_update_carry_visual()
var hand_capacity := 5
var grab_interval := 0.12
## false, solange z. B. der Shop offen ist.
var input_enabled := true
var _grab_cooldown := 0.0
var _throw_cooldown := 0.0
var _near: Node3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var camera: Camera3D
var _body: Node3D
var _hand: Node3D
var _tool_visual: Node3D
var _container_visual: Node3D
var _container_fill: Node3D
var _hand_pile: Array[Node3D] = []
var _pickup_area: Area3D
var _pickup_shape: SphereShape3D


func _init() -> void:
	# Synchronizer müssen schon vor dem Betreten des Baums existieren, damit ihre
	# Authority in _enter_tree feststeht, bevor das Netzwerk sie registriert.
	_build_sync()


func _enter_tree() -> void:
	if str(name).is_valid_int():
		set_multiplayer_authority(str(name).to_int())
	$StateSync.set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("player")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD
	_build_body()
	_build_camera()
	_build_pickup_area()
	GameState.upgrades_changed.connect(apply_upgrades)
	apply_upgrades()
	if is_local():
		camera.current = true
	else:
		_build_name_tag()


## Ist das die Figur, die auf diesem Rechner gesteuert wird?
func is_local() -> bool:
	return is_multiplayer_authority()


func _build_sync() -> void:
	# Bewegung: gehört dem Spieler selbst.
	var move := SceneReplicationConfig.new()
	for prop in [NodePath(".:position"), NodePath(".:rotation")]:
		move.add_property(prop)
		move.property_set_spawn(prop, false)
		move.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var move_sync := MultiplayerSynchronizer.new()
	move_sync.name = "MoveSync"
	move_sync.replication_config = move
	add_child(move_sync)
	# Spielstand der Figur: gehört dem Host.
	var state := SceneReplicationConfig.new()
	state.add_property(NodePath(".:carried"))
	state.property_set_spawn(NodePath(".:carried"), false)
	state.property_set_replication_mode(NodePath(".:carried"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var state_sync := MultiplayerSynchronizer.new()
	state_sync.name = "StateSync"
	state_sync.replication_config = state
	add_child(state_sync)


func _build_name_tag() -> void:
	var tag := Label3D.new()
	tag.text = display_name
	tag.font_size = 48
	tag.outline_size = 12
	tag.modulate = PLAYER_COLORS[color_index % PLAYER_COLORS.size()]
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.2
	add_child(tag)


## Übernimmt Werkzeug und Behälter aus dem aktuellen Upgrade-Stand.
func apply_upgrades() -> void:
	var tool := GameState.current("tool")
	var container := GameState.current("container")
	_pickup_shape.radius = tool.radius
	grab_interval = tool.interval
	hand_capacity = container.capacity
	_build_tool_visual(GameState.levels.tool)
	_build_container_visual(GameState.levels.container)
	_update_carry_visual()


func _build_body() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)

	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.4
	capsule_mesh.height = 1.6
	Toon.mesh(_body, capsule_mesh, PLAYER_COLORS[color_index % PLAYER_COLORS.size()], Vector3(0, 0.8, 0))
	# Große Cartoon-Augen schauen nach vorne (-Z).
	for side in [-1, 1]:
		Toon.sphere(_body, 0.12, Color.WHITE, Vector3(0.15 * side, 1.3, -0.32))
		Toon.sphere(_body, 0.06, Color.BLACK, Vector3(0.15 * side, 1.3, -0.43))
	# Kinomitarbeiter-Mütze.
	var cap := CylinderMesh.new()
	cap.top_radius = 0.3
	cap.bottom_radius = 0.36
	cap.height = 0.2
	Toon.mesh(_body, cap, Color(0.85, 0.15, 0.2), Vector3(0, 1.62, 0))
	Toon.box(_body, Vector3(0.5, 0.04, 0.25), Color(0.85, 0.15, 0.2), Vector3(0, 1.54, -0.4))

	_hand = Node3D.new()
	_hand.name = "Hand"
	_hand.position = Vector3(0.45, 0.95, -0.35)
	_body.add_child(_hand)
	Toon.sphere(_hand, 0.12, Color(1.0, 0.8, 0.65))
	for i in 5:
		var piece := Toon.sphere(_hand, 0.06, Color(1.0, 0.95, 0.75))
		piece.position = Vector3(cos(i * 2.4) * 0.08, 0.1 + i * 0.035, sin(i * 2.4) * 0.08)
		_hand_pile.append(piece)


func _build_tool_visual(level: int) -> void:
	if _tool_visual:
		_tool_visual.queue_free()
	_tool_visual = Node3D.new()
	_body.add_child(_tool_visual)
	match level:
		1: # Besen: Stiel schräg nach vorne, Borsten am Boden.
			var stick := Toon.box(_tool_visual, Vector3(0.05, 1.3, 0.05), Color(0.6, 0.4, 0.2), Vector3(0.55, 0.6, -0.55))
			stick.rotation.x = deg_to_rad(-30)
			Toon.box(_tool_visual, Vector3(0.6, 0.15, 0.15), Color(0.95, 0.8, 0.3), Vector3(0.55, 0.08, -0.9))
		2: # Staubsauger: Kanister neben dem Spieler, Rohr nach vorne.
			var can := CylinderMesh.new()
			can.top_radius = 0.22
			can.bottom_radius = 0.25
			can.height = 0.5
			Toon.mesh(_tool_visual, can, Color(1.0, 0.55, 0.1), Vector3(0.7, 0.25, 0.2))
			var tube := Toon.box(_tool_visual, Vector3(0.08, 0.08, 1.2), Color(0.25, 0.25, 0.25), Vector3(0.6, 0.45, -0.45))
			tube.rotation.x = deg_to_rad(25)
			Toon.box(_tool_visual, Vector3(0.45, 0.08, 0.2), Color(0.25, 0.25, 0.25), Vector3(0.6, 0.06, -1.0))


func _build_container_visual(level: int) -> void:
	if _container_visual:
		_container_visual.queue_free()
		_container_visual = null
		_container_fill = null
	if level == 0:
		return
	_container_visual = Node3D.new()
	_body.add_child(_container_visual)
	var fill_radius := 0.3
	var fill_y := 0.3
	match level:
		1: # Eimer in der linken Hand.
			_container_visual.position = Vector3(-0.55, 0.55, -0.1)
			var bucket := CylinderMesh.new()
			bucket.top_radius = 0.22
			bucket.bottom_radius = 0.17
			bucket.height = 0.35
			Toon.mesh(_container_visual, bucket, Color(0.3, 0.5, 0.9))
			fill_radius = 0.2
			fill_y = 0.12
		2: # Müllsack auf dem Rücken.
			_container_visual.position = Vector3(0, 0.9, 0.5)
			Toon.sphere(_container_visual, 0.38, Color(0.15, 0.15, 0.18))
		3: # Schubkarre vor dem Bauch.
			_container_visual.position = Vector3(0, 0.45, -0.9)
			Toon.box(_container_visual, Vector3(0.7, 0.3, 0.8), Color(0.2, 0.55, 0.3))
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.15
			wheel.bottom_radius = 0.15
			wheel.height = 0.08
			var w := Toon.mesh(_container_visual, wheel, Color(0.1, 0.1, 0.1), Vector3(0, -0.3, -0.35))
			w.rotation.z = PI / 2.0
			fill_radius = 0.32
			fill_y = 0.15
		_: # Container-Rucksack: riesige gelbe Kiste auf dem Rücken.
			_container_visual.position = Vector3(0, 1.1, 0.75)
			Toon.box(_container_visual, Vector3(1.0, 1.3, 0.7), Color(1.0, 0.75, 0.1))
			fill_radius = 0.45
			fill_y = 0.7
	# Popcorn-Füllung, wird mit der Menge größer.
	_container_fill = Node3D.new()
	_container_visual.add_child(_container_fill)
	Toon.sphere(_container_fill, fill_radius, Color(1.0, 0.92, 0.65), Vector3(0, fill_y, 0))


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
	_pickup_shape = SphereShape3D.new()
	shape.shape = _pickup_shape
	_pickup_area.add_child(shape)
	add_child(_pickup_area)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or not is_local():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := MOUSE_SENSITIVITY * Settings.mouse_sensitivity
		rotate_y(-event.relative.x * sens)
		_camera_pivot.rotation.x = clampf(_camera_pivot.rotation.x - event.relative.y * sens, -1.2, 0.5)
	elif event.is_action_pressed("ui_cancel"):
		pause_requested.emit()
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		interact()


func _physics_process(delta: float) -> void:
	if not is_local():
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif input_enabled and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if input_enabled else Vector2.ZERO
	var direction := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var target := direction * WALK_SPEED
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * delta)
	move_and_slide()

	_grab_cooldown -= delta
	_throw_cooldown -= delta
	var mouse_ok := input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if mouse_ok and Input.is_action_pressed("grab"):
		try_grab()
	if mouse_ok and Input.is_action_pressed("throw") and _throw_cooldown <= 0.0:
		throw_one()
	_update_near()


## Hebt das nächstgelegene Popcorn auf, falls Platz ist.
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
	_grab_cooldown = grab_interval
	_server_grab.rpc_id(1, best.name)
	Sfx.play("pop")
	return true


@rpc("any_peer", "call_local", "reliable")
func _server_grab(popcorn_name: String) -> void:
	if not _sender_is_owner() or carried >= hand_capacity:
		return
	var hall := _hall()
	var popcorn := hall.popcorn_root.get_node_or_null(popcorn_name) as Popcorn if hall else null
	if popcorn == null or popcorn.collected:
		return
	if popcorn.global_position.distance_to(_pickup_area.global_position) > _pickup_shape.radius + SERVER_REACH_SLACK:
		return
	popcorn.collect(_hand)
	carried += 1


## Wirft ein Popcorn dorthin, wo die Kamera hinschaut.
func throw_one() -> bool:
	if carried <= 0:
		return false
	_throw_cooldown = THROW_INTERVAL
	var start := _hand.global_position + Vector3.UP * 0.2
	_server_throw.rpc_id(1, start, _aim_direction(start) * THROW_SPEED + Vector3.UP * 1.5)
	Sfx.play("throw")
	return true


@rpc("any_peer", "call_local", "reliable")
func _server_throw(start: Vector3, velocity_in: Vector3) -> void:
	if not _sender_is_owner() or carried <= 0:
		return
	var hall := _hall()
	if hall == null or start.distance_to(global_position) > 3.0:
		return
	carried -= 1
	hall.add_popcorn(hall.to_local(start), velocity_in.limit_length(THROW_SPEED * 1.5))


## E: Mülleimer → ausleeren, Shop → Shop öffnen.
func interact() -> void:
	if _near is TrashCan:
		dump_into_trash()
	elif _near is ShopKiosk:
		shop_requested.emit()


## Leert alles Getragene in den Mülleimer, wenn man nah genug dran steht.
func dump_into_trash() -> bool:
	if carried <= 0 or not (_near is TrashCan):
		return false
	_server_dump.rpc_id(1)
	return true


@rpc("any_peer", "call_local", "reliable")
func _server_dump() -> void:
	if not _sender_is_owner() or carried <= 0:
		return
	for trash in get_tree().get_nodes_in_group("trash_can"):
		var flat: Vector3 = trash.global_position - global_position
		flat.y = 0
		if flat.length() <= INTERACT_DISTANCE + SERVER_REACH_SLACK:
			trash.deposit(carried)
			carried = 0
			return


## Auf dem Host: kommt die Anfrage wirklich vom Spieler, dem diese Figur gehört?
func _sender_is_owner() -> bool:
	if not multiplayer.is_server():
		return false
	var sender := multiplayer.get_remote_sender_id()
	# Lokaler Aufruf auf dem Host (oder offline) liefert 0.
	if sender == 0:
		sender = multiplayer.get_unique_id()
	return sender == get_multiplayer_authority()


func _hall() -> Hall:
	return get_tree().get_first_node_in_group("hall") as Hall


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


## Sucht Mülleimer oder Shop in Reichweite.
func _update_near() -> void:
	var nearest: Node3D = null
	var best := INF
	for node in get_tree().get_nodes_in_group("interactable"):
		var flat: Vector3 = node.global_position - global_position
		flat.y = 0
		var reach: float = INTERACT_DISTANCE + node.get_meta("reach_bonus", 0.0)
		if flat.length() <= reach and flat.length() - reach < best:  # am tiefsten in Reichweite gewinnt
			best = flat.length() - reach
			nearest = node
	if nearest != _near:
		_near = nearest
		var hint := ""
		if _near is TrashCan:
			hint = "E: ausleeren"
		elif _near is ShopKiosk:
			hint = "E: Shop öffnen"
		interact_hint_changed.emit(hint)


func _update_carry_visual() -> void:
	var in_hands: bool = GameState.levels.container == 0
	for i in _hand_pile.size():
		_hand_pile[i].visible = in_hands and i < carried
	if _container_fill:
		var fill := float(carried) / float(hand_capacity)
		_container_fill.visible = carried > 0
		_container_fill.scale = Vector3.ONE * lerpf(0.3, 1.0, fill)
	carried_changed.emit(carried, hand_capacity)
