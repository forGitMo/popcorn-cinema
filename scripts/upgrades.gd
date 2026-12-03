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
]

## Behälter: wie viel Popcorn man auf einmal tragen kann.
const CONTAINERS := [
	{"name": "Hände", "cost": 0, "capacity": 5,
		"desc": "Passt nicht viel rein."},
	{"name": "Eimer", "cost": 30, "capacity": 20,
		"desc": "Trägt 20 Popcorn."},
	{"name": "Müllsack", "cost": 150, "capacity": 60,
		"desc": "Trägt 60 Popcorn."},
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

const LINES := {"tool": TOOLS, "container": CONTAINERS, "audience": AUDIENCE}
const LINE_NAMES := {"tool": "Werkzeug", "container": "Behälter", "audience": "Zuschauer"}
const LINE_ORDER := ["tool", "container", "audience"]
