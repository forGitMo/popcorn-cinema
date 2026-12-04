class_name Popcorn
extends RigidBody3D
## Ein einzelnes Popcorn. Liegt auf dem Boden, kann aufgehoben und geworfen werden.
## Physik läuft nur auf dem Host; Clients bekommen die Position synchronisiert
## (nur wenn sie sich ändert, liegendes Popcorn kostet also keine Bandbreite).

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Layers := preload("res://scripts/layers.gd")

const RADIUS := 0.14
## Optische Größe der Popcorn-Form (cartoonig groß).
const VISUAL_SCALE := 1.35

## Drei vorgefertigte Formen (je ein einziges Mesh), damit auch 1500 Popcorn flüssig laufen.
static var _shared_meshes: Array[ArrayMesh] = []

## Wird gesetzt, sobald es eingesammelt wurde, damit es nicht doppelt zählt.
var collected := false
## Liegt zu Beginn still im Saal: keine Physik, bis es aufgehoben und geworfen wird.
var resting := false


func _ready() -> void:
	add_to_group("popcorn")
	collision_layer = _Layers.POPCORN
	collision_mask = _Layers.WORLD | _Layers.POPCORN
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
	elif resting:
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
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


## Ein paar Kugeln zu einem knubbeligen Popcorn zusammengesetzt (ein Mesh pro Variante).
func _build_visual() -> void:
	if _shared_meshes.is_empty():
		for variant in 3:
			_shared_meshes.append(_make_mesh(variant))
	var mi := MeshInstance3D.new()
	mi.mesh = _shared_meshes[randi() % _shared_meshes.size()]
	mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	mi.scale = Vector3.ONE * VISUAL_SCALE * randf_range(0.85, 1.15)
	# Weit entferntes Popcorn nicht zeichnen (spart in großen Sälen viel Leistung).
	mi.visibility_range_end = 45.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func _make_mesh(variant: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs := [
		[Vector3(0, 0, 0), 0.075], [Vector3(0.065, 0.03, 0.0), 0.06],
		[Vector3(-0.045, 0.045, 0.045), 0.065], [Vector3(0.0, -0.015, -0.065), 0.055],
		[Vector3(-0.02, 0.07, -0.03), 0.045],
	]
	var palette := [Color(1.0, 0.98, 0.88), Color(1.0, 0.93, 0.7), Color(1.0, 0.85, 0.45)]
	for i in blobs.size():
		var sphere := SphereMesh.new()
		sphere.radius = blobs[i][1]
		sphere.height = blobs[i][1] * 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		var arrays := sphere.get_mesh_arrays()
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var color: Color = palette[(i + variant) % palette.size()]
		for idx in indices:
			st.set_color(color)
			st.set_normal(normals[idx])
			st.add_vertex(verts[idx] + blobs[i][0])
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mesh.surface_set_material(0, mat)
	return mesh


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
