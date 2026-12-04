extends Node3D
## Einstiegsszene: baut den Saal, setzt den Spieler hinein und verbindet das HUD.

const PLAYER_SCENE := preload("res://scenes/player.tscn")

var hall: Hall
var player: Player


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

	if not DisplayServer.get_name() == "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
