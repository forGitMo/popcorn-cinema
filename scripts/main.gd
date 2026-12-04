extends Node3D
## Spielszene: der Waschsalon (wächst bis zum Wäscherei-Imperium) mit Straße drumherum.
## Spawnt die Spieler (Host) und verbindet HUD, Shop, Bau-Modus und Charakter-Editor
## mit der eigenen Figur. Sind alle Upgrades gemaxed, läuft das Abschluss-Video.
##
## Startet das Netzwerk selbst (Net.start), damit Gäste die Szene schon geladen
## haben, bevor der Host ihnen Spieler und Anlage schickt.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _BuildTool := preload("res://scripts/build_tool.gd")
const _CharacterCreator := preload("res://scripts/character_creator.gd")
const _Cutscene := preload("res://scripts/cutscene.gd")
const _EndingScreen := preload("res://scripts/ending_screen.gd")
const _Factory := preload("res://scripts/factory.gd")
const _Hud := preload("res://scripts/hud.gd")
const _Laundromat := preload("res://scripts/laundromat.gd")
const _PauseMenu := preload("res://scripts/pause_menu.gd")
const _Player := preload("res://scripts/player.gd")
const _ShopUI := preload("res://scripts/shop_ui.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const MENU_SCENE := "res://scenes/menu.tscn"

var laundromat: _Laundromat
var factory: _Factory
## Die auf diesem Rechner gesteuerte Figur (null, bis sie gespawnt ist).
var player: _Player
var shop_ui: _ShopUI
## Bau-Modus der eigenen Figur.
var build_tool: _BuildTool
var creator: _CharacterCreator
## Beim Spielstart den Charakter-Editor öffnen (Tests schalten das ab).
var open_creator_on_start := DisplayServer.get_name() != "headless"
var hud: _Hud
var pause_menu: _PauseMenu
var cutscene: _Cutscene
var players_root: Node3D
var _player_spawner: MultiplayerSpawner
var _spawned_count := 0
var _ending_shown := false


func _ready() -> void:
	var error := Net.start()
	if error != "":
		_back_to_menu(error)
		return
	if multiplayer.is_server():
		if Net.use_save and not Net.new_game:
			GameState.load_game()
		else:
			GameState.reset()
		GameState.saving_enabled = Net.use_save
	else:
		GameState.reset()
	_ending_shown = GameState.finale == GameState.Finale.DONE

	add_to_group("game")
	_build_world()
	if multiplayer.is_server():
		if GameState.factory_data.is_empty():
			factory.setup_default()
		else:
			factory.load_list(GameState.factory_data)
		GameState.before_save = func(): GameState.factory_data = factory.to_list()
		GameState.save_game()
	GameState.finale_changed.connect(_on_finale_changed)
	GameState.upgrades_changed.connect(_on_upgrades_changed)

	players_root = Node3D.new()
	players_root.name = "Players"
	add_child(players_root)
	players_root.child_entered_tree.connect(_on_player_entered)
	_player_spawner = MultiplayerSpawner.new()
	_player_spawner.name = "PlayerSpawner"
	add_child(_player_spawner)
	_player_spawner.spawn_path = _player_spawner.get_path_to(players_root)
	_player_spawner.spawn_function = _create_player

	hud = _Hud.new()
	add_child(hud)
	hud.bind_factory(factory)
	pause_menu = _PauseMenu.new()
	pause_menu.leave_action = _back_to_menu
	add_child(pause_menu)
	pause_menu.closed.connect(_resume_input)
	shop_ui = _ShopUI.new()
	add_child(shop_ui)
	shop_ui.closed.connect(_resume_input)
	creator = _CharacterCreator.new()
	add_child(creator)
	creator.closed.connect(_resume_input)

	Net.session_ended.connect(_back_to_menu)
	Net.connection_failed.connect(_back_to_menu)
	if multiplayer.is_server():
		Net.player_registered.connect(spawn_player)
		Net.player_left.connect(_remove_player)
		spawn_player(multiplayer.get_unique_id(), Net.player_name)

	if not DisplayServer.get_name() == "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Nur auf dem Host: neue Figur für einen Spieler, wird an alle repliziert.
func spawn_player(id: int, player_name: String) -> void:
	if players_root.has_node(str(id)):
		return
	_player_spawner.spawn({"id": id, "name": player_name, "color": _spawned_count, "pos": laundromat.player_spawn_point() + _spawn_offset(_spawned_count)})
	_spawned_count += 1


func _spawn_offset(i: int) -> Vector3:
	return Vector3((i % 3 - 1) * 1.2, 0, (i / 3) * 1.2)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.6, 0.95)
	sky_mat.sky_horizon_color = Color(0.75, 0.88, 1.0)
	sky_mat.ground_horizon_color = Color(0.7, 0.85, 0.95)
	sky_mat.ground_bottom_color = Color(0.4, 0.55, 0.4)
	sky.sky_material = sky_mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.85)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.25
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(30), 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	laundromat = _Laundromat.new()
	laundromat.name = "Laundromat"
	add_child(laundromat)
	factory = laundromat.factory


