extends RefCounted
## Wäschestücke: Jedes Stück hat eine Art (Socke, T-Shirt …) und einen Zustand
## (schmutzig → gewaschen → trocken → gebügelt → gefaltet). Im Spiel ist ein Stück
## nur eine Zahl (`code`), damit es leicht übers Netz und in den Spielstand passt.
##
## Verkauft wird an der Ausgabe: Je weiter ein Stück bearbeitet ist, desto mehr zahlt
## die Kundschaft. Schmutzige Wäsche nimmt niemand zurück.

# Per preload statt über globale Klassennamen: Ein veralteter Klassen-Cache
# (.godot-Ordner einer älteren Version) darf den Start nicht verhindern.
const _Toon := preload("res://scripts/toon.gd")

enum State { DIRTY, WASHED, DRY, IRONED, FOLDED }

const STATE_NAMES := ["schmutzig", "nass", "trocken", "gebügelt", "gefaltet"]
## Preis-Faktor je Zustand (mal Grundpreis der Kundschaft mal Art).
const STATE_VALUE := [0.0, 1.0, 2.0, 3.0, 5.0]

## Arten. `from` = ab welcher Kundschafts-Stufe sie vorkommen.
const KINDS := [
	{"name": "Socke", "color": Color(0.95, 0.35, 0.35), "value": 1.0, "from": 0, "size": Vector3(0.18, 0.06, 0.26)},
	{"name": "T-Shirt", "color": Color(0.3, 0.6, 1.0), "value": 1.5, "from": 0, "size": Vector3(0.3, 0.07, 0.26)},
	{"name": "Hose", "color": Color(0.25, 0.35, 0.7), "value": 2.0, "from": 2, "size": Vector3(0.24, 0.08, 0.34)},
	{"name": "Hemd", "color": Color(0.95, 0.95, 0.98), "value": 3.0, "from": 3, "size": Vector3(0.3, 0.07, 0.28)},
	{"name": "Abendkleid", "color": Color(0.8, 0.25, 0.85), "value": 5.0, "from": 5, "size": Vector3(0.32, 0.09, 0.36)},
]

const DIRT := Color(0.45, 0.33, 0.2)


static func code(kind: int, state: int) -> int:
	return kind * 8 + state


static func kind_of(c: int) -> int:
	return clampi(c / 8, 0, KINDS.size() - 1)


static func state_of(c: int) -> int:
	return clampi(c % 8, 0, State.FOLDED)


static func next_state(c: int) -> int:
	return code(kind_of(c), mini(state_of(c) + 1, State.FOLDED))


static func is_valid(c: int) -> bool:
	return c >= 0 and c / 8 < KINDS.size() and c % 8 <= State.FOLDED


## Zufällige schmutzige Art, passend zur Kundschafts-Stufe.
static func random_dirty(customer_level: int, rng: RandomNumberGenerator) -> int:
	var pool := []
	for k in KINDS.size():
		if KINDS[k].from <= customer_level:
			pool.append(k)
	return code(pool[rng.randi() % pool.size()], State.DIRTY)


## Preis in $ an der Ausgabe.
static func value(c: int, base: float) -> int:
	return int(round(base * KINDS[kind_of(c)].value * STATE_VALUE[state_of(c)]))


static func describe(c: int) -> String:
	return "%s (%s)" % [KINDS[kind_of(c)].name, STATE_NAMES[state_of(c)]]


## Farbe für die Anzeige: schmutzig = braun, nass = dunkler, gebügelt/gefaltet = leuchtend.
static func color(c: int) -> Color:
	var base: Color = KINDS[kind_of(c)].color
	match state_of(c):
		State.DIRTY:
			return base.lerp(DIRT, 0.6)
		State.WASHED:
			return base.darkened(0.3).lerp(Color(0.3, 0.45, 0.8), 0.15)
		State.IRONED:
			return base.lightened(0.12)
		State.FOLDED:
			return base.lightened(0.2)
	return base


## Größe des Wäschestücks (Box), gefaltete Stücke sind flach und ordentlich.
static func size(c: int) -> Vector3:
	var s: Vector3 = KINDS[kind_of(c)].size
	match state_of(c):
		State.DIRTY, State.WASHED:
			return Vector3(s.x * 1.1, s.y * 1.8, s.z * 1.1)
		State.FOLDED:
			return Vector3(s.x * 0.8, s.y * 0.9, s.z * 0.7)
	return s


## Kleines Modell eines Stücks (für die Hände bzw. den Wäschekorb).
static func make_model(c: int) -> Node3D:
	var root := Node3D.new()
	var st := state_of(c)
	var s := size(c)
	if st <= State.DRY:
		# Zerknüllt: ein paar Kugeln.
		for i in 3:
			var ball := _Toon.sphere(root, s.x * 0.45, color(c), Vector3((i - 1) * s.x * 0.3, 0.0, (i % 2) * 0.04))
			ball.scale = Vector3(1.0, 0.6, 1.0)
		if st == State.DIRTY:
			_Toon.sphere(root, s.x * 0.12, DIRT.darkened(0.3), Vector3(0.03, s.x * 0.22, -0.05))
	else:
		_Toon.box(root, s, color(c))
		# Gefaltet: Streifen als Kante.
		if st == State.FOLDED:
			_Toon.box(root, Vector3(s.x * 1.01, s.y * 0.25, s.z * 0.15), color(c).darkened(0.2), Vector3(0, 0, s.z * 0.3))
	return root
