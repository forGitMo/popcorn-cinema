extends Node
## Automatischer Test für den Kern-Loop (ohne Fenster):
##   godot --headless res://tests/test_core_loop.tscn
## Annahme → Waschbecken (schrubben) → Ausgabe → Geld → Upgrade. Dazu Charakter-Editor,
## Büro und Garderobe.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Factory := preload("res://scripts/factory.gd")
const _Laundry := preload("res://scripts/laundry.gd")
const _Machines := preload("res://scripts/machines.gd")
const _Player := preload("res://scripts/player.gd")
const _ShopCounter := preload("res://scripts/shop_counter.gd")
const _Wardrobe := preload("res://scripts/wardrobe.gd")

const INTAKE := Vector2i(-4, 3)
const SINK := Vector2i(-1, 0)
const OUTPUT := Vector2i(3, 3)

var _failures := 0


func _ready() -> void:
	# Notbremse: hängt ein Test (z. B. nach einem Skriptfehler), gilt er als fehlgeschlagen.
	get_tree().create_timer(30.0).timeout.connect(func():
		print("FEHLGESCHLAGEN: Zeitüberschreitung")
		get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	Net.use_save = false
	Net.configure(Net.Mode.OFFLINE)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.open_creator_on_start = false
	get_tree().root.add_child(main)
	await _until(func(): return main.player != null, 5.0)
	var player: _Player = main.player
	var factory: _Factory = main.factory
	_check(player != null, "Spieler gespawnt")
	_check(factory.kind_at(INTAKE) == _Machines.Kind.INTAKE and factory.kind_at(SINK) == _Machines.Kind.SINK and factory.kind_at(OUTPUT) == _Machines.Kind.OUTPUT, "Start: Annahme, Waschbecken und Ausgabe stehen")
	_check(GameState.money == 0 and player.capacity == 2, "Start ohne Geld, zwei Arme")
	_check(get_tree().get_nodes_in_group("interactable").any(func(n): return n is _ShopCounter), "Büro mit Upgrades ist da")
	_check(get_tree().get_nodes_in_group("interactable").any(func(n): return n is _Wardrobe), "Garderobe ist da")

	# Charakter-Editor
	var hat_before: int = player.appearance.hat
	main._open_creator()
	_check(main.creator.visible and not player.input_enabled, "Charakter-Editor öffnet")
	main.creator.cycle("hat", 1)
	main.creator.close_creator()
	_check(not main.creator.visible and player.input_enabled and player.appearance.hat != hat_before, "Editor schließt, Hut gewechselt")

	# Kundschaft bringt Wäsche.
	factory.buildings[INTAKE].timer = 100.0
	await _physics_frames(2)
	_check(factory.buildings[INTAKE].items.size() >= 1, "Kundschaft gibt schmutzige Wäsche ab")
	factory.buildings[INTAKE].items.append([_Laundry.code(1, _Laundry.State.DIRTY), 1.0])

	_stand_near(player, factory, INTAKE)
	player.aim_at(INTAKE)
	player.use_target()
	_check(player.carried.size() == 2, "An der Annahme 2 Stücke genommen (Hände voll)")
	_check(_Laundry.state_of(player.carried[0]) == _Laundry.State.DIRTY, "Die Wäsche ist schmutzig")

	_stand_near(player, factory, OUTPUT)
	player.aim_at(OUTPUT)
	player.use_target()
	_check(player.carried.size() == 2 and GameState.money == 0, "Schmutzige Wäsche nimmt die Ausgabe nicht")

	_stand_near(player, factory, SINK)
	player.aim_at(SINK)
	player.use_target()
	_check(player.carried.size() == 1 and factory.buildings[SINK].items.size() == 1, "Ein Stück ins Waschbecken gelegt")
	for i in 40:
		player.aim_at(SINK)
		player._work_cooldown = 0.0
		player.try_work()
		await get_tree().physics_frame
	var sink_items: Array = factory.buildings[SINK].items
	var washed := sink_items.size() == 1 and _Laundry.state_of(sink_items[0][0]) == _Laundry.State.WASHED
	# Das Becken reicht Fertiges nach vorne weiter, wenn dort etwas steht – hier steht nichts.
	_check(washed, "Schrubben wäscht das Stück")
	player.aim_at(SINK)
	player.take_target()
	_check(player.carried.size() == 2 and _Laundry.state_of(player.carried[1]) == _Laundry.State.WASHED, "Gewaschenes Stück genommen")

	_stand_near(player, factory, OUTPUT)
	player.aim_at(OUTPUT)
	player.use_target()
	_check(GameState.money > 0 and GameState.items_sold == 1, "Ausgabe zahlt (%d $)" % GameState.money)
	_check(player.carried.size() == 1, "Schmutziges Stück bleibt in der Hand")

	# Fehler aus dem Spieltest: Hände voll mit Schmutzigem, im Becken liegt Fertiges.
	# E tauscht: Fertiges heraus, Schmutziges hinein.
	var dirty := _Laundry.code(0, _Laundry.State.DIRTY)
	player.carried = PackedInt32Array([dirty, dirty])
	factory.buildings[SINK].items = [[_Laundry.code(1, _Laundry.State.WASHED), 1.0]]
	_stand_near(player, factory, SINK)
	player.aim_at(SINK)
	player._refresh_hint()
	var hint: Dictionary = player.current_hint()
	_check(hint.get("title", "") == "Waschbecken" and hint.actions.any(func(a): return a[2] and "fertig" in a[1]), "Hinweis zeigt: Fertiges herausnehmen geht auch mit vollen Händen")
	player.use_target()
	var states := Array(player.carried).map(func(c): return _Laundry.state_of(c))
	_check(player.carried.size() == 2 and states.has(_Laundry.State.WASHED) and states.has(_Laundry.State.DIRTY), "Mit vollen Händen: E tauscht (Gewaschenes genommen)")
	_check(factory.buildings[SINK].items.size() == 1 and _Laundry.state_of(factory.buildings[SINK].items[0][0]) == _Laundry.State.DIRTY, "Schmutziges liegt jetzt im Becken")
	# Q legt Schmutziges zurück in die Annahme.
	factory.buildings[INTAKE].items.clear()
	var waiting: int = factory.buildings[INTAKE].items.size()
	_stand_near(player, factory, INTAKE)
	player.aim_at(INTAKE)
	player.drop_target()
	_check(player.carried.size() == 1 and factory.buildings[INTAKE].items.size() == waiting + 1, "Q legt schmutzige Wäsche zurück in die Annahme")
	player.aim_at(OUTPUT)
	_stand_near(player, factory, OUTPUT)
	player.use_target()
	_check(player.carried.is_empty(), "Gewaschenes an der Ausgabe abgegeben")

	# Upgrade kaufen
	GameState.add_money(100)
	GameState.request_buy("korb")
	_check(GameState.levels.korb == 1 and player.capacity == 5, "Wäschekorb gekauft: trägt 5")
	main._open_shop()
	_check(main.shop_ui.visible and not player.input_enabled, "Büro-Shop öffnet")
	main.shop_ui.close_shop()
	_check(player.input_enabled, "Shop schließt")

	print("\n%s: %d Fehler" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _stand_near(player: _Player, factory: _Factory, cell: Vector2i) -> void:
	player.global_position = factory.to_global(_Factory.cell_center(cell)) + Vector3(0, 0.1, -1.4)


func _check(cond: bool, what: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + what)
	if not cond:
		_failures += 1


func _physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _until(cond: Callable, timeout: float) -> void:
	var waited := 0.0
	while not cond.call() and waited < timeout:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
