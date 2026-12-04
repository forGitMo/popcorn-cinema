class_name ShiftDoor
extends StaticBody3D
## Tür vom Mitarbeiterraum in den nächsten Saal. E startet die Schicht für alle.


func _ready() -> void:
	add_to_group("interactable")
	set_meta("reach_bonus", 0.5)
	collision_layer = Layers.WORLD
	collision_mask = 0
	Toon.box(self, Vector3(2.0, 2.8, 0.2), Color(0.95, 0.75, 0.2), Vector3(0, 1.4, 0))
	Toon.box(self, Vector3(1.6, 2.5, 0.22), Color(0.55, 0.3, 0.15), Vector3(0, 1.25, 0))
	Toon.sphere(self, 0.07, Color(1.0, 0.85, 0.3), Vector3(0.6, 1.2, -0.15))
	# Lampe über der Tür.
	Toon.box(self, Vector3(1.2, 0.2, 0.15), Color(0.3, 1.0, 0.4), Vector3(0, 2.95, 0)).material_override = Toon.mat(Color(0.3, 1.0, 0.4), 1.5)

	var title := Label3D.new()
	title.text = "ZUM SAAL"
	title.font_size = 80
	title.outline_size = 18
	title.modulate = Color(0.4, 1.0, 0.5)
	title.position = Vector3(0, 3.3, -0.12)
	title.rotation.y = PI
	add_child(title)
	var next := Label3D.new()
	var h: Dictionary = Locations.HALLS[GameState.levels.hall]
	next.text = "Nächste Schicht:\n%s\n%d Popcorn · %d $ pro Stück" % [Locations.hall_title(GameState.levels.hall), h.popcorn, h.value]
	next.font_size = 36
	next.outline_size = 10
	next.position = Vector3(-2.6, 1.9, -0.12)
	next.rotation.y = PI
	add_child(next)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.8, 0.3)
	shape.shape = box
	shape.position.y = 1.4
	add_child(shape)
