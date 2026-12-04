class_name Lobby
extends Node3D
## Foyer: das Herz der Open World. An der Nordwand führen neun Türen in die Säle
## der drei Kinos, man sucht sich selbst aus, wo man putzt. Gegenüber: Tür zum
## Mitarbeiterraum, Shop, der Kiosk mit frischem Popcorn aus der Fabrik und die
## Treppe in den Keller.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Cellar := preload("res://scripts/cellar.gd")
const _Locations := preload("res://scripts/locations.gd")
const _ShopKiosk := preload("res://scripts/shop_kiosk.gd")
const _Toon := preload("res://scripts/toon.gd")
const _ZoneDoor := preload("res://scripts/zone_door.gd")

const WIDTH := 50.0
const DEPTH := 18.0
const HEIGHT := 5.0
const DOOR_SPACING := 5.0

var _sales: Label3D
var _sales_timer := 0.0


func _ready() -> void:
	add_to_group("lobby")
	_build_room()
	_build_doors()
	_build_decor()
	_build_lights()


func _process(delta: float) -> void:
	_sales_timer -= delta
	if _sales_timer <= 0.0:
		_sales_timer = 0.5
		_refresh_sales()


func player_spawn_point() -> Vector3:
	return to_global(Vector3(0, 0.1, 2.0))


## Ankunft (Welt-Koordinaten): vor der Tür, durch die man kommt.
func arrival_point(from_zone: int) -> Vector3:
	for door in get_tree().get_nodes_in_group("zone_door"):
		if door.home_zone == _Locations.LOBBY and door.target_zone == from_zone and is_ancestor_of(door):
			return door.arrival_point()
	return player_spawn_point()


func door_to(zone: int) -> _ZoneDoor:
	for door in get_tree().get_nodes_in_group("zone_door"):
		if door.home_zone == _Locations.LOBBY and door.target_zone == zone and is_ancestor_of(door):
			return door
	return null


func _build_room() -> void:
	var hw := WIDTH / 2.0
	var hd := DEPTH / 2.0
	# Teppich mit Kino-Muster.
	_Toon.solid_box(self, Vector3(WIDTH, 0.2, DEPTH), Color(0.5, 0.1, 0.16), Vector3(0, -0.1, 0))
	_Toon.box(self, Vector3(WIDTH - 4.0, 0.02, 3.0), Color(0.85, 0.65, 0.15), Vector3(0, 0.01, 1.0))
	var wall := Color(0.32, 0.16, 0.3)
	var y := HEIGHT / 2.0
	_Toon.solid_box(self, Vector3(WIDTH, HEIGHT, 0.3), wall, Vector3(0, y, -hd))
	_Toon.solid_box(self, Vector3(WIDTH, HEIGHT, 0.3), wall, Vector3(0, y, hd))
	_Toon.solid_box(self, Vector3(0.3, HEIGHT, DEPTH), wall, Vector3(-hw, y, 0))
	_Toon.solid_box(self, Vector3(0.3, HEIGHT, DEPTH), wall, Vector3(hw, y, 0))
	_Toon.box(self, Vector3(WIDTH, 0.2, DEPTH), Color(0.2, 0.1, 0.2), Vector3(0, HEIGHT + 0.1, 0))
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
	var count := _Locations.HALLS.size()
	for i in count:
		var door := _ZoneDoor.new()
		door.name = "HallDoor%d" % i
		door.home_zone = _Locations.LOBBY
		door.target_zone = i
		door.title = _Locations.HALLS[i].hall.to_upper()
		door.accent = Color(1.0, 0.85, 0.3)
		door.position = Vector3((i - (count - 1) / 2.0) * DOOR_SPACING, 0, -hd + 0.2)
		door.rotation.y = PI
		add_child(door)
	# Über jeder Dreiergruppe der Name des Kinos.
	for c in _Locations.CINEMAS.size():
		var sign_label := Label3D.new()
		sign_label.text = _Locations.CINEMAS[c].name.to_upper()
		sign_label.font_size = 90
		sign_label.outline_size = 20
		sign_label.modulate = [Color(1.0, 0.5, 0.6), Color(0.5, 0.8, 1.0), Color(1.0, 0.8, 0.3)][c]
		sign_label.position = Vector3((c - 1) * DOOR_SPACING * 3.0, HEIGHT - 0.55, -hd + 0.17)
		add_child(sign_label)

	var staff := _ZoneDoor.new()
	staff.name = "StaffDoor"
	staff.home_zone = _Locations.LOBBY
	staff.target_zone = _Locations.STAFF
	staff.title = "MITARBEITER"
	staff.accent = Color(0.6, 0.9, 1.0)
	staff.position = Vector3(-WIDTH / 2.0 + 4.0, 0, hd - 0.2)
	add_child(staff)

	var cellar := _ZoneDoor.new()
	cellar.name = "CellarDoor"
	cellar.home_zone = _Locations.LOBBY
	cellar.target_zone = _Locations.CELLAR
	cellar.title = "KELLER\nPopcorn-Fabrik"
	cellar.accent = Color(0.75, 0.75, 0.8)
	cellar.position = Vector3(WIDTH / 2.0 - 5.0, 0, hd - 0.2)
	add_child(cellar)


