class_name Popcorn
extends RigidBody3D
## Ein einzelnes Popcorn. Liegt auf dem Boden, kann aufgehoben und geworfen werden.
## Physik läuft nur auf dem Host; Clients bekommen die Position synchronisiert
## (nur wenn sie sich ändert, liegendes Popcorn kostet also keine Bandbreite).

const RADIUS := 0.11

static var _shared_mesh: SphereMesh
static var _shared_mats: Array[StandardMaterial3D] = []

## Wird gesetzt, sobald es eingesammelt wurde, damit es nicht doppelt zählt.
var collected := false


func _ready() -> void:
	add_to_group("popcorn")
	collision_layer = Layers.POPCORN
	collision_mask = Layers.WORLD | Layers.POPCORN
	mass = 0.05
	continuous_cd = true
	angular_damp = 2.0
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.35
	phys.friction = 0.8
	physics_material_override = phys

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	shape.shape = sphere
	add_child(shape)
	_build_visual()
	_build_sync()
	if not multiplayer.is_server():
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true


func _build_sync() -> void:
	var config := SceneReplicationConfig.new()
	config.add_property(NodePath(".:position"))
	config.property_set_spawn(NodePath(".:position"), true)
	config.property_set_replication_mode(NodePath(".:position"), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_interval = 0.05
	sync.delta_interval = 0.05
	sync.replication_config = config
	add_child(sync)


## Ein paar Kugeln zu einem knubbeligen Popcorn zusammengesetzt.
func _build_visual() -> void:
	if _shared_mesh == null:
		_shared_mesh = SphereMesh.new()
		_shared_mesh.radius = 0.075
		_shared_mesh.height = 0.15
		_shared_mesh.radial_segments = 8
		_shared_mesh.rings = 4
		for c in [Color(1.0, 0.98, 0.88), Color(1.0, 0.93, 0.7), Color(1.0, 0.85, 0.45)]:
			_shared_mats.append(Toon.mat(c))
	var offsets := [Vector3(0, 0, 0), Vector3(0.065, 0.03, 0.0), Vector3(-0.045, 0.045, 0.045), Vector3(0.0, -0.015, -0.065)]
	for i in offsets.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _shared_mesh
		mi.material_override = _shared_mats[randi() % _shared_mats.size()]
		mi.position = offsets[i]
		mi.scale = Vector3.ONE * randf_range(0.8, 1.15)
		add_child(mi)
	rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)


## Nur auf dem Host: Popcorn wird eingesammelt. Alle sehen es zum Ziel fliegen.
func collect(target: Node3D) -> void:
	if collected:
		return
	collected = true
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_play_collect.rpc(get_path_to(target))
	_animate_to(target, true)


@rpc("authority", "call_remote", "reliable")
func _play_collect(target_path: NodePath) -> void:
	var target := get_node_or_null(target_path) as Node3D
	if target and not collected:
		collected = true
		_animate_to(target, false)


func _animate_to(target: Node3D, free_after: bool) -> void:
	remove_from_group("popcorn")
	freeze = true
	collision_layer = 0
	collision_mask = 0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "global_position", target.global_position, 0.12)
	tween.tween_property(self, "scale", Vector3.ONE * 0.2, 0.12)
	if free_after:
		tween.chain().tween_callback(queue_free)
	else:
		tween.chain().tween_callback(hide)
