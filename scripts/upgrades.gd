extends RefCounted
## Alle Upgrade-Linien mit ihren Stufen. Stufe 0 hat man von Anfang an.
## Sind alle Linien ganz oben, ist das Spiel geschafft: Die ganze Welt hat saubere
## Klamotten (Abspann-Video, siehe Cutscene).

const LINES := {
	# Wie viele Wäschestücke man auf einmal tragen kann.
	"korb": [
		{"name": "Zwei Arme", "capacity": 2, "cost": 0, "desc": ""},
		{"name": "Wäschekorb", "capacity": 5, "cost": 40, "desc": "Trägt 5 Stücke."},
		{"name": "Wäschewagen", "capacity": 10, "cost": 600, "desc": "Trägt 10 Stücke."},
		{"name": "Rollcontainer", "capacity": 20, "cost": 5000, "desc": "Trägt 20 Stücke."},
	],
	# Wie schnell man von Hand schrubbt, bügelt und faltet.
	"seife": [
		{"name": "Kernseife", "speed": 1.0, "cost": 0, "desc": ""},
		{"name": "Waschbrett", "speed": 1.8, "cost": 60, "desc": "Handarbeit ×1,8 schneller."},
		{"name": "Wurzelbürste", "speed": 3.0, "cost": 500, "desc": "Handarbeit ×3 schneller."},
		{"name": "Turbo-Schrubber", "speed": 5.0, "cost": 4000, "desc": "Handarbeit ×5 schneller."},
	],
	# Wie oft Kundschaft schmutzige Wäsche bringt und was sie zahlt.
	"kunden": [
		{"name": "Nachbarschaft", "interval": 6.0, "base": 5.0, "cost": 0, "desc": ""},
		{"name": "Flyer", "interval": 4.0, "base": 8.0, "cost": 100, "desc": "Alle 4 s Wäsche, 8 $ Grundpreis."},
		{"name": "Zeitungsanzeige", "interval": 2.5, "base": 14.0, "cost": 900, "desc": "Alle 2,5 s, 14 $, jetzt auch Hosen."},
		{"name": "Radiowerbung", "interval": 1.5, "base": 25.0, "cost": 7000, "desc": "Alle 1,5 s, 25 $, jetzt auch Hemden."},
		{"name": "TV-Spot", "interval": 0.8, "base": 40.0, "cost": 45000, "desc": "Alle 0,8 s, 40 $."},
		{"name": "Weltweite Kampagne", "interval": 0.4, "base": 70.0, "cost": 300000, "desc": "Alle 0,4 s, 70 $, jetzt auch Abendkleider."},
	],
	# Strom für die Maschinen (kW). Mehr Bedarf als Strom: alle Maschinen laufen langsamer.
	"strom": [
		{"name": "Kein Anschluss", "power": 0.0, "cost": 0, "desc": ""},
		{"name": "Hausanschluss", "power": 5.0, "cost": 150, "desc": "5 kW für die ersten Maschinen."},
		{"name": "Starkstrom", "power": 15.0, "cost": 1500, "desc": "15 kW."},
		{"name": "Dieselgenerator", "power": 40.0, "cost": 12000, "desc": "40 kW."},
		{"name": "Solardach", "power": 100.0, "cost": 80000, "desc": "100 kW."},
		{"name": "Mini-Kraftwerk", "power": 300.0, "cost": 300000, "desc": "300 kW."},
	],
	# Tempo der Förderbänder (Felder pro Sekunde).
	"band": [
		{"name": "Gummiband", "speed": 1.0, "cost": 0, "desc": ""},
		{"name": "Rollenband", "speed": 1.8, "cost": 400, "desc": "Bänder ×1,8 schneller."},
		{"name": "Turbo-Band", "speed": 3.0, "cost": 3500, "desc": "Bänder ×3 schneller."},
		{"name": "Magnetband", "speed": 5.0, "cost": 25000, "desc": "Bänder ×5 schneller."},
	],
	# Tempo aller Maschinen.
	"technik": [
		{"name": "Haushaltsgeräte", "speed": 1.0, "cost": 0, "desc": ""},
		{"name": "Profi-Geräte", "speed": 1.5, "cost": 1000, "desc": "Maschinen ×1,5 schneller."},
		{"name": "Industrie-Geräte", "speed": 2.2, "cost": 8000, "desc": "Maschinen ×2,2 schneller."},
		{"name": "Hightech", "speed": 3.5, "cost": 50000, "desc": "Maschinen ×3,5 schneller."},
		{"name": "Quanten-Waschtechnik", "speed": 6.0, "cost": 250000, "desc": "Maschinen ×6 schneller."},
	],
	# Größe des Gebäudes (Felder Breite × Tiefe).
	"gebaeude": [
		{"name": "Waschsalon", "size": Vector2i(12, 10), "cost": 0, "desc": ""},
		{"name": "Hinterhof-Anbau", "size": Vector2i(16, 12), "cost": 800, "desc": "Mehr Platz: 16 × 12 Felder."},
		{"name": "Lagerhalle", "size": Vector2i(22, 16), "cost": 6000, "desc": "22 × 16 Felder."},
		{"name": "Großwäscherei", "size": Vector2i(30, 20), "cost": 40000, "desc": "30 × 20 Felder."},
		{"name": "Wäscherei-Imperium", "size": Vector2i(40, 26), "cost": 250000, "desc": "40 × 26 Felder. Das Hauptquartier."},
	],
}

const LINE_ORDER := ["korb", "seife", "kunden", "strom", "band", "technik", "gebaeude"]

const LINE_NAMES := {
	"korb": "Tragen",
	"seife": "Handarbeit",
	"kunden": "Kundschaft",
	"strom": "Strom",
	"band": "Förderbänder",
	"technik": "Maschinen",
	"gebaeude": "Gebäude",
}


## Anzahl aller kaufbaren Stufen (für die Welt-Sauberkeit im HUD).
static func total_stages() -> int:
	var n := 0
	for line in LINE_ORDER:
		n += LINES[line].size() - 1
	return n
