# Popcorn Cinema (Arbeitstitel)

3D-Incremental-Game im Koop: Sammelt Popcorn vom Kinoboden auf, werft es weg, verdient Geld und rüstet auf, bis das größte Kino blitzsauber ist.

> Der Name ist ein Arbeitstitel. Der richtige Spielname steht noch aus.

## Konzept

- **Genre:** Incremental-Game in 3D, cartoonig
- **Plattform:** PC (Release voraussichtlich über Steam)
- **Multiplayer:** Koop für bis zu 6 Spieler
- **Core Loop:** Popcorn aufsammeln → in den Mülleimer werfen → Geld → Upgrades
- **Upgrades:** bloße Hände → Eimer → Besen → Staubsauger → gigantische Sauger → Drohnen …
- **Progression:** immer größere Kinosäle, danach immer größere Kinos
- **Ende:** Das Spiel hat ein echtes Ende, es ist kein endloses Idle-Game.

## Technik

- Engine: [Godot 4](https://godotengine.org/) (Projekt angelegt für 4.3+, Forward+)
- Sprache: GDScript

## Projekt öffnen

1. Godot 4 installieren.
2. Im Projektmanager „Importieren“ wählen und die `project.godot` in diesem Ordner öffnen.
3. Mit F5 starten.

## Koop

Bis zu 6 Spieler. Im Menü „Koop hosten“ wählen; die anderen tragen die IP des Hosts ein
und klicken „Beitreten“ (UDP-Port 24680). Geld und Upgrades teilt sich das Team.
Details zur Technik und zum späteren Steam-Anschluss: [docs/multiplayer.md](docs/multiplayer.md).

## Steuerung

| Taste | Aktion |
|---|---|
| WASD | laufen |
| Maus | umsehen |
| Leertaste | springen |
| Linksklick halten | Popcorn in der Nähe aufsammeln (Hand fasst 5) |
| Rechtsklick (halten) | Popcorn dorthin werfen, wo das Fadenkreuz hinzeigt |
| E | am Mülleimer alles ausleeren, an der Popcorn-Theke den Shop öffnen |
| Esc | Pausenmenü: Einstellungen (Maus, Lautstärke, Vollbild) und zurück ins Menü |

Jedes Popcorn im Mülleimer bringt 1 $. Treffer per Wurf zählen genauso.

## Fortschritt

Im Shop an der Popcorn-Theke gibt es Werkzeuge (bis zum Riesensauger), Behälter (bis zum
Container-Rucksack), mehr Zuschauer, Putz-Drohnen und den Umzug in den nächsten Saal.
Drei Kinos mit je drei Sälen, jeder größer und lukrativer. Im letzten Saal wartet die
Gala-Premiere als Finale, danach ist das Spiel geschafft. Der Spielstand wird automatisch
gespeichert. Alles im Detail: [docs/progression.md](docs/progression.md).

![IMAX-Saal](docs/img/imax.png)

## Release

Was für Steam noch fehlt und wer was erledigt: [docs/steam-release.md](docs/steam-release.md).
Export-Vorlagen für Windows und Linux liegen in `export_presets.cfg`.

## Tests

Automatische Tests laufen ohne Fenster:

```
GODOT=/pfad/zu/godot ./run_tests.sh
```

Auf GitHub laufen die Tests automatisch bei jedem Push und Pull Request.

## Ordnerstruktur

```
scenes/    Szenen (.tscn)
scripts/   GDScript-Dateien
assets/    Modelle, Texturen, Audio, UI
docs/      Design-Notizen
tests/     automatische Tests und Screenshot-Werkzeug
```

## Status

Spielbarer Prototyp: ein Kinosaal, Popcorn aufsammeln, werfen, Geld verdienen, Upgrades im Shop kaufen, Koop für bis zu 6 Spieler.

![Prototyp](docs/img/prototyp.png)
