class_name Appearance
## Kosmetische Optionen für die Spielfigur. Ein Aussehen ist ein Dictionary mit
## einem Index pro Option, z. B. {"body": 2, "hat": 0, "hat_color": 1, "eyes": 3, "extra": 1}.

const _Toon := preload("res://scripts/toon.gd")

const COLORS := [
	Color(0.3, 0.6, 1.0), Color(0.35, 0.85, 0.4), Color(0.7, 0.45, 1.0), Color(1.0, 0.8, 0.2),
	Color(1.0, 0.45, 0.7), Color(0.3, 0.9, 0.9), Color(1.0, 0.55, 0.2), Color(0.95, 0.95, 0.95),
	Color(0.25, 0.25, 0.3), Color(0.85, 0.15, 0.2),
]
const COLOR_NAMES := ["Blau", "Grün", "Lila", "Gelb", "Pink", "Türkis", "Orange", "Weiß", "Schwarz", "Rot"]

const OPTIONS := {
	"body": COLOR_NAMES,
	"hat": ["Kinomütze", "Zylinder", "Partyhut", "Krone", "Cowboyhut", "Kein Hut"],
	"hat_color": COLOR_NAMES,
	"eyes": ["Normal", "Kulleraugen", "Müde", "Sonnenbrille", "Zwinkern"],
	"extra": ["Nichts", "Fliege", "Schnurrbart", "Schal", "Namensschild"],
}
const LABELS := {"body": "Farbe", "hat": "Hut", "hat_color": "Hutfarbe", "eyes": "Augen", "extra": "Extra"}
const ORDER := ["body", "hat", "hat_color", "eyes", "extra"]


static func default_for(color_index: int) -> Dictionary:
	return {"body": color_index % COLORS.size(), "hat": 0, "hat_color": 9, "eyes": 0, "extra": 0}


static func random() -> Dictionary:
	var a := {}
	for key in ORDER:
		a[key] = randi() % OPTIONS[key].size()
	return a


## Ungültige oder fehlende Werte reparieren (Daten können aus dem Netz oder einer Datei kommen).
static func sanitize(data, color_index := 0) -> Dictionary:
	var a := default_for(color_index)
	if data is Dictionary:
		for key in ORDER:
			if data.has(key):
				a[key] = clampi(int(data[key]), 0, OPTIONS[key].size() - 1)
	return a


## Baut die Figur unter `parent` (Füße bei y = 0, Blick nach -Z).
static func build(parent: Node3D, a: Dictionary) -> void:
	var body_color: Color = COLORS[a.body]
	var hat_color: Color = COLORS[a.hat_color]
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	_Toon.mesh(parent, capsule, body_color, Vector3(0, 0.8, 0))
	_build_eyes(parent, a.eyes)
	_build_hat(parent, a.hat, hat_color)
	_build_extra(parent, a.extra, hat_color)


static func _build_eyes(parent: Node3D, style: int) -> void:
	for side in [-1, 1]:
		var pos := Vector3(0.15 * side, 1.3, -0.32)
		match style:
			1: # Kulleraugen
				_Toon.sphere(parent, 0.16, Color.WHITE, pos)
				_Toon.sphere(parent, 0.08, Color.BLACK, pos + Vector3(0, -0.02, -0.13))
			2: # Müde: halb geschlossene Lider
				_Toon.sphere(parent, 0.12, Color.WHITE, pos)
				_Toon.sphere(parent, 0.06, Color.BLACK, pos + Vector3(0, -0.03, -0.11))
				var lid := _Toon.sphere(parent, 0.125, Color(0.3, 0.3, 0.35), pos + Vector3(0, 0.03, 0))
				lid.scale = Vector3(1, 0.55, 1)
			3: # Sonnenbrille
				_Toon.box(parent, Vector3(0.2, 0.12, 0.05), Color(0.05, 0.05, 0.08), pos + Vector3(0, 0, -0.08))
			4: # Zwinkern: links zu
				if side < 0:
					_Toon.box(parent, Vector3(0.16, 0.03, 0.05), Color.BLACK, pos + Vector3(0, 0, -0.08))
				else:
					_Toon.sphere(parent, 0.12, Color.WHITE, pos)
					_Toon.sphere(parent, 0.06, Color.BLACK, pos + Vector3(0, 0, -0.11))
			_:
				_Toon.sphere(parent, 0.12, Color.WHITE, pos)
				_Toon.sphere(parent, 0.06, Color.BLACK, pos + Vector3(0, 0, -0.11))
	if style == 3:
		_Toon.box(parent, Vector3(0.12, 0.03, 0.04), Color(0.05, 0.05, 0.08), Vector3(0, 1.32, -0.4))


