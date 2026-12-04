extends CharacterBody3D
## Spielfigur in der Ich-Perspektive (First Person). Die eigene Figur sieht man nur
## als Hände mit Wäsche (und später Korb oder Wagen), Mitspieler sieht man komplett.
##
## E: Station unter dem Fadenkreuz benutzen: Fertiges herausnehmen und Neues hineinlegen
##    in einem Zug (klappt auch mit vollen Händen), an der Ausgabe verkaufen, im Büro
##    einkaufen, an der Garderobe das Aussehen ändern.
## Q: ein Stück zurücklegen. Rechtsklick: herausnehmen.
## Linksklick halten: Handarbeit (schrubben, bügeln, falten).
##
## Koop: Der Knoten heißt wie die Peer-ID seines Spielers. Dieser Spieler steuert
## Bewegung und Blickrichtung (MoveSync). Alles, was zählt (nehmen, ablegen, arbeiten),
## geht als Anfrage an den Host, der prüft und `carried` setzt (StateSync).

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Appearance := preload("res://scripts/appearance.gd")
const _Factory := preload("res://scripts/factory.gd")
const _Laundry := preload("res://scripts/laundry.gd")
const _Layers := preload("res://scripts/layers.gd")
const _ShopCounter := preload("res://scripts/shop_counter.gd")
const _Toon := preload("res://scripts/toon.gd")
const _Wardrobe := preload("res://scripts/wardrobe.gd")

signal carried_changed(items: PackedInt32Array, capacity: int)
## Hinweis unten in der Mitte: {"title", "status", "actions": [[taste, text, möglich]],
## "warn"}. Leeres Dictionary = nichts in der Nähe.
signal interact_hint_changed(hint: Dictionary)
signal shop_requested(lines: Array, title: String)
signal wardrobe_requested
signal pause_requested

const WALK_SPEED := 5.5
const ACCELERATION := 40.0
const JUMP_VELOCITY := 4.8
const MOUSE_SENSITIVITY := 0.0025
## Lage der Ausrüstung (Hände, Korb) relativ zur Kamera, wenn man selbst spielt.
## Die Ausrüstung ist in Körper-Koordinaten gebaut (Füße = 0).
const VIEWMODEL_OFFSET := Vector3(0.0, -1.36, -0.5)
const EYE_HEIGHT := 1.55
const INTERACT_DISTANCE := 1.9
## So weit reicht man mit dem Fadenkreuz an eine Station.
const REACH := 2.8
const WORK_STEP := 0.1
const MAX_SHOWN := 10

## Toleranz für Netzwerk-Verzögerung bei Reichweiten-Prüfungen auf dem Host.
const SERVER_REACH_SLACK := 1.5

var color_index := 0
var display_name := "Spieler"
## Aussehen (siehe Appearance), vom Host gesetzt und an alle synchronisiert.
var appearance := {}:
	set(value):
		appearance = _Appearance.sanitize(value, color_index)
		if is_node_ready():
			_rebuild_look()

## Getragene Wäschestücke (Codes, siehe Laundry). Vom Host gesetzt und synchronisiert.
var carried := PackedInt32Array():
	set(value):
		if value.size() != carried.size():
			_kick = 1.0
		carried = value
		if is_node_ready():
			_update_carry_visual()
var capacity := 2
## true, solange Handarbeit läuft (vom Host gesetzt, für die Animation bei allen).
var working := false
## false, solange z. B. der Shop offen ist.
var input_enabled := true
## Bau-Modus aktiv (siehe BuildTool): dann wird nicht gearbeitet oder genommen.
var building := false
var _work_cooldown := 0.0
var _work_hold := 0.0
var _near: Node3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
## Feld unter dem Fadenkreuz (gültig, wenn _has_target).
var _target := Vector2i.ZERO
var _has_target := false
var _hint_timer := 0.0
var _hint := {}
## Rahmen am Boden um das Feld unter dem Fadenkreuz (nur lokal).
var _marker: MeshInstance3D
var _marker_mat: StandardMaterial3D

