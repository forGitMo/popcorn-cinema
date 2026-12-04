extends Node3D
## Abschluss-Video, wenn alles gemaxed ist: Eine riesige Waschmaschine fällt vom
## Himmel, die schmutzige Erde kommt in den Schleudergang und kommt blitzsauber wieder
## heraus. Ganz am Ende fehlt natürlich eine Socke.
##
## Läuft komplett in der Engine (Platzhalter-Formen), etwa 24 Sekunden. Leertaste,
## Enter oder Esc überspringt. Danach `finished`.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Laundry := preload("res://scripts/laundry.gd")
const _Toon := preload("res://scripts/toon.gd")

signal finished

const LENGTH := 24.0

var camera: Camera3D
var _earth: Node3D
var _dirt: Node3D
var _clean: Node3D
var _orbit: Node3D
var _machine: Node3D
var _door: Node3D
var _sock: Node3D
var _caption: Label
var _layer: CanvasLayer
var _done := false
var _shaking := false
var _spin := 0.0
var _time := 0.0


func _ready() -> void:
	add_to_group("cutscene")
	add_to_group("open_menu")
	position = Vector3(0, 600, 0)
	_build_scene()
	_build_overlay()
	camera.current = true
	_run()


func _build_scene() -> void:
	camera = Camera3D.new()
	camera.fov = 55.0
	camera.position = Vector3(0, 1.5, 16)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.05, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.85)
	env.ambient_light_energy = 0.8
	env.glow_enabled = true
	env.glow_intensity = 0.6
	camera.environment = env
	add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.5, 0)
	sun.light_energy = 1.3
	add_child(sun)
	# Sterne
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 120:
		var star := _Toon.sphere(self, rng.randf_range(0.03, 0.09), Color(1, 1, 0.9), Vector3(rng.randf_range(-40, 40), rng.randf_range(-25, 25), rng.randf_range(-40, -15)))
		star.material_override = _Toon.mat(Color(1, 1, 0.9), 3.0)

	# Die Erde, voller Flecken, umkreist von schmutziger Wäsche.
	_earth = Node3D.new()
	_earth.name = "Earth"
	add_child(_earth)
	_Toon.sphere(_earth, 3.0, Color(0.25, 0.5, 0.95))
	var land := [Vector3(1, 0.5, 0.6), Vector3(-0.7, 0.2, 0.7), Vector3(0.2, -0.8, 0.5), Vector3(-0.5, 0.7, -0.5), Vector3(0.8, -0.2, -0.6), Vector3(0, 0.95, 0.2)]
	for d in land:
		var blob := _Toon.sphere(_earth, 1.1, Color(0.3, 0.75, 0.35), d.normalized() * 2.35)
		blob.scale = Vector3(1.0, 0.75, 1.0)
	_dirt = Node3D.new()
	_earth.add_child(_dirt)
	for i in 40:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		_Toon.sphere(_dirt, rng.randf_range(0.25, 0.6), _Laundry.DIRT.darkened(rng.randf_range(0.0, 0.4)), dir * 2.95)
	_clean = Node3D.new()
	_clean.visible = false
	_earth.add_child(_clean)
	# Kleine Leute oben auf der sauberen Erde, in frischen Klamotten.
	for i in 9:
		var person := Node3D.new()
		var a := -0.9 + i * 0.22
		person.position = Vector3(sin(a) * 3.0, cos(a) * 3.0, 0.6)
		person.rotation.z = -a
		_clean.add_child(person)
		var cap := CapsuleMesh.new()
		cap.radius = 0.12
		cap.height = 0.45
		_Toon.mesh(person, cap, [Color(1, 1, 1), Color(0.5, 0.8, 1.0), Color(1.0, 0.85, 0.3)][i % 3], Vector3(0, 0.22, 0))
		_Toon.sphere(person, 0.1, Color(1.0, 0.8, 0.65), Vector3(0, 0.52, 0))
		person.set_meta("jump", i * 0.37)
	for i in 30:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var sparkle := _Toon.box(_clean, Vector3(0.18, 0.18, 0.18), Color(1, 1, 0.8), dir * rng.randf_range(3.3, 4.5))
		sparkle.material_override = _Toon.mat(Color(1, 1, 0.8), 4.0)
		sparkle.rotation = Vector3(0.6, 0.6, 0)
	_orbit = Node3D.new()
	_earth.add_child(_orbit)
	for i in 8:
		var code := _Laundry.code(i % _Laundry.KINDS.size(), _Laundry.State.DIRTY)
		var piece := _Laundry.make_model(code)
		var a := i * TAU / 8.0
		piece.position = Vector3(cos(a) * 4.3, sin(a * 2.0) * 0.6, sin(a) * 4.3)
		piece.scale = Vector3.ONE * 2.5
		_orbit.add_child(piece)

	# Die gigantische Waschmaschine (wartet oben außerhalb des Bildes).
	_machine = Node3D.new()
	_machine.name = "Machine"
	_machine.position = Vector3(0, 30, -4)
	add_child(_machine)
	_Toon.box(_machine, Vector3(10, 10.5, 9), Color(0.96, 0.96, 0.98), Vector3(0, 0, 0))
	_Toon.box(_machine, Vector3(10, 1.4, 0.2), Color(0.3, 0.6, 1.0), Vector3(0, 4.4, 4.55))
	for k in 3:
		_Toon.sphere(_machine, 0.35, [Color(1, 0.3, 0.3), Color(1, 0.9, 0.2), Color(0.3, 1, 0.4)][k], Vector3(2.9 + k * 0.85, 4.4, 4.7))
	var title := Label3D.new()
	title.text = "WÄSCHEREI-IMPERIUM 9000"
	title.font_size = 90
	title.outline_size = 20
	title.modulate = Color(1, 1, 1)
	title.position = Vector3(-1.4, 4.4, 4.7)
	_machine.add_child(title)
	var ring := CylinderMesh.new()
	ring.top_radius = 3.6
	ring.bottom_radius = 3.6
	ring.height = 0.3
	_Toon.mesh(_machine, ring, Color(0.7, 0.72, 0.78), Vector3(0, -0.6, 4.5)).rotation.x = PI / 2.0
	var hole := CylinderMesh.new()
	hole.top_radius = 3.1
	hole.bottom_radius = 3.1
	hole.height = 0.35
	_Toon.mesh(_machine, hole, Color(0.1, 0.12, 0.2), Vector3(0, -0.6, 4.52)).rotation.x = PI / 2.0
	# Tür mit Scharnier links.
	_door = Node3D.new()
	_door.position = Vector3(-3.6, -0.6, 4.75)
	_machine.add_child(_door)
	var glass := CylinderMesh.new()
	glass.top_radius = 3.2
	glass.bottom_radius = 3.2
	glass.height = 0.25
	var g := _Toon.mesh(_door, glass, Color(0.55, 0.8, 1.0, 0.45), Vector3(3.6, 0, 0))
	g.rotation.x = PI / 2.0
	(g.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rim := CylinderMesh.new()
	rim.top_radius = 3.4
	rim.bottom_radius = 3.4
	rim.height = 0.15
	_Toon.mesh(_door, rim, Color(0.6, 0.62, 0.7), Vector3(3.6, 0, -0.05)).rotation.x = PI / 2.0

	# Die eine Socke für den Schluss.
	_sock = _Laundry.make_model(_Laundry.code(0, _Laundry.State.FOLDED))
	_sock.position = Vector3(0, 14, 10)
	_sock.scale = Vector3.ONE * 3.0
	_sock.visible = false
	add_child(_sock)


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 30
	add_child(_layer)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			bar.offset_bottom = 110
		else:
			bar.offset_top = -150
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(bar)
	_caption = Label.new()
	_caption.add_theme_font_size_override("font_size", 44)
	_caption.add_theme_color_override("font_color", Color.WHITE)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_top = -125
	_caption.offset_bottom = -40
	_layer.add_child(_caption)
	var skip := Label.new()
	skip.text = "Leertaste: überspringen"
	skip.add_theme_font_size_override("font_size", 20)
	skip.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -300
	skip.offset_top = 40
	_layer.add_child(skip)


func _run() -> void:
	# Ablauf als eine Zeitleiste: Wird die Szene übersprungen und freigegeben,
	# stirbt die Zeitleiste mit (kein Weiterlaufen nach dem Ende).
	var tl := create_tween()
	tl.tween_callback(_say.bind("Überall auf der Welt: schmutzige Klamotten …"))
	tl.tween_interval(3.5)
	tl.tween_callback(_drop_machine)
	tl.tween_interval(2.8)
	tl.tween_callback(_swallow_earth)
	tl.tween_interval(2.4)
	tl.tween_callback(_start_spin)
	tl.tween_interval(5.0)
	tl.tween_callback(_release_earth)
	tl.tween_interval(5.0)
	tl.tween_callback(_drop_sock)
	tl.tween_interval(4.5)
	tl.tween_callback(finish)


func _drop_machine() -> void:
	_say("Bis ein kleiner Waschsalon groß wurde. Sehr groß.")
	var t := create_tween()
	t.tween_property(_machine, "position:y", 0.0, 1.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(camera, "position", Vector3(0, 1.5, 24), 1.5)
	Sfx.play("thud")


## Tür auf, Erde rein, Tür zu.
func _swallow_earth() -> void:
	var t := create_tween()
	t.tween_property(_door, "rotation:y", -1.9, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_earth, "position", Vector3(0, -0.6, -2.5), 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(_earth, "scale", Vector3.ONE * 0.85, 1.0)
	t.tween_property(_door, "rotation:y", 0.0, 0.4)
	Sfx.play("splash")


func _start_spin() -> void:
	_say("SCHLEUDERGANG!")
	_shaking = true
	Sfx.play("spin")
	_spawn_bubbles()


func _release_earth() -> void:
	_shaking = false
	_machine.position = Vector3.ZERO
	_dirt.visible = false
	_orbit.visible = false
	_clean.visible = true
	var t := create_tween()
	t.tween_property(_door, "rotation:y", -1.9, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_earth, "position", Vector3(0, 1.5, 7.0), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_earth, "scale", Vector3.ONE, 0.9)
	Sfx.play("fanfare")
	_say("Blitzsauber! Die ganze Welt trägt frische Klamotten.")


func _drop_sock() -> void:
	_say("Na ja … fast. Eine Socke bleibt für immer verschollen.")
	_sock.visible = true
	var t := create_tween()
	t.tween_property(_sock, "position", Vector3(0.3, 1.6, 22.5), 3.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_sock, "rotation", Vector3(0.4, 4.0, 0.6), 3.0)


func _process(delta: float) -> void:
	_time += delta
	if _earth:
		_earth.rotation.y += delta * (6.0 if _shaking else 0.3)
		if _shaking:
			_earth.rotation.z += delta * 9.0
	if _orbit:
		_orbit.rotation.y -= delta * 0.5
	if _shaking and _machine:
		_machine.position = Vector3(sin(_time * 47.0) * 0.25, absf(sin(_time * 31.0)) * 0.3, cos(_time * 53.0) * 0.1)
		_machine.rotation.z = sin(_time * 40.0) * 0.02
	elif _machine:
		_machine.rotation.z = 0.0
	if _clean and _clean.visible:
		for p in _clean.get_children():
			if p.has_meta("jump"):
				var phase: float = _time * 6.0 + p.get_meta("jump")
				p.scale = Vector3.ONE * (1.0 + absf(sin(phase)) * 0.25)


func _spawn_bubbles() -> void:
	for i in 40:
		var b := _Toon.sphere(self, randf_range(0.2, 0.6), Color(0.85, 0.95, 1.0, 0.7), Vector3(randf_range(-5, 5), randf_range(-4, 2), 5.0))
		(b.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var tw := create_tween()
		tw.tween_interval(randf() * 3.5)
		tw.tween_property(b, "position", b.position + Vector3(randf_range(-2, 2), randf_range(8, 14), randf_range(0, 6)), 2.5)
		tw.parallel().tween_property(b, "scale", Vector3.ONE * 1.6, 2.5)
		tw.tween_callback(b.queue_free)


func _say(text: String) -> void:
	_caption.text = text


## Sofort beenden (Überspringen oder Ende).
func finish() -> void:
	if _done:
		return
	_done = true
	remove_from_group("open_menu")
	finished.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		finish()
