extends Node
## Tests für die Popcorn-Recycling-Fabrik im Keller:
##   godot --headless res://tests/test_factory.tscn

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Cellar := preload("res://scripts/cellar.gd")
const _Lobby := preload("res://scripts/lobby.gd")
const _Locations := preload("res://scripts/locations.gd")
const _Player := preload("res://scripts/player.gd")
const _ShopKiosk := preload("res://scripts/shop_kiosk.gd")
const _Upgrades := preload("res://scripts/upgrades.gd")
const _ZoneDoor := preload("res://scripts/zone_door.gd")

var _failures := 0


func _ready() -> void:
	get_tree().create_timer(40.0).timeout.connect(func():
		print("FEHLGESCHLAGEN: Zeitüberschreitung")
		get_tree().quit(1))
	_run.call_deferred()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(10)
	var player: _Player = main.player

	# Vom Foyer über die Kellertreppe in die Fabrik.
	main.travel(player, _Locations.LOBBY)
	await _frames(3)
	var door: _ZoneDoor = main.lobby.door_to(_Locations.CELLAR)
	_check(door != null, "Im Foyer gibt es eine Tür in den Keller")
	player.global_position = door.arrival_point()
	await _physics_frames(3)
	player.interact()
	await _frames(5)
	_check(main.location is _Cellar and player.zone == _Locations.CELLAR, "Tür führt in den Keller")
	var pult: _ShopKiosk = main.cellar.get_node("FactoryShop")
	_check(pult.lines == _Upgrades.FACTORY_ORDER, "Fabrik-Pult verkauft Maschinen und Bänder")
	var opened := [[]]
	player.shop_requested.connect(func(lines, _title): opened[0] = lines)
	player.global_position = pult.global_position + pult.global_basis.z * -1.4 + Vector3.UP * 0.1
	await _physics_frames(3)
	player.interact()
	_check(opened[0] == _Upgrades.FACTORY_ORDER, "E am Pult öffnet den Fabrik-Shop")
	main._open_shop(opened[0], "Popcorn-Fabrik")
	_check(main.shop_ui._rows.factory.row.visible and not main.shop_ui._rows.tool.row.visible, "Fabrik-Shop zeigt nur Fabrik-Upgrades")
	main.shop_ui.close_shop()

	# Ohne Fabrik: Geld sofort, wie bisher.
	_check(not GameState.factory_active(), "Am Anfang gibt es keine Fabrik")
	var money0 := GameState.money
	GameState.popcorn_disposed(10, 2)
	_check(GameState.money == money0 + 10 * _Locations.HALLS[2].value, "Ohne Fabrik: Geld sofort am Mülleimer")

	# Rutschen kaufen: Popcorn landet im Keller.
	GameState.add_money(_Upgrades.FACTORY[1].cost)
	_check(GameState.buy("factory"), "Rutschen gekauft")
	var money1 := GameState.money
	_check(GameState.popcorn_disposed(100, 2) == 0 and GameState.money == money1, "Mit Fabrik: kein Geld am Mülleimer")
	_check(GameState.factory_stock == 100, "100 Popcorn liegen im Keller-Lager")
	await _frames(2)
	_check(main.cellar.shown_pieces() > 0, "Popcorn fährt übers Band")

	# Das Band verkauft nach und nach, teurer als im Müll.
	await _until(func(): return GameState.factory_stock == 0, 30.0)
	var earned := GameState.money - money1
	var expected := 100 * _Locations.HALLS[2].value * _Upgrades.FACTORY[1].value
	_check(GameState.factory_stock == 0 and GameState.factory_sold == 100, "Band hat alles verarbeitet")
	_check(absf(earned - expected) <= 1.0, "Verkauf bringt ×1,3 (%d $ statt %d $)" % [earned, 100 * _Locations.HALLS[2].value])

	# Mehr Maschinen = mehr Geld pro Popcorn; schnelleres Band.
	GameState.add_money(_Upgrades.FACTORY[2].cost + _Upgrades.BELTS[1].cost)
	_check(GameState.buy("factory") and GameState.buy("belt"), "Waschanlage und Motor-Band gekauft")
	_check(main.cellar._stations[1].label.text.contains("×1,7"), "Waschanlage steht im Keller")
	var money2 := GameState.money
	GameState.popcorn_disposed(50, 0)
	var t0 := Time.get_ticks_msec()
	await _until(func(): return GameState.factory_stock == 0, 15.0)
	_check(GameState.money - money2 >= 50 * 1.7 - 1, "Gewaschenes Popcorn bringt ×1,7 (%d $)" % (GameState.money - money2))
	_check(Time.get_ticks_msec() - t0 < 8000, "Motor-Band ist schneller")

	# Spielstand: Lager und Fabrik bleiben.
	GameState.popcorn_disposed(7, 1)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_save_dict()))
	GameState.reset()
	_check(GameState.factory_stock == 0 and not GameState.factory_active(), "Reset leert die Fabrik")
	GameState.from_dict(saved)
	_check(GameState.factory_active() and GameState.levels.belt == 1 and GameState.factory_stock >= 1, "Laden stellt Fabrik und Lager wieder her")

	# Zurück ins Foyer: Kiosk zeigt die Verkäufe.
	main.travel(player, _Locations.LOBBY)
	await _seconds(0.7)
	_check(main.location is _Lobby and main.lobby._sales.text.contains("FRISCHES POPCORN"), "Kiosk im Foyer verkauft Fabrik-Popcorn")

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


func _seconds(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _until(cond: Callable, timeout: float) -> void:
	var waited := 0.0
	while not cond.call() and waited < timeout:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