var _camera_pivot: Node3D
var camera: Camera3D
var _body: Node3D
var _body_visual: Node3D
var _name_tag: Label3D
var _preview_camera: Camera3D
## Hält Hände und Wäsche: bei Mitspielern am Körper, bei einem selbst an der Kamera.
var _gear: Node3D
var _hands: Array[Node3D] = []
var _holder: Node3D
var _pile: Node3D

# Animation
var _walk_phase := 0.0
var _kick := 0.0
var _land_dip := 0.0
var _sway := Vector2.ZERO
var _was_on_floor := true
var _last_pos := Vector3.ZERO
var _move_amount := 0.0
var _work_phase := 0.0
var _work_amount := 0.0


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
	if is_local():
		# Eigener Körper unsichtbar, Ausrüstung hängt an der Kamera.
		_body.visible = false
		_gear.reparent(_camera_pivot, false)
		_gear.position = VIEWMODEL_OFFSET
		camera.current = true
		_build_marker()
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
	for prop in [NodePath(".:carried"), NodePath(".:working")]:
		state.add_property(prop)
		state.property_set_spawn(prop, false)
		state.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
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


## Übernimmt Korb und Handarbeit aus dem aktuellen Upgrade-Stand.
func apply_upgrades() -> void:
	capacity = GameState.carry_capacity()
	_build_holder(GameState.levels.korb)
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
	for s in [-1, 1]:
		var hand := Node3D.new()
		hand.name = "Hand%s" % ("L" if s < 0 else "R")
		hand.position = Vector3(s * 0.36, 0.95, -0.35)
		_gear.add_child(hand)
		_Toon.sphere(hand, 0.1, Color(1.0, 0.8, 0.65))
		_hands.append(hand)


## Korb bzw. Wagen je nach Upgrade „Tragen“, darin der Wäschestapel.
func _build_holder(level: int) -> void:
	if _holder:
		_holder.queue_free()
	_holder = Node3D.new()
	_holder.name = "Holder"
	_gear.add_child(_holder)
	match level:
		0: # Auf den Armen.
			_holder.position = Vector3(0, 0.88, -0.45)
		1: # Wäschekorb (geflochten).
			_holder.position = Vector3(0, 0.8, -0.5)
			_Toon.box(_holder, Vector3(0.62, 0.05, 0.42), Color(0.75, 0.55, 0.3), Vector3(0, -0.02, 0))
			for s in [-1, 1]:
				_Toon.box(_holder, Vector3(0.05, 0.26, 0.42), Color(0.8, 0.6, 0.35), Vector3(s * 0.3, 0.11, 0))
				_Toon.box(_holder, Vector3(0.62, 0.26, 0.05), Color(0.8, 0.6, 0.35), Vector3(0, 0.11, s * 0.2))
		2: # Wäschewagen auf Rollen.
			_holder.position = Vector3(0, 0.55, -0.75)
			_Toon.box(_holder, Vector3(0.8, 0.5, 0.6), Color(0.3, 0.65, 0.9), Vector3(0, 0.0, 0))
			_Toon.box(_holder, Vector3(0.84, 0.05, 0.05), Color(0.7, 0.7, 0.75), Vector3(0, 0.35, 0.33))
			for dx in [-0.35, 0.35]:
				for dz in [-0.25, 0.25]:
					_Toon.sphere(_holder, 0.06, Color(0.15, 0.15, 0.15), Vector3(dx, -0.5, dz))
		_: # Rollcontainer: großer Gitterwagen.
			_holder.position = Vector3(0, 0.45, -0.85)
			_Toon.box(_holder, Vector3(0.95, 0.06, 0.75), Color(0.55, 0.55, 0.6), Vector3(0, -0.35, 0))
			for dx in [-0.45, 0.45]:
				for dz in [-0.35, 0.35]:
					_Toon.box(_holder, Vector3(0.04, 0.9, 0.04), Color(0.7, 0.7, 0.75), Vector3(dx, 0.1, dz))
			for y in [0.1, 0.5]:
				_Toon.box(_holder, Vector3(0.95, 0.03, 0.03), Color(0.7, 0.7, 0.75), Vector3(0, y, -0.36))
	if is_local():
		# In der Ich-Perspektive kleiner, sonst verdeckt der Korb die halbe Sicht.
		_holder.scale = Vector3.ONE * 0.7
		_holder.position.z += 0.1
	_pile = Node3D.new()
	_pile.name = "Pile"
	_pile.position.y = 0.06 if level >= 1 else 0.0
	if level >= 2:
		_pile.position.y = 0.27 if level == 2 else -0.28
	_holder.add_child(_pile)


