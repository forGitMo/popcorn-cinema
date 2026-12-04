extends Node3D
## Spielszene, die Open World: Mitarbeiterraum und Foyer sind immer da, die Säle
## werden geladen, sobald jemand hineingeht, und entladen, wenn alle draußen sind
## (ihr Stand wird gemerkt). Spawnt die Spieler (Host) und verbindet HUD, Shop und
## Charakter-Editor mit der eigenen Figur.
##
## Startet das Netzwerk selbst (Net.start), damit Clients die Szene schon geladen
## haben, bevor der Host ihnen Spieler und Popcorn schickt.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _BuildTool := preload("res://scripts/build_tool.gd")
const _Cellar := preload("res://scripts/cellar.gd")
const _CharacterCreator := preload("res://scripts/character_creator.gd")
const _EndingScreen := preload("res://scripts/ending_screen.gd")
const _Hall := preload("res://scripts/hall.gd")
const _Hud := preload("res://scripts/hud.gd")
const _Lobby := preload("res://scripts/lobby.gd")
const _Locations := preload("res://scripts/locations.gd")
const _PauseMenu := preload("res://scripts/pause_menu.gd")
const _Player := preload("res://scripts/player.gd")
const _ShopUI := preload("res://scripts/shop_ui.gd")
const _StaffRoom := preload("res://scripts/staff_room.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const MENU_SCENE := "res://scenes/menu.tscn"

## So lange darf ein Saal leer stehen, bevor er entladen wird.
const UNLOAD_AFTER := 3.0

var staff_room: _StaffRoom
var lobby: _Lobby
var cellar: _Cellar
## Geladene Säle: Index → Hall.
var halls := {}
## Ort der eigenen Figur: StaffRoom, Lobby, Cellar oder Hall.
var location: Node3D:
	get:
		return zone_node(player.zone) if player else staff_room
## Saal der eigenen Figur (null außerhalb der Säle).
var hall: _Hall:
	get:
		return halls.get(player.zone) if player else null
## Die auf diesem Rechner gesteuerte Figur (null, bis sie gespawnt ist).
var player: _Player
var shop_ui: _ShopUI
## Bau-Modus der eigenen Figur (Bänder, Saugrohre, Mülleimer im Saal).
var build_tool: _BuildTool
var creator: _CharacterCreator
## Beim Spielstart den Charakter-Editor öffnen (Tests schalten das ab).
var open_creator_on_start := DisplayServer.get_name() != "headless"
var hud: _Hud
var pause_menu: _PauseMenu
var players_root: Node3D
var _player_spawner: MultiplayerSpawner
var _spawned_count := 0
var _ending_shown := false
var _empty_time := {}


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
		GameState.save_game()
	else:
		GameState.reset()
	_ending_shown = GameState.finale == GameState.Finale.DONE

	add_to_group("game")
	GameState.before_save = snapshot_halls
	_build_world()
	GameState.world_changed.connect(_sync_halls)
	GameState.finale_changed.connect(_on_finale_changed)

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
	pause_menu = _PauseMenu.new()
	pause_menu.leave_action = _back_to_menu
	add_child(pause_menu)
	pause_menu.closed.connect(func(): if player: player.input_enabled = true)
	shop_ui = _ShopUI.new()
	add_child(shop_ui)
	shop_ui.closed.connect(func(): if player: player.input_enabled = true)
	creator = _CharacterCreator.new()
	add_child(creator)
	creator.closed.connect(func(): if player: player.input_enabled = true)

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
	_player_spawner.spawn({"id": id, "name": player_name, "color": _spawned_count, "pos": staff_room.player_spawn_point() + _spawn_offset(_spawned_count)})
	_spawned_count += 1


func _spawn_offset(i: int) -> Vector3:
	return Vector3((i % 3 - 1) * 1.5, 0, (i / 3) * 1.5)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.03, 0.08)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.52, 0.65)
	e.ambient_light_energy = 0.95
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 0.35
	env.environment = e
	add_child(env)
	staff_room = _StaffRoom.new()
	staff_room.name = "StaffRoom"
	staff_room.position = _Locations.zone_origin(_Locations.STAFF)
	add_child(staff_room)
	lobby = _Lobby.new()
	lobby.name = "Lobby"
	lobby.position = _Locations.zone_origin(_Locations.LOBBY)
	add_child(lobby)
	cellar = _Cellar.new()
	cellar.name = "Cellar"
	cellar.position = _Locations.zone_origin(_Locations.CELLAR)
	add_child(cellar)
	_sync_halls()


