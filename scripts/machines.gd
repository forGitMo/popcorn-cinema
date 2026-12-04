extends RefCounted
## Alles, was man in der Wäscherei aufs Raster bauen kann (1 Feld = 1 m), mit Werten
## und Platzhalter-Modellen. Jede Station nimmt Wäsche in genau einem Zustand an und
## gibt sie einen Zustand weiter wieder heraus, nach vorne in Pfeilrichtung.
##
## Richtung `dir`: 0 = nach hinten (−z), 1 = rechts (+x), 2 = nach vorne zur Straße (+z),
## 3 = links (−x). Modelle werden mit Blick nach −z gebaut und dann gedreht.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Laundry := preload("res://scripts/laundry.gd")
const _Toon := preload("res://scripts/toon.gd")

enum Kind { BELT, SINK, LINE, WASHER, DRYER, BOARD, PRESS, TABLE, FOLDER, INTAKE, OUTPUT }

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const ARROWS := ["↑", "→", "↓", "←"]

## input = angenommener Zustand (-1: keiner), manual = nur mit Handarbeit (Linksklick
## halten), time = Sekunden pro Stück, slots = Stücke gleichzeitig, power = kW.
const KINDS := {
	Kind.BELT: {"name": "Förderband", "cost": 10, "power": 0.0, "input": -1, "manual": false, "time": 1.0, "slots": 3,
		"desc": "Bringt Wäsche in Pfeilrichtung weiter.", "height": 0.2},
	Kind.SINK: {"name": "Waschbecken", "cost": 60, "power": 0.0, "input": _Laundry.State.DIRTY, "manual": true, "time": 3.0, "slots": 1,
		"desc": "Von Hand waschen (schrubben).", "verb": "schrubben", "height": 1.0},
	Kind.LINE: {"name": "Wäscheleine", "cost": 50, "power": 0.0, "input": _Laundry.State.WASHED, "manual": false, "time": 18.0, "slots": 4,
		"desc": "Trocknet langsam, braucht keinen Strom.", "height": 1.6},
	Kind.WASHER: {"name": "Waschmaschine", "cost": 250, "power": 2.0, "input": _Laundry.State.DIRTY, "manual": false, "time": 8.0, "slots": 2,
		"desc": "Wäscht von selbst.", "height": 1.0},
	Kind.DRYER: {"name": "Trockner", "cost": 500, "power": 3.0, "input": _Laundry.State.WASHED, "manual": false, "time": 8.0, "slots": 2,
		"desc": "Trocknet schnell.", "height": 1.0},
	Kind.BOARD: {"name": "Bügelbrett", "cost": 120, "power": 0.0, "input": _Laundry.State.DRY, "manual": true, "time": 2.5, "slots": 1,
		"desc": "Von Hand bügeln.", "verb": "bügeln", "height": 0.95},
	Kind.PRESS: {"name": "Bügelpresse", "cost": 1500, "power": 2.0, "input": _Laundry.State.DRY, "manual": false, "time": 6.0, "slots": 2,
		"desc": "Bügelt von selbst.", "height": 1.2},
	Kind.TABLE: {"name": "Falttisch", "cost": 250, "power": 0.0, "input": _Laundry.State.IRONED, "manual": true, "time": 2.0, "slots": 1,
		"desc": "Von Hand falten.", "verb": "falten", "height": 0.9},
	Kind.FOLDER: {"name": "Faltmaschine", "cost": 4000, "power": 2.0, "input": _Laundry.State.IRONED, "manual": false, "time": 5.0, "slots": 2,
		"desc": "Faltet von selbst.", "height": 1.2},
	Kind.INTAKE: {"name": "Annahme", "cost": 1500, "power": 0.0, "input": -1, "manual": false, "time": 1.0, "slots": 8,
		"desc": "Kundschaft gibt hier schmutzige Wäsche ab.", "height": 1.0},
	Kind.OUTPUT: {"name": "Ausgabe", "cost": 500, "power": 0.0, "input": -1, "manual": false, "time": 1.0, "slots": 0,
		"desc": "Fertige Wäsche geht hier an die Kundschaft zurück (gegen Geld).", "height": 1.0},
}

