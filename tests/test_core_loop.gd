extends Node
## Automatischer Rauchtest für den Core Loop (ohne Fenster):
##   godot --headless res://tests/test_core_loop.tscn
## Prüft: Saal lädt, Popcorn liegt herum, Aufheben, Ausleeren am Mülleimer, Wurf in den Mülleimer.

var _failures := 0


func _ready() -> void:
	# Notbremse: hängt ein Test (z. B. nach einem Skriptfehler), gilt er als fehlgeschlagen.
	get_tree().create_timer(30.0).timeout.connect(func():
		print("FEHLGESCHLAGEN: Zeitüberschreitung")
		get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(30)
	var player: Player = main.player
	var hall: Hall = main.hall

	_check(get_tree().get_nodes_in_group("popcorn").size() >= hall.start_popcorn, "Start-Popcorn liegt im Saal")
	_check(get_tree().get_nodes_in_group("trash_can").size() == 2, "Zwei Mülleimer stehen im Saal")

	# Aufheben: Spieler direkt neben ein Popcorn stellen.
	var target: Popcorn = get_tree().get_nodes_in_group("popcorn")[0]
	player.global_position = target.global_position + Vector3(0, 0, 0.6)
	player.rotation = Vector3.ZERO
	await _physics_frames(5)
	_check(player.try_grab(), "Popcorn in Reichweite wird aufgehoben")
	_check(player.carried == 1, "Hand trägt 1 Popcorn")

	# Hand ist begrenzt.
	player.carried = player.hand_capacity
	player._grab_cooldown = 0.0
	_check(not player.try_grab(), "Volle Hand hebt nichts mehr auf")

	# Ausleeren am Mülleimer gibt Geld.
	var trash: TrashCan = get_tree().get_nodes_in_group("trash_can")[0]
	var money_before: int = GameState.money
	player.global_position = trash.global_position + Vector3(1.0, 0.1, 0)
	await _physics_frames(3)
	_check(player.dump_into_trash(), "Ausleeren am Mülleimer klappt")
	_check(GameState.money == money_before + player.hand_capacity, "Geld für ausgeleertes Popcorn")
	_check(player.carried == 0, "Hand ist danach leer")

	# Popcorn, das von oben in den Mülleimer fällt, zählt.
	money_before = GameState.money
	var dropped: Popcorn = load("res://scenes/popcorn.tscn").instantiate()
	hall.add_child(dropped)
	dropped.global_position = trash.global_position + Vector3(0, 2.0, 0)
	await _physics_frames(60)
	_check(GameState.money == money_before + 1, "Wurf in den Mülleimer gibt Geld")

	# Weit weg vom Mülleimer kann man nicht ausleeren.
	player.carried = 2
	player.global_position = Vector3(0, 0.1, 0)
	await _physics_frames(3)
	_check(not player.dump_into_trash(), "Kein Ausleeren weit weg vom Mülleimer")

	# Werfen erzeugt ein fliegendes Popcorn.
	var count_before := get_tree().get_nodes_in_group("popcorn").size()
	_check(player.throw_one(), "Werfen klappt")
	_check(get_tree().get_nodes_in_group("popcorn").size() == count_before + 1, "Geworfenes Popcorn ist in der Welt")

	print("\n%s: %d Fehler" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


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