func _build_decor() -> void:
	var hd := DEPTH / 2.0
	var shop := _ShopKiosk.new()
	shop.name = "Shop"
	shop.position = Vector3(-6.0, 0, hd - 1.2)
	shop.rotation.y = PI
	add_child(shop)
	# Kiosk: hier wird das Popcorn aus der Fabrik verkauft.
	var kiosk := Node3D.new()
	kiosk.position = Vector3(-14.0, 0, hd - 1.2)
	add_child(kiosk)
	_Toon.solid_box(kiosk, Vector3(3.0, 1.0, 0.9), Color(0.85, 0.2, 0.25), Vector3(0, 0.5, 0))
	_Toon.box(kiosk, Vector3(3.1, 0.08, 1.0), Color(1.0, 0.85, 0.3), Vector3(0, 1.04, 0))
	for k in 5:
		_Toon.box(kiosk, Vector3(0.3, 0.45, 0.2), Color(0.9, 0.15, 0.2), Vector3(-1.0 + k * 0.5, 1.3, 0))
		_Toon.sphere(kiosk, 0.12, Color(1.0, 0.95, 0.75), Vector3(-1.0 + k * 0.5, 1.58, 0))
	_sales = Label3D.new()
	_sales.font_size = 52
	_sales.outline_size = 14
	_sales.modulate = Color(1.0, 0.85, 0.3)
	_sales.position = Vector3(0, 2.6, 0.4)
	_sales.rotation.y = PI
	kiosk.add_child(_sales)
	_refresh_sales()
	# Kinoplakate und Sitzbänke.
	var poster_colors := [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.95), Color(0.95, 0.75, 0.2), Color(0.5, 0.9, 0.5)]
	for k in 4:
		var x := 4.0 + k * 3.2
		_Toon.box(self, Vector3(1.6, 2.2, 0.05), Color(0.1, 0.1, 0.1), Vector3(x, 2.2, hd - 0.18))
		_Toon.box(self, Vector3(1.4, 2.0, 0.06), poster_colors[k], Vector3(x, 2.2, hd - 0.2))
	for x in [-14.0, 0.0, 14.0]:
		_Toon.solid_box(self, Vector3(3.0, 0.45, 0.8), Color(0.55, 0.12, 0.18), Vector3(x, 0.22, 3.5))


func _refresh_sales() -> void:
	if GameState.factory_active():
		_sales.text = "KIOSK – FRISCHES POPCORN\naus dem Keller · ×%s\nverkauft: %d" % [_Cellar._fmt_mult(GameState.factory_multiplier()), GameState.factory_sold]
	else:
		_sales.text = "KIOSK\n(Fabrik im Keller fehlt noch)"


func _build_lights() -> void:
	for x in range(-20, 21, 10):
		for z in [-4.0, 4.0]:
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.88, 0.7)
			light.light_energy = 1.3
			light.omni_range = 11.0
			light.position = Vector3(x, HEIGHT - 0.5, z)
			add_child(light)
			_Toon.sphere(self, 0.25, Color(1, 0.95, 0.8), Vector3(x, HEIGHT - 0.2, z)).material_override = _Toon.mat(Color(1, 0.95, 0.8), 2.0)
