# Fortschritt, Level und Ende

## Ablauf

1. **Mitarbeiterraum:** Jedes Spiel startet hier. Beim Start öffnet sich der
   Charakter-Editor. Im Raum gibt es die Garderobe (Aussehen ändern), die Popcorn-Theke
   (Shop) und die Tür „Zum Foyer“.
2. **Foyer (Open World):** An der Nordwand führen neun Türen in die Säle der drei Kinos.
   Auf jeder Tür steht, was ein Popcorn dort wert ist und wie viel noch liegt (oder
   „SAUBER ✓“). Dazu gibt es einen Shop und die Kellertreppe (dort entsteht die
   Popcorn-Fabrik). Jeder Spieler geht, wohin er will; im Koop können alle in
   verschiedenen Sälen putzen.
3. **Saal:** Jeder Saal ist anfangs randvoll mit Popcorn: Der ganze Boden ist ein Popcorn-Teppich, dazu liegen einzelne
   Stücke und Häufchen auf Boden, Sitzen und Bühne. Oben zeigt ein Balken, wie viel
   noch liegt. Es fällt nichts nach.
   - **Fegen:** Linksklick halten fegt dort, wo das Fadenkreuz auf den Boden zeigt, und
     zieht sichtbare Bahnen in den Teppich. Breite der Bahn je Werkzeug: Hand 0,3 m,
     Besen 0,55 m, Staubsauger 0,75 m, Industriesauger 1 m, Riesensauger 1,5 m (Radius).
     Gefegtes landet in Hand bzw. Behälter. Drohnen fegen den Teppich, wenn keine
     einzelnen Stücke mehr herumliegen.
   Verlässt man einen Saal, wird er nach ein paar Sekunden ohne Spieler entladen; sein
   Stand (Teppich, einzelne Stücke) wird gemerkt und beim nächsten Betreten wiederhergestellt.
4. **Saal sauber:** Liegt nichts mehr herum und hat niemand im Saal Popcorn in der Hand,
   gibt es „Saal sauber!“. Man bleibt im Saal und geht selbst weiter.
5. **Ende:** Sind alle neun Säle sauber, ist das Spiel geschafft: Abspann mit Statistik
   (weggeräumtes Popcorn, Spielzeit, Team). Danach kann man weiterspielen.

## Säle

Popcorn = so viel steckt im Teppich; dazu kommt die Hälfte davon als einzelne Stücke.

| # | Kino | Saal | Popcorn | $ pro Popcorn | Größe |
|---|---|---|---|---|---|
| 1 | Kino Sternchen | Saal 1 | 900 | 1 | 18 × 22 m |
| 2 | Kino Sternchen | Saal 2 | 1.200 | 2 | 22 × 26 m |
| 3 | Kino Sternchen | Saal 3 | 1.500 | 3 | 26 × 30 m |
| 4 | Multiplex am Markt | Saal 1 | 1.800 | 5 | 28 × 32 m |
| 5 | Multiplex am Markt | Saal 2 | 2.100 | 8 | 32 × 36 m |
| 6 | Multiplex am Markt | IMAX-Saal | 2.400 | 12 | 36 × 40 m |
| 7 | Popcorn-Palast | Saal Gold | 2.700 | 20 | 40 × 44 m |
| 8 | Popcorn-Palast | Saal Diamant | 3.000 | 30 | 44 × 48 m |
| 9 | Popcorn-Palast | Der Riesensaal | 3.500 | 50 | 50 × 56 m |

Säle kann man nicht kaufen, man muss sie freiputzen. Upgrades bleiben erhalten.

## Upgrades (Shop an der Popcorn-Theke im Mitarbeiterraum, im Foyer und in jedem Saal)

- **Werkzeug:** Hand → Besen (40) → Staubsauger (250) → Industriesauger (3.000) → Riesensauger (40.000)
- **Behälter:** Hände 5 → Eimer 20 (30) → Müllsack 60 (150) → Schubkarre 200 (1.500) → Container-Rucksack 1000 (20.000)
- **Ausleeren:** wie schnell der Behälter am Mülleimer leer wird. Langsam kippen 8/s →
  Schnellkipper 25/s (60) → Klappboden 80/s (400) → Turbo-Rutsche 250/s (2.500) →
  Sofort-Entleerer, alles auf einmal (15.000). Wer beim Ausleeren wegläuft, hört auf.
