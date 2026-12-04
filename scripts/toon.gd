class_name Toon
## Kleine Helfer für den cartoonigen Platzhalter-Look (einfache Formen, kräftige Farben).

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Layers := preload("res://scripts/layers.gd")


static func mat(color: Color, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


static func mesh(parent: Node3D, m: Mesh, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(parent, b, color, pos)


static func sphere(parent: Node3D, radius: float, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 16
	s.rings = 8
	return mesh(parent, s, color, pos)


## Statischer Block mit Kollision (Wände, Boden, Sitze …).
static func solid_box(parent: Node3D, size: Vector3, color: Color, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = _Layers.WORLD
	body.collision_mask = 0
	body.position = pos
	parent.add_child(body)
	box(body, size, color)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	return body
