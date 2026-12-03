extends Node
## Globaler Spielzustand (Autoload "GameState").
## Hält Geld und Werte, die in allen Szenen gebraucht werden.
## Im Koop hat der Host die Wahrheit: Nur er ändert Geld und Upgrades und
## schickt den neuen Stand an alle (`_sync_state`). Clients fragen per `request_buy` an.

signal money_changed(new_amount: int)
signal upgrades_changed

## Geld pro Popcorn, das im Mülleimer landet.
const POPCORN_VALUE := 1

var money: int = 0
## Aktuelle Stufe pro Upgrade-Linie (siehe Upgrades.LINES).
var levels := {"tool": 0, "container": 0, "audience": 0}


func _ready() -> void:
	_setup_input()
	multiplayer.peer_connected.connect(_on_peer_connected)


## Neues Spiel: alles auf Anfang.
func reset() -> void:
	money = 0
	for line in levels:
		levels[line] = 0
	money_changed.emit(money)
	upgrades_changed.emit()


## Nur auf dem Host aufrufen.
func add_money(amount: int) -> void:
	money += amount
	money_changed.emit(money)
	_broadcast()


func can_afford(cost: int) -> bool:
	return money >= cost


func spend(cost: int) -> bool:
	if not can_afford(cost):
		return false
	money -= cost
	money_changed.emit(money)
	_broadcast()
	return true


## Werte der aktuellen Stufe einer Linie, z. B. current("tool").radius.
func current(line: String) -> Dictionary:
	return Upgrades.LINES[line][levels[line]]


## Nächste Stufe oder leeres Dictionary, wenn alles gekauft ist.
func next_upgrade(line: String) -> Dictionary:
	var stages: Array = Upgrades.LINES[line]
	var nxt: int = levels[line] + 1
	return stages[nxt] if nxt < stages.size() else {}


## Nur auf dem Host. Clients nehmen `request_buy`.
func buy(line: String) -> bool:
	if not Upgrades.LINES.has(line):
		return false
	var nxt := next_upgrade(line)
	if nxt.is_empty() or not spend(nxt.cost):
		return false
	levels[line] += 1
	upgrades_changed.emit()
	_broadcast()
	return true


## Kaufen von jedem Spieler aus: geht als Anfrage an den Host.
func request_buy(line: String) -> void:
	_server_buy.rpc_id(1, line)


@rpc("any_peer", "call_local", "reliable")
func _server_buy(line: String) -> void:
	if multiplayer.is_server():
		buy(line)


func _broadcast() -> void:
	if multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_sync_state.rpc(money, levels)


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_sync_state.rpc_id(id, money, levels)


@rpc("authority", "call_remote", "reliable")
func _sync_state(new_money: int, new_levels: Dictionary) -> void:
	money = new_money
	var changed := new_levels != levels
	levels = new_levels.duplicate()
	money_changed.emit(money)
	if changed:
		upgrades_changed.emit()


## Tastenbelegung im Code, damit project.godot lesbar bleibt.
## Physische Tasten, damit WASD auch auf QWERTZ/AZERTY an derselben Stelle liegt.
func _setup_input() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("jump", KEY_SPACE)
	_add_key("interact", KEY_E)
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
