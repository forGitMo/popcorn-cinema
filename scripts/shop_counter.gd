extends StaticBody3D
## Büro mit Schreibtisch und Kasse: E öffnet den Upgrade-Shop.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Layers := preload("res://scripts/layers.gd")
const _Toon := preload("res://scripts/toon.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")

var lines: Array = _Upgrades.LINE_ORDER
var shop_title := "Büro: Upgrades"


func _ready() -> void:
	add_to_group("interactable")
	set_meta("reach_bonus", 0.5)
	collision_layer = _Layers.WORLD
	collision_mask = 0
	# Schreibtisch mit Kasse, Ordnern und Lampe (Blick nach +z).
	_Toon.box(self, Vector3(1.9, 0.08, 0.8), Color(0.55, 0.38, 0.22), Vector3(0, 0.78, 0))
	_Toon.box(self, Vector3(1.9, 0.74, 0.06), Color(0.45, 0.3, 0.18), Vector3(0, 0.37, 0.35))
	for x in [-0.9, 0.9]:
		_Toon.box(self, Vector3(0.08, 0.76, 0.8), Color(0.45, 0.3, 0.18), Vector3(x, 0.38, 0))
	var till := _Toon.box(self, Vector3(0.45, 0.25, 0.35), Color(0.2, 0.55, 0.85), Vector3(-0.4, 0.95, 0.05))
	_Toon.box(till, Vector3(0.36, 0.12, 0.02), Color(0.3, 1.0, 0.5), Vector3(0, 0.1, 0.18)).material_override = _Toon.mat(Color(0.3, 1.0, 0.5), 1.5)
	for i in 3:
		_Toon.box(self, Vector3(0.08, 0.3, 0.25), [Color(0.9, 0.3, 0.3), Color(0.3, 0.7, 0.4), Color(0.95, 0.8, 0.2)][i], Vector3(0.45 + i * 0.1, 0.97, -0.2))
	_Toon.box(self, Vector3(0.05, 0.4, 0.05), Color(0.2, 0.2, 0.2), Vector3(0.8, 1.02, -0.2))
	_Toon.sphere(self, 0.1, Color(1.0, 0.9, 0.5), Vector3(0.75, 1.22, -0.15)).material_override = _Toon.mat(Color(1.0, 0.9, 0.5), 2.0)
	# Bürostuhl dahinter.
	_Toon.box(self, Vector3(0.5, 0.08, 0.5), Color(0.2, 0.2, 0.25), Vector3(0, 0.5, -0.75))
	_Toon.box(self, Vector3(0.5, 0.6, 0.08), Color(0.2, 0.2, 0.25), Vector3(0, 0.85, -1.0))

	var sign_label := Label3D.new()
	sign_label.text = "BÜRO\nUpgrades"
	sign_label.font_size = 64
	sign_label.outline_size = 14
	sign_label.modulate = Color(1.0, 0.85, 0.3)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.position = Vector3(0, 2.1, 0)
	add_child(sign_label)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.0, 1.7)
	shape.shape = box
	shape.position = Vector3(0, 0.5, -0.4)
	add_child(shape)
