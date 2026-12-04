class_name ShopKiosk
extends StaticBody3D
## Popcorn-Theke, an der man mit E den Upgrade-Shop öffnet. Im Keller steht eine
## zweite als Fabrik-Pult (andere Upgrade-Linien).

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Layers := preload("res://scripts/layers.gd")
const _Toon := preload("res://scripts/toon.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")

## Upgrade-Linien, die dieser Shop zeigt, Titel im Shop und Schild über der Theke.
var lines: Array = _Upgrades.LINE_ORDER
var shop_title := "Kino-Shop"
var sign_text := "SHOP"


func _ready() -> void:
	add_to_group("shop")
	add_to_group("interactable")
	set_meta("reach_bonus", 0.6)
	collision_layer = _Layers.WORLD
	collision_mask = 0

	var counter := Vector3(2.4, 1.0, 0.9)
	_Toon.box(self, counter, Color(0.95, 0.75, 0.2), Vector3(0, counter.y / 2.0, 0))
	_Toon.box(self, Vector3(2.5, 0.08, 1.0), Color(0.85, 0.15, 0.2), Vector3(0, counter.y + 0.04, 0))
	# Popcornmaschine auf der Theke.
	_Toon.box(self, Vector3(0.7, 0.8, 0.6), Color(0.9, 0.2, 0.2), Vector3(-0.6, counter.y + 0.48, 0))
	_Toon.box(self, Vector3(0.6, 0.5, 0.62), Color(0.85, 0.95, 1.0), Vector3(-0.6, counter.y + 0.55, 0))
	_Toon.sphere(self, 0.18, Color(1.0, 0.92, 0.6), Vector3(-0.6, counter.y + 0.45, 0))

	var sign_label := Label3D.new()
	sign_label.text = sign_text
	sign_label.font_size = 96
	sign_label.outline_size = 20
	sign_label.modulate = Color(1.0, 0.85, 0.2)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.position = Vector3(0, 2.6, 0)
	add_child(sign_label)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = counter
	shape.shape = box
	shape.position.y = counter.y / 2.0
	add_child(shape)
