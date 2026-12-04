extends Node
## Globaler Spielzustand (Autoload "GameState").
## Hält Geld und Werte, die in allen Szenen gebraucht werden.
## Später (Multiplayer) liegt die Wahrheit hier beim Host.

signal money_changed(new_amount: int)

## Geld pro Popcorn, das im Mülleimer landet.
const POPCORN_VALUE := 1

var money: int = 0


func _ready() -> void:
	_setup_input()


func add_money(amount: int) -> void:
	money += amount
	money_changed.emit(money)


func can_afford(cost: int) -> bool:
	return money >= cost


func spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	money -= cost
	money_changed.emit(money)
	return true


## Tastenbelegung im Code, damit project.godot lesbar bleibt.
## Physische Tasten, damit WASD auch auf QWERTZ/AZERTY an derselben Stelle liegt.
func _setup_input() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("jump", KEY_SPACE)
	_add_key("dump", KEY_E)
	_add_mouse("grab", MOUSE_BUTTON_LEFT)
	_add_mouse("throw", MOUSE_BUTTON_RIGHT)


func _add_key(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _add_mouse(action: StringName, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
