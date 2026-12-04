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

## Upgrades (Shop an der Popcorn-Theke, im Mitarbeiterraum und in jedem Saal)

- **Werkzeug:** Hand → Besen (40) → Staubsauger (250) → Industriesauger (3.000) → Riesensauger (40.000)
- **Behälter:** Hände 5 → Eimer 20 (30) → Müllsack 60 (150) → Schubkarre 200 (1.500) → Container-Rucksack 1000 (20.000)
- **Ausleeren:** wie schnell der Behälter am Mülleimer leer wird. Langsam kippen 8/s →
  Schnellkipper 25/s (60) → Klappboden 80/s (400) → Turbo-Rutsche 250/s (2.500) →
  Sofort-Entleerer, alles auf einmal (15.000). Wer beim Ausleeren wegläuft, hört auf.
- **Drohnen:** 1 / 2 / 3 / 4 / 6 Drohnen (500 bis 25.000). Sie sammeln selbstständig und fliegen zum nächsten Mülleimer.

Alle Werte: `scripts/upgrades.gd` und `scripts/locations.gd`.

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
