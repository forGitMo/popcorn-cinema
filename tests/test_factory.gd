extends Node
## Test der Automatik (ohne Fenster):
##   godot --headless res://tests/test_factory.tscn
## Bänder, Maschinen, Strom, Bauen/Abreißen, ganze Kette bis zur Ausgabe, Spielstand,
## Gebäude-Ausbau.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Factory := preload("res://scripts/factory.gd")
const _Laundry := preload("res://scripts/laundry.gd")
const _Machines := preload("res://scripts/machines.gd")

const K := _Machines.Kind
const INTAKE := Vector2i(-4, 3)
const OUTPUT := Vector2i(3, 3)

var _failures := 0


func _ready() -> void:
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
	var f: _Factory = main.factory
	# Die Simulation läuft hier nur über f.tick (schneller als Echtzeit).
	f.set_physics_process(false)

	# Bauen kostet Geld, außerhalb des Gebäudes oder auf Möbeln geht nichts.
	f.request_build(K.BELT, Vector2i(-4, 2), 0)
	_check(not f.buildings.has(Vector2i(-4, 2)), "Ohne Geld wird nichts gebaut")
	GameState.add_money(100000)
	f.request_build(K.BELT, Vector2i(20, 0), 0)
	_check(not f.buildings.has(Vector2i(20, 0)), "Außerhalb des Gebäudes wird nichts gebaut")
	f.request_build(K.BELT, Vector2i(4, -4), 0)
	_check(not f.buildings.has(Vector2i(4, -4)), "Auf dem Büro wird nichts gebaut")
	f.request_remove(INTAKE)
	_check(f.buildings.has(INTAKE), "Annahme lässt sich nicht abreißen")

	# Kette: Annahme → Band → Waschmaschine → Bänder → Ausgabe.
	var money := GameState.money
	f.request_build(K.BELT, Vector2i(-4, 2), 0)
	_check(f.kind_at(Vector2i(-4, 2)) == K.BELT and GameState.money == money - 10, "Förderband gebaut (10 $)")
	f.request_build(K.WASHER, Vector2i(-4, 1), 1)
	for x in range(-3, 3):
		f.request_build(K.BELT, Vector2i(x, 1), 1)
	f.request_build(K.BELT, Vector2i(3, 1), 2)
	f.request_build(K.BELT, Vector2i(3, 2), 2)
	_check(f.kind_at(Vector2i(-4, 1)) == K.WASHER and f.kind_at(Vector2i(3, 2)) == K.BELT, "Waschmaschine und Bänder bis zur Ausgabe stehen")

	# Ohne Strom steht die Maschine.
	_check(GameState.power_capacity() == 0.0, "Am Anfang kein Stromanschluss")
	for i in 300:
		f.tick(0.1)
	var washer: Dictionary = f.buildings[Vector2i(-4, 1)]
	_check(washer.items.size() == 2 and washer.items.all(func(it): return it[1] == 0.0), "Ohne Strom wäscht die Maschine nicht (2 Stücke warten)")
	_check(f.power_factor() == 0.0 and f.power_demand == 2.0, "Strombedarf 2 kW, Faktor 0")
	_check(GameState.items_sold == 0, "Noch nichts verkauft")

	GameState.buy("strom")
	money = GameState.money
	for i in 600:
		f.tick(0.1)
	_check(f.power_factor() == 1.0, "Mit Hausanschluss genug Strom")
	_check(GameState.items_sold >= 5 and GameState.money > money, "Kette läuft von selbst: %d Stück verkauft, +%d $" % [GameState.items_sold, GameState.money - money])

	# Band nimmt nichts von vorne zurück und hält Abstand.
	var belt: Dictionary = f.buildings[Vector2i(0, 1)]
	_check(belt.items.size() <= 3, "Band trägt höchstens 3 Stücke")
	_check(not f.accepts(Vector2i(0, 1), _Laundry.code(0, 1), Vector2i(1, 1)), "Band nimmt nichts von seinem Ausgang an")

	# Zu wenig Strom: alles langsamer.
	for x in range(-3, 1):
		f.request_build(K.DRYER, Vector2i(x, -2), 2)
	for b in f.buildings.values():
		if b.kind == K.DRYER:
			b.items.append([_Laundry.code(0, _Laundry.State.WASHED), 0.0])
	f.tick(0.1)
	_check(f.power_demand > GameState.power_capacity() and f.power_factor() < 1.0, "Mehr Bedarf als Strom: Faktor %.2f" % f.power_factor())

	# Abreißen gibt die Hälfte zurück.
	money = GameState.money
	f.request_remove(Vector2i(-3, -2))
	_check(not f.buildings.has(Vector2i(-3, -2)) and GameState.money == money + 250, "Abreißen gibt halben Preis zurück")

	# Spielstand: Aufbau samt Inhalt.
	var list := f.to_list()
	var json: Variant = JSON.parse_string(JSON.stringify(list))
	var count := f.buildings.size()
	f.load_list(json)
	_check(f.buildings.size() == count and f.kind_at(Vector2i(-4, 1)) == K.WASHER and f.buildings[INTAKE].fixed, "Aufbau übersteht Speichern und Laden (%d Felder)" % count)

	# Gebäude wächst, Gebautes bleibt.
	var old := f.bounds()
	GameState.buy("gebaeude")
	_check(f.bounds().size.x > old.size.x and f.can_build(Vector2i(7, 0)), "Gebäude-Ausbau: mehr Platz (%s)" % [f.bounds().size])
	_check(f.kind_at(Vector2i(-4, 1)) == K.WASHER, "Gebautes bleibt beim Ausbau stehen")

	# Handarbeit an Stationen weiterreichen: Waschbecken schiebt Fertiges aufs Band.
	f.request_build(K.BELT, Vector2i(-1, 1), 1) # existiert schon (Kette) – kein Doppelbau
	var sink: Dictionary = f.buildings[Vector2i(-1, 0)]
	sink.items.append([_Laundry.code(0, _Laundry.State.DIRTY), 0.0])
	_check(f.work(Vector2i(-1, 0), 10.0), "Handarbeit am Waschbecken")
	f.tick(0.3)
	_check(sink.items.is_empty(), "Waschbecken reicht Gewaschenes aufs Band davor")

	print("\n%s: %d Fehler" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func _check(cond: bool, what: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + what)
	if not cond:
		_failures += 1


func _until(cond: Callable, timeout: float) -> void:
	var waited := 0.0
	while not cond.call() and waited < timeout:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