func _build_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "Head"
	_camera_pivot.position.y = EYE_HEIGHT
	_camera_pivot.rotation.x = -0.2
	add_child(_camera_pivot)
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.03
	_camera_pivot.add_child(camera)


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
	elif event.is_action_pressed("take") and not building:
		take_target()
	elif event.is_action_pressed("drop") and not building:
		drop_target()


func _physics_process(delta: float) -> void:
	if working and multiplayer.is_server():
		_work_hold -= delta
		if _work_hold <= 0.0:
			working = false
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

	_update_target()
	_work_cooldown -= delta
	var mouse_ok := input_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if mouse_ok and not building and Input.is_action_pressed("work"):
		try_work()
	_update_near()
	_hint_timer -= delta
	if _hint_timer <= 0.0:
		_hint_timer = 0.1
		_refresh_hint()
	_update_marker()


func _factory() -> _Factory:
	return get_tree().get_first_node_in_group("factory") as _Factory


## Feld, auf das das Fadenkreuz zeigt: eine Station (Kollision) oder der Boden.
func _update_target() -> void:
	_has_target = false
	var factory := _factory()
	if factory == null or camera == null:
		return
	var from := camera.global_position
	var ray := -camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(from, from + ray * (REACH + 0.6), _Layers.WORLD)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider.has_meta("cell"):
		_target = hit.collider.get_meta("cell")
		_has_target = true
		return
	# Sonst: Feld am Boden (Förderbänder haben keine Kollision).
	if ray.y < -0.05:
		var t := (factory.global_position.y + 0.2 - from.y) / ray.y
		if t > 0.0 and t <= REACH + 0.6:
			_target = _Factory.cell_at(factory.to_local(from + ray * t))
			_has_target = factory.buildings.has(_target)
			if _has_target:
				return
	# Großzügig: die nächste Station in Blickrichtung (man muss nicht genau zielen).
	var best := INF
	var look := Vector2(ray.x, ray.z).normalized()
	var me := factory.to_local(global_position)
	for cell in factory.buildings:
		var c := _Factory.cell_center(cell)
		var d := Vector2(c.x - me.x, c.z - me.z)
		var dist := d.length()
		if dist > 2.0 or dist < 0.05:
			continue
		var dot := d.normalized().dot(look)
		if dot < 0.55:
			continue
		var score := dist - dot
		if score < best:
			best = score
			_target = cell
			_has_target = true


## Feld unter dem Fadenkreuz (oder null). Für Tests und das HUD.
func target_cell() -> Variant:
	return _target if _has_target else null


func aim_at(cell: Vector2i) -> void:
	_target = cell
	_has_target = true


## E: Büro / Garderobe in der Nähe, sonst Station unter dem Fadenkreuz benutzen.
func interact() -> void:
	if _near is _ShopCounter:
		shop_requested.emit(_near.lines, _near.shop_title)
	elif _near is _Wardrobe:
		wardrobe_requested.emit()
	elif _has_target:
		use_target()


## Wäsche hineinlegen (an der Ausgabe: verkaufen), sonst herausnehmen.
func use_target() -> bool:
	if not _has_target:
		return false
	Sfx.play("pop")
	_server_use.rpc_id(1, _target)
	return true


## Q: ein Stück zurücklegen (z. B. schmutzige Wäsche zurück in die Annahme).
func drop_target() -> bool:
	if not _has_target or carried.is_empty():
		return false
	Sfx.play("pop")
	_server_drop.rpc_id(1, _target)
	return true


func take_target() -> bool:
	if not _has_target or carried.size() >= capacity:
		return false
	Sfx.play("pop")
	_server_take.rpc_id(1, _target)
	return true


## Linksklick halten: Handarbeit an der Station (alle 0,1 s eine Portion beim Host).
func try_work() -> bool:
	if _work_cooldown > 0.0 or not _has_target:
		return false
	var factory := _factory()
	if factory == null or not factory.needs_work(_target):
		return false
	_work_cooldown = WORK_STEP
	_server_work.rpc_id(1, _target)
	if randf() < 0.3:
		Sfx.play("scrub")
	return true


