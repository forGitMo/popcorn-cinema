# Steam-Release: Checkliste

Stand: Dezember 2026. Was Claude vorbereiten konnte, ist abgehakt. Alles mit
**(Moritz)** braucht deinen Account, Geld oder eine Entscheidung.

## 1. Vorher entscheiden

- [ ] **(Moritz)** Endgültiger Spielname (Arbeitstitel: „Wäscherei-Imperium“). Vorher prüfen, ob der Name auf Steam und als Marke frei ist.
- [ ] **(Moritz)** Preis (Koop-Incremental-Spiele liegen oft bei 5 bis 15 €) oder kostenlos.
- [ ] **(Moritz)** Early Access oder Vollversion.

## 2. Steamworks-Konto

- [ ] **(Moritz)** Steamworks-Partnerkonto anlegen: <https://partner.steamgames.com/steamdirect>
  (Steuer- und Bankdaten, Identitätsprüfung).
- [ ] **(Moritz)** Steam-Direct-Gebühr bezahlen: 100 US-$ pro Spiel, wird nach 1.000 $ Umsatz
  zurückerstattet ([Steamworks-Doku](https://partner.steamgames.com/doc/gettingstarted/appfee)).
  Danach gibt es eine **App-ID**.
- [ ] Wartezeit einplanen: Nach dem Bezahlen dauert es ca. 30 Tage bis zur Veröffentlichung,
  die Store-Seite sollte mindestens 2 Wochen vorher als „Demnächst“ sichtbar sein.

## 3. Steam ins Spiel einbauen (Claude kann das übernehmen, sobald die App-ID da ist)

- [x] Netzwerk-Code ist vorbereitet: Nur `scripts/autoload/net.gd` muss den Transport kennen.
- [ ] [GodotSteam](https://github.com/GodotSteam/GodotSteam) (GDExtension) für Godot 4.3 einbinden.
- [ ] Steam-Transport in `Net._create_host_peer` / `_create_client_peer` mit `SteamMultiplayerPeer`
  ([GodotSteam MultiplayerPeer](https://codeberg.org/godotsteam/multiplayerpeer/releases))
  oder dem [Steam Multiplayer Peer von expressobits](https://github.com/expressobits/steam-multiplayer-peer).
- [ ] Menü: „Koop hosten“ legt eine Steam-Lobby an, Freunde treten über das Steam-Overlay bei.
- [ ] `steam_appid.txt` mit der App-ID (nur zum lokalen Testen, nicht ausliefern).
- [ ] Optional: Errungenschaften (Ideen: erste Waschmaschine, erstes Förderband,
  Großwäscherei erreicht, 10.000 Stück gewaschen, Abschluss-Video gesehen),
  Steam Cloud für `user://savegame.json`.

## 4. Builds

- [x] Export-Vorlagen für Windows und Linux in `export_presets.cfg`
  (Ausgabe nach `build/`, Tests und Doku werden nicht mitgepackt).
- [x] Automatische Tests auf GitHub bei jedem Push und PR (`.github/workflows/tests.yml`).
- [ ] **(Moritz)** In Godot einmal „Editor → Export-Vorlagen verwalten → Herunterladen“, dann
  „Projekt → Exportieren“. Windows-Build auf einem echten Windows-PC testen.
- [ ] Eigenes Spiel-Icon (aktuell Godot-Standard) und Windows-Icon im Export setzen.
- [ ] Optional: macOS-Export (braucht Apple-Signierung, aufwändiger).

## 5. Store-Seite **(Moritz)**

Pflicht-Grafiken laut Steamworks (Größen vorher in der Steamworks-Doku „Graphical Assets“
gegenprüfen, Valve ändert sie gelegentlich):

- [ ] Header Capsule, Small Capsule, Main Capsule, Vertical Capsule, Library-Grafiken
- [ ] Mindestens 5 Screenshots (die Bilder in `docs/img/` sind Platzhalter-Optik)
- [ ] Trailer (sehr empfohlen)
- [ ] Kurzbeschreibung, lange Beschreibung, Tags (Incremental, Co-op, Casual, Cute, Funny)
- [ ] Altersfreigabe-Fragebogen, Systemanforderungen

## 6. Bevor es rausgeht

- [ ] Echte Grafik statt Platzhalterformen (Figuren, Maschinen, Wäsche, Gebäude)
- [ ] Echte Sounds und Musik statt der erzeugten Pieptöne in `scripts/autoload/sfx.gd`
- [ ] Balancing anspielen (Ziel: 1,5 bis 2,5 h bis zur Gala-Premiere)
- [ ] Koop über das Internet mit Freunden testen (nach Steam-Einbau)
- [ ] Lizenzen: Godot (MIT) und GodotSteam (MIT) in den Credits nennen
- [ ] **(Moritz)** Build mit SteamPipe hochladen, Review bei Valve einreichen, Release-Knopf
