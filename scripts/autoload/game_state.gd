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
## Restmenge Popcorn in einem Saal hat sich geändert (siehe `hall_progress`).
signal hall_progress_changed
## Ein Saal ist gerade komplett sauber geworden.
signal hall_cleaned(index: int)
## Welche Säle gerade geladen sind, hat sich geändert (siehe `active_halls`).
signal world_changed

enum Finale { NONE, DONE }

const SAVE_PATH := "user://savegame.json"
const AUTOSAVE_SECONDS := 20.0

var money: int = 0
## Aktuelle Stufe pro Upgrade-Linie (siehe Upgrades.LINES).
var levels := {"tool": 0, "container": 0, "dump": 0, "drones": 0, "factory": 0, "belt": 0}
## Insgesamt weggeworfenes Popcorn (für die Statistik am Ende).
var total_popcorn: int = 0
## Gespielte Sekunden in diesem Spielstand.
var play_time: float = 0.0
var finale := Finale.NONE
## Open World: Jeder Saal hat seinen eigenen Stand.
## Saal-Index → [noch übrig, am Anfang] (vom Host gezählt, für Türschilder und HUD).
var hall_progress := {}
## Säle, die komplett sauber sind.
var halls_clean: Array = []
## Säle, die gerade geladen sind (weil jemand drin ist). Vom Host bestimmt.
var active_halls: Array = []
## Nur auf dem Host: gespeicherter Zustand der Säle, die gerade nicht geladen sind
## (Teppich und liegende Stücke), Saal-Index → Dictionary (siehe Hall.save_state).
var hall_states := {}

## Popcorn-Fabrik im Keller (siehe Upgrades.FACTORY): wartendes Popcorn, dessen
## Grundwert in $ (Saal-Preis, Summe), insgesamt verkauft und damit verdient.
var factory_stock: int = 0
var factory_stock_value: float = 0.0
var factory_sold: int = 0
var factory_earned: int = 0
var _factory_acc := 0.0
var _factory_money := 0.0

## Wird vor dem Speichern aufgerufen (die Spielszene merkt sich dort den Stand der
## geladenen Säle).
var before_save := Callable()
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


## Geld pro Popcorn aus Saal `hall_index`.
func popcorn_value(hall_index: int) -> int:
	return _Locations.HALLS[clampi(hall_index, 0, _Locations.HALLS.size() - 1)].value


## Nur auf dem Host aufrufen.
func add_money(amount: int) -> void:
	money += amount
	money_changed.emit(money)
	_broadcast()


## Nur auf dem Host: Popcorn ist im Mülleimer gelandet. Gibt das sofort verdiente
## Geld zurück; mit Fabrik rutscht es in den Keller und bringt dort später mehr (0).
func popcorn_disposed(count: int, hall_index: int) -> int:
	total_popcorn += count
	var amount := count * popcorn_value(hall_index)
	if factory_active():
		factory_stock += count
		factory_stock_value += amount
		_broadcast()
		return 0
	add_money(amount)
	return amount


## Gibt es die Rutschen in den Keller schon?
func factory_active() -> bool:
	return levels.factory >= 1


## Faktor auf den Saal-Preis für Popcorn aus der Fabrik.
func factory_multiplier() -> float:
	return float(current("factory").value)


## Nur auf dem Host: die Fabrik arbeitet `delta` Sekunden. Das Förderband schafft
## `belt.rate` Popcorn pro Sekunde, verkauft wird zum Saal-Preis mal Fabrik-Faktor.
func factory_tick(delta: float) -> void:
	if factory_stock <= 0:
		_factory_acc = 0.0
		return
	_factory_acc += float(current("belt").rate) * delta
	var n := mini(int(_factory_acc), factory_stock)
	if n <= 0:
		return
	_factory_acc -= n
	var avg := factory_stock_value / factory_stock
	factory_stock -= n
	factory_stock_value = 0.0 if factory_stock == 0 else maxf(0.0, factory_stock_value - avg * n)
	factory_sold += n
	_factory_money += avg * n * factory_multiplier()
	var cash := int(_factory_money)
	_factory_money -= cash
	factory_earned += cash
	if cash > 0:
		add_money(cash)
	else:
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
	return _Upgrades.LINES[line][levels[line]]


## Nächste Stufe oder leeres Dictionary, wenn alles gekauft ist.
func next_upgrade(line: String) -> Dictionary:
	var stages: Array = _Upgrades.LINES[line]
	var nxt: int = levels[line] + 1
	return stages[nxt] if nxt < stages.size() else {}


## Nur auf dem Host. Clients nehmen `request_buy`.
func buy(line: String) -> bool:
	if not _Upgrades.LINES.has(line):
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


## Nur auf dem Host: Fortschritt in einem Saal melden.
func set_hall_progress(index: int, remaining: int, total: int) -> void:
	if hall_progress.get(index, []) == [remaining, total]:
		return
	hall_progress[index] = [remaining, total]
	hall_progress_changed.emit()
	_broadcast()


## Wie viel liegt noch in Saal `index`? -1, wenn noch nie betreten.
func hall_remaining(index: int) -> int:
	if halls_clean.has(index):
		return 0
	return hall_progress[index][0] if hall_progress.has(index) else -1


