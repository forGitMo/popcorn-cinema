extends Node3D
## Einstiegsszene: baut den Saal, setzt den Spieler hinein und verbindet das HUD.

const PLAYER_SCENE := preload("res://scenes/player.tscn")

var hall: Hall
var player: Player
var shop_ui: ShopUI


func _ready() -> void:
	hall = Hall.new()
	hall.name = "Hall"
	add_child(hall)

	player = PLAYER_SCENE.instantiate()
	player.name = "Player"
	hall.add_child(player)
	player.global_position = hall.player_spawn_point()
	player.camera.current = true

	var hud := Hud.new()
	add_child(hud)
	hud.bind_player(player)

	shop_ui = ShopUI.new()
	add_child(shop_ui)
	player.shop_requested.connect(_open_shop)
	shop_ui.closed.connect(func(): player.input_enabled = true)

	if not DisplayServer.get_name() == "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_shop() -> void:
	player.input_enabled = false
	shop_ui.open_shop()
