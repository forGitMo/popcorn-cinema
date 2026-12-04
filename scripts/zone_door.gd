class_name ZoneDoor
extends StaticBody3D
## Tür zu einem anderen Ort der Open World (Foyer, Mitarbeiterraum, ein Saal).
## E bringt einen hin. Vorderseite (Schilder) zeigt nach -Z.
## Türen zu Sälen zeigen, wie viel dort noch liegt.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Layers := preload("res://scripts/layers.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Toon := preload("res://scripts/toon.gd")

## Wohin die Tür führt (Locations.STAFF, Locations.LOBBY oder ein Saal-Index).
var target_zone := _Locations.LOBBY
## Wo die Tür steht (für die Ankunft auf der anderen Seite).
var home_zone := _Locations.LOBBY
var title := ""
var accent := Color(0.4, 1.0, 0.5)
var _info: Label3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("zone_door")
	set_meta("reach_bonus", 0.5)
	collision_layer = _Layers.WORLD
	collision_mask = 0
	_Toon.box(self, Vector3(2.0, 2.8, 0.2), Color(0.95, 0.75, 0.2), Vector3(0, 1.4, 0))
	_Toon.box(self, Vector3(1.6, 2.5, 0.22), Color(0.55, 0.3, 0.15), Vector3(0, 1.25, 0))
	_Toon.sphere(self, 0.07, Color(1.0, 0.85, 0.3), Vector3(0.6, 1.2, -0.15))
	_Toon.box(self, Vector3(1.2, 0.2, 0.15), accent, Vector3(0, 2.95, 0)).material_override = _Toon.mat(accent, 1.5)

	var label := Label3D.new()
	label.text = title if title != "" else _Locations.zone_name(target_zone).to_upper()
	label.font_size = 64
	label.outline_size = 16
	label.modulate = accent
	label.width = 900.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = Vector3(0, 3.45, -0.12)
	label.rotation.y = PI
	add_child(label)
	_info = Label3D.new()
	_info.font_size = 34
	_info.outline_size = 10
	_info.position = Vector3(0, 1.95, -0.14)
	_info.rotation.y = PI
	add_child(_info)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.8, 0.3)
	shape.shape = box
	shape.position.y = 1.4
	add_child(shape)
	GameState.hall_progress_changed.connect(_refresh)
	_refresh()


## Wo man ankommt, wenn man durch diese Tür zurückkommt (vor der Tür).
func arrival_point() -> Vector3:
	return global_position - global_basis.z * 1.8 + Vector3.UP * 0.1


func hint() -> String:
	return "E: %s" % _Locations.zone_name(target_zone)


func _refresh() -> void:
	if not is_inside_tree() or target_zone < 0:
		_info.text = ""
		return
	var h: Dictionary = _Locations.HALLS[target_zone]
	var status := ""
	if GameState.is_hall_clean(target_zone):
		status = "SAUBER ✓"
	elif GameState.hall_remaining(target_zone) >= 0:
		status = "Noch %d Popcorn" % GameState.hall_remaining(target_zone)
	else:
		status = "%d Popcorn" % int(h.popcorn * 1.5)
	_info.text = "%d $ pro Stück\n%s" % [h.value, status]
	_info.modulate = Color(0.5, 1.0, 0.6) if GameState.is_hall_clean(target_zone) else Color.WHITE
