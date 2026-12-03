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

## Steuerung

| Taste | Aktion |
|---|---|
| WASD | laufen |
| Maus | umsehen |
| Leertaste | springen |
| Linksklick halten | Popcorn in der Nähe aufsammeln (Hand fasst 5) |
| Rechtsklick | ein Popcorn dorthin werfen, wo das Fadenkreuz hinzeigt |
| E | am Mülleimer die ganze Hand ausleeren |
| Esc | Maus freigeben (Klick fängt sie wieder) |

Jedes Popcorn im Mülleimer bringt 1 $. Treffer per Wurf zählen genauso.

## Tests

Automatische Tests laufen ohne Fenster:

```
GODOT=/pfad/zu/godot ./run_tests.sh
```

## Ordnerstruktur

```
scenes/    Szenen (.tscn)
scripts/   GDScript-Dateien
assets/    Modelle, Texturen, Audio, UI
docs/      Design-Notizen
tests/     automatische Tests und Screenshot-Werkzeug
```

## Status

Spielbarer Prototyp: ein Kinosaal, Popcorn aufsammeln, werfen, Geld verdienen.

![Prototyp](docs/img/prototyp.png)
