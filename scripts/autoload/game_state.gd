extends Node
## Globaler Spielzustand (Autoload "GameState").
## Hält Geld und Werte, die in allen Szenen gebraucht werden.
## Im Koop hat der Host die Wahrheit: Nur er ändert Geld und Upgrades und
## schickt den neuen Stand an alle (`_sync_state`). Clients fragen per `request_buy` an.

signal money_changed(new_amount: int)
signal upgrades_changed
## Finale-Status hat sich geändert (siehe `finale`).
signal finale_changed

enum Finale { NONE, RUNNING, DONE }

const SAVE_PATH := "user://savegame.json"
const AUTOSAVE_SECONDS := 20.0

var money: int = 0
## Aktuelle Stufe pro Upgrade-Linie (siehe Upgrades.LINES). "hall" = aktueller Saal.
var levels := {"tool": 0, "container": 0, "audience": 0, "drones": 0, "hall": 0}
## Insgesamt weggeworfenes Popcorn (für die Statistik am Ende).
var total_popcorn: int = 0
## Gespielte Sekunden in diesem Spielstand.
var play_time: float = 0.0
var finale := Finale.NONE
## Wie viel Popcorn im Finale noch fehlt (vom Host gezählt).
var finale_remaining: int = 0

var _autosave_timer := 0.0
## Nur der Host (oder offline) speichert, und nur während eines laufenden Spiels.
var saving_enabled := false


func _ready() -> void:
	_setup_input()
	multiplayer.peer_connected.connect(_on_peer_connected)


func _process(delta: float) -> void:
	if not saving_enabled:
		return
	play_time += delta
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_SECONDS:
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and saving_enabled:
		save_game()


## Neues Spiel: alles auf Anfang.
func reset() -> void:
	from_dict({})


## Geld pro Popcorn im aktuellen Saal.
func popcorn_value() -> int:
	return Locations.HALLS[levels.hall].value


## Nur auf dem Host aufrufen.
func add_money(amount: int) -> void:
	money += amount
	money_changed.emit(money)
	_broadcast()


## Nur auf dem Host: Popcorn ist im Mülleimer gelandet.
func popcorn_disposed(count: int) -> int:
	total_popcorn += count
	var amount := count * popcorn_value()
	add_money(amount)
	return amount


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
	if not Upgrades.LINES.has(line) or finale == Finale.RUNNING:
		return false
	var nxt := next_upgrade(line)
	if nxt.is_empty() or not spend(nxt.cost):
		return false
	levels[line] += 1
	upgrades_changed.emit()
	_broadcast()
	save_game()
	return true


## Kaufen von jedem Spieler aus: geht als Anfrage an den Host.
func request_buy(line: String) -> void:
	_server_buy.rpc_id(1, line)


@rpc("any_peer", "call_local", "reliable")
func _server_buy(line: String) -> void:
	if multiplayer.is_server():
		buy(line)


## Kann das Finale gekauft werden? (Nur im letzten Saal.)
func finale_available() -> bool:
	return Locations.is_last(levels.hall) and finale == Finale.NONE


func request_finale() -> void:
	_server_finale.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _server_finale() -> void:
	if multiplayer.is_server() and finale_available() and spend(Locations.FINALE_COST):
		finale_remaining = Locations.FINALE_POPCORN
		set_finale(Finale.RUNNING)


## Nur auf dem Host.
func set_finale(state: Finale) -> void:
	finale = state
	finale_changed.emit()
	_broadcast()
	save_game()


## Nur auf dem Host: Finale-Zähler aktualisieren.
func set_finale_remaining(count: int) -> void:
	if count != finale_remaining:
		finale_remaining = count
		finale_changed.emit()
		_broadcast()


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"money": money,
		"levels": levels.duplicate(),
		"total_popcorn": total_popcorn,
		"play_time": play_time,
		# Ein laufendes Finale wird beim Laden neu gestartet (Geld bleibt bezahlt).
		"finale": finale,
		"finale_remaining": finale_remaining,
	}


func from_dict(data: Dictionary) -> void:
	money = int(data.get("money", 0))
	var saved_levels: Dictionary = data.get("levels", {})
	for line in levels:
		var max_level: int = Upgrades.LINES[line].size() - 1
		levels[line] = clampi(int(saved_levels.get(line, 0)), 0, max_level)
	total_popcorn = int(data.get("total_popcorn", 0))
	play_time = float(data.get("play_time", 0.0))
	finale = int(data.get("finale", Finale.NONE)) as Finale
	finale_remaining = int(data.get("finale_remaining", 0))
	money_changed.emit(money)
	upgrades_changed.emit()
	finale_changed.emit()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	_autosave_timer = 0.0
	if not saving_enabled:
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(to_dict(), "\t"))


## Lädt den Spielstand (falls vorhanden), sonst neues Spiel.
func load_game() -> void:
	var data := {}
	if has_save():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			data = parsed
	from_dict(data)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _broadcast() -> void:
	if multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_sync_state.rpc(to_dict())


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_sync_state.rpc_id(id, to_dict())


@rpc("authority", "call_remote", "reliable")
func _sync_state(data: Dictionary) -> void:
	var old_levels := levels.duplicate()
	var old_finale := [finale, finale_remaining]
	money = int(data.money)
	levels = data.levels.duplicate()
	total_popcorn = int(data.total_popcorn)
	play_time = float(data.play_time)
	finale = int(data.finale) as Finale
	finale_remaining = int(data.finale_remaining)
	money_changed.emit(money)
	if old_levels != levels:
		upgrades_changed.emit()
	if old_finale != [finale, finale_remaining]:
		finale_changed.emit()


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