func _on_upgrades_changed() -> void:
	if hud and GameState.world_progress() > 0.0 and not GameState.all_maxed():
		hud.show_banner("%d %% der Welt sauber!" % int(round(GameState.world_progress() * 100.0)))


func _on_finale_changed() -> void:
	if GameState.finale == GameState.Finale.DONE and not _ending_shown:
		_ending_shown = true
		play_finale()


## Abschluss-Video, danach Abspann mit Statistik.
func play_finale() -> void:
	if build_tool:
		build_tool.set_active(false)
	shop_ui.close_shop()
	if player:
		player.input_enabled = false
	hud.visible = false
	cutscene = _Cutscene.new()
	cutscene.name = "Cutscene"
	add_child(cutscene)
	cutscene.finished.connect(_show_ending)


func _show_ending() -> void:
	cutscene = null
	var ending := _EndingScreen.new()
	ending.menu_action = _back_to_menu
	ending.continued.connect(func():
		hud.visible = true
		if player:
			player.camera.current = true
			player.input_enabled = true)
	add_child(ending)


func _create_player(data: Dictionary) -> Node:
	var p: _Player = PLAYER_SCENE.instantiate()
	p.name = str(data.id)
	p.display_name = data.name
	p.color_index = data.color
	p.appearance = data.get("appearance", {})
	p.position = data.pos
	return p


func _remove_player(id: int) -> void:
	var p := players_root.get_node_or_null(str(id))
	if p:
		p.queue_free()


func _on_player_entered(node: Node) -> void:
	if node.name == str(multiplayer.get_unique_id()):
		_bind_local_player.call_deferred(node)


func _bind_local_player(p: _Player) -> void:
	player = p
	hud.bind_player(p)
	p.shop_requested.connect(_open_shop)
	build_tool = _BuildTool.new()
	build_tool.name = "BuildTool"
	build_tool.player = p
	add_child(build_tool)
	p.wardrobe_requested.connect(_open_creator)
	if not Settings.appearance.is_empty():
		p.request_appearance(Settings.appearance)
	if cutscene:
		p.input_enabled = false
	elif open_creator_on_start:
		_open_creator()
	p.pause_requested.connect(_open_pause)


func _resume_input() -> void:
	if player and cutscene == null:
		player.input_enabled = true


func _open_pause() -> void:
	player.input_enabled = false
	pause_menu.open_menu()


func _open_creator() -> void:
	player.input_enabled = false
	creator.open_creator(player)


func _open_shop(lines: Array = _Upgrades.LINE_ORDER, title := "Büro: Upgrades") -> void:
	if build_tool:
		build_tool.set_active(false)
	player.input_enabled = false
	shop_ui.open_shop(lines, title)


func _back_to_menu(reason: String = "") -> void:
	GameState.save_game()
	GameState.before_save = Callable()
	GameState.saving_enabled = false
	Net.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().root.set_meta("menu_message", reason)
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