func _in_reach(cell: Vector2i) -> bool:
	var factory := _factory()
	if factory == null:
		return false
	var p := factory.to_global(_Factory.cell_center(cell))
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() <= REACH + 0.8 + SERVER_REACH_SLACK


@rpc("any_peer", "call_local", "reliable")
func _server_use(cell: Vector2i) -> void:
	if not _sender_is_owner() or not _in_reach(cell):
		return
	var items := _factory().player_use(cell, carried, capacity)
	if items != carried:
		carried = items


@rpc("any_peer", "call_local", "reliable")
func _server_drop(cell: Vector2i) -> void:
	if not _sender_is_owner() or not _in_reach(cell):
		return
	var i := _factory().player_drop(cell, carried)
	if i >= 0:
		var items := carried.duplicate()
		items.remove_at(i)
		carried = items


@rpc("any_peer", "call_local", "reliable")
func _server_take(cell: Vector2i) -> void:
	if _sender_is_owner() and _in_reach(cell):
		_take(cell)


func _take(cell: Vector2i) -> void:
	var got := _factory().player_take(cell, capacity - carried.size())
	if got.is_empty():
		return
	var items := carried.duplicate()
	for code in got:
		items.append(code)
	carried = items


@rpc("any_peer", "call_local", "unreliable_ordered")
func _server_work(cell: Vector2i) -> void:
	if not _sender_is_owner() or not _in_reach(cell):
		return
	if _factory().work(cell, WORK_STEP * GameState.hand_speed()):
		working = true
		_work_hold = 0.25


## Vom Host: Figur an einen anderen Ort setzen (nur der Besitzer bewegt sie).
@rpc("any_peer", "call_local", "reliable")
func teleport(pos: Vector3, yaw: float) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	global_position = pos
	rotation.y = yaw
	velocity = Vector3.ZERO
	_last_pos = pos


## Auf dem Host: kommt die Anfrage wirklich vom Spieler, dem diese Figur gehört?
func _sender_is_owner() -> bool:
	if not multiplayer.is_server():
		return false
	var sender := multiplayer.get_remote_sender_id()
	# Lokaler Aufruf auf dem Host (oder offline) liefert 0.
	if sender == 0:
		sender = multiplayer.get_unique_id()
	return sender == get_multiplayer_authority()


## Sucht Büro oder Garderobe in Reichweite.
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
		_hint_timer = 0.0


func _refresh_hint() -> void:
	var hint := {}
	if building:
		hint = {}
	elif _near is _ShopCounter:
		hint = {"title": _near.shop_title, "status": "Upgrades und Maschinen kaufen", "actions": [["E", "Büro öffnen", true]], "warn": ""}
	elif _near is _Wardrobe:
		hint = {"title": "Garderobe", "status": "Hut, Farbe, Augen …", "actions": [["E", "Charakter anpassen", true]], "warn": ""}
	elif _has_target and _factory():
		hint = _factory().describe_use(_target, carried, capacity)
	if hint != _hint:
		_hint = hint
		interact_hint_changed.emit(hint)


## Aktueller Hinweis (für Tests).
func current_hint() -> Dictionary:
	return _hint


func _build_marker() -> void:
	_marker = MeshInstance3D.new()
	_marker.name = "TargetMarker"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(1.0, 1.0)
	_marker.mesh = mesh
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.albedo_texture = _marker_texture()
	_marker_mat.no_depth_test = false
	_marker_mat.render_priority = 1
	_marker.material_override = _marker_mat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.top_level = true
	_marker.visible = false
	add_child(_marker)