## Reihenfolge im Bau-Menü (Tasten 1–9, 0, dann Mausrad).
const BUILD_ORDER := [Kind.BELT, Kind.SINK, Kind.LINE, Kind.WASHER, Kind.DRYER, Kind.BOARD, Kind.PRESS, Kind.TABLE, Kind.FOLDER, Kind.INTAKE, Kind.OUTPUT]


static func front(cell: Vector2i, dir: int) -> Vector2i:
	return cell + DIRS[dir]


static func is_machine(kind: int) -> bool:
	return KINDS[kind].input >= 0


## Wo ein Stück im Gerät angezeigt wird (lokal, Blick nach −z). `p` = Fortschritt.
static func slot_transform(kind: int, i: int, p: float, time: float) -> Transform3D:
	match kind:
		Kind.BELT:
			return Transform3D(Basis.IDENTITY, Vector3(0, 0.24, 0.5 - p))
		Kind.SINK:
			return Transform3D(Basis(Vector3.UP, sin(time * 6.0) * 0.4 * (1.0 if p < 1.0 else 0.0)), Vector3(0, 0.86, 0.02))
		Kind.WASHER, Kind.DRYER:
			# Im Bullauge, dreht sich, solange es läuft.
			var spin := time * 9.0 + i * PI if p < 1.0 else 0.0
			return Transform3D(Basis(Vector3.BACK, spin), Vector3(0.0, 0.5 + i * 0.04, -0.3))
		Kind.LINE:
			var b := Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.FORWARD, sin(time * 2.0 + i) * 0.1)
			return Transform3D(b, Vector3(-0.33 + i * 0.22, 1.35, 0))
		Kind.BOARD:
			return Transform3D(Basis.IDENTITY, Vector3(0, 0.93, 0.05))
		Kind.TABLE:
			return Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 0.0))
		Kind.PRESS, Kind.FOLDER:
			return Transform3D(Basis.IDENTITY, Vector3(-0.2 + i * 0.4, 0.95, -0.38))
		Kind.INTAKE:
			return Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(-0.28 + (i % 3) * 0.28, 1.05 + (i / 3) * 0.1, 0.05))
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0))


