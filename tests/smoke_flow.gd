extends Node
## Durchlauf wie ein Spieler: echtes Menü → „Allein spielen“ → Mitarbeiterraum →
## Tür → Saal → aufsammeln → zurück ins Menü. Läuft mit Fenster (echter Renderer),
## gestartet von tests/check_start.sh. Spielstand und Einstellungen werden vorher
## gesichert und danach wiederhergestellt.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Lobby := preload("res://scripts/lobby.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Player := preload("res://scripts/player.gd")
const _Popcorn := preload("res://scripts/popcorn.gd")
const _StaffRoom := preload("res://scripts/staff_room.gd")

const BACKUP := ["user://savegame.json", "user://settings.cfg"]

var _failures := 0
var _saved := {}


func _ready() -> void:
	get_tree().create_timer(60.0).timeout.connect(func():
		print("FEHLGESCHLAGEN: Zeitüberschreitung")
		_finish())
	for path in BACKUP:
		if FileAccess.file_exists(path):
			_saved[path] = FileAccess.get_file_as_bytes(path)
	_run.call_deferred()


func _run() -> void:
	# Dieser Knoten soll den Szenenwechsel überleben.
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
	await _until(func(): return get_tree().current_scene is Control, 5.0)
	var menu := get_tree().current_scene
	await _frames(5)
	var start: Button = _find_button(menu, "Allein spielen")
	_check(start != null, "Menü ist da, „Allein spielen“ gefunden")
	if start == null:
		_finish()
		return
	start.pressed.emit()
	await _until(func(): return get_tree().current_scene != null and get_tree().current_scene.has_method("_open_creator") and get_tree().current_scene.player != null, 10.0)
	var main = get_tree().current_scene
	_check(main.has_method("_open_creator"), "Spiel startet")
	_check(main.location is _StaffRoom, "Im Mitarbeiterraum")
	if main.creator.visible:
		_check(true, "Charakter-Editor ist offen")
		main.creator.cycle("hat", 1)
		main.creator.close_creator()
	await _frames(10)
	var player: _Player = main.player
	player.travel(_Locations.LOBBY)
	await _until(func(): return main.location is _Lobby, 5.0)
	_check(main.location is _Lobby, "Durch die Tür ins Foyer")
	player.travel(0)
	await _until(func(): return main.hall != null and main.hall.popcorn_count() > 100, 10.0)
	_check(main.hall != null and main.hall.popcorn_count() > 100, "Vom Foyer in den vollen Saal")
	var target: _Popcorn = get_tree().get_nodes_in_group("popcorn").filter(func(p): return p.global_position.y < 0.3)[0]
	player.global_position = target.global_position + Vector3(0, 0.1, 0.6)
	await _physics_frames(5)
	_check(player.try_grab(), "Aufsammeln klappt")
	player.carried = 0
	var cells: int = main.hall.carpet.remaining_count
	for i in 10:
		player._sweep_cooldown = 0.0
		player.try_sweep()
		await _physics_frames(2)
	_check(main.hall.carpet.remaining_count < cells, "Fegen zieht eine Bahn in den Teppich")
	await _frames(30)
	main._back_to_menu()
	await _until(func(): return get_tree().current_scene is Control and get_tree().current_scene.name == "Menu", 5.0)
	_check(get_tree().current_scene.name == "Menu", "Zurück im Menü")
	await _frames(10)
	_finish()


func _finish() -> void:
	for path in BACKUP:
		if _saved.has(path):
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_buffer(_saved[path])
			f.close()
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("\n%s: %d Fehler" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _find_button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix):
		return node
	for child in node.get_children():
		var found := _find_button(child, prefix)
		if found:
			return found
	return null


func _check(cond: bool, what: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + what)
	if not cond:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _until(cond: Callable, timeout: float) -> void:
	var waited := 0.0
	while not cond.call() and waited < timeout:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