## Rahmen mit runden Ecken (weiß, wird per albedo_color eingefärbt).
static func _marker_texture() -> Texture2D:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := mini(mini(x, y), mini(size - 1 - x, size - 1 - y))
			var a := 0.0
			if d < 5:
				a = 1.0
			elif d < 9:
				a = 0.25
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _update_marker() -> void:
	if _marker == null:
		return
	var factory := _factory()
	var show := _has_target and factory != null and input_enabled and not building and _near == null
	_marker.visible = show
	if not show:
		return
	var t := Time.get_ticks_msec() / 1000.0
	var pos := factory.to_global(_Factory.cell_center(_target))
	_marker.global_position = pos + Vector3(0, 0.03, 0)
	_marker.global_rotation = factory.global_rotation
	var s := 0.98 + 0.03 * sin(t * 6.0)
	_marker.scale = Vector3(s, 1, s)
	var ok := false
	for a in _hint.get("actions", []):
		if a[2]:
			ok = true
	var col := Color(0.45, 1.0, 0.55, 0.9) if ok else Color(1.0, 0.85, 0.35, 0.75)
	if _hint.get("warn", "") != "" and not ok:
		col = Color(1.0, 0.45, 0.4, 0.8)
	_marker_mat.albedo_color = col


func _update_carry_visual() -> void:
	if _pile == null:
		return
	for c in _pile.get_children():
		c.queue_free()
	var shown := mini(carried.size(), MAX_SHOWN)
	for i in shown:
		var piece := _Laundry.make_model(carried[i])
		piece.position = Vector3(sin(i * 2.3) * 0.05, i * 0.085, cos(i * 1.7) * 0.04)
		piece.rotation.y = i * 0.6
		_pile.add_child(piece)
	carried_changed.emit(carried, capacity)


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
	_kick = move_toward(_kick, 0.0, delta * 5.0)
	_land_dip = move_toward(_land_dip, 0.0, delta * 0.6)
	_sway = _sway.lerp(Vector2.ZERO, clampf(delta * 8.0, 0.0, 1.0))
	# Handarbeit: lokal sofort beim Drücken, bei Mitspielern über `working` vom Host.
	var wants_work := working or (is_local() and input_enabled and not building and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
		and Input.is_action_pressed("work") and _has_target and _factory() != null and _factory().needs_work(_target))
	_work_amount = move_toward(_work_amount, 1.0 if wants_work else 0.0, delta * 5.0)
	_work_phase += delta * (6.0 + 8.0 * _work_amount)

	var kick := sin(_kick * PI)
	# Hände: halten den Stapel; beim Arbeiten kreisen sie vorne (schrubben, bügeln).
	for i in _hands.size():
		var s := -1.0 if i == 0 else 1.0
		var base := Vector3(s * 0.36, 0.95, -0.35)
		var circle := Vector3(cos(_work_phase + i * PI) * 0.12, sin(_work_phase * 2.0 + i) * 0.05, sin(_work_phase + i * PI) * 0.08)
		var work_pos := Vector3(s * 0.18, 0.85 if is_local() else 0.95, -0.7) + circle
		_hands[i].position = base.lerp(work_pos, _work_amount) + Vector3(0, 0.08 * kick, -0.12 * kick)
	if _holder:
		_holder.position.y = _holder_base_y() + 0.05 * kick - 0.15 * _work_amount
		_holder.visible = _work_amount < 0.95 or carried.size() > 0

	if is_local():
		var bob := _move_amount * (1.0 if is_on_floor() else 0.2)
		camera.position = Vector3(cos(_walk_phase) * 0.035 * bob, absf(sin(_walk_phase)) * 0.06 * bob - _land_dip, 0)
		_gear.position = VIEWMODEL_OFFSET + Vector3(
			-_sway.x * 0.6 + cos(_walk_phase) * 0.02 * bob,
			_sway.y * 0.6 - absf(sin(_walk_phase)) * 0.03 * bob - _land_dip * 0.5,
			0)
		_gear.rotation.z = -_sway.x * 0.8
	else:
		# Mitspieler watscheln beim Laufen und hüpfen leicht.
		_body.rotation.z = sin(_walk_phase) * 0.12 * _move_amount
		_body.position.y = absf(sin(_walk_phase)) * 0.1 * _move_amount
		_body.rotation.x = 0.1 * _work_amount
		_gear.rotation.z = _body.rotation.z
		_gear.position.y = _body.position.y


func _holder_base_y() -> float:
	var lower := 0.12 if is_local() else 0.0
	match GameState.levels.korb:
		0:
			return 0.88 - lower
		1:
			return 0.8 - lower
		2:
			return 0.55 - lower
	return 0.45 - lower