## Platzhalter-Modell einer Station mit Blick nach −z, gedreht nach `dir`.
## Maschinen bekommen ein Schild "Status" (Label3D), Wasch-/Trockenmaschinen eine
## Trommel "Drum", die sich beim Arbeiten dreht.
static func make_model(kind: int, dir: int, ghost := false) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	body.rotation.y = -dir * PI / 2.0
	root.add_child(body)
	match kind:
		Kind.BELT:
			_Toon.box(body, Vector3(0.98, 0.14, 0.98), Color(0.3, 0.3, 0.34), Vector3(0, 0.07, 0))
			_Toon.box(body, Vector3(0.8, 0.03, 0.98), Color(0.12, 0.12, 0.14), Vector3(0, 0.155, 0))
			for k in 2:
				# Pfeil als zwei schräge Streifen.
				for s in [-1, 1]:
					var stripe := _Toon.box(body, Vector3(0.28, 0.01, 0.07), Color(1.0, 0.8, 0.15), Vector3(s * 0.1, 0.175, 0.15 - k * 0.35))
					stripe.rotation.y = -s * 0.6
		Kind.SINK:
			_Toon.box(body, Vector3(0.9, 0.7, 0.7), Color(0.92, 0.92, 0.95), Vector3(0, 0.35, 0))
			_Toon.box(body, Vector3(0.94, 0.12, 0.74), Color(0.85, 0.88, 0.92), Vector3(0, 0.76, 0))
			_Toon.box(body, Vector3(0.6, 0.06, 0.45), Color(0.4, 0.65, 0.9), Vector3(0, 0.8, 0.02))
			_Toon.box(body, Vector3(0.06, 0.35, 0.06), Color(0.75, 0.75, 0.8), Vector3(0, 0.95, 0.3))
			_Toon.box(body, Vector3(0.06, 0.06, 0.2), Color(0.75, 0.75, 0.8), Vector3(0, 1.1, 0.2))
			_Toon.box(body, Vector3(0.5, 0.02, 0.3), Color(0.55, 0.45, 0.3), Vector3(0, 0.71, -0.36))
		Kind.WASHER, Kind.DRYER:
			var accent := Color(0.3, 0.6, 1.0) if kind == Kind.WASHER else Color(1.0, 0.55, 0.2)
			_Toon.box(body, Vector3(0.88, 0.95, 0.85), Color(0.95, 0.95, 0.97), Vector3(0, 0.475, 0))
			_Toon.box(body, Vector3(0.88, 0.14, 0.04), accent, Vector3(0, 0.86, -0.43))
			var ring := CylinderMesh.new()
			ring.top_radius = 0.3
			ring.bottom_radius = 0.3
			ring.height = 0.05
			var r := _Toon.mesh(body, ring, Color(0.7, 0.72, 0.78), Vector3(0, 0.45, -0.43))
			r.rotation.x = PI / 2.0
			var drum := Node3D.new()
			drum.name = "Drum"
			drum.position = Vector3(0, 0.45, -0.44)
			body.add_child(drum)
			var glass := CylinderMesh.new()
			glass.top_radius = 0.23
			glass.bottom_radius = 0.23
			glass.height = 0.03
			var g := _Toon.mesh(drum, glass, Color(0.55, 0.75, 0.95, 0.5))
			g.rotation.x = PI / 2.0
			var gm: StandardMaterial3D = g.material_override
			gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_Toon.box(drum, Vector3(0.36, 0.04, 0.035), Color(1, 1, 1, 0.8), Vector3(0, 0, -0.005))
			for k in 2:
				_Toon.sphere(body, 0.035, Color(0.2, 0.2, 0.25), Vector3(0.2 + k * 0.1, 0.86, -0.46))
		Kind.LINE:
			for x in [-0.45, 0.45]:
				_Toon.box(body, Vector3(0.06, 1.6, 0.06), Color(0.6, 0.45, 0.3), Vector3(x, 0.8, 0))
				_Toon.box(body, Vector3(0.06, 0.06, 0.5), Color(0.6, 0.45, 0.3), Vector3(x, 0.03, 0))
			_Toon.box(body, Vector3(0.95, 0.02, 0.02), Color(0.95, 0.95, 0.9), Vector3(0, 1.5, 0))
			for k in 4:
				_Toon.box(body, Vector3(0.025, 0.07, 0.03), Color(0.9, 0.5, 0.6), Vector3(-0.33 + k * 0.22, 1.48, 0))
		Kind.BOARD:
			_Toon.box(body, Vector3(0.42, 0.04, 0.95), Color(0.55, 0.75, 0.95), Vector3(0, 0.88, 0))
			for s in [-1, 1]:
				var leg := _Toon.box(body, Vector3(0.04, 1.05, 0.04), Color(0.6, 0.6, 0.65), Vector3(0, 0.45, 0))
				leg.rotation.x = s * 0.45
			var iron := _Toon.box(body, Vector3(0.14, 0.09, 0.24), Color(0.85, 0.25, 0.25), Vector3(0.12, 0.95, -0.3))
			_Toon.box(iron, Vector3(0.04, 0.08, 0.14), Color(0.2, 0.2, 0.2), Vector3(0, 0.08, 0))
		Kind.PRESS:
			_Toon.box(body, Vector3(0.95, 0.85, 0.9), Color(0.65, 0.68, 0.75), Vector3(0, 0.425, 0))
			_Toon.box(body, Vector3(0.9, 0.08, 0.5), Color(0.9, 0.9, 0.92), Vector3(0, 0.88, -0.2))
			var lid := _Toon.box(body, Vector3(0.9, 0.12, 0.45), Color(0.85, 0.3, 0.3), Vector3(0, 1.12, 0.15))
			lid.name = "Lid"
		Kind.TABLE:
			_Toon.box(body, Vector3(0.95, 0.06, 0.8), Color(0.75, 0.55, 0.35), Vector3(0, 0.84, 0))
			for dx in [-0.4, 0.4]:
				for dz in [-0.33, 0.33]:
					_Toon.box(body, Vector3(0.06, 0.84, 0.06), Color(0.5, 0.35, 0.2), Vector3(dx, 0.42, dz))
		Kind.FOLDER:
			_Toon.box(body, Vector3(0.95, 0.85, 0.9), Color(0.3, 0.75, 0.55), Vector3(0, 0.425, 0))
			_Toon.box(body, Vector3(0.9, 0.08, 0.5), Color(0.9, 0.9, 0.92), Vector3(0, 0.88, -0.2))
			for k in 3:
				_Toon.sphere(body, 0.04, [Color(1, 0.3, 0.3), Color(1, 0.9, 0.2), Color(0.3, 1, 0.4)][k], Vector3(-0.2 + k * 0.2, 1.0, 0.3))
			var arm := _Toon.box(body, Vector3(0.08, 0.35, 0.08), Color(0.9, 0.9, 0.3), Vector3(0.3, 1.05, 0.0))
			arm.name = "Lid"
		Kind.INTAKE, Kind.OUTPUT:
			var col := Color(1.0, 0.78, 0.25) if kind == Kind.INTAKE else Color(0.4, 0.85, 0.45)
			_Toon.box(body, Vector3(0.98, 0.95, 0.8), col, Vector3(0, 0.475, 0))
			_Toon.box(body, Vector3(1.02, 0.06, 0.86), col.lightened(0.4), Vector3(0, 0.97, 0))
			if kind == Kind.INTAKE:
				_Toon.sphere(body, 0.07, Color(0.9, 0.8, 0.3), Vector3(0.38, 1.04, 0.3))
			else:
				_Toon.box(body, Vector3(0.3, 0.22, 0.25), Color(0.25, 0.25, 0.3), Vector3(0.3, 1.11, 0.15))
				_Toon.box(body, Vector3(0.2, 0.06, 0.02), Color(0.4, 1.0, 0.5), Vector3(0.3, 1.18, 0.02))
			# Pfeil am Boden: wohin weitergereicht bzw. woher angenommen wird.
			_Toon.box(body, Vector3(0.12, 0.01, 0.3), Color(1, 1, 1, 0.9), Vector3(0, 0.01, -0.62))
	if not ghost and kind != Kind.BELT:
		var top: float = KINDS[kind].height
		var sign_label := Label3D.new()
		sign_label.name = "Status"
		sign_label.text = KINDS[kind].name
		sign_label.font = _ui_font()
		sign_label.font_size = 30
		sign_label.pixel_size = 0.002
		sign_label.outline_size = 9
		sign_label.outline_modulate = Color(0.03, 0.05, 0.1, 0.9)
		sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_label.position = Vector3(0, top + 0.42, 0)
		# Nur aus der Nähe, sonst wird es in großen Hallen unübersichtlich.
		# Ganz nah zeigt das HUD unten dasselbe, dann stört das Schild nur.
		sign_label.visibility_range_begin = 1.9
		sign_label.visibility_range_begin_margin = 0.5
		sign_label.visibility_range_end = 6.5
		sign_label.visibility_range_end_margin = 1.0
		sign_label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		root.add_child(sign_label)
		if is_machine(kind):
			var bar := MeshInstance3D.new()
			bar.name = "Bar"
			var quad := QuadMesh.new()
			quad.size = Vector2(0.5, 0.06)
			bar.mesh = quad
			bar.material_override = _bar_material()
			bar.position = Vector3(0, top + 0.2, 0)
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bar.visibility_range_end = 9.0
			bar.visible = false
			root.add_child(bar)
		if kind in [Kind.WASHER, Kind.DRYER, Kind.PRESS, Kind.FOLDER]:
			root.add_child(_make_fx(kind, top))
	return root


