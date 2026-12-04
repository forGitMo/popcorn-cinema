extends Node
## Globaler Spielzustand (Autoload "GameState").
## Hält Geld und Werte, die in allen Szenen gebraucht werden.
## Im Koop hat der Host die Wahrheit: Nur er ändert Geld und Upgrades und
## schickt den neuen Stand an alle (`_sync_state`). Clients fragen per `request_buy` an.

## Per preload statt über den globalen Klassennamen: Autoloads laden vor allem anderen,
## und ein veralteter Klassen-Cache im .godot-Ordner darf den Start nicht verhindern.
const _Upgrades := preload("res://scripts/upgrades.gd")
const _Locations := preload("res://scripts/locations.gd")

signal money_changed(new_amount: int)
signal upgrades_changed
## Spiel geschafft (siehe `finale`).
signal finale_changed
## Restmenge Popcorn im Saal oder „Saal sauber“-Status hat sich geändert.
signal hall_progress_changed
## Wechsel zwischen Mitarbeiterraum und Saal.
signal location_changed

enum Finale { NONE, DONE }

const SAVE_PATH := "user://savegame.json"
const AUTOSAVE_SECONDS := 20.0

var money: int = 0
## Aktuelle Stufe pro Upgrade-Linie (siehe Upgrades.LINES). "hall" = aktueller Saal.
var levels := {"tool": 0, "container": 0, "dump": 0, "drones": 0, "hall": 0}
## Insgesamt weggeworfenes Popcorn (für die Statistik am Ende).
var total_popcorn: int = 0
## Gespielte Sekunden in diesem Spielstand.
var play_time: float = 0.0
var finale := Finale.NONE
## Wie viel Popcorn im aktuellen Saal noch liegt / am Anfang lag (vom Host gezählt).
var hall_remaining: int = 0
var hall_total: int = 0
## true für ein paar Sekunden, nachdem ein Saal sauber ist (Jubel, dann nächstes Level).
var hall_cleared := false
## true = alle sind im Mitarbeiterraum (Spielstart und zwischen zwei Sälen).
## Durch die Tür geht es in den Saal `levels.hall`.
var in_staff_room := true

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
	return _Locations.HALLS[levels.hall].value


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
	return _Upgrades.LINES[line][levels[line]]


## Nächste Stufe oder leeres Dictionary, wenn alles gekauft ist.
func next_upgrade(line: String) -> Dictionary:
	var stages: Array = _Upgrades.LINES[line]
	var nxt: int = levels[line] + 1
	return stages[nxt] if nxt < stages.size() else {}


## Nur auf dem Host. Clients nehmen `request_buy`.
func buy(line: String) -> bool:
	if not _Upgrades.LINE_ORDER.has(line):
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


## Nur auf dem Host: Fortschritt im aktuellen Saal melden.
func set_hall_progress(remaining: int, total: int, cleared: bool) -> void:
	if [remaining, total, cleared] == [hall_remaining, hall_total, hall_cleared]:
		return
	hall_remaining = remaining
	hall_total = total
	hall_cleared = cleared
	hall_progress_changed.emit()
	_broadcast()


## Tür im Mitarbeiterraum: Schicht im nächsten Saal starten (jeder darf das).
func request_start_shift() -> void:
	_server_start_shift.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _server_start_shift() -> void:
	if multiplayer.is_server() and in_staff_room:
		_set_staff_room(false)
		_broadcast()


## Nur auf dem Host: Saal ist sauber → nächster Saal freigeschaltet (oder nach dem
## letzten das Ende), und alle gehen zurück in den Mitarbeiterraum.
func advance_hall() -> void:
	if _Locations.is_last(levels.hall):
		finale = Finale.DONE
		finale_changed.emit()
	else:
		levels.hall += 1
		upgrades_changed.emit()
	hall_remaining = 0
	hall_total = 0
	hall_cleared = false
	hall_progress_changed.emit()
	_set_staff_room(true)
	_broadcast()
	save_game()


func _set_staff_room(value: bool) -> void:
	if in_staff_room != value:
		in_staff_room = value
		location_changed.emit()


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"money": money,
		"levels": levels.duplicate(),
		"total_popcorn": total_popcorn,
		"play_time": play_time,
		"finale": finale,
		"hall_remaining": hall_remaining,
		"hall_total": hall_total,
		"hall_cleared": hall_cleared,
		"in_staff_room": in_staff_room,
	}


func from_dict(data: Dictionary) -> void:
	money = int(data.get("money", 0))
	var saved_levels: Dictionary = data.get("levels", {})
	for line in levels:
		var max_level: int = _Upgrades.LINES[line].size() - 1
		levels[line] = clampi(int(saved_levels.get(line, 0)), 0, max_level)
	total_popcorn = int(data.get("total_popcorn", 0))
	play_time = float(data.get("play_time", 0.0))
	finale = Finale.DONE if int(data.get("finale", 0)) != 0 else Finale.NONE
	hall_remaining = 0
	hall_total = 0
	hall_cleared = false
	# Ein Spiel startet immer im Mitarbeiterraum.
	_set_staff_room(true)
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
	var old_finale := finale
	var old_progress := [hall_remaining, hall_total, hall_cleared]
	money = int(data.money)
	levels = data.levels.duplicate()
	total_popcorn = int(data.total_popcorn)
	play_time = float(data.play_time)
	finale = int(data.finale) as Finale
	hall_remaining = int(data.hall_remaining)
	hall_total = int(data.hall_total)
	hall_cleared = bool(data.hall_cleared)
	_set_staff_room(bool(data.get("in_staff_room", true)))
	money_changed.emit(money)
	if old_levels != levels:
		upgrades_changed.emit()
	if old_finale != finale:
		finale_changed.emit()
	if old_progress != [hall_remaining, hall_total, hall_cleared]:
		hall_progress_changed.emit()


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
