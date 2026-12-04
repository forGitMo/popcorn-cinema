# Progression und Ende

## Orte

Drei Kinos mit je drei Sälen. Umziehen kostet Geld (Shop-Zeile „Umzug“), dafür ist
der nächste Saal größer, hat mehr Mülleimer, mehr Popcorn und jedes Popcorn bringt mehr.

| # | Kino | Saal | Umzug | $ pro Popcorn | Größe |
|---|---|---|---|---|---|
| 1 | Kino Sternchen | Saal 1 | Start | 1 | 18 × 22 m |
| 2 | Kino Sternchen | Saal 2 | 300 $ | 2 | 22 × 26 m |
| 3 | Kino Sternchen | Saal 3 | 900 $ | 3 | 26 × 30 m |
| 4 | Multiplex am Markt | Saal 1 | 2.500 $ | 5 | 28 × 32 m |
| 5 | Multiplex am Markt | Saal 2 | 6.000 $ | 8 | 32 × 36 m |
| 6 | Multiplex am Markt | IMAX-Saal | 15.000 $ | 12 | 36 × 40 m |
| 7 | Popcorn-Palast | Saal Gold | 35.000 $ | 20 | 40 × 44 m |
| 8 | Popcorn-Palast | Saal Diamant | 80.000 $ | 30 | 44 × 48 m |
| 9 | Popcorn-Palast | Der Riesensaal | 180.000 $ | 50 | 50 × 56 m |

Werkzeuge, Behälter, Zuschauer und Drohnen bleiben beim Umzug erhalten.

## Upgrades (komplett)

- **Werkzeug:** Hand → Besen (40) → Staubsauger (250) → Industriesauger (3.000) → Riesensauger (40.000)
- **Behälter:** Hände 5 → Eimer 20 (30) → Müllsack 60 (150) → Schubkarre 200 (1.500) → Container-Rucksack 1000 (20.000)
- **Zuschauer:** mehr Popcorn pro Sekunde (60 / 200 / 500)
- **Drohnen:** 1 / 2 / 3 / 4 / 6 Drohnen (2.000 bis 100.000). Sie sammeln selbstständig und fliegen zum nächsten Mülleimer.

Alle Werte: `scripts/upgrades.gd` und `scripts/locations.gd`.

## Das Ende (Vorschlag, umgesetzt)

Im Riesensaal gibt es im Shop die **Gala-Premiere** (300.000 $). Dann regnen
500 Popcorn von der Decke, normales Nachfallen stoppt, oben zählt ein Banner herunter.
Ist der Saal komplett sauber, ist das Spiel geschafft: Abspann mit Statistik
(weggeräumtes Popcorn, Spielzeit, Team) und „ENDE“. Danach kann man frei weiterspielen.

Grobe Schätzung der Spielzeit bis zum Ende: 1,5 bis 2,5 Stunden (nicht angespielt,
Balancing kommt nach dem ersten Testen).

## Spielstand

Host bzw. Einzelspieler speichert automatisch (alle 20 Sekunden, nach jedem Kauf,
beim Beenden und beim Zurück ins Menü) nach `user://savegame.json`. Im Menü lässt sich
der Stand fortsetzen oder mit „Neues Spiel“ löschen. Gäste speichern nichts; der
Fortschritt gehört dem Host.
