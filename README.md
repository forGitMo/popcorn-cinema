# Popcorn Cinema (Arbeitstitel)

3D-Incremental-Game im Koop: Sammelt Popcorn vom Kinoboden auf, werft es weg, verdient Geld und rüstet auf, bis das größte Kino blitzsauber ist.

> Der Name ist ein Arbeitstitel. Der richtige Spielname steht noch aus.

## Konzept

- **Genre:** Incremental-Game in 3D, cartoonig
- **Plattform:** PC (Release voraussichtlich über Steam)
- **Multiplayer:** Koop für bis zu 6 Spieler
- **Core Loop:** Popcorn aufsammeln → in den Mülleimer werfen → Geld → Upgrades
- **Upgrades:** bloße Hände → Eimer → Besen → Staubsauger → gigantische Sauger → Drohnen …
- **Perspektive:** Ich-Perspektive (First Person)
- **Open World:** Vom Foyer führen Türen in alle neun Säle der drei Kinos. Man sucht
  sich selbst aus, wo man putzt; jeder Saal merkt sich, wie weit er schon sauber ist.
- **Popcorn-Fabrik im Keller:** Mülleimer rutschen in den Keller, Popcorn wird gereinigt,
  neu gepoppt, glasiert und verpackt und am Kiosk teurer verkauft.
- **Automatik im Saal:** selbst Förderbänder, Saugrohre und Mülleimer bauen, die das
  Popcorn von allein wegschaffen (wie Factorio, nur im Kleinen).
- **Charakter:** eigener Look (Farbe, Hut, Augen, Extra) im Mitarbeiterraum
- **Ende:** Das Spiel hat ein echtes Ende, es ist kein endloses Idle-Game.

## Technik

- Engine: [Godot 4.7](https://godotengine.org/) (Forward+)
- Sprache: GDScript

## Projekt öffnen

1. Godot 4.7 installieren.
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
| Linksklick halten | Popcorn in der Nähe aufsammeln und den Boden fegen (Hände fassen 5) |
| Rechtsklick (halten) | Popcorn dorthin werfen, wo das Fadenkreuz hinzeigt |
| E | am Mülleimer ausleeren, an der Popcorn-Theke den Shop öffnen, im Mitarbeiterraum an der Garderobe den Charakter ändern oder durch eine Tür gehen (Foyer, Säle) |
| B | im Saal: Bau-Modus an/aus. Dann 1–3 Bauteil wählen (Förderband, Saugrohr, Mülleimer), R drehen, Linksklick bauen, Rechtsklick abreißen |
| Esc | Pausenmenü: Einstellungen (Maus, Lautstärke, Vollbild) und zurück ins Menü |

Jedes Popcorn im Mülleimer bringt 1 $. Treffer per Wurf zählen genauso.

## Fortschritt

Jedes Spiel startet im Mitarbeiterraum. Durch die Tür geht es ins Foyer, von dort in
jeden der neun Säle (drei Kinos mit je drei Sälen). Jeder Saal ist anfangs randvoll mit
Popcorn: Der ganze Boden ist bedeckt, beim Fegen entstehen Bahnen. Größere Säle bringen
mehr Geld pro Popcorn. Wer einen Saal verlässt, findet ihn später genau so wieder. Sind
alle neun sauber, ist das Spiel geschafft. Im Shop gibt es Werkzeuge (bis zum Riesensauger), Behälter (bis
zum Container-Rucksack), schnelleres Ausleeren und Putz-Drohnen. Der Spielstand wird
automatisch gespeichert. Alles im Detail: [docs/progression.md](docs/progression.md).

![Foyer mit Türen zu den Sälen](docs/img/foyer.png)
![Popcorn-Fabrik im Keller](docs/img/fabrik.png)
![Förderbänder und Saugrohr im Saal](docs/img/foerderbaender.png)
![Popcorn-Teppich](docs/img/popcorn-teppich.png)
![Fegen zieht Bahnen](docs/img/fegen.png)
![Ich-Perspektive im vollen Saal](docs/img/ich-perspektive.png)
![Mitarbeiterraum](docs/img/mitarbeiterraum.png)
![Charakter-Editor](docs/img/charakter.png)

## Release

Was für Steam noch fehlt und wer was erledigt: [docs/steam-release.md](docs/steam-release.md).
Export-Vorlagen für Windows und Linux liegen in `export_presets.cfg`.

## Tests

Automatische Tests laufen ohne Fenster:

```
GODOT=/pfad/zu/godot ./run_tests.sh
```

Vor jedem Update zusätzlich die Startprüfung (Import wie im Editor, echter Start mit
Fenster, Durchlauf Menü → Mitarbeiterraum → Saal; jede Fehlermeldung oder Warnung von
Godot lässt sie fehlschlagen). Unter Windows geht das in der Git Bash:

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

## Status

Spielbarer Prototyp: ein Kinosaal, Popcorn aufsammeln, werfen, Geld verdienen, Upgrades im Shop kaufen, Koop für bis zu 6 Spieler.

![Prototyp](docs/img/prototyp.png)
