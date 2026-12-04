class_name Cellar
extends Node3D
## Keller unter dem Foyer: die Popcorn-Recycling-Fabrik. Mit den Rutschen
## (Upgrades.FACTORY Stufe 1) fällt alles aus den Mülleimern hier auf ein
## Förderband, läuft durch die gekauften Maschinen und wird oben am Kiosk verkauft.
## Am Fabrik-Pult kauft man Maschinen und schnellere Bänder.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Locations := preload("res://scripts/locations.gd")
const _ShopKiosk := preload("res://scripts/shop_kiosk.gd")
const _Toon := preload("res://scripts/toon.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")
const _ZoneDoor := preload("res://scripts/zone_door.gd")

const WIDTH := 32.0
const DEPTH := 14.0
const HEIGHT := 4.0
const BELT_Z := -1.5
const BELT_Y := 0.85
const BELT_START := -13.5
const BELT_END := 12.5
## x-Position jeder Maschine (Index = Fabrik-Stufe - 1).
const STATIONS := [-10.0, -5.0, 0.0, 5.0, 10.0]
const STATION_COLORS := [Color(0.3, 0.6, 0.95), Color(0.3, 0.85, 0.9), Color(1.0, 0.45, 0.2), Color(0.75, 0.45, 0.15), Color(0.9, 0.2, 0.3)]
## Farbe der Stücke nach der jeweiligen Maschine (vorher: schmutzig).
const PIECE_COLORS := [Color(0.85, 0.72, 0.42), Color(1.0, 0.97, 0.88), Color(1.0, 0.92, 0.55), Color(0.82, 0.5, 0.15), Color(0.9, 0.15, 0.2)]
const DIRTY := Color(0.42, 0.36, 0.26)
const PIECES := 90

var _stations: Array = []
var _board: Label3D
var _chute: Node3D
var _hint: Label3D
## Popcorn auf dem Band: je Verarbeitungsstufe ein MultiMesh in eigener Farbe.
var _pieces: Array = []
var _offset := 0.0
var _tick := 0.0
var _label_timer := 0.0


func _ready() -> void:
	add_to_group("cellar")
	_build_room()
	_build_belt()
	_build_stations()
	_build_pieces()
	_build_lights()
	GameState.upgrades_changed.connect(_refresh)
	_refresh()


func player_spawn_point() -> Vector3:
	return to_global(Vector3(-10, 0.1, 3.0))


func arrival_point(_from_zone: int) -> Vector3:
	return $Door.arrival_point()


func _process(delta: float) -> void:
	# Nur der Host rechnet die Fabrik; alle anderen sehen den Stand über GameState.
	if multiplayer.is_server():
		_tick += delta
		if _tick >= 0.25:
			GameState.factory_tick(_tick)
			_tick = 0.0
	_animate(delta)
	_label_timer -= delta
	if _label_timer <= 0.0:
		_label_timer = 0.25
		_refresh_board()


