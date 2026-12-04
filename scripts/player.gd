class_name Player
extends CharacterBody3D
## Spielfigur in der Ich-Perspektive (First Person). Die eigene Figur sieht man nur
## als Hand und Werkzeug im Bild, Mitspieler sieht man komplett.
## Linksklick halten: Popcorn in der Nähe aufheben. Rechtsklick (halten): werfen.
## E: am Mülleimer ausleeren, am Shop einkaufen, an der Garderobe das Aussehen
## ändern oder durch eine Tür gehen (Foyer, Säle, Mitarbeiterraum).
## Werkzeug und Behälter kommen aus den Upgrades (GameState).
##
## Koop: Der Knoten heißt wie die Peer-ID seines Spielers. Dieser Spieler steuert
## Bewegung und Blickrichtung (MoveSync). Alles, was zählt (aufheben, werfen,
## ausleeren), geht als Anfrage an den Host, der prüft und `carried` setzt (StateSync).

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Appearance := preload("res://scripts/appearance.gd")
const _Hall := preload("res://scripts/hall.gd")
const _Layers := preload("res://scripts/layers.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Popcorn := preload("res://scripts/popcorn.gd")
const _ShopKiosk := preload("res://scripts/shop_kiosk.gd")
const _Toon := preload("res://scripts/toon.gd")
const _TrashCan := preload("res://scripts/trash_can.gd")
const _Wardrobe := preload("res://scripts/wardrobe.gd")
const _ZoneDoor := preload("res://scripts/zone_door.gd")

signal carried_changed(count: int, capacity: int)
## Text für den Hinweis unten in der Mitte ("" = nichts in der Nähe).
signal interact_hint_changed(text: String)
signal shop_requested(lines: Array, title: String)
signal wardrobe_requested
signal pause_requested

const WALK_SPEED := 5.5
const ACCELERATION := 40.0
const JUMP_VELOCITY := 4.8
const MOUSE_SENSITIVITY := 0.0025
const THROW_INTERVAL := 0.15
const THROW_SPEED := 11.0
## Lage der Ausrüstung (Hand, Werkzeug, Behälter) relativ zur Kamera, wenn man
## selbst spielt. Die Ausrüstung ist in Körper-Koordinaten gebaut (Füße = 0).
const VIEWMODEL_OFFSET := Vector3(-0.08, -1.36, -0.5)
const EYE_HEIGHT := 1.55
const INTERACT_DISTANCE := 1.9

## Toleranz für Netzwerk-Verzögerung bei Reichweiten-Prüfungen auf dem Host.
const SERVER_REACH_SLACK := 1.5

var color_index := 0
var display_name := "Spieler"
## Wo die Figur gerade ist (Locations.STAFF, Locations.LOBBY oder Saal-Index).
## Setzt der Host, wenn jemand durch eine Tür geht.
var zone := _Locations.STAFF
## Aussehen (siehe Appearance), vom Host gesetzt und an alle synchronisiert.
var appearance := {}:
	set(value):
		appearance = _Appearance.sanitize(value, color_index)
		if is_node_ready():
			_rebuild_look()

## Vom Host gesetzt und an alle synchronisiert.
var carried := 0:
	set(value):
		# Animation passend zur Änderung (läuft auf allen Rechnern).
		if value > carried and not sweeping:
			_grab_kick = 1.0
		elif value == carried - 1 and not dumping:
			_throw_kick = 1.0
		carried = value
		if is_node_ready():
			_update_carry_visual()
var hand_capacity := 5
## true, solange der Behälter am Mülleimer ausgeleert wird (vom Host gesetzt).
var dumping := false
var dump_rate := 8.0
var _dump_timer := 0.0
var _dump_acc := 0.0
var _dump_kick := 0.0
var grab_interval := 0.12
## Radius der Bahn, die man in den Popcorn-Teppich fegt (aus dem Werkzeug).
var sweep_radius := 0.3
## true, solange gefegt wird (vom Host gesetzt, für die Animation bei allen).
var sweeping := false
var _sweep_cooldown := 0.0
var _sweep_hold := 0.0
var _carpet_acc := 0.0
var _sweep_phase := 0.0
var _sweep_amount := 0.0
## false, solange z. B. der Shop offen ist.
var input_enabled := true
## Bau-Modus aktiv (siehe BuildTool): dann wird nicht gesammelt oder geworfen.
var building := false
var _grab_cooldown := 0.0
var _throw_cooldown := 0.0
var _near: Node3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _camera_pivot: Node3D
var camera: Camera3D
var _body: Node3D
var _body_visual: Node3D
var _name_tag: Label3D
var _preview_camera: Camera3D
## Hält Hand, Werkzeug und Behälter: bei Mitspielern am Körper, bei einem selbst an der Kamera.
var _gear: Node3D
var _hand: Node3D
var _tool_visual: Node3D
var _container_visual: Node3D
var _container_fill: Node3D
var _hand_pile: Array[Node3D] = []
var _pickup_area: Area3D
var _pickup_shape: SphereShape3D

# Animation
var _walk_phase := 0.0
var _grab_kick := 0.0
var _throw_kick := 0.0
var _land_dip := 0.0
var _sway := Vector2.ZERO
var _was_on_floor := true
var _last_pos := Vector3.ZERO
var _move_amount := 0.0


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
	collision_layer = _Layers.PLAYER
	collision_mask = _Layers.WORLD
	if appearance.is_empty():
		appearance = _Appearance.default_for(color_index)
	_build_body()
	_build_camera()
	_build_pickup_area()
	if is_local():
		# Eigener Körper unsichtbar, Ausrüstung hängt an der Kamera.
		_body.visible = false
		_gear.reparent(_camera_pivot, false)
		_gear.position = VIEWMODEL_OFFSET
		camera.current = true
	else:
		_build_name_tag()
	_last_pos = global_position
	GameState.upgrades_changed.connect(apply_upgrades)
	apply_upgrades()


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
	state.add_property(NodePath(".:zone"))
	state.property_set_spawn(NodePath(".:zone"), true)
	state.property_set_replication_mode(NodePath(".:zone"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	state.add_property(NodePath(".:sweeping"))
	state.property_set_spawn(NodePath(".:sweeping"), false)
	state.property_set_replication_mode(NodePath(".:sweeping"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	state.add_property(NodePath(".:dumping"))
	state.property_set_spawn(NodePath(".:dumping"), false)
	state.property_set_replication_mode(NodePath(".:dumping"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	# Aussehen auch beim Spawn mitschicken, damit Nachzügler alle richtig sehen.
	state.add_property(NodePath(".:appearance"))
	state.property_set_spawn(NodePath(".:appearance"), true)
	state.property_set_replication_mode(NodePath(".:appearance"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var state_sync := MultiplayerSynchronizer.new()
	state_sync.name = "StateSync"
	state_sync.replication_config = state
	add_child(state_sync)


func _build_name_tag() -> void:
	_name_tag = Label3D.new()
	_name_tag.text = display_name
	_name_tag.font_size = 48
	_name_tag.outline_size = 12
	_name_tag.modulate = _Appearance.COLORS[appearance.body]
	_name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_tag.position.y = 2.3
	add_child(_name_tag)


## Neues Aussehen wünschen: sofort lokal zeigen, der Host prüft und verteilt es.
func request_appearance(a: Dictionary) -> void:
	appearance = a
	_server_set_appearance.rpc_id(1, appearance)


@rpc("any_peer", "call_local", "reliable")
func _server_set_appearance(a: Dictionary) -> void:
	if _sender_is_owner():
		appearance = a


func _rebuild_look() -> void:
	if _body_visual:
		_body.remove_child(_body_visual)
		_body_visual.queue_free()
	_body_visual = Node3D.new()
	_body_visual.name = "Look"
	_body.add_child(_body_visual)
	_Appearance.build(_body_visual, appearance)
	if _name_tag:
		_name_tag.modulate = _Appearance.COLORS[appearance.body]


## Charakter-Editor: Kamera schaut die eigene Figur von vorne an.
func set_preview(on: bool) -> void:
	if not is_local():
		return
	_body.visible = on
	_gear.visible = not on
	if on:
		# Steht etwas im Weg (z. B. vor dem Spiegel)? Dann umdrehen, die Kamera
		# braucht freien Raum vor der Figur.
		var space := get_world_3d().direct_space_state
		var from := global_position + Vector3.UP * 1.2
		var query := PhysicsRayQueryParameters3D.create(from, from - global_basis.z * 3.4, _Layers.WORLD)
		query.exclude = [get_rid()]
		if not space.intersect_ray(query).is_empty():
			rotate_y(PI)
		if _preview_camera == null:
			_preview_camera = Camera3D.new()
			_preview_camera.fov = 50.0
			add_child(_preview_camera)
			# Vor der Figur, leicht von oben. Der Blick zielt links an ihr vorbei,
			# damit sie rechts im Bild steht (links ist das Menü).
			var pos := Vector3(0.75, 1.35, -3.1)
			_preview_camera.transform = Transform3D(Basis.IDENTITY, pos).looking_at(Vector3(0.75, 0.95, 0), Vector3.UP)
		_preview_camera.current = true
	else:
		camera.current = true


## Übernimmt Werkzeug und Behälter aus dem aktuellen Upgrade-Stand.
func apply_upgrades() -> void:
	var tool := GameState.current("tool")
	var container := GameState.current("container")
	_pickup_shape.radius = tool.radius
	grab_interval = tool.interval
	sweep_radius = tool.sweep
	hand_capacity = container.capacity
	dump_rate = GameState.current("dump").rate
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
	_rebuild_look()

	_gear = Node3D.new()
	_gear.name = "Gear"
	add_child(_gear)
	_hand = Node3D.new()
	_hand.name = "Hand"
	_hand.position = Vector3(0.45, 0.95, -0.35)
	_gear.add_child(_hand)
	_Toon.sphere(_hand, 0.12, Color(1.0, 0.8, 0.65))
	for i in 5:
		var piece := _Toon.sphere(_hand, 0.06, Color(1.0, 0.95, 0.75))
		piece.position = Vector3(cos(i * 2.4) * 0.08, 0.1 + i * 0.035, sin(i * 2.4) * 0.08)
		_hand_pile.append(piece)


func _build_tool_visual(level: int) -> void:
	if _tool_visual:
		_tool_visual.queue_free()
	_tool_visual = Node3D.new()
	_gear.add_child(_tool_visual)
	match level:
		1: # Besen: Stiel schräg nach vorne, Borsten am Boden.
			var stick := _Toon.box(_tool_visual, Vector3(0.05, 1.3, 0.05), Color(0.6, 0.4, 0.2), Vector3(0.55, 0.6, -0.55))
			stick.rotation.x = deg_to_rad(-30)
			_Toon.box(_tool_visual, Vector3(0.6, 0.15, 0.15), Color(0.95, 0.8, 0.3), Vector3(0.55, 0.08, -0.9))
		2, 3, 4: # Sauger: Kanister neben dem Spieler, Rohr nach vorne. Größer je Stufe.
			var colors := {2: Color(1.0, 0.55, 0.1), 3: Color(0.2, 0.6, 1.0), 4: Color(0.85, 0.2, 0.9)}
			var size := 1.0 + (level - 2) * 0.35
			var can := CylinderMesh.new()
			can.top_radius = 0.22 * size
			can.bottom_radius = 0.25 * size
			can.height = 0.5 * size
			_Toon.mesh(_tool_visual, can, colors[level], Vector3(0.7, 0.25 * size, 0.2))
			var tube := _Toon.box(_tool_visual, Vector3(0.08, 0.08, 1.2), Color(0.25, 0.25, 0.25), Vector3(0.6, 0.45, -0.45))
			tube.rotation.x = deg_to_rad(25)
			_Toon.box(_tool_visual, Vector3(0.45, 0.08, 0.2), Color(0.25, 0.25, 0.25), Vector3(0.6, 0.06, -1.0))


func _build_container_visual(level: int) -> void:
	if _container_visual:
		_container_visual.queue_free()
		_container_visual = null
		_container_fill = null
	if level == 0:
		return
	_container_visual = Node3D.new()
	_gear.add_child(_container_visual)
	var fill_radius := 0.3
	var fill_y := 0.3
	match level:
		1: # Eimer in der linken Hand.
			_container_visual.position = Vector3(-0.42, 0.72, -0.55)
			var bucket := CylinderMesh.new()
			bucket.top_radius = 0.22
			bucket.bottom_radius = 0.17
			bucket.height = 0.35
			_Toon.mesh(_container_visual, bucket, Color(0.3, 0.5, 0.9))
			fill_radius = 0.2
			fill_y = 0.12
		2: # Müllsack auf dem Rücken.
			_container_visual.position = Vector3(0, 0.9, 0.5)
			_Toon.sphere(_container_visual, 0.38, Color(0.15, 0.15, 0.18))
		3: # Schubkarre vor dem Bauch.
			_container_visual.position = Vector3(0, 0.45, -0.9)
			_Toon.box(_container_visual, Vector3(0.7, 0.3, 0.8), Color(0.2, 0.55, 0.3))
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.15
			wheel.bottom_radius = 0.15
			wheel.height = 0.08
			var w := _Toon.mesh(_container_visual, wheel, Color(0.1, 0.1, 0.1), Vector3(0, -0.3, -0.35))
			w.rotation.z = PI / 2.0
			fill_radius = 0.32
			fill_y = 0.15
		_: # Container-Rucksack: riesige gelbe Kiste auf dem Rücken.
			_container_visual.position = Vector3(0, 1.1, 0.75)
			_Toon.box(_container_visual, Vector3(1.0, 1.3, 0.7), Color(1.0, 0.75, 0.1))
			fill_radius = 0.45
			fill_y = 0.7
	# Popcorn-Füllung, wird mit der Menge größer.
	_container_fill = Node3D.new()
	_container_visual.add_child(_container_fill)
	_Toon.sphere(_container_fill, fill_radius, Color(1.0, 0.92, 0.65), Vector3(0, fill_y, 0))


func _build_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "Head"
	_camera_pivot.position.y = EYE_HEIGHT
	_camera_pivot.rotation.x = -0.25
	add_child(_camera_pivot)
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.03
	_camera_pivot.add_child(camera)


func _build_pickup_area() -> void:
	_pickup_area = Area3D.new()
	_pickup_area.collision_layer = 0
	_pickup_area.collision_mask = _Layers.POPCORN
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
		_camera_pivot.rotation.x = clampf(_camera_pivot.rotation.x - event.relative.y * sens, -1.45, 1.3)
		_sway += Vector2(event.relative.x, event.relative.y) * 0.0006
	elif event.is_action_pressed("ui_cancel"):
		pause_requested.emit()
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		interact()


func _physics_process(delta: float) -> void:
	if dumping and multiplayer.is_server():
		_server_dump_tick(delta)
	if sweeping and multiplayer.is_server():
		_sweep_hold -= delta
		if _sweep_hold <= 0.0:
			sweeping = false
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
	if is_on_floor() and not _was_on_floor:
		_land_dip = clampf(-velocity.y * 0.02 + 0.08, 0.0, 0.15)
	_was_on_floor = is_on_floor()

	_grab_cooldown -= delta
	_throw_cooldown -= delta
	_sweep_cooldown -= delta
	var mouse_ok := input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if mouse_ok and not building and Input.is_action_pressed("grab"):
		try_grab()
		try_sweep()
	if mouse_ok and not building and Input.is_action_pressed("throw") and _throw_cooldown <= 0.0:
		throw_one()
	_update_near()


## Hebt das nächstgelegene Popcorn auf, falls Platz ist.
func try_grab() -> bool:
	if _grab_cooldown > 0.0 or carried >= hand_capacity:
		return false
	var best: _Popcorn = null
	var best_dist := INF
	var look := -camera.global_basis.z
	for body in _pickup_area.get_overlapping_bodies():
		if body is _Popcorn and not body.collected:
			# Nah und dort, wo man hinschaut, gewinnt.
			var to_p: Vector3 = body.global_position - camera.global_position
			var d := to_p.length() * (1.6 - look.dot(to_p.normalized()))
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
	var popcorn := hall.popcorn_root.get_node_or_null(popcorn_name) as _Popcorn if hall else null
	if popcorn == null or popcorn.collected:
		return
	if popcorn.global_position.distance_to(_pickup_area.global_position) > _pickup_shape.radius + SERVER_REACH_SLACK:
		return
	popcorn.collect(_hand)
	carried += 1


const SWEEP_INTERVAL := 0.08

## Fegt den Popcorn-Teppich dort, wo man hinschaut (auf dem Boden vor einem).
## Der Host leert die Zellen und füllt Hand bzw. Behälter.
func try_sweep() -> bool:
	if _sweep_cooldown > 0.0 or carried >= hand_capacity:
		return false
	_sweep_cooldown = SWEEP_INTERVAL
	_server_sweep.rpc_id(1, sweep_point())
	return true


## Punkt auf dem Boden, an dem gefegt wird: wo das Fadenkreuz den Boden trifft,
## aber nicht weiter als eine Armlänge (plus Werkzeug) weg.
func sweep_point() -> Vector3:
	var forward := -global_basis.z
	forward.y = 0
	forward = forward.normalized()
	var dist := 0.7 + sweep_radius
	var look := -camera.global_basis.z
	if look.y < -0.1:
		var hit := camera.global_position + look * (camera.global_position.y - global_position.y) / -look.y
		var flat := Vector3(hit.x - global_position.x, 0, hit.z - global_position.z)
		dist = clampf(flat.dot(forward), 0.45 + sweep_radius * 0.5, 1.2 + sweep_radius)
	return global_position + forward * dist


@rpc("any_peer", "call_local", "unreliable_ordered")
func _server_sweep(at: Vector3) -> void:
	if not _sender_is_owner() or carried >= hand_capacity:
		return
	var hall := _hall()
	if hall == null or Vector2(at.x - global_position.x, at.z - global_position.z).length() > 1.5 + sweep_radius + SERVER_REACH_SLACK:
		return
	var budget := float(hand_capacity - carried)
	var got: float = hall.sweep_carpet(at, sweep_radius, budget)
	if got <= 0.0:
		return
	sweeping = true
	_sweep_hold = 0.25
	_carpet_acc += got
	var whole := int(floor(_carpet_acc + 0.0001))
	if whole > 0:
		_carpet_acc -= whole
		carried = mini(carried + whole, hand_capacity)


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
	if _near is _TrashCan:
		dump_into_trash()
	elif _near is _ShopKiosk:
		shop_requested.emit(_near.lines, _near.shop_title)
	elif _near is _Wardrobe:
		wardrobe_requested.emit()
	elif _near is _ZoneDoor:
		travel(_near.target_zone)


## Durch eine Tür gehen: Der Host lädt den Ort und teleportiert die Figur hin.
func travel(target_zone: int) -> void:
	Sfx.play("move")
	_server_travel.rpc_id(1, target_zone)


@rpc("any_peer", "call_local", "reliable")
func _server_travel(target_zone: int) -> void:
	if not _sender_is_owner():
		return
	var game := get_tree().get_first_node_in_group("game")
	if game:
		game.travel(self, target_zone)


## Vom Host: Figur an einen anderen Ort setzen (nur der Besitzer bewegt sie).
@rpc("any_peer", "call_local", "reliable")
func teleport(pos: Vector3, yaw: float) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	global_position = pos
	rotation.y = yaw
	velocity = Vector3.ZERO
	_last_pos = pos


## Fängt an, alles Getragene in den Mülleimer zu leeren, wenn man nah genug dran
## steht. Wie schnell das geht, bestimmt das Upgrade „Ausleeren“.
func dump_into_trash() -> bool:
	if carried <= 0 or dumping or not (_near is _TrashCan):
		return false
	_server_dump.rpc_id(1)
	return true


@rpc("any_peer", "call_local", "reliable")
func _server_dump() -> void:
	if not _sender_is_owner() or carried <= 0 or dumping or _nearby_trash() == null:
		return
	dumping = true
	_dump_timer = 0.0
	_dump_acc = 0.0
	_server_dump_tick(0.0)


## Nur auf dem Host: Stück für Stück ausleeren, alle 0,1 s eine Portion.
## Wer wegläuft, hört auf.
const DUMP_STEP := 0.1
func _server_dump_tick(delta: float) -> void:
	var trash := _nearby_trash()
	if trash == null or carried <= 0:
		dumping = false
		return
	_dump_timer -= delta
	if _dump_timer > 0.0:
		return
	_dump_timer = DUMP_STEP
	var amount := carried
	if dump_rate > 0.0:
		_dump_acc += dump_rate * DUMP_STEP
		amount = mini(carried, int(_dump_acc))
		_dump_acc -= amount
	if amount <= 0:
		return
	trash.deposit(amount)
	carried -= amount
	if carried <= 0:
		dumping = false


func _nearby_trash() -> _TrashCan:
	for trash in get_tree().get_nodes_in_group("trash_can"):
		var flat: Vector3 = trash.global_position - global_position
		flat.y = 0
		if flat.length() <= INTERACT_DISTANCE + SERVER_REACH_SLACK:
			return trash
	return null


## Auf dem Host: kommt die Anfrage wirklich vom Spieler, dem diese Figur gehört?
func _sender_is_owner() -> bool:
	if not multiplayer.is_server():
		return false
	var sender := multiplayer.get_remote_sender_id()
	# Lokaler Aufruf auf dem Host (oder offline) liefert 0.
	if sender == 0:
		sender = multiplayer.get_unique_id()
	return sender == get_multiplayer_authority()


## Der Saal, in dem die Figur gerade ist (null im Foyer und Mitarbeiterraum).
func _hall() -> _Hall:
	for h in get_tree().get_nodes_in_group("hall"):
		if h.location_index == zone:
			return h
	return null


func _aim_direction(from: Vector3) -> Vector3:
	var ray_from := camera.global_position
	var ray_dir := -camera.global_basis.z
	var target := ray_from + ray_dir * 60.0
	var query := PhysicsRayQueryParameters3D.create(ray_from, target, _Layers.WORLD)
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
		if _near is _TrashCan:
			hint = "E: ausleeren"
		elif _near is _ShopKiosk:
			hint = "E: %s öffnen" % _near.shop_title
		elif _near is _Wardrobe:
			hint = "E: Charakter anpassen"
		elif _near is _ZoneDoor:
			hint = _near.hint()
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


# --- Animationen -------------------------------------------------------------

func _process(delta: float) -> void:
	# Wie schnell bewegt sich die Figur gerade (funktioniert auch für Mitspieler,
	# deren Position per Netzwerk kommt)?
	var moved := global_position - _last_pos
	moved.y = 0
	_last_pos = global_position
	var speed := moved.length() / maxf(delta, 0.0001)
	_move_amount = lerpf(_move_amount, clampf(speed / WALK_SPEED, 0.0, 1.0), clampf(delta * 10.0, 0.0, 1.0))
	_walk_phase += delta * (4.0 + 7.0 * _move_amount)
	_grab_kick = move_toward(_grab_kick, 0.0, delta * 7.0)
	_throw_kick = move_toward(_throw_kick, 0.0, delta * 4.0)
	_dump_kick = move_toward(_dump_kick, 1.0 if dumping else 0.0, delta * 6.0)
	_land_dip = move_toward(_land_dip, 0.0, delta * 0.6)
	_sway = _sway.lerp(Vector2.ZERO, clampf(delta * 8.0, 0.0, 1.0))
	# Fegen: lokal sofort beim Drücken, bei Mitspielern über `sweeping` vom Host.
	var wants_sweep := sweeping or (is_local() and input_enabled and not building and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
		and Input.is_action_pressed("grab") and carried < hand_capacity)
	_sweep_amount = move_toward(_sweep_amount, 1.0 if wants_sweep else 0.0, delta * 5.0)
	_sweep_phase += delta * (5.0 + 6.0 * _sweep_amount)

	var grab := sin(_grab_kick * PI)
	var throw := sin(_throw_kick * PI)
	# Hand: beim Aufheben nach vorne-unten greifen, beim Werfen ausholen und schleudern.
	_hand.position = Vector3(0.45, 0.95, -0.35) + Vector3(-0.05 * grab, -0.12 * grab + 0.25 * throw, -0.25 * grab - 0.2 * throw)
	_hand.rotation.x = -0.8 * throw
	var swing := sin(_sweep_phase)
	if GameState.levels.tool == 0:
		# Mit der Hand: runter zum Boden und hin und her wischen.
		# In der Ich-Perspektive nicht so tief, sonst ist die Hand aus dem Bild.
		var reach := Vector3(swing * 0.3 - 0.2, -0.12, -0.3) if is_local() else Vector3(swing * 0.3 - 0.15, -0.55, -0.35)
		_hand.position += reach * _sweep_amount
		_hand.rotation.z = swing * 0.5 * _sweep_amount
	# Ausleeren: Hand und Behälter nach vorne kippen und schütteln.
	var shake := sin(_walk_phase * 9.0) * 0.08 * _dump_kick
	_hand.rotation.x += -1.2 * _dump_kick + shake
	_hand.position.y += 0.15 * _dump_kick
	if _container_visual:
		_container_visual.rotation.x = -1.0 * _dump_kick + shake
	if _tool_visual:
		# Um die Hände drehen: Besen schwingt hin und her, Sauger schiebt vor und zurück.
		var pivot := Vector3(0.45, 1.0, -0.3)
		var yaw := 0.15 * grab
		var pitch := 0.0
		var push := Vector3.ZERO
		if GameState.levels.tool == 1:
			yaw += swing * 0.6 * _sweep_amount
			# Selbst sieht man den Besenkopf vorne im Bild hin und her wischen.
			pitch = (0.55 if is_local() else -0.12) * _sweep_amount
			push = Vector3(swing * 0.12, 0, -0.1) * _sweep_amount
		else:
			yaw += swing * 0.18 * _sweep_amount
			pitch = (0.35 if is_local() else 0.0) * _sweep_amount
			push = Vector3(0, 0, sin(_sweep_phase * 2.0) * 0.18 - 0.1) * _sweep_amount
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		_tool_visual.transform = Transform3D(b, pivot - b * pivot + push)

	if is_local():
		var bob := _move_amount * (1.0 if is_on_floor() else 0.2)
		camera.position = Vector3(cos(_walk_phase) * 0.035 * bob + swing * 0.012 * _sweep_amount,
			absf(sin(_walk_phase)) * 0.06 * bob - _land_dip - 0.04 * _sweep_amount, 0)
		_gear.position = VIEWMODEL_OFFSET + Vector3(
			-_sway.x * 0.6 + cos(_walk_phase) * 0.02 * bob,
			_sway.y * 0.6 - absf(sin(_walk_phase)) * 0.03 * bob - _land_dip * 0.5,
			0)
		_gear.rotation.z = -_sway.x * 0.8
	else:
		# Mitspieler watscheln beim Laufen und hüpfen leicht.
		_body.rotation.z = sin(_walk_phase) * 0.12 * _move_amount
		_body.position.y = absf(sin(_walk_phase)) * 0.1 * _move_amount
		_body.rotation.x = 0.08 * grab - 0.1 * throw
		_gear.rotation.z = _body.rotation.z
		_gear.position.y = _body.position.y
