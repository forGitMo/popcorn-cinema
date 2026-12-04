class_name Locations
## Alle Kinos und Säle in Spielreihenfolge = die Level des Spiels.
## Jeder Saal startet randvoll mit Popcorn. Ist er leer, geht es in den nächsten,
## größeren Saal, in dem Popcorn mehr Geld bringt. Ist der letzte Saal sauber,
## ist das Spiel geschafft.

const CINEMAS := [
	{"name": "Kino Sternchen", "carpet": Color(0.45, 0.12, 0.22), "wall": Color(0.28, 0.18, 0.35), "seat": Color(0.8, 0.1, 0.15)},
	{"name": "Multiplex am Markt", "carpet": Color(0.12, 0.2, 0.42), "wall": Color(0.15, 0.22, 0.3), "seat": Color(0.15, 0.45, 0.85)},
	{"name": "Popcorn-Palast", "carpet": Color(0.35, 0.1, 0.1), "wall": Color(0.3, 0.22, 0.1), "seat": Color(0.95, 0.7, 0.15)},
]

## width/depth in Metern, rows = Sitzreihen, seats = Sitze pro Seite,
## value = $ pro Popcorn, popcorn = so viel steckt im Popcorn-Teppich auf dem Boden;
## dazu kommt noch einmal die Hälfte als einzelne Stücke und Häufchen.
const HALLS := [
	{"cinema": 0, "hall": "Saal 1", "width": 18, "depth": 22, "rows": 6, "seats": 5, "value": 1, "popcorn": 900},
	{"cinema": 0, "hall": "Saal 2", "width": 22, "depth": 26, "rows": 8, "seats": 6, "value": 2, "popcorn": 1200},
	{"cinema": 0, "hall": "Saal 3", "width": 26, "depth": 30, "rows": 9, "seats": 7, "value": 3, "popcorn": 1500},
	{"cinema": 1, "hall": "Saal 1", "width": 28, "depth": 32, "rows": 10, "seats": 8, "value": 5, "popcorn": 1800},
	{"cinema": 1, "hall": "Saal 2", "width": 32, "depth": 36, "rows": 11, "seats": 9, "value": 8, "popcorn": 2100},
	{"cinema": 1, "hall": "IMAX-Saal", "width": 36, "depth": 40, "rows": 12, "seats": 10, "value": 12, "popcorn": 2400},
	{"cinema": 2, "hall": "Saal Gold", "width": 40, "depth": 44, "rows": 13, "seats": 11, "value": 20, "popcorn": 2700},
	{"cinema": 2, "hall": "Saal Diamant", "width": 44, "depth": 48, "rows": 14, "seats": 12, "value": 30, "popcorn": 3000},
	{"cinema": 2, "hall": "Der Riesensaal", "width": 50, "depth": 56, "rows": 16, "seats": 14, "value": 50, "popcorn": 3500},
]

static func hall_title(index: int) -> String:
	var h: Dictionary = HALLS[index]
	return "%s – %s" % [CINEMAS[h.cinema].name, h.hall]


static func is_last(index: int) -> bool:
	return index == HALLS.size() - 1


## Stufen der Linie "hall" (nicht kaufbar, nur damit Spielstände geprüft werden können).
static func shop_stages() -> Array:
	var stages := []
	for i in HALLS.size():
		stages.append({"name": hall_title(i), "cost": 0, "desc": ""})
	return stages