static var _bar_mat: ShaderMaterial
static var _font: FontVariation


static func _bar_material() -> ShaderMaterial:
	if _bar_mat == null:
		_bar_mat = ShaderMaterial.new()
		_bar_mat.shader = preload("res://scripts/bar.gdshader")
	return _bar_mat


static func _ui_font() -> Font:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = 0.7
	return _font


## Seifenblasen (Waschmaschine), warme Luft (Trockner) oder Dampf (Presse, Faltmaschine).
static func _make_fx(kind: int, top: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Fx"
	p.emitting = false
	p.amount = 10
	p.lifetime = 1.4
	p.position = Vector3(0, top, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.3, 0.05, 0.3)
	p.direction = Vector3.UP
	p.spread = 20.0
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.6
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.1
	ball.radial_segments = 8
	ball.rings = 4
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	ball.material = m
	p.mesh = ball
	var col := Color(0.8, 0.92, 1.0, 0.7)
	if kind == Kind.DRYER:
		col = Color(1.0, 0.85, 0.6, 0.5)
	elif kind != Kind.WASHER:
		col = Color(1, 1, 1, 0.45)
		p.scale_amount_min = 1.5
		p.scale_amount_max = 2.5
	var ramp := Gradient.new()
	ramp.set_color(0, col)
	ramp.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = ramp
	return p
