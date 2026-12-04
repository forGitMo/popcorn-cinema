extends Node3D
## Das Gebäude: vom kleinen Waschsalon bis zum Wäscherei-Imperium. Wände, Boden und
## Dach wachsen mit dem Upgrade „Gebäude“ nach außen mit, alles Gebaute bleibt stehen.
## Drinnen: Anlage (Factory), Büro mit Upgrades und Garderobe. Draußen: Straße und
## Nachbarhäuser.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Factory := preload("res://scripts/factory.gd")
const _ShopCounter := preload("res://scripts/shop_counter.gd")
const _Toon := preload("res://scripts/toon.gd")
const _Wardrobe := preload("res://scripts/wardrobe.gd")

const WALL_HEIGHT := 3.4
const DOOR_WIDTH := 3.0
const WALL_COLOR := Color(0.62, 0.82, 0.9)

var factory: _Factory
var shop: _ShopCounter
var wardrobe: _Wardrobe
var _shell: Node3D
var _shell_size := Vector2i.ZERO


func _ready() -> void:
	add_to_group("laundromat")
	_build_outside()
	factory = _Factory.new()
	factory.name = "Factory"
	add_child(factory)
	_build_furniture()
	_rebuild_shell()
	GameState.upgrades_changed.connect(_rebuild_shell)


## Startpunkt im Gebäude (Welt-Koordinaten).
func player_spawn_point() -> Vector3:
	return to_global(Vector3(0, 0.1, 3.2))


func _build_furniture() -> void:
	shop = _ShopCounter.new()
	shop.name = "Shop"
	shop.position = Vector3(4.5, 0, -3.4)
	add_child(shop)
	for x in range(3, 6):
		for y in range(-5, -3):
			factory.blocked[Vector2i(x, y)] = true
	wardrobe = _Wardrobe.new()
	wardrobe.name = "Wardrobe"
	wardrobe.position = Vector3(-3.8, 0, -4.5)
	wardrobe.rotation.y = PI
	add_child(wardrobe)
	for x in range(-6, -2):
		factory.blocked[Vector2i(x, -5)] = true


## Wände, Boden und Dach passend zur aktuellen Gebäudegröße.
func _rebuild_shell() -> void:
	var size: Vector2i = GameState.building_size()
	if size == _shell_size:
		return
	_shell_size = size
	if _shell:
		_shell.queue_free()
	_shell = Node3D.new()
	_shell.name = "Shell"
	add_child(_shell)
	var w := float(size.x)
	var d := float(size.y)
	var hw := w / 2.0
	var hd := d / 2.0
	var h := WALL_HEIGHT

	# Fliesenboden im Schachbrettmuster (eine Fläche mit Textur, 1 Kachel = 1 Feld).
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(w, d)
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = floor_mesh
	floor_mi.position = Vector3(0, 0.005, 0)
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = _checker_texture(Color(0.93, 0.93, 0.9), Color(0.78, 0.86, 0.92))
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fm.uv1_scale = Vector3(w / 2.0, d / 2.0, 1.0)
	fm.roughness = 0.6
	floor_mi.material_override = fm
	_shell.add_child(floor_mi)

	# Wände, vorne mit Eingang zur Straße.
	_Toon.solid_box(_shell, Vector3(w + 0.3, h, 0.3), WALL_COLOR, Vector3(0, h / 2.0, -hd - 0.15))
	_Toon.solid_box(_shell, Vector3(0.3, h, d), WALL_COLOR, Vector3(-hw - 0.15, h / 2.0, 0))
	_Toon.solid_box(_shell, Vector3(0.3, h, d), WALL_COLOR, Vector3(hw + 0.15, h / 2.0, 0))
	var side := (w - DOOR_WIDTH) / 2.0
	for s in [-1, 1]:
		_Toon.solid_box(_shell, Vector3(side + 0.3, h, 0.3), WALL_COLOR, Vector3(s * (DOOR_WIDTH / 2.0 + side / 2.0 + 0.075), h / 2.0, hd + 0.15))
		# Schaufenster
		for k in int(side / 3.0):
			var x: float = s * (DOOR_WIDTH / 2.0 + 1.5 + k * 3.0)
			_Toon.box(_shell, Vector3(2.0, 1.4, 0.32), Color(0.6, 0.85, 1.0), Vector3(x, 1.6, hd + 0.15)).material_override = _Toon.mat(Color(0.6, 0.85, 1.0), 0.4)
	_Toon.solid_box(_shell, Vector3(DOOR_WIDTH, 0.8, 0.3), WALL_COLOR, Vector3(0, h - 0.4, hd + 0.15))
	# Fußleiste und Streifen innen.
	for z in [-hd + 0.02, hd - 0.02]:
		_Toon.box(_shell, Vector3(w, 0.12, 0.02), Color(0.3, 0.55, 0.85), Vector3(0, 1.2, z))
	# Dach mit Lampen.
	_Toon.box(_shell, Vector3(w + 0.6, 0.25, d + 0.6), Color(0.85, 0.4, 0.35), Vector3(0, h + 0.125, 0))
	_Toon.box(_shell, Vector3(w, 0.02, d), Color(0.97, 0.97, 0.95), Vector3(0, h - 0.01, 0))
	var nx := maxi(2, int(round(w / 6.0)))
	var nz := maxi(2, int(round(d / 6.0)))
	for ix in nx:
		for iz in nz:
			var pos := Vector3(-hw + (ix + 0.5) * w / nx, h - 0.3, -hd + (iz + 0.5) * d / nz)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.97, 0.92)
			light.light_energy = 0.8
			light.omni_range = maxf(w / nx, d / nz) * 1.1 + 2.0
			light.position = pos
			_shell.add_child(light)
			_Toon.box(_shell, Vector3(1.4, 0.06, 0.35), Color(1, 1, 0.95), pos + Vector3(0, 0.27, 0)).material_override = _Toon.mat(Color(1, 1, 0.95), 2.0)

	# Schild über dem Eingang.
	var title := Label3D.new()
	title.text = GameState.current("gebaeude").name.to_upper()
	title.font_size = 120
	title.outline_size = 24
	title.modulate = Color(1.0, 0.9, 0.3)
	title.position = Vector3(0, h + 0.8, hd + 0.35)
	_shell.add_child(title)
	var inside := Label3D.new()
	inside.text = "Wäscherei-Imperium"
	inside.font_size = 64
	inside.outline_size = 14
	inside.modulate = Color(0.2, 0.45, 0.85)
	inside.position = Vector3(0, 2.6, -hd + 0.03)
	_shell.add_child(inside)


