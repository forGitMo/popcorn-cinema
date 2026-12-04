class_name TrashCan
extends StaticBody3D
## Mülleimer: Popcorn, das oben hineinfliegt, bringt Geld (mit Fabrik rutscht es
## stattdessen in den Keller und bringt dort mehr).
## Spieler können außerdem ihre Hand direkt davor ausleeren (Taste E).

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Layers := preload("res://scripts/layers.gd")
const _Popcorn := preload("res://scripts/popcorn.gd")
const _Toon := preload("res://scripts/toon.gd")

const HEIGHT := 1.0

## Aus welchem Saal das Popcorn kommt (bestimmt den Preis). Setzt der Saal.
var hall_index := 0
const RADIUS := 0.45

var _label: Label3D
var _chute: MeshInstance3D


func _ready() -> void:
	add_to_group("trash_can")
	add_to_group("interactable")
	collision_layer = _Layers.WORLD
	collision_mask = 0

	var body := CylinderMesh.new()
	body.top_radius = RADIUS
	body.bottom_radius = RADIUS * 0.82
	body.height = HEIGHT
	_Toon.mesh(self, body, Color(0.2, 0.62, 0.38), Vector3(0, HEIGHT / 2.0, 0))
	var rim := TorusMesh.new()
	rim.inner_radius = RADIUS - 0.05
	rim.outer_radius = RADIUS + 0.05
	_Toon.mesh(self, rim, Color(0.15, 0.45, 0.28), Vector3(0, HEIGHT, 0))
	var hole := CylinderMesh.new()
	hole.top_radius = RADIUS - 0.04
	hole.bottom_radius = RADIUS - 0.04
	hole.height = 0.02
	_Toon.mesh(self, hole, Color(0.05, 0.05, 0.05), Vector3(0, HEIGHT - 0.005, 0))

	_label = Label3D.new()
	_label.font_size = 48
	_label.outline_size = 12
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, HEIGHT + 0.6, 0)
	add_child(_label)
	# Rutsche in den Keller (sichtbar, sobald die Fabrik gekauft ist).
	var tube := CylinderMesh.new()
	tube.top_radius = 0.16
	tube.bottom_radius = 0.16
	tube.height = 0.7
	_chute = _Toon.mesh(self, tube, Color(0.75, 0.75, 0.8), Vector3(RADIUS + 0.12, 0.35, 0))
	GameState.upgrades_changed.connect(_refresh_label)
	_refresh_label()

	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS
	cyl.height = HEIGHT
	shape.shape = cyl
	shape.position.y = HEIGHT / 2.0
	add_child(shape)

	# Fangbereich oberhalb der Öffnung (großzügig, damit Werfen Spaß macht).
	var catch_area := Area3D.new()
	catch_area.collision_layer = 0
	catch_area.collision_mask = _Layers.POPCORN
	catch_area.position.y = HEIGHT + 0.15
	var catch_shape := CollisionShape3D.new()
	var catch_cyl := CylinderShape3D.new()
	catch_cyl.radius = RADIUS + 0.15
	catch_cyl.height = 0.5
	catch_shape.shape = catch_cyl
	catch_area.add_child(catch_shape)
	add_child(catch_area)
	catch_area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not multiplayer.is_server():
		return
	if body is _Popcorn and not body.collected:
		body.collect(self)
		_pay(1)


## Nur auf dem Host: ein Spieler leert seine Hand aus.
func deposit(count: int) -> void:
	if count > 0:
		_pay(count)


func _pay(count: int) -> void:
	var amount := GameState.popcorn_disposed(count, hall_index)
	_show_pay.rpc(amount)


@rpc("authority", "call_local", "reliable")
func _show_pay(amount: int) -> void:
	_float_text("+%d $" % amount if amount > 0 else "↓ Keller")
	_burst()
	Sfx.play("pay", global_position + Vector3.UP)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(1.12, 0.9, 1.12), 0.06)
	tween.tween_property(self, "scale", Vector3.ONE, 0.12)


func _refresh_label() -> void:
	_label.text = "MÜLL ↓ FABRIK" if GameState.factory_active() else "MÜLL"
	_chute.visible = GameState.factory_active()


func _float_text(text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.outline_size = 16
	label.modulate = Color(1.0, 0.9, 0.2)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(randf_range(-0.2, 0.2), HEIGHT + 0.9, 0)
	add_child(label)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 1.0, 0.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.8)
	tween.chain().tween_callback(label.queue_free)


## Kleiner Popcorn-Konfetti-Ausbruch über der Öffnung.
func _burst() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = 12
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _Toon.mat(Color(1.0, 0.85, 0.3), 0.5)
	p.mesh = mesh
	p.position.y = HEIGHT + 0.1
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
