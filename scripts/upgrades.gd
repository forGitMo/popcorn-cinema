class_name Upgrades
## Alle kaufbaren Upgrades. Jede Linie ist eine Liste von Stufen; Stufe 0 hat man von Anfang an.
## Upgrades gelten fürs ganze Team (geteiltes Geld, geteilte Ausrüstung im Koop).

const _Locations := preload("res://scripts/locations.gd")

## Werkzeug: wie weit und wie schnell man Popcorn aufsammelt. sweep = Breite (Radius)
## der Bahn, die man in den Popcorn-Teppich fegt.
const TOOLS := [
	{"name": "Bloße Hand", "cost": 0, "radius": 1.4, "interval": 0.12, "sweep": 0.3,
		"desc": "Ein Popcorn nach dem anderen."},
	{"name": "Besen", "cost": 40, "radius": 2.3, "interval": 0.06, "sweep": 0.55,
		"desc": "Fegt Popcorn aus größerem Umkreis zusammen."},
	{"name": "Staubsauger", "cost": 250, "radius": 3.6, "interval": 0.025, "sweep": 0.75,
		"desc": "Saugt alles im weiten Umkreis blitzschnell ein."},
	{"name": "Industriesauger", "cost": 3000, "radius": 5.0, "interval": 0.015, "sweep": 1.0,
		"desc": "Profi-Gerät mit riesiger Reichweite."},
	{"name": "Riesensauger", "cost": 40000, "radius": 8.0, "interval": 0.008, "sweep": 1.5,
		"desc": "Saugt halbe Sitzreihen auf einmal leer."},
]

## Behälter: wie viel Popcorn man auf einmal tragen kann.
const CONTAINERS := [
	{"name": "Hände", "cost": 0, "capacity": 5,
		"desc": "Passt nicht viel rein."},
	{"name": "Eimer", "cost": 30, "capacity": 20,
		"desc": "Trägt 20 Popcorn."},
	{"name": "Müllsack", "cost": 150, "capacity": 60,
		"desc": "Trägt 60 Popcorn."},
	{"name": "Schubkarre", "cost": 1500, "capacity": 200,
		"desc": "Trägt 200 Popcorn."},
	{"name": "Container-Rucksack", "cost": 20000, "capacity": 1000,
		"desc": "Trägt 1000 Popcorn."},
]

## Ausleeren: wie schnell man den Behälter am Mülleimer leert (Popcorn pro Sekunde,
## 0 = alles auf einmal).
const DUMPERS := [
	{"name": "Langsam kippen", "cost": 0, "rate": 8.0,
		"desc": "Popcorn rieselt gemütlich in den Müll."},
	{"name": "Schnellkipper", "cost": 60, "rate": 25.0,
		"desc": "Leert dreimal so schnell aus."},
	{"name": "Klappboden", "cost": 400, "rate": 80.0,
		"desc": "Boden auf, Popcorn raus."},
	{"name": "Turbo-Rutsche", "cost": 2500, "rate": 250.0,
		"desc": "Eine Rutsche direkt in den Mülleimer."},
	{"name": "Sofort-Entleerer", "cost": 15000, "rate": 0.0,
		"desc": "Alles auf einmal – zack, leer."},
]

## Drohnen: sammeln selbstständig Popcorn und bringen es zum Mülleimer.
const DRONES := [
	{"name": "Keine Drohnen", "cost": 0, "count": 0, "desc": ""},
	{"name": "1 Drohne", "cost": 500, "count": 1, "desc": "Sammelt von allein Popcorn ein."},
	{"name": "2 Drohnen", "cost": 1500, "count": 2, "desc": "Noch eine fleißige Helferin."},
	{"name": "3 Drohnen", "cost": 4000, "count": 3, "desc": "Ein kleiner Schwarm."},
	{"name": "4 Drohnen", "cost": 10000, "count": 4, "desc": "Der Saal putzt sich fast selbst."},
	{"name": "6 Drohnen", "cost": 25000, "count": 6, "desc": "Volle Drohnenflotte."},
]


## "hall" ist der aktuelle Saal (Level). Er wird nicht gekauft, sondern freigeputzt.
static var LINES := {"tool": TOOLS, "container": CONTAINERS, "dump": DUMPERS, "drones": DRONES, "hall": _Locations.shop_stages()}
const LINE_NAMES := {"tool": "Werkzeug", "container": "Behälter", "dump": "Ausleeren", "drones": "Drohnen"}
## Diese Linien zeigt der Shop.
const LINE_ORDER := ["tool", "container", "dump", "drones"]