- **Drohnen:** 1 / 2 / 3 / 4 / 6 Drohnen (500 bis 25.000). Sie sammeln selbstständig und fliegen zum nächsten Mülleimer.

## Popcorn-Recycling-Fabrik (Keller)

Die Treppe im Foyer führt in den Keller. Am Fabrik-Pult gibt es zwei Upgrade-Linien:

- **Fabrik:** Stufe 1 „Rutschen + Sortierband“ (300 $) schließt alle Mülleimer an den
  Keller an. Ab dann gibt es am Mülleimer kein Geld mehr sofort: Das Popcorn rutscht aufs
  Förderband, läuft durch die gekauften Maschinen und wird am Kiosk im Foyer verkauft,
  zum Saal-Preis mal Fabrik-Faktor. Jede Maschine erhöht den Faktor:
  Sortierband ×1,3 → Waschanlage ×1,7 (1.200) → Neu-Popper ×2,4 (5.000) →
  Karamell-Glasur ×3,3 (18.000) → Tüten-Abfüller ×4,5 (60.000).
- **Förderband:** wie viel pro Sekunde verarbeitet wird. Handkurbel 5/s → Motor-Band
  12/s (400) → Schnellband 30/s (2.500) → Doppelband 75/s (12.000) → Turbo-Band 200/s (40.000).
  Was das Band nicht schafft, wartet im Lager und wird später verkauft (auch nach dem Laden).

Die Fabrik läuft immer, egal wo man gerade ist. Die Tafel im Keller und der Kiosk im
Foyer zeigen Lager, Faktor und Verkäufe.

Alle Werte: `scripts/upgrades.gd` und `scripts/locations.gd`.

## Bauen im Saal (Förderbänder, Saugrohre)

Mit **B** schaltet man in einem Saal den Bau-Modus an. Gebaut wird auf einem 1-m-Raster
am Boden (nicht auf Sitzen, Bühne, an Shop oder Ausgang); eine grüne Vorschau zeigt, ob
es passt. **1–3** wählt das Bauteil, **R** dreht, **Linksklick** baut, **Rechtsklick**
reißt ab (die Hälfte des Preises kommt zurück, Popcorn darauf fällt herunter).

| Bauteil | Preis | Was es tut |
|---|---|---|
| Förderband | 25 $ | Schiebt Popcorn Feld für Feld in Pfeilrichtung, 5 pro Sekunde, bis zu 4 Stück pro Feld. |
| Saugrohr | 400 $ | Saugt Teppich und einzelne Stücke im Umkreis von 1,6 m ein (8 pro Sekunde, Puffer 30) und gibt sie vorne aufs Band. |
| Mülleimer | 150 $ | Ein zusätzlicher, echter Mülleimer als Ziel für Bänder. |

Zeigt ein Band oder Saugrohr direkt auf einen Mülleimer (gebaut oder fest im Saal),
landet das Popcorn darin und bringt Geld, mit Fabrik geht es weiter in den Keller.
Bauten bleiben im Saal, auch nach dem Verlassen und im Spielstand. Popcorn auf Bändern
zählt zum Saal: Er ist erst sauber, wenn auch die Bänder leer sind.

## Charakter

Kosmetisch, ohne Einfluss aufs Spiel: Farbe, Hut (Kinomütze, Zylinder, Partyhut, Krone,
Cowboyhut, keiner), Hutfarbe, Augen (normal, Kulleraugen, müde, Sonnenbrille, Zwinkern)
und ein Extra (Fliege, Schnurrbart, Schal, Namensschild). Das Aussehen wird pro Rechner
in `user://settings.cfg` gemerkt und im Koop an alle verteilt (`scripts/appearance.gd`).

## Spielstand

Host bzw. Einzelspieler speichert automatisch (alle 20 Sekunden, nach jedem Kauf, nach
jedem sauberen Saal, beim Beenden und beim Zurück ins Menü) nach `user://savegame.json`.
Ein geladenes Spiel startet im Mitarbeiterraum. Jeder Saal behält seinen Stand
(gefegte Bahnen, einzelne Stücke, sauber ja/nein).
Gäste speichern nichts; der Fortschritt gehört dem Host.
