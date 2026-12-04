# Wäscherei-Imperium (Arbeitstitel)

3D-Incremental- und Fabrik-Spiel im Koop: Ihr startet in einem kleinen Waschsalon mit
einem einzigen Waschbecken und wascht von Hand. Mit dem Geld kauft ihr Maschinen,
Förderbänder und Strom, bis eine vollautomatische Großwäscherei die ganze Welt mit
sauberen Klamotten versorgt.

> Der Name ist ein Arbeitstitel. Der richtige Spielname steht noch aus.

## Konzept

- **Genre:** Incremental- und Fabrik-Spiel in 3D, cartoonig
- **Plattform:** PC (Release voraussichtlich über Steam)
- **Perspektive:** Ich-Perspektive (First Person)
- **Multiplayer:** Koop für bis zu 6 Spieler
- **Kern-Loop:** Kundschaft bringt schmutzige Wäsche → waschen → trocknen → bügeln →
  falten → an der Ausgabe zurückgeben → Geld → Upgrades und Maschinen
- **Automatik:** Förderbänder verbinden Annahme, Maschinen und Ausgabe; Maschinen
  brauchen Strom
- **Ende:** Sind alle Upgrades gemaxed, hat die ganze Welt saubere Klamotten, und es
  läuft ein lustiges Abschluss-Video.

## Technik

- Engine: [Godot 4.7](https://godotengine.org/) (Forward+)
- Sprache: GDScript

## Projekt öffnen

1. Godot 4.7 installieren.
2. Im Projektmanager „Importieren“ wählen und die `project.godot` in diesem Ordner öffnen.
3. Mit F5 starten.

## Koop

Bis zu 6 Spieler. Im Menü „Koop hosten“ wählen; die anderen tragen die IP des Hosts ein
und klicken „Beitreten“ (UDP-Port 24680). Geld, Upgrades und die Anlage teilt sich das
Team. Details zur Technik und zum späteren Steam-Anschluss: [docs/multiplayer.md](docs/multiplayer.md).

## Steuerung

| Taste | Aktion |
|---|---|
| WASD | laufen |
| Maus | umsehen |
| Leertaste | springen |
| E | Station unter dem Fadenkreuz benutzen: Fertiges herausnehmen **und** Neues hineinlegen in einem Zug (klappt auch mit vollen Händen), an der Ausgabe abgeben, im Büro Upgrades kaufen, an der Garderobe den Charakter ändern |
| Q | Ein Stück zurücklegen (z. B. schmutzige Wäsche zurück in die Annahme) |
| Rechtsklick | Nur herausnehmen (Annahme, Band, fertige Stationen) |
| Linksklick halten | Handarbeit: schrubben (Waschbecken), bügeln (Bügelbrett), falten (Falttisch) |
| H | Steuerungs-Übersicht ein/aus |
| B | Bau-Modus an/aus. 1–9, 0 oder Mausrad: Bauteil wählen, R: drehen, Linksklick: bauen, Rechtsklick: abreißen (halber Preis zurück) |
| Esc | Pausenmenü: Einstellungen (Maus, Lautstärke, Vollbild) und zurück ins Menü |

## So läuft es

Jedes Stück Wäsche durchläuft bis zu fünf Zustände: **schmutzig → nass → trocken →
gebügelt → gefaltet**. An der Ausgabe zahlt die Kundschaft je nach Zustand 1×, 2×, 3×
oder 5× den Grundpreis (schmutzig nimmt niemand zurück). Jede Station nimmt genau einen
Zustand an und gibt das Ergebnis nach vorne (in Pfeilrichtung) weiter, zum Beispiel auf
ein Förderband.

| Station | macht | Strom |
|---|---|---|
| Waschbecken | waschen (von Hand) | – |
| Waschmaschine | waschen | 2 kW |
| Wäscheleine | trocknen (langsam) | – |
| Trockner | trocknen | 3 kW |
| Bügelbrett | bügeln (von Hand) | – |
| Bügelpresse | bügeln | 2 kW |
| Falttisch | falten (von Hand) | – |
| Faltmaschine | falten | 2 kW |
| Förderband, Annahme, Ausgabe | weiterreichen, Wäsche bringen, verkaufen | – |

Im Büro gibt es sieben Upgrade-Linien: Tragen (bis Rollcontainer), Handarbeit,
Kundschaft (öfter, mehr Geld, neue Kleidungsarten), Strom, Förderbänder, Maschinen und
Gebäude (vom Waschsalon bis zum 40 × 26 Felder großen Hauptquartier). Die Leiste oben
zeigt, wie sauber die Welt schon ist. Alle Werte: [docs/progression.md](docs/progression.md).

Der Spielstand wird automatisch gespeichert.

![Start im Waschsalon](docs/img/waschsalon.png)
![Kleine Anlage mit Maschinen und Bändern](docs/img/anlage.png)
![Bau-Modus](docs/img/bau-modus.png)
![Büro mit Upgrades](docs/img/buero.png)
![Abschluss-Video](docs/img/abschluss-video.png)

## Release

Was für Steam noch fehlt und wer was erledigt: [docs/steam-release.md](docs/steam-release.md).
Export-Vorlagen für Windows und Linux liegen in `export_presets.cfg`.

## Tests

Automatische Tests laufen ohne Fenster:

```
GODOT=/pfad/zu/godot ./run_tests.sh
```

Vor jedem Update zusätzlich die Startprüfung (Import wie im Editor, echter Start mit
Fenster, Durchlauf Menü → Waschsalon → Wäsche nehmen und schrubben, auch mit altem und
leerem Klassen-Cache; jede Fehlermeldung oder Warnung von Godot lässt sie fehlschlagen).
Unter Windows geht das in der Git Bash:

```
GODOT=/pfad/zu/godot ./tests/check_start.sh
```

Auf GitHub laufen Tests und Startprüfung automatisch bei jedem Push und Pull Request.

## Ordnerstruktur

```
scenes/    Szenen (.tscn)
scripts/   GDScript-Dateien
assets/    Modelle, Texturen, Audio, UI
docs/      Design-Notizen
tests/     automatische Tests und Screenshot-Werkzeug
```
