extends Node
## Globaler Spielzustand (Autoload "GameState"): Geld, Upgrades, Statistik, Ende.
## Im Koop hat der Host die Wahrheit: Nur er ändert Geld und Upgrades und schickt den
## neuen Stand an alle (`_sync_state`). Gäste fragen per `request_buy` an.

## Per preload statt über den globalen Klassennamen: Autoloads laden vor allem anderen,
## und ein veralteter Klassen-Cache im .godot-Ordner darf den Start nicht verhindern.
const _Laundry := preload("res://scripts/laundry.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")

signal money_changed(new_amount: int)
signal upgrades_changed
## Spiel geschafft (siehe `finale`).
signal finale_changed

enum Finale { NONE, DONE }

const SAVE_PATH := "user://savegame.json"
const SAVE_VERSION := 2
const AUTOSAVE_SECONDS := 20.0

var money: int = 0
## Aktuelle Stufe pro Upgrade-Linie (siehe Upgrades.LINES).
var levels := {}
## Statistik für den Abspann.
var items_sold: int = 0
var total_earned: int = 0
var play_time: float = 0.0
var finale := Finale.NONE
## Nur auf dem Host: Aufbau der Wäscherei für den Spielstand (siehe Factory.to_list).
## Leer = neues Spiel, Standard-Aufbau.
var factory_data: Array = []

## Wird vor dem Speichern aufgerufen (die Spielszene legt dort den Aufbau ab).
var before_save := Callable()
var _autosave_timer := 0.0
## Nur der Host (oder offline) speichert, und nur während eines laufenden Spiels.
var saving_enabled := false


func _ready() -> void:
	_setup_input()
	multiplayer.peer_connected.connect(_on_peer_connected)
	reset()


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


# --- Werte aus den Upgrades ----------------------------------------------------

## Werte der aktuellen Stufe einer Linie, z. B. current("korb").capacity.
func current(line: String) -> Dictionary:
	return _Upgrades.LINES[line][levels[line]]


## Nächste Stufe oder leeres Dictionary, wenn alles gekauft ist.
func next_upgrade(line: String) -> Dictionary:
	var stages: Array = _Upgrades.LINES[line]
	var nxt: int = levels[line] + 1
	return stages[nxt] if nxt < stages.size() else {}


func carry_capacity() -> int:
	return current("korb").capacity


func hand_speed() -> float:
	return current("seife").speed


func power_capacity() -> float:
	return current("strom").power


func building_size() -> Vector2i:
	return current("gebaeude").size


## Anteil aller gekauften Upgrade-Stufen (0…1). Bei 1 hat die ganze Welt saubere Klamotten.
func world_progress() -> float:
	var bought := 0
	for line in _Upgrades.LINE_ORDER:
		bought += levels[line]
	return float(bought) / float(_Upgrades.total_stages())


func all_maxed() -> bool:
	for line in _Upgrades.LINE_ORDER:
		if not next_upgrade(line).is_empty():
			return false
	return true


# --- Geld ------------------------------------------------------------------------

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


## Nur auf dem Host: ein Stück ist an der Ausgabe verkauft. Gibt den Preis zurück.
func sell(code: int) -> int:
	var amount := _Laundry.value(code, current("kunden").base)
	items_sold += 1
	total_earned += amount
	add_money(amount)
	return amount


## Nur auf dem Host. Gäste nehmen `request_buy`.
func buy(line: String) -> bool:
	if not _Upgrades.LINES.has(line):
		return false
	var nxt := next_upgrade(line)
	if nxt.is_empty() or not spend(nxt.cost):
		return false
	levels[line] += 1
	upgrades_changed.emit()
	if all_maxed() and finale == Finale.NONE:
		finale = Finale.DONE
		finale_changed.emit()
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


# --- Spielstand -------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"money": money,
		"levels": levels.duplicate(),
		"items_sold": items_sold,
		"total_earned": total_earned,
		"play_time": play_time,
		"finale": finale,
	}


## Spielstand-Variante mit dem Aufbau der Wäscherei (nur der Host speichert).
func to_save_dict() -> Dictionary:
	var d := to_dict()
	d["factory"] = factory_data
	return d


func from_dict(data: Dictionary) -> void:
	# Spielstände des alten Popcorn-Spiels (ohne Version 2) werden nicht übernommen.
	if int(data.get("version", SAVE_VERSION)) != SAVE_VERSION:
		data = {}
	money = int(data.get("money", 0))
	var saved_levels = data.get("levels", {})
	if not (saved_levels is Dictionary):
		saved_levels = {}
	levels = {}
	for line in _Upgrades.LINE_ORDER:
		var max_level: int = _Upgrades.LINES[line].size() - 1
		levels[line] = clampi(int(saved_levels.get(line, 0)), 0, max_level)
	items_sold = int(data.get("items_sold", 0))
	total_earned = int(data.get("total_earned", 0))
	play_time = float(data.get("play_time", 0.0))
	finale = Finale.DONE if int(data.get("finale", 0)) != 0 else Finale.NONE
	var f = data.get("factory", [])
	factory_data = f if f is Array else []
	money_changed.emit(money)
	upgrades_changed.emit()
	finale_changed.emit()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	_autosave_timer = 0.0
	if not saving_enabled:
		return
	if before_save.is_valid():
		before_save.call()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(to_save_dict(), "\t"))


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


# --- Netz ---------------------------------------------------------------------------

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
	money = int(data.money)
	for line in _Upgrades.LINE_ORDER:
		levels[line] = int(data.levels.get(line, 0))
	items_sold = int(data.items_sold)
	total_earned = int(data.total_earned)
	play_time = float(data.play_time)
	finale = int(data.finale) as Finale
	money_changed.emit(money)
	if old_levels != levels:
		upgrades_changed.emit()
	if old_finale != finale:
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
	_add_key("build", KEY_B)
	_add_key("rotate", KEY_R)
	_add_key("drop", KEY_Q)
	_add_key("help", KEY_H)
	_add_mouse("work", MOUSE_BUTTON_LEFT)
	_add_mouse("take", MOUSE_BUTTON_RIGHT)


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