func _build_room() -> void:
	var hw := WIDTH / 2.0
	var hd := DEPTH / 2.0
	_Toon.solid_box(self, Vector3(WIDTH, 0.2, DEPTH), Color(0.38, 0.38, 0.4), Vector3(0, -0.1, 0))
	# Gelbe Sicherheitslinien rund ums Band.
	for z in [BELT_Z - 1.0, BELT_Z + 1.0]:
		_Toon.box(self, Vector3(BELT_END - BELT_START + 2.0, 0.01, 0.1), Color(1.0, 0.8, 0.1), Vector3((BELT_START + BELT_END) / 2.0, 0.01, z))
	var wall := Color(0.45, 0.42, 0.4)
	var y := HEIGHT / 2.0
	_Toon.solid_box(self, Vector3(WIDTH, HEIGHT, 0.3), wall, Vector3(0, y, -hd))
	_Toon.solid_box(self, Vector3(WIDTH, HEIGHT, 0.3), wall, Vector3(0, y, hd))
	_Toon.solid_box(self, Vector3(0.3, HEIGHT, DEPTH), wall, Vector3(-hw, y, 0))
	_Toon.solid_box(self, Vector3(0.3, HEIGHT, DEPTH), wall, Vector3(hw, y, 0))
	_Toon.box(self, Vector3(WIDTH, 0.2, DEPTH), Color(0.25, 0.24, 0.24), Vector3(0, HEIGHT + 0.1, 0))
	# Rohre an der Decke.
	for z in [-hd + 0.6, hd - 0.6]:
		var pipe := CylinderMesh.new()
		pipe.top_radius = 0.12
		pipe.bottom_radius = 0.12
		pipe.height = WIDTH
		_Toon.mesh(self, pipe, Color(0.6, 0.35, 0.2), Vector3(0, HEIGHT - 0.3, z)).rotation.z = PI / 2.0

	var door := _ZoneDoor.new()
	door.name = "Door"
	door.home_zone = _Locations.CELLAR
	door.target_zone = _Locations.LOBBY
	door.title = "ZUM FOYER"
	door.accent = Color(1.0, 0.85, 0.3)
	door.position = Vector3(-12.0, 0, hd - 0.2)
	add_child(door)

	var pult := _ShopKiosk.new()
	pult.name = "FactoryShop"
	pult.lines = _Upgrades.FACTORY_ORDER
	pult.shop_title = "Popcorn-Fabrik"
	pult.sign_text = "FABRIK"
	pult.position = Vector3(-4.0, 0, hd - 1.4)
	pult.rotation.y = PI
	add_child(pult)

	_board = Label3D.new()
	_board.font_size = 48
	_board.outline_size = 14
	_board.modulate = Color(1.0, 0.9, 0.5)
	# Anzeigetafel an der Ostwand, gut sichtbar vom Pult und der Tür aus.
	_board.position = Vector3(hw - 0.17, 2.3, 2.5)
	_board.rotation.y = -PI / 2.0
	add_child(_board)

	_hint = Label3D.new()
	_hint.text = "Am Fabrik-Pult die Rutschen kaufen:\ndann landet alles aus den Mülleimern hier."
	_hint.font_size = 40
	_hint.outline_size = 10
	_hint.position = Vector3(-4.0, 2.0, hd - 0.17)
	_hint.rotation.y = PI
	add_child(_hint)


func _build_belt() -> void:
	var length := BELT_END - BELT_START
	var mid := (BELT_START + BELT_END) / 2.0
	_Toon.solid_box(self, Vector3(length, BELT_Y - 0.05, 1.0), Color(0.3, 0.3, 0.33), Vector3(mid, (BELT_Y - 0.05) / 2.0, BELT_Z))
	_Toon.box(self, Vector3(length, 0.06, 0.85), Color(0.12, 0.12, 0.12), Vector3(mid, BELT_Y - 0.02, BELT_Z))
	# Rutsche von oben (aus den Mülleimern) an den Anfang des Bandes.
	_chute = Node3D.new()
	_chute.position = Vector3(BELT_START + 0.4, 0, BELT_Z)
	add_child(_chute)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.45
	tube.bottom_radius = 0.35
	tube.height = HEIGHT - BELT_Y - 0.6
	_Toon.mesh(_chute, tube, Color(0.75, 0.75, 0.8), Vector3(0, BELT_Y + 0.6 + tube.height / 2.0, 0))
	var chute_label := Label3D.new()
	chute_label.text = "RUTSCHE\naus allen Mülleimern"
	chute_label.font_size = 40
	chute_label.outline_size = 10
	chute_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	chute_label.position = Vector3(1.2, 2.6, 0)
	_chute.add_child(chute_label)
	# Am Ende: Aufzug nach oben zum Kiosk.
	var lift := CylinderMesh.new()
	lift.top_radius = 0.4
	lift.bottom_radius = 0.4
	lift.height = HEIGHT - BELT_Y
	_Toon.mesh(self, lift, Color(0.95, 0.75, 0.2), Vector3(BELT_END + 0.3, BELT_Y + lift.height / 2.0, BELT_Z))
	var kiosk_label := Label3D.new()
	kiosk_label.text = "↑ ZUM KIOSK"
	kiosk_label.font_size = 48
	kiosk_label.outline_size = 12
	kiosk_label.modulate = Color(1.0, 0.85, 0.3)
	kiosk_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	kiosk_label.position = Vector3(BELT_END - 0.6, 2.9, BELT_Z)
	add_child(kiosk_label)


func _build_stations() -> void:
	for i in STATIONS.size():
		var stage: Dictionary = _Upgrades.FACTORY[i + 1]
		var station := Node3D.new()
		station.position = Vector3(STATIONS[i], 0, BELT_Z)
		add_child(station)
		var parts: Array = []
		# Ein Tor über dem Band: zwei Säulen und ein Kasten oben, das Popcorn fährt durch.
		for side in [-1.0, 1.0]:
			parts.append(_Toon.solid_box(station, Vector3(1.6, 1.9, 0.3), Color.WHITE, Vector3(0, 0.95, side * 0.75)))
		parts.append(_Toon.solid_box(station, Vector3(1.6, 0.8, 1.8), Color.WHITE, Vector3(0, 2.3, 0)))
		var light := _Toon.sphere(station, 0.15, Color.WHITE, Vector3(0, 2.85, 0))
		var label := Label3D.new()
		label.font_size = 40
		label.outline_size = 12
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = Vector3(0, 3.3, 0)
		station.add_child(label)
		_stations.append({"node": station, "parts": parts, "light": light, "label": label, "stage": stage, "color": STATION_COLORS[i]})


