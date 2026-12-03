extends Node3D
## Spielszene: baut den Saal, spawnt die Spieler (Host) und verbindet HUD und Shop
## mit der eigenen Figur.
##
## Startet das Netzwerk selbst (Net.start), damit Clients die Szene schon geladen
## haben, bevor der Host ihnen Spieler und Popcorn schickt.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const MENU_SCENE := "res://scenes/menu.tscn"

var hall: Hall
## Die auf diesem Rechner gesteuerte Figur (null, bis sie gespawnt ist).
var player: Player
var shop_ui: ShopUI
var hud: Hud
var pause_menu: PauseMenu
var players_root: Node3D
var _player_spawner: MultiplayerSpawner
var _spawned_count := 0
var _ending_shown := false
var _finale_announced := false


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
	_finale_announced = GameState.finale != GameState.Finale.NONE

	_build_hall()
	GameState.upgrades_changed.connect(_on_upgrades_changed)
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

	hud = Hud.new()
	add_child(hud)
	pause_menu = PauseMenu.new()
	pause_menu.leave_action = _back_to_menu
	add_child(pause_menu)
	pause_menu.closed.connect(func(): if player: player.input_enabled = true)
	shop_ui = ShopUI.new()
	add_child(shop_ui)
	shop_ui.closed.connect(func(): if player: player.input_enabled = true)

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
	_player_spawner.spawn({"id": id, "name": player_name, "color": _spawned_count, "pos": hall.player_spawn_point() + _spawn_offset(_spawned_count)})
	_spawned_count += 1


func _spawn_offset(i: int) -> Vector3:
	return Vector3((i % 3 - 1) * 1.5, 0, (i / 3) * 1.5)


## Saal (neu) bauen. Läuft auf allen Rechnern gleich, Popcorn und Drohnen schickt der Host.
func _build_hall() -> void:
	if hall:
		remove_child(hall)
		hall.queue_free()
	hall = Hall.new()
	hall.setup(GameState.levels.hall)
	hall.name = "Hall"
	add_child(hall)
	move_child(hall, 0)


func _on_upgrades_changed() -> void:
	if hall and GameState.levels.hall != hall.location_index:
		Sfx.play("move")
		_build_hall()
		# Jeder bringt seine eigene Figur in den neuen Saal.
		if player:
			player.global_position = hall.player_spawn_point() + _spawn_offset(player.color_index)
			player.velocity = Vector3.ZERO


func _on_finale_changed() -> void:
	if GameState.finale == GameState.Finale.RUNNING and not _finale_announced:
		_finale_announced = true
		Sfx.play("fanfare")
	if GameState.finale == GameState.Finale.DONE and not _ending_shown:
		_ending_shown = true
		Sfx.play("fanfare")
		var ending := EndingScreen.new()
		ending.menu_action = _back_to_menu
		add_child(ending)


func _create_player(data: Dictionary) -> Node:
	var p: Player = PLAYER_SCENE.instantiate()
	p.name = str(data.id)
	p.display_name = data.name
	p.color_index = data.color
	p.position = data.pos
	return p


func _remove_player(id: int) -> void:
	var p := players_root.get_node_or_null(str(id))
	if p:
		p.queue_free()


func _on_player_entered(node: Node) -> void:
	if node.name == str(multiplayer.get_unique_id()):
		_bind_local_player.call_deferred(node)


func _bind_local_player(p: Player) -> void:
	player = p
	hud.bind_player(p)
	p.shop_requested.connect(_open_shop)
	p.pause_requested.connect(_open_pause)


func _open_pause() -> void:
	player.input_enabled = false
	pause_menu.open_menu()


func _open_shop() -> void:
	player.input_enabled = false
	shop_ui.open_shop()


func _back_to_menu(reason: String = "") -> void:
	GameState.save_game()
	GameState.saving_enabled = false
	Net.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var menu_message := reason
	get_tree().root.set_meta("menu_message", menu_message)
	get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
