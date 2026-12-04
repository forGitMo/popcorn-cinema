extends Node
## Entwickler-Werkzeug: startet das Spiel, wartet kurz und speichert ein Bildschirmfoto.
##   godot res://tests/screenshot.tscn -- out=/pfad/bild.png [demo] [korb=1] [carry=3]
##     [x=0] [z=0] [yaw=0] [pitch=-0.3] [shop] [build] [creator] [guests=3] [size=2]
##     [cutscene=12] [ending] [wait=2] [sinkdone] [dirty]

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Appearance := preload("res://scripts/appearance.gd")
const _Cutscene := preload("res://scripts/cutscene.gd")
const _Factory := preload("res://scripts/factory.gd")
const _Laundry := preload("res://scripts/laundry.gd")
const _Machines := preload("res://scripts/machines.gd")
const _Player := preload("res://scripts/player.gd")

const K := _Machines.Kind


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	Net.use_save = false
	Net.configure(Net.Mode.OFFLINE)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.open_creator_on_start = false
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.5).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player: _Player = main.player
	var f: _Factory = main.factory
	GameState.levels.korb = int(args.get("korb", "0"))
	GameState.levels.gebaeude = int(args.get("size", "0"))
	GameState.levels.strom = int(args.get("strom", "0"))
	GameState.levels.kunden = int(args.get("kunden", "0"))
	GameState.add_money(int(args.get("money", "0")))
	GameState.upgrades_changed.emit()
	if args.has("demo"):
		_build_demo(f)
	var carry := PackedInt32Array()
	for i in int(args.get("carry", "0")):
		carry.append(_Laundry.code(i % 4, i % 5))
	player.carried = carry
	if args.has("sinkdone"):
		f.buildings[Vector2i(-1, 0)].items = [[_Laundry.code(1, _Laundry.State.WASHED), 1.0]]
	if args.has("dirty"):
		player.carried = PackedInt32Array([_Laundry.code(0, 0), _Laundry.code(1, 0)])
	for i in int(args.get("guests", "0")):
		main.spawn_player(100 + i, ["Lea", "Tom", "Mia", "Ben", "Ida"][i % 5])
		var guest: _Player = main.players_root.get_node(str(100 + i))
		guest.global_position = Vector3(-1.5 + i * 1.6, 0.1, -1.0 - i * 0.5)
		guest.rotation.y = PI + 0.4 * (i - 1)
		seed(i * 7 + 3)
		guest.appearance = _Appearance.random()
		guest.carried = PackedInt32Array([_Laundry.code(i % 4, 4), _Laundry.code((i + 1) % 4, 4)])
	await get_tree().process_frame
	player.global_position = Vector3(float(args.get("x", "0")), 0.1, float(args.get("z", "3.5")))
	player.rotation.y = deg_to_rad(float(args.get("yaw", "0")))
	player._camera_pivot.rotation.x = float(args.get("pitch", "-0.3"))
	if args.has("shop"):
		main._open_shop()
	if args.has("build"):
		main.build_tool.set_active(true)
	if args.has("creator"):
		main._open_creator()
	if args.has("work"):
		player.working = true
		player._work_hold = 999.0
	if args.has("cutscene"):
		main.play_finale()
		await get_tree().create_timer(float(args.cutscene)).timeout
	if args.has("ending"):
		main._show_ending()
	await get_tree().create_timer(float(args.get("wait", "2.0"))).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(args.get("out", "user://screenshot.png"))
	get_tree().quit()


## Kleine Anlage: Annahme → Waschmaschine → Trockner → Bügelbrett → Bänder → Ausgabe.
func _build_demo(f: _Factory) -> void:
	GameState.add_money(100000)
	GameState.levels.strom = maxi(GameState.levels.strom, 2)
	f.request_build(K.BELT, Vector2i(-4, 2), 0)
	f.request_build(K.WASHER, Vector2i(-4, 1), 1)
	f.request_build(K.BELT, Vector2i(-3, 1), 1)
	f.request_build(K.DRYER, Vector2i(-2, 1), 1)
	f.request_build(K.BELT, Vector2i(-1, 1), 1)
	f.request_build(K.PRESS, Vector2i(0, 1), 1)
	f.request_build(K.BELT, Vector2i(1, 1), 1)
	f.request_build(K.FOLDER, Vector2i(2, 1), 1)
	f.request_build(K.BELT, Vector2i(3, 1), 2)
	f.request_build(K.BELT, Vector2i(3, 2), 2)
	f.request_build(K.LINE, Vector2i(-2, -2), 2)
	f.request_build(K.BOARD, Vector2i(0, -2), 2)
	f.request_build(K.TABLE, Vector2i(2, -2), 2)
	f.buildings[Vector2i(-4, 3)].timer = 100.0
	f.buildings[Vector2i(-2, -2)].items = [[_Laundry.code(1, 1), 0.3], [_Laundry.code(0, 1), 0.5], [_Laundry.code(2, 1), 0.7]]
	f.buildings[Vector2i(0, -2)].items = [[_Laundry.code(3, 2), 0.4]]
	f.buildings[Vector2i(2, -2)].items = [[_Laundry.code(1, 3), 0.6]]
	for i in 6:
		f.buildings[Vector2i(-4, 3)].items.append([_Laundry.random_dirty(3, RandomNumberGenerator.new()), 1.0])
	for i in 400:
		f.tick(0.05)
