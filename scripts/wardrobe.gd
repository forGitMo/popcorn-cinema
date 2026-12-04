class_name Wardrobe
extends StaticBody3D
## Garderobe im Mitarbeiterraum: Spiegel mit Kleiderstange. E öffnet den Charakter-Editor.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Layers := preload("res://scripts/layers.gd")
const _Toon := preload("res://scripts/toon.gd")


func _ready() -> void:
	add_to_group("interactable")
	set_meta("reach_bonus", 0.4)
	collision_layer = _Layers.WORLD
	collision_mask = 0
	# Kleiderstange mit drei Mützen und Hüten.
	_Toon.box(self, Vector3(1.8, 0.06, 0.06), Color(0.7, 0.7, 0.75), Vector3(0, 1.9, 0))
	for x in [-0.8, 0.8]:
		_Toon.box(self, Vector3(0.06, 1.9, 0.06), Color(0.7, 0.7, 0.75), Vector3(x, 0.95, 0))
	var hat_colors := [Color(0.85, 0.15, 0.2), Color(0.3, 0.6, 1.0), Color(1.0, 0.8, 0.2)]
	for i in 3:
		var hat := CylinderMesh.new()
		hat.top_radius = 0.18
		hat.bottom_radius = 0.22
		hat.height = 0.16
		_Toon.mesh(self, hat, hat_colors[i], Vector3(-0.5 + i * 0.5, 1.75, 0))
	# Großer Spiegel daneben.
	_Toon.box(self, Vector3(1.0, 2.0, 0.08), Color(0.55, 0.35, 0.2), Vector3(1.6, 1.1, 0))
	_Toon.box(self, Vector3(0.85, 1.8, 0.02), Color(0.75, 0.9, 1.0), Vector3(1.6, 1.1, -0.05)).material_override = _Toon.mat(Color(0.75, 0.9, 1.0), 0.35)

	var sign_label := Label3D.new()
	sign_label.text = "GARDEROBE"
	sign_label.font_size = 72
	sign_label.outline_size = 16
	sign_label.modulate = Color(0.6, 0.9, 1.0)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.position = Vector3(0.4, 2.6, 0)
	add_child(sign_label)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 2.0, 0.4)
	shape.shape = box
	shape.position = Vector3(0.4, 1.0, 0)
	add_child(shape)