func zone_node(zone: int) -> Node3D:
	match zone:
		_Locations.STAFF:
			return staff_room
		_Locations.LOBBY:
			return lobby
		_Locations.CELLAR:
			return cellar
	return halls.get(zone)


## Säle laden bzw. entladen, wie der Host es sagt (GameState.active_halls).
func _sync_halls() -> void:
	for i in halls.keys():
		if not GameState.active_halls.has(i):
			var h: _Hall = halls[i]
			halls.erase(i)
			remove_child(h)
			h.queue_free()
	for i in GameState.active_halls:
		_load_hall(i)


func _load_hall(i: int) -> _Hall:
	if halls.has(i):
		return halls[i]
	var h := _Hall.new()
	h.setup(i)
	h.name = "Hall%d" % i
	h.position = _Locations.zone_origin(i)
	halls[i] = h
	add_child(h)
	return h


## Nur auf dem Host: Figur `p` will durch eine Tür nach `target`.
func travel(p: _Player, target: int) -> void:
	if target != _Locations.STAFF and target != _Locations.LOBBY and target != _Locations.CELLAR and (target < 0 or target >= _Locations.HALLS.size()):
		return
	var from := p.zone
	if target >= 0:
		_load_hall(target)
		_empty_time.erase(target)
		var list := GameState.active_halls.duplicate()
		if not list.has(target):
			list.append(target)
		GameState.set_active_halls(list)
	p.zone = target
	var node := zone_node(target)
	var pos: Vector3 = node.arrival_point(from) + _spawn_offset(p.color_index) * 0.5
	var yaw := 0.0
	if target == _Locations.LOBBY:
		yaw = 0.0 if from >= 0 else PI
	p.teleport.rpc_id(p.get_multiplayer_authority(), pos, yaw)


func _process(delta: float) -> void:
	if not multiplayer.is_server() or players_root == null:
		return
	# Leere Säle nach kurzer Zeit entladen und ihren Stand merken.
	var changed := false
	var list := GameState.active_halls.duplicate()
	for i in GameState.active_halls:
		var occupied := false
		for p in players_root.get_children():
			if p.zone == i:
				occupied = true
				break
		if occupied:
			_empty_time.erase(i)
			continue
		_empty_time[i] = _empty_time.get(i, 0.0) + delta
		if _empty_time[i] >= UNLOAD_AFTER and halls.has(i) and halls[i]._started:
			GameState.hall_states[i] = halls[i].save_state()
			list.erase(i)
			_empty_time.erase(i)
			changed = true
	if changed:
		GameState.set_active_halls(list)
		GameState.save_game()


## Nur auf dem Host: Stand der geladenen Säle für den Spielstand merken.
func snapshot_halls() -> void:
	if multiplayer.is_server():
		for i in halls:
			if halls[i]._started:
				GameState.hall_states[i] = halls[i].save_state()


func _on_finale_changed() -> void:
	if GameState.finale == GameState.Finale.DONE and not _ending_shown:
		_ending_shown = true
		Sfx.play("fanfare")
		var ending := _EndingScreen.new()
		ending.menu_action = _back_to_menu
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
	if open_creator_on_start:
		_open_creator()
	p.pause_requested.connect(_open_pause)


func _open_pause() -> void:
	player.input_enabled = false
	pause_menu.open_menu()


func _open_creator() -> void:
	player.input_enabled = false
	creator.open_creator(player)


func _open_shop(lines: Array = _Upgrades.LINE_ORDER, title := "Kino-Shop") -> void:
	player.input_enabled = false
	shop_ui.open_shop(lines, title)


func _back_to_menu(reason: String = "") -> void:
	GameState.save_game()
	GameState.before_save = Callable()
	GameState.saving_enabled = false
	Net.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var menu_message := reason
	get_tree().root.set_meta("menu_message", menu_message)
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
