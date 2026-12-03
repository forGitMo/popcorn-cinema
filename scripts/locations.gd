class_name Locations
## Alle Kinos und Säle in Spielreihenfolge. Jeder Saal ist eine Stufe der Upgrade-Linie
## „hall“: Umziehen kostet Geld, dafür ist der Saal größer und Popcorn bringt mehr.
## Im letzten Saal wartet das Finale (Gala-Premiere).

const CINEMAS := [
	{"name": "Kino Sternchen", "carpet": Color(0.45, 0.12, 0.22), "wall": Color(0.28, 0.18, 0.35), "seat": Color(0.8, 0.1, 0.15)},
	{"name": "Multiplex am Markt", "carpet": Color(0.12, 0.2, 0.42), "wall": Color(0.15, 0.22, 0.3), "seat": Color(0.15, 0.45, 0.85)},
	{"name": "Popcorn-Palast", "carpet": Color(0.35, 0.1, 0.1), "wall": Color(0.3, 0.22, 0.1), "seat": Color(0.95, 0.7, 0.15)},
]

## width/depth in Metern, rows = Sitzreihen, seats = Sitze pro Seite,
## value = $ pro Popcorn, spawn = Faktor auf die Popcorn-Menge.
const HALLS := [
	{"cinema": 0, "hall": "Saal 1", "cost": 0, "width": 18, "depth": 22, "rows": 6, "seats": 5, "value": 1, "spawn": 1.0},
	{"cinema": 0, "hall": "Saal 2", "cost": 300, "width": 22, "depth": 26, "rows": 8, "seats": 6, "value": 2, "spawn": 1.2},
	{"cinema": 0, "hall": "Saal 3", "cost": 900, "width": 26, "depth": 30, "rows": 9, "seats": 7, "value": 3, "spawn": 1.4},
	{"cinema": 1, "hall": "Saal 1", "cost": 2500, "width": 28, "depth": 32, "rows": 10, "seats": 8, "value": 5, "spawn": 1.6},
	{"cinema": 1, "hall": "Saal 2", "cost": 6000, "width": 32, "depth": 36, "rows": 11, "seats": 9, "value": 8, "spawn": 1.8},
	{"cinema": 1, "hall": "IMAX-Saal", "cost": 15000, "width": 36, "depth": 40, "rows": 12, "seats": 10, "value": 12, "spawn": 2.0},
	{"cinema": 2, "hall": "Saal Gold", "cost": 35000, "width": 40, "depth": 44, "rows": 13, "seats": 11, "value": 20, "spawn": 2.2},
	{"cinema": 2, "hall": "Saal Diamant", "cost": 80000, "width": 44, "depth": 48, "rows": 14, "seats": 12, "value": 30, "spawn": 2.4},
	{"cinema": 2, "hall": "Der Riesensaal", "cost": 180000, "width": 50, "depth": 56, "rows": 16, "seats": 14, "value": 50, "spawn": 2.6},
]

## Das Finale: im letzten Saal kaufbar. Startet einen Popcorn-Regen; ist alles sauber,
## ist das Spiel geschafft.
const FINALE_COST := 300000
const FINALE_POPCORN := 500


static func hall_title(index: int) -> String:
	var h: Dictionary = HALLS[index]
	return "%s – %s" % [CINEMAS[h.cinema].name, h.hall]


static func is_last(index: int) -> bool:
	return index == HALLS.size() - 1


## Stufen für den Shop (gleiches Format wie die anderen Upgrade-Linien).
static func shop_stages() -> Array:
	var stages := []
	for i in HALLS.size():
		var h: Dictionary = HALLS[i]
		stages.append({
			"name": hall_title(i),
			"cost": h.cost,
			"desc": "Größerer Saal, Popcorn bringt %d $." % h.value,
		})
	return stages
