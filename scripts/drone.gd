class_name Drone
extends Node3D
## Putz-Drohne: fliegt selbstständig zum nächsten Popcorn, sammelt bis zu 10 Stück
## und bringt sie zum nächsten Mülleimer. Liegen keine einzelnen Stücke mehr herum,
## fegt sie den Popcorn-Teppich frei. Läuft nur auf dem Host; Clients sehen die
## synchronisierte Position.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Hall := preload("res://scripts/hall.gd")
const _Popcorn := preload("res://scripts/popcorn.gd")
const _Toon := preload("res://scripts/toon.gd")
const _TrashCan := preload("res://scripts/trash_can.gd")

const SPEED := 6.0
const CAPACITY := 10
const CRUISE_HEIGHT := 2.2
const PICK_DISTANCE := 0.8

var carried := 0
var _target: _Popcorn = null
var _carpet_goal := Vector3.INF
var _carpet_acc := 0.0
const SWEEP_RADIUS := 0.5
var _visual: Node3D
var _rotors: Array[Node3D] = []
var _time := randf() * TAU


func _init() -> void:
	var config := SceneReplicationConfig.new()
	for prop in [NodePath(".:position"), NodePath(".:carried")]:
		config.add_property(prop)
		config.property_set_spawn(prop, true)
		config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = config
	add_child(sync)


func _ready() -> void:
	add_to_group("drone")
	_visual = Node3D.new()
	add_child(_visual)
	var body := _Toon.sphere(_visual, 0.3, Color(0.85, 0.88, 0.95))
	body.scale = Vector3(1.0, 0.55, 1.0)
	_Toon.sphere(_visual, 0.1, Color(0.2, 0.8, 1.0), Vector3(0, 0, -0.27))
	for x in [-1, 1]:
		for z in [-1, 1]:
			var arm := _Toon.box(_visual, Vector3(0.05, 0.05, 0.5), Color(0.3, 0.3, 0.35), Vector3(x * 0.25, 0.05, z * 0.25))
			arm.rotation.y = PI / 4.0 * x * z
			var rotor := Node3D.new()
			rotor.position = Vector3(x * 0.42, 0.12, z * 0.42)
			_visual.add_child(rotor)
			_Toon.box(rotor, Vector3(0.4, 0.02, 0.06), Color(0.15, 0.15, 0.15))
			_rotors.append(rotor)
	var label := Label3D.new()
	label.text = "Drohne"
	label.font_size = 32
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 0.5
	add_child(label)


func _process(delta: float) -> void:
	_time += delta
	_visual.position.y = sin(_time * 3.0) * 0.06
	for r in _rotors:
		r.rotate_y(delta * 30.0)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if carried >= CAPACITY:
		_deliver(delta)
		return
	if _target == null or not is_instance_valid(_target) or _target.collected:
		_target = _find_popcorn()
	if _target == null:
		if _sweep_carpet(delta):
			return
		if carried > 0:
			_deliver(delta)
		return
	var goal := _target.global_position + Vector3.UP * 0.6
	_fly_to(goal, delta)
	if global_position.distance_to(goal) < PICK_DISTANCE:
		_target.collect(self)
		_target = null
		carried += 1


## Teppich fegen: zur nächsten vollen Stelle fliegen und dort saugen.
func _sweep_carpet(delta: float) -> bool:
	var hall := _hall()
	if hall == null:
		return false
	if _carpet_goal == Vector3.INF:
		var local := hall.to_local(global_position)
		var p: Vector2 = hall.carpet.nearest_full(Vector2(local.x, local.z))
		if p == Vector2.INF:
			return false
		_carpet_goal = hall.to_global(Vector3(p.x, 0.7, p.y))
	_fly_to(_carpet_goal, delta)
	if Vector2(global_position.x - _carpet_goal.x, global_position.z - _carpet_goal.z).length() < 0.3:
		var got: float = hall.sweep_carpet(_carpet_goal, SWEEP_RADIUS, CAPACITY - carried)
		_carpet_acc += got
		var whole := int(floor(_carpet_acc + 0.0001))
		_carpet_acc -= whole
		carried = mini(carried + whole, CAPACITY)
		_carpet_goal = Vector3.INF
	return true


func _deliver(delta: float) -> void:
	var trash := _nearest_trash()
	if trash == null:
		return
	var goal := trash.global_position + Vector3.UP * 1.8
	_fly_to(goal, delta)
	if global_position.distance_to(goal) < PICK_DISTANCE:
		trash.deposit(carried)
		carried = 0


func _fly_to(goal: Vector3, delta: float) -> void:
	var flat := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	# Auf Reiseflughöhe fliegen, erst über dem Ziel absinken.
	var height := goal.y if flat.length() < 1.5 else maxf(goal.y, CRUISE_HEIGHT)
	var target := Vector3(goal.x, height, goal.z)
	global_position = global_position.move_toward(target, SPEED * delta)
	if flat.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), delta * 8.0)


## Der Saal, zu dem die Drohne gehört (sie hängt unter Hall/Drones).
func _hall() -> _Hall:
	var p := get_parent()
	return p.get_parent() as _Hall if p else null


## Nächstes Popcorn, das noch keine andere Drohne anfliegt.
func _find_popcorn() -> _Popcorn:
	var taken := {}
	var hall := _hall()
	if hall == null:
		return null
	for d in hall.drones_root.get_children():
		if d != self and d._target:
			taken[d._target] = true
	var best: _Popcorn = null
	var best_dist := INF
	for p in hall.popcorn_root.get_children():
		if p.collected or taken.has(p):
			continue
		var dist := global_position.distance_squared_to(p.global_position)
		if dist < best_dist:
			best_dist = dist
			best = p
	return best


func _nearest_trash() -> _TrashCan:
	var best: _TrashCan = null
	var best_dist := INF
	var hall := _hall()
	for t in get_tree().get_nodes_in_group("trash_can"):
		if hall and not hall.is_ancestor_of(t):
			continue
		var dist := global_position.distance_squared_to(t.global_position)
		if dist < best_dist:
			best_dist = dist
			best = t
	return best