static func _checker_texture(a: Color, b: Color) -> ImageTexture:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, a)
	img.set_pixel(1, 1, a)
	img.set_pixel(1, 0, b)
	img.set_pixel(0, 1, b)
	return ImageTexture.create_from_image(img)


## Boden, Straße, Nachbarhäuser und Bäume. Weit genug weg, dass das größte Gebäude passt.
func _build_outside() -> void:
	_Toon.solid_box(self, Vector3(240, 0.2, 240), Color(0.45, 0.72, 0.38), Vector3(0, -0.1, 0))
	_Toon.box(self, Vector3(240, 0.02, 7.0), Color(0.3, 0.3, 0.33), Vector3(0, 0.01, 19.0))
	_Toon.box(self, Vector3(240, 0.04, 3.0), Color(0.75, 0.75, 0.72), Vector3(0, 0.02, 14.5))
	for x in range(-110, 111, 6):
		_Toon.box(self, Vector3(2.5, 0.025, 0.25), Color(1, 1, 1), Vector3(x, 0.025, 19.0))
	var house_colors := [Color(0.95, 0.6, 0.55), Color(0.6, 0.75, 0.95), Color(0.95, 0.85, 0.5), Color(0.7, 0.9, 0.65), Color(0.85, 0.65, 0.95)]
	var spots := []
	for i in 9:
		spots.append(Vector3(-40 + i * 10, 0, 30))
	for i in 5:
		spots.append(Vector3(-30, 0, -14 + i * 8))
		spots.append(Vector3(30, 0, -14 + i * 8))
	for i in 7:
		spots.append(Vector3(-30 + i * 10, 0, -24))
	for i in spots.size():
		var pos: Vector3 = spots[i]
		var hgt := 4.0 + (i * 37 % 5)
		var house := _Toon.solid_box(self, Vector3(7, hgt, 6), house_colors[i % house_colors.size()], pos + Vector3(0, hgt / 2.0, 0))
		_Toon.box(house, Vector3(7.4, 0.6, 6.4), Color(0.7, 0.3, 0.25), Vector3(0, hgt / 2.0 + 0.3, 0))
		for wx in [-2.0, 0.0, 2.0]:
			for wy in range(1, int(hgt / 2.0)):
				var face := 1.0 if pos.z < 0 or absf(pos.x) > 25 else -1.0
				if absf(pos.x) > 25:
					_Toon.box(house, Vector3(0.1, 0.9, 0.9), Color(0.6, 0.85, 1.0), Vector3(-signf(pos.x) * 3.52, wy * 2.0 - hgt / 2.0, wx))
				else:
					_Toon.box(house, Vector3(0.9, 0.9, 0.1), Color(0.6, 0.85, 1.0), Vector3(wx, wy * 2.0 - hgt / 2.0, face * 3.02))
	for i in 14:
		var tree_pos := Vector3(-36 + i * 5.5, 0, 24.5)
		_Toon.box(self, Vector3(0.3, 1.6, 0.3), Color(0.5, 0.33, 0.2), tree_pos + Vector3(0, 0.8, 0))
		_Toon.sphere(self, 1.0, Color(0.25, 0.6, 0.3), tree_pos + Vector3(0, 2.2, 0))