func is_hall_clean(index: int) -> bool:
	return halls_clean.has(index)


## Nur auf dem Host: Saal ist komplett sauber. Sind alle sauber, ist das Spiel geschafft.
func mark_hall_clean(index: int) -> void:
	if halls_clean.has(index):
		return
	halls_clean.append(index)
	hall_progress[index] = [0, hall_progress.get(index, [0, 0])[1]]
	hall_cleaned.emit(index)
	hall_progress_changed.emit()
	if halls_clean.size() >= _Locations.HALLS.size() and finale == Finale.NONE:
		finale = Finale.DONE
		finale_changed.emit()
	_broadcast()
	if multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_hall_cleaned_remote.rpc(index)
	save_game()


@rpc("authority", "call_remote", "reliable")
func _hall_cleaned_remote(index: int) -> void:
	hall_cleaned.emit(index)


## Nur auf dem Host: welche Säle geladen sein sollen.
func set_active_halls(list: Array) -> void:
	list = list.duplicate()
	list.sort()
	if list == active_halls:
		return
	active_halls = list
	world_changed.emit()
	_broadcast()


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"money": money,
		"levels": levels.duplicate(),
		"total_popcorn": total_popcorn,
		"play_time": play_time,
		"finale": finale,
		"hall_progress": _progress_to_list(),
		"halls_clean": halls_clean.duplicate(),
		"active_halls": active_halls.duplicate(),
		"factory": [factory_stock, factory_stock_value, factory_sold, factory_earned],
	}


## Spielstand-Variante mit dem Zustand der Säle (nur der Host speichert).
func to_save_dict() -> Dictionary:
	var d := to_dict()
	d.erase("active_halls")
	var states := {}
	for i in hall_states:
		states[str(i)] = hall_states[i]
	d["hall_states"] = states
	return d


## JSON kennt nur Text-Schlüssel, deshalb als Liste [[index, übrig, gesamt], …].
func _progress_to_list() -> Array:
	var out := []
	for i in hall_progress:
		out.append([i, hall_progress[i][0], hall_progress[i][1]])
	return out


func _progress_from_list(list) -> Dictionary:
	var out := {}
	if list is Array:
		for e in list:
			if e is Array and e.size() == 3 and int(e[0]) >= 0 and int(e[0]) < _Locations.HALLS.size():
				out[int(e[0])] = [int(e[1]), int(e[2])]
	return out


func _clean_from_list(list) -> Array:
	var out := []
	if list is Array:
		for e in list:
			var i := int(e)
			if i >= 0 and i < _Locations.HALLS.size() and not out.has(i):
				out.append(i)
	return out


func from_dict(data: Dictionary) -> void:
	money = int(data.get("money", 0))
	var saved_levels: Dictionary = data.get("levels", {})
	for line in levels:
		var max_level: int = _Upgrades.LINES[line].size() - 1
		levels[line] = clampi(int(saved_levels.get(line, 0)), 0, max_level)
	total_popcorn = int(data.get("total_popcorn", 0))
	play_time = float(data.get("play_time", 0.0))
	finale = Finale.DONE if int(data.get("finale", 0)) != 0 else Finale.NONE
	hall_progress = _progress_from_list(data.get("hall_progress", []))
	halls_clean = _clean_from_list(data.get("halls_clean", []))
	hall_states = {}
	var states = data.get("hall_states", {})
	if states is Dictionary:
		for k in states:
			if str(k).is_valid_int() and states[k] is Dictionary:
				hall_states[int(k)] = states[k]
	_factory_from_list(data.get("factory", []))
	_factory_acc = 0.0
	_factory_money = 0.0
	active_halls = []
	world_changed.emit()
	hall_progress_changed.emit()
	money_changed.emit(money)
	upgrades_changed.emit()
	finale_changed.emit()


func _factory_from_list(list) -> void:
	var f: Array = list if list is Array and list.size() == 4 else [0, 0, 0, 0]
	factory_stock = maxi(0, int(f[0]))
	factory_stock_value = maxf(0.0, float(f[1]))
	factory_sold = maxi(0, int(f[2]))
	factory_earned = maxi(0, int(f[3]))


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
	var old_progress := [hall_progress.duplicate(), halls_clean.duplicate()]
	var old_active := active_halls.duplicate()
	money = int(data.money)
	levels = data.levels.duplicate()
	total_popcorn = int(data.total_popcorn)
	play_time = float(data.play_time)
	finale = int(data.finale) as Finale
	hall_progress = _progress_from_list(data.get("hall_progress", []))
	halls_clean = _clean_from_list(data.get("halls_clean", []))
	active_halls = _clean_from_list(data.get("active_halls", []))
	_factory_from_list(data.get("factory", []))
	money_changed.emit(money)
	if old_levels != levels:
		upgrades_changed.emit()
	if old_active != active_halls:
		world_changed.emit()
	if old_finale != finale:
		finale_changed.emit()
	if old_progress != [hall_progress, halls_clean]:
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
	_add_key("build", KEY_B)
	_add_key("rotate", KEY_R)
	_add_key("slot_1", KEY_1)
	_add_key("slot_2", KEY_2)
	_add_key("slot_3", KEY_3)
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
