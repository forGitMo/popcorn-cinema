class_name StaffRoom
extends Node3D
## Mitarbeiterraum: Hier startet jedes Spiel. Garderobe (Charakter anpassen), Shop
## und die Tür ins Foyer, von wo aus man in alle Säle kommt.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Locations := preload("res://scripts/locations.gd")
const _ShopKiosk := preload("res://scripts/shop_kiosk.gd")
const _Toon := preload("res://scripts/toon.gd")
const _Wardrobe := preload("res://scripts/wardrobe.gd")
const _ZoneDoor := preload("res://scripts/zone_door.gd")

const WIDTH := 14.0
const DEPTH := 12.0
const HEIGHT := 3.6
const LOCKER_COLORS := [Color(0.3, 0.6, 1.0), Color(0.85, 0.15, 0.2), Color(0.35, 0.85, 0.4), Color(1.0, 0.8, 0.2), Color(0.7, 0.45, 1.0)]


func _ready() -> void:
	add_to_group("staff_room")
	_build_room()
	_build_furniture()
	_build_stations()
	_build_lights()


## Mitte des Raums (Welt-Koordinaten).
func player_spawn_point() -> Vector3:
	return to_global(Vector3(0, 0.1, 2.5))


## Ankunft (Welt-Koordinaten): beim Spielstart in der Mitte, sonst vor der Tür.
func arrival_point(from_zone: int) -> Vector3:
	if from_zone == _Locations.LOBBY:
		return $Door.arrival_point()
	return player_spawn_point()


func _build_room() -> void:
	var hw := WIDTH / 2.0
	var hd := DEPTH / 2.0
	# Fliesenboden im Schachbrettmuster.
	_Toon.solid_box(self, Vector3(WIDTH, 0.2, DEPTH), Color(0.75, 0.72, 0.68), Vector3(0, -0.1, 0))
	for ix in int(WIDTH):
		for iz in int(DEPTH):
			if (ix + iz) % 2 == 0:
				_Toon.box(self, Vector3(1.0, 0.01, 1.0), Color(0.55, 0.5, 0.48), Vector3(-hw + ix + 0.5, 0.005, -hd + iz + 0.5))
	var wall := Color(0.55, 0.7, 0.65)
	var y := HEIGHT / 2.0
	_Toon.solid_box(self, Vector3(WIDTH, HEIGHT, 0.3), wall, Vector3(0, y, -hd))
	_Toon.solid_box(self, Vector3(WIDTH, HEIGHT, 0.3), wall, Vector3(0, y, hd))
	_Toon.solid_box(self, Vector3(0.3, HEIGHT, DEPTH), wall, Vector3(-hw, y, 0))
	_Toon.solid_box(self, Vector3(0.3, HEIGHT, DEPTH), wall, Vector3(hw, y, 0))
	_Toon.box(self, Vector3(WIDTH, 0.2, DEPTH), Color(0.9, 0.9, 0.85), Vector3(0, HEIGHT + 0.1, 0))
	# Streifen an der Wand.
	for z in [-hd + 0.16, hd - 0.16]:
		_Toon.box(self, Vector3(WIDTH, 0.15, 0.02), Color(0.95, 0.75, 0.2), Vector3(0, 1.1, z))

	var title := Label3D.new()
	title.text = "MITARBEITERRAUM"
	title.font_size = 72
	title.outline_size = 16
	title.modulate = Color(1.0, 0.85, 0.2)
	title.position = Vector3(0, 2.9, hd - 0.17)
	title.rotation.y = PI
	add_child(title)


