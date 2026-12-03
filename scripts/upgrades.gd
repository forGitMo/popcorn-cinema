class_name Upgrades
## Alle kaufbaren Upgrades. Jede Linie ist eine Liste von Stufen; Stufe 0 hat man von Anfang an.
## Upgrades gelten fürs ganze Team (geteiltes Geld, geteilte Ausrüstung im Koop).

## Werkzeug: wie weit und wie schnell man Popcorn aufsammelt.
const TOOLS := [
	{"name": "Bloße Hand", "cost": 0, "radius": 1.4, "interval": 0.12,
		"desc": "Ein Popcorn nach dem anderen."},
	{"name": "Besen", "cost": 40, "radius": 2.3, "interval": 0.06,
		"desc": "Fegt Popcorn aus größerem Umkreis zusammen."},
	{"name": "Staubsauger", "cost": 250, "radius": 3.6, "interval": 0.025,
		"desc": "Saugt alles im weiten Umkreis blitzschnell ein."},
	{"name": "Industriesauger", "cost": 3000, "radius": 5.0, "interval": 0.015,
		"desc": "Profi-Gerät mit riesiger Reichweite."},
	{"name": "Riesensauger", "cost": 40000, "radius": 8.0, "interval": 0.008,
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

## Drohnen: sammeln selbstständig Popcorn und bringen es zum Mülleimer.
const DRONES := [
	{"name": "Keine Drohnen", "cost": 0, "count": 0, "desc": ""},
	{"name": "1 Drohne", "cost": 2000, "count": 1, "desc": "Sammelt von allein Popcorn ein."},
	{"name": "2 Drohnen", "cost": 6000, "count": 2, "desc": "Noch eine fleißige Helferin."},
	{"name": "3 Drohnen", "cost": 15000, "count": 3, "desc": "Ein kleiner Schwarm."},
	{"name": "4 Drohnen", "cost": 40000, "count": 4, "desc": "Der Saal putzt sich fast selbst."},
	{"name": "6 Drohnen", "cost": 100000, "count": 6, "desc": "Volle Drohnenflotte."},
]

## Zuschauer: mehr Publikum, mehr Popcorn auf dem Boden.
const AUDIENCE := [
	{"name": "Halb voller Saal", "cost": 0, "spawn_interval": 1.0, "max_popcorn": 80,
		"desc": "1 Popcorn pro Sekunde."},
	{"name": "Voller Saal", "cost": 60, "spawn_interval": 0.6, "max_popcorn": 120,
		"desc": "Fast doppelt so viel Popcorn."},
	{"name": "Ausverkauft", "cost": 200, "spawn_interval": 0.35, "max_popcorn": 180,
		"desc": "Fast 3 Popcorn pro Sekunde."},
	{"name": "Premiere", "cost": 500, "spawn_interval": 0.2, "max_popcorn": 250,
		"desc": "5 Popcorn pro Sekunde. Viel Spaß."},
]

## "hall" ist der Umzug in den nächsten Saal (siehe Locations).
static var LINES := {"tool": TOOLS, "container": CONTAINERS, "audience": AUDIENCE, "drones": DRONES, "hall": Locations.shop_stages()}
const LINE_NAMES := {"tool": "Werkzeug", "container": "Behälter", "audience": "Zuschauer", "drones": "Drohnen", "hall": "Umzug"}
const LINE_ORDER := ["tool", "container", "audience", "drones", "hall"]