static func _build_hat(parent: Node3D, style: int, color: Color) -> void:
	match style:
		0: # Kinomütze mit Schirm
			var cap := CylinderMesh.new()
			cap.top_radius = 0.3
			cap.bottom_radius = 0.36
			cap.height = 0.2
			_Toon.mesh(parent, cap, color, Vector3(0, 1.62, 0))
			_Toon.box(parent, Vector3(0.5, 0.04, 0.25), color, Vector3(0, 1.54, -0.4))
		1: # Zylinder
			var top := CylinderMesh.new()
			top.top_radius = 0.26
			top.bottom_radius = 0.26
			top.height = 0.5
			_Toon.mesh(parent, top, color, Vector3(0, 1.85, 0))
			var brim := CylinderMesh.new()
			brim.top_radius = 0.42
			brim.bottom_radius = 0.42
			brim.height = 0.04
			_Toon.mesh(parent, brim, color, Vector3(0, 1.6, 0))
		2: # Partyhut mit Bommel
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.25
			cone.height = 0.55
			_Toon.mesh(parent, cone, color, Vector3(0, 1.85, 0))
			_Toon.sphere(parent, 0.07, Color.WHITE, Vector3(0, 2.14, 0))
		3: # Krone
			var ring := CylinderMesh.new()
			ring.top_radius = 0.3
			ring.bottom_radius = 0.28
			ring.height = 0.18
			_Toon.mesh(parent, ring, Color(1.0, 0.82, 0.15), Vector3(0, 1.66, 0))
			for i in 5:
				var a := TAU * i / 5.0
				var spike := _Toon.box(parent, Vector3(0.08, 0.16, 0.08), Color(1.0, 0.82, 0.15), Vector3(cos(a) * 0.26, 1.82, sin(a) * 0.26))
				spike.rotation.y = -a
				_Toon.sphere(parent, 0.035, color, Vector3(cos(a) * 0.26, 1.92, sin(a) * 0.26))
		4: # Cowboyhut
			var crown := CylinderMesh.new()
			crown.top_radius = 0.24
			crown.bottom_radius = 0.3
			crown.height = 0.28
			_Toon.mesh(parent, crown, color, Vector3(0, 1.75, 0))
			var brim := CylinderMesh.new()
			brim.top_radius = 0.6
			brim.bottom_radius = 0.6
			brim.height = 0.04
			var b := _Toon.mesh(parent, brim, color.darkened(0.15), Vector3(0, 1.62, 0))
			b.scale = Vector3(1, 1, 0.8)


static func _build_extra(parent: Node3D, style: int, color: Color) -> void:
	match style:
		1: # Fliege
			for side in [-1, 1]:
				var wing := _Toon.box(parent, Vector3(0.14, 0.12, 0.05), color, Vector3(0.08 * side, 0.98, -0.4))
				wing.rotation.z = 0.3 * side
			_Toon.sphere(parent, 0.04, color.darkened(0.3), Vector3(0, 0.98, -0.42))
		2: # Schnurrbart
			for side in [-1, 1]:
				var half := _Toon.sphere(parent, 0.08, Color(0.25, 0.15, 0.08), Vector3(0.08 * side, 1.12, -0.38))
				half.scale = Vector3(1.4, 0.5, 0.6)
		3: # Schal
			var scarf := TorusMesh.new()
			scarf.inner_radius = 0.32
			scarf.outer_radius = 0.45
			_Toon.mesh(parent, scarf, color, Vector3(0, 1.02, 0))
			_Toon.box(parent, Vector3(0.14, 0.4, 0.06), color, Vector3(0.18, 0.8, -0.4))
		4: # Namensschild
			_Toon.box(parent, Vector3(0.22, 0.1, 0.03), Color.WHITE, Vector3(-0.17, 0.95, -0.39))
			_Toon.box(parent, Vector3(0.18, 0.02, 0.031), color, Vector3(-0.17, 0.95, -0.395))
