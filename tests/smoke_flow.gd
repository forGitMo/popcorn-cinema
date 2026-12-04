extends Node
## Durchlauf wie ein Spieler: echtes Menü → „Allein spielen“ → Charakter-Editor →
## Wäsche an der Annahme nehmen → ins Waschbecken → schrubben → zurück ins Menü.
## Läuft mit Fenster (echter Renderer), gestartet von tests/check_start.sh. Spielstand
## und Einstellungen werden vorher gesichert und danach wiederhergestellt.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Factory := preload("res://scripts/factory.gd")
const _Player := preload("res://scripts/player.gd")

const INTAKE := Vector2i(-4, 3)
const SINK := Vector2i(-1, 0)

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
	if main.creator.visible:
		_check(true, "Charakter-Editor ist offen")
		main.creator.cycle("hat", 1)
		main.creator.close_creator()
	await _frames(10)
	var player: _Player = main.player
	var f: _Factory = main.factory
	_check(f.buildings.has(INTAKE) and f.buildings.has(SINK), "Waschsalon mit Annahme und Waschbecken")
	f.buildings[INTAKE].timer = 100.0
	await _until(func(): return not f.buildings[INTAKE].items.is_empty(), 5.0)
	player.global_position = f.to_global(_Factory.cell_center(INTAKE)) + Vector3(0, 0.1, -1.4)
	await _physics_frames(3)
	player.aim_at(INTAKE)
	_check(player.use_target() and player.carried.size() >= 1, "Wäsche an der Annahme genommen")
	player.global_position = f.to_global(_Factory.cell_center(SINK)) + Vector3(0, 0.1, -1.4)
	await _physics_frames(3)
	player.aim_at(SINK)
	player.use_target()
	_check(f.buildings[SINK].items.size() == 1, "Ins Waschbecken gelegt")
	for i in 10:
		player.aim_at(SINK)
		player._work_cooldown = 0.0
		player.try_work()
		await _physics_frames(2)
	_check(f.buildings[SINK].items.size() == 1 and f.buildings[SINK].items[0][1] > 0.0, "Schrubben läuft")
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