func _build_furniture() -> void:
	var hw := WIDTH / 2.0
	var hd := DEPTH / 2.0
	# Spinde an der Rückwand.
	for i in 8:
		var x := -3.5 + i * 1.0
		var locker := _Toon.solid_box(self, Vector3(0.9, 2.1, 0.6), LOCKER_COLORS[i % LOCKER_COLORS.size()], Vector3(x, 1.05, hd - 0.5))
		_Toon.box(locker, Vector3(0.5, 0.05, 0.02), Color(0.15, 0.15, 0.2), Vector3(0, 0.7, -0.31))
		_Toon.box(locker, Vector3(0.5, 0.05, 0.02), Color(0.15, 0.15, 0.2), Vector3(0, 0.6, -0.31))
		_Toon.sphere(locker, 0.04, Color(0.85, 0.85, 0.9), Vector3(0.3, 0.0, -0.32))
	# Bank vor den Spinden.
	_Toon.solid_box(self, Vector3(5.0, 0.12, 0.5), Color(0.6, 0.4, 0.2), Vector3(0, 0.45, hd - 1.6))
	for x in [-2.2, 2.2]:
		_Toon.box(self, Vector3(0.1, 0.4, 0.4), Color(0.3, 0.3, 0.35), Vector3(x, 0.2, hd - 1.6))
	# Pausentisch mit Kaffee und Popcorn.
	var table := _Toon.solid_box(self, Vector3(2.0, 0.08, 1.2), Color(0.9, 0.9, 0.92), Vector3(-3.2, 0.8, -1.5))
	for dx in [-0.9, 0.9]:
		for dz in [-0.5, 0.5]:
			_Toon.box(table, Vector3(0.06, 0.8, 0.06), Color(0.3, 0.3, 0.35), Vector3(dx, -0.4, dz))
	_Toon.box(table, Vector3(0.12, 0.16, 0.12), Color(0.95, 0.95, 0.95), Vector3(-0.5, 0.12, 0.2))
	_Toon.box(table, Vector3(0.3, 0.3, 0.2), Color(0.85, 0.15, 0.2), Vector3(0.4, 0.19, -0.1))
	_Toon.sphere(table, 0.14, Color(1.0, 0.92, 0.6), Vector3(0.4, 0.36, -0.1))
	# Pinnwand mit Dienstplan.
	_Toon.box(self, Vector3(2.4, 1.4, 0.05), Color(0.7, 0.5, 0.3), Vector3(hw - 0.2, 1.8, 3.6)).rotation.y = PI / 2.0
	var plan := Label3D.new()
	plan.text = "DIENSTPLAN\nAlle Säle putzen!\nSauber: %d / %d" % [GameState.halls_clean.size(), _Locations.HALLS.size()]
	plan.font_size = 28
	plan.modulate = Color(0.1, 0.1, 0.1)
	plan.position = Vector3(hw - 0.24, 1.8, 3.6)
	plan.rotation.y = -PI / 2.0
	add_child(plan)
	# Pflanze in der Ecke.
	_Toon.box(self, Vector3(0.5, 0.5, 0.5), Color(0.6, 0.35, 0.2), Vector3(-hw + 0.6, 0.25, -hd + 0.6))
	_Toon.sphere(self, 0.5, Color(0.2, 0.65, 0.3), Vector3(-hw + 0.6, 0.95, -hd + 0.6))


func _build_stations() -> void:
	var hw := WIDTH / 2.0
	var hd := DEPTH / 2.0
	var door := _ZoneDoor.new()
	door.name = "Door"
	door.home_zone = _Locations.STAFF
	door.target_zone = _Locations.LOBBY
	door.title = "ZUM FOYER"
	door.position = Vector3(0, 0, -hd + 0.2)
	door.rotation.y = PI
	add_child(door)
	var wardrobe := _Wardrobe.new()
	wardrobe.name = "Wardrobe"
	wardrobe.position = Vector3(hw - 0.4, 0, -1.0)
	wardrobe.rotation.y = PI / 2.0
	add_child(wardrobe)
	var shop := _ShopKiosk.new()
	shop.name = "Shop"
	shop.position = Vector3(-hw + 1.0, 0, 2.2)
	shop.rotation.y = -PI / 2.0
	add_child(shop)


func _build_lights() -> void:
	for x in [-4.0, 0.0, 4.0]:
		for z in [-3.0, 3.0]:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.97, 0.9)
			light.light_energy = 1.1
			light.omni_range = 7.0
			light.position = Vector3(x, HEIGHT - 0.4, z)
			add_child(light)
			_Toon.box(self, Vector3(1.2, 0.05, 0.3), Color(1, 1, 0.95), Vector3(x, HEIGHT - 0.03, z)).material_override = _Toon.mat(Color(1, 1, 0.95), 2.0)
