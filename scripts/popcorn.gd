class_name Popcorn
extends RigidBody3D
## Ein einzelnes Popcorn. Liegt auf dem Boden, kann aufgehoben und geworfen werden.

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


## Fliegt kurz zum Ziel (Hand oder Mülleimer) und verschwindet.
func collect(target: Node3D) -> void:
	if collected:
		return
	collected = true
	remove_from_group("popcorn")
	freeze = true
	collision_layer = 0
	collision_mask = 0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "global_position", target.global_position, 0.12)
	tween.tween_property(self, "scale", Vector3.ONE * 0.2, 0.12)
	tween.chain().tween_callback(queue_free)
