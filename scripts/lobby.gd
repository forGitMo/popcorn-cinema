class_name Lobby
extends Node3D
## Foyer: das Herz der Open World. An der Nordwand führen neun Türen in die Säle
## der drei Kinos, man sucht sich selbst aus, wo man putzt. Gegenüber: Tür zum
## Mitarbeiterraum, Shop und die Treppe in den Keller.

const WIDTH := 50.0
const DEPTH := 18.0
const HEIGHT := 5.0
const DOOR_SPACING := 5.0


func _ready() -> void:
	add_to_group("lobby")
	_build_room()
	_build_doors()
	_build_decor()
	_build_lights()


func player_spawn_point() -> Vector3:
	return to_global(Vector3(0, 0.1, 2.0))


## Ankunft (Welt-Koordinaten): vor der Tür, durch die man kommt.
func arrival_point(from_zone: int) -> Vector3:
	for door in get_tree().get_nodes_in_group("zone_door"):
		if door.home_zone == Locations.LOBBY and door.target_zone == from_zone and is_ancestor_of(door):
			return door.arrival_point()
	return player_spawn_point()


func door_to(zone: int) -> ZoneDoor:
	for door in get_tree().get_nodes_in_group("zone_door"):
		if door.home_zone == Locations.LOBBY and door.target_zone == zone and is_ancestor_of(door):
			return door
	return null


func _build_room() -> void:
	var hw := WIDTH / 2.0
	var hd := DEPTH / 2.0
	# Teppich mit Kino-Muster.
	Toon.solid_box(self, Vector3(WIDTH, 0.2, DEPTH), Color(0.5, 0.1, 0.16), Vector3(0, -0.1, 0))
	Toon.box(self, Vector3(WIDTH - 4.0, 0.02, 3.0), Color(0.85, 0.65, 0.15), Vector3(0, 0.01, 1.0))
	var wall := Color(0.32, 0.16, 0.3)
	var y := HEIGHT / 2.0
	Toon.solid_box(self, Vector3(WIDTH, HEIGHT, 0.3), wall, Vector3(0, y, -hd))
	Toon.solid_box(self, Vector3(WIDTH, HEIGHT, 0.3), wall, Vector3(0, y, hd))
	Toon.solid_box(self, Vector3(0.3, HEIGHT, DEPTH), wall, Vector3(-hw, y, 0))
	Toon.solid_box(self, Vector3(0.3, HEIGHT, DEPTH), wall, Vector3(hw, y, 0))
	Toon.box(self, Vector3(WIDTH, 0.2, DEPTH), Color(0.2, 0.1, 0.2), Vector3(0, HEIGHT + 0.1, 0))
	var title := Label3D.new()
	title.text = "FOYER"
	title.font_size = 140
	title.outline_size = 28
	title.modulate = Color(1.0, 0.85, 0.2)
	title.position = Vector3(0, HEIGHT - 0.6, hd - 0.17)
	title.rotation.y = PI
	add_child(title)


func _build_doors() -> void:
	var hd := DEPTH / 2.0
	var count := Locations.HALLS.size()
	for i in count:
		var door := ZoneDoor.new()
		door.name = "HallDoor%d" % i
		door.home_zone = Locations.LOBBY
		door.target_zone = i
		door.title = Locations.HALLS[i].hall.to_upper()
		door.accent = Color(1.0, 0.85, 0.3)
		door.position = Vector3((i - (count - 1) / 2.0) * DOOR_SPACING, 0, -hd + 0.2)
		door.rotation.y = PI
		add_child(door)
	# Über jeder Dreiergruppe der Name des Kinos.
	for c in Locations.CINEMAS.size():
		var sign_label := Label3D.new()
		sign_label.text = Locations.CINEMAS[c].name.to_upper()
		sign_label.font_size = 90
		sign_label.outline_size = 20
		sign_label.modulate = [Color(1.0, 0.5, 0.6), Color(0.5, 0.8, 1.0), Color(1.0, 0.8, 0.3)][c]
		sign_label.position = Vector3((c - 1) * DOOR_SPACING * 3.0, HEIGHT - 0.55, -hd + 0.17)
		add_child(sign_label)

	var staff := ZoneDoor.new()
	staff.name = "StaffDoor"
	staff.home_zone = Locations.LOBBY
	staff.target_zone = Locations.STAFF
	staff.title = "MITARBEITER"
	staff.accent = Color(0.6, 0.9, 1.0)
	staff.position = Vector3(-WIDTH / 2.0 + 4.0, 0, hd - 0.2)
	add_child(staff)


func _build_decor() -> void:
	var hd := DEPTH / 2.0
	var shop := ShopKiosk.new()
	shop.name = "Shop"
	shop.position = Vector3(-6.0, 0, hd - 1.2)
	shop.rotation.y = PI
	add_child(shop)
	# Kellertreppe: die Fabrik kommt hier hinunter.
	var stairs := Node3D.new()
	stairs.position = Vector3(WIDTH / 2.0 - 5.0, 0, hd - 1.5)
	add_child(stairs)
	Toon.box(stairs, Vector3(3.0, 0.05, 2.4), Color(0.12, 0.1, 0.12), Vector3(0, 0.02, 0))
	for k in 4:
		Toon.box(stairs, Vector3(3.0, 0.05, 0.35), Color(0.35, 0.3, 0.3), Vector3(0, 0.03, -0.9 + k * 0.6))
	var cellar := Label3D.new()
	cellar.text = "KELLER\nPopcorn-Fabrik"
	cellar.font_size = 56
	cellar.outline_size = 14
	cellar.modulate = Color(0.7, 0.7, 0.75)
	cellar.position = Vector3(0, 2.6, 1.3)
	cellar.rotation.y = PI
	stairs.add_child(cellar)
	# Kinoplakate und Sitzbänke.
	var poster_colors := [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.95), Color(0.95, 0.75, 0.2), Color(0.5, 0.9, 0.5)]
	for k in 4:
		var x := 4.0 + k * 3.2
		Toon.box(self, Vector3(1.6, 2.2, 0.05), Color(0.1, 0.1, 0.1), Vector3(x, 2.2, hd - 0.18))
		Toon.box(self, Vector3(1.4, 2.0, 0.06), poster_colors[k], Vector3(x, 2.2, hd - 0.2))
	for x in [-14.0, 0.0, 14.0]:
		Toon.solid_box(self, Vector3(3.0, 0.45, 0.8), Color(0.55, 0.12, 0.18), Vector3(x, 0.22, 3.5))


func _build_lights() -> void:
	for x in range(-20, 21, 10):
		for z in [-4.0, 4.0]:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.88, 0.7)
			light.light_energy = 1.3
			light.omni_range = 11.0
			light.position = Vector3(x, HEIGHT - 0.5, z)
			add_child(light)
			Toon.sphere(self, 0.25, Color(1, 0.95, 0.8), Vector3(x, HEIGHT - 0.2, z)).material_override = Toon.mat(Color(1, 0.95, 0.8), 2.0)