func _build_pieces() -> void:
	var s := SphereMesh.new()
	s.radius = 0.09
	s.height = 0.15
	s.radial_segments = 8
	s.rings = 4
	for color in [DIRTY] + PIECE_COLORS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = PIECES
		mm.mesh = s
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _Toon.mat(color)
		add_child(mmi)
		_pieces.append(mm)


## Wie viele Stücke gerade aufs Band gezeichnet werden.
func shown_pieces() -> int:
	var n := 0
	for mm in _pieces:
		n += mm.visible_instance_count
	return n


func _build_lights() -> void:
	for x in range(-12, 13, 8):
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.95, 0.85)
		light.light_energy = 1.2
		light.omni_range = 10.0
		light.position = Vector3(x, HEIGHT - 0.5, 0)
		add_child(light)
		_Toon.box(self, Vector3(1.2, 0.08, 0.3), Color(1, 1, 0.9), Vector3(x, HEIGHT - 0.05, 0)).material_override = _Toon.mat(Color(1, 1, 0.9), 2.0)


## Maschinen und Rutsche zeigen, was gekauft ist.
func _refresh() -> void:
	var level: int = GameState.levels.factory
	_chute.visible = level >= 1
	_hint.visible = level < 1
	for i in _stations.size():
		var st: Dictionary = _stations[i]
		var owned := level >= i + 1
		var color: Color = st.color if owned else Color(0.22, 0.22, 0.25)
		for body in st.parts:
			body.get_child(0).material_override = _Toon.mat(color)
		st.light.material_override = _Toon.mat(color if owned else Color(0.1, 0.1, 0.1), 2.0 if owned else 0.0)
		if owned:
			st.label.text = "%s\n×%s" % [st.stage.name, _fmt_mult(st.stage.value)]
			st.label.modulate = Color.WHITE
		else:
			st.label.text = "%s\n%d $ am Fabrik-Pult" % [st.stage.name, st.stage.cost]
			st.label.modulate = Color(0.65, 0.65, 0.7)
	_refresh_board()


func _refresh_board() -> void:
	if GameState.factory_active():
		_board.text = "POPCORN-FABRIK\nIm Lager: %d Popcorn\nPreis ×%s  ·  Band: %d pro Sekunde\nVerkauft: %d Popcorn\nVerdient: %d $" % [
			GameState.factory_stock, _fmt_mult(GameState.factory_multiplier()), int(GameState.current("belt").rate),
			GameState.factory_sold, GameState.factory_earned]
	else:
		_board.text = "POPCORN-FABRIK\n(noch keine Rutschen)"


## Popcorn fährt übers Band und ändert nach jeder gekauften Maschine sein Aussehen.
func _animate(delta: float) -> void:
	var shown := clampi(GameState.factory_stock, 0, PIECES) if GameState.factory_active() else 0
	var counts := []
	counts.resize(_pieces.size())
	counts.fill(0)
	if shown > 0:
		var rate := float(GameState.current("belt").rate)
		var speed := clampf(0.8 + rate * 0.02, 0.8, 4.0)
		var length := BELT_END - BELT_START
		_offset = fmod(_offset + speed * delta, length)
		var level: int = GameState.levels.factory
		for i in shown:
			var x := BELT_START + fmod(_offset + i * length / shown, length)
			var stage := 0
			for k in STATIONS.size():
				if level >= k + 1 and x > STATIONS[k]:
					stage = k + 1
			var size := 1.6 if stage >= 5 else (1.2 if stage >= 3 else 1.0)
			var z := BELT_Z + sin(i * 2.3) * 0.25
			var mm: MultiMesh = _pieces[stage]
			mm.set_instance_transform(counts[stage], Transform3D(Basis().scaled(Vector3.ONE * size), Vector3(x, BELT_Y + 0.08 * size, z)))
			counts[stage] += 1
	for k in _pieces.size():
		_pieces[k].visible_instance_count = counts[k]


static func _fmt_mult(v: float) -> String:
	return ("%.1f" % v).replace(".", ",")
