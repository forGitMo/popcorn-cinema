# Koop-Multiplayer

Bis zu 6 Spieler. Einer hostet (spielt selbst mit), die anderen treten bei.

## Wer entscheidet was?

| Was | Wer hat die Wahrheit | Wie kommt es zu den anderen |
|---|---|---|
| Bewegung und Blickrichtung einer Figur | der Spieler selbst | `MoveSync` (MultiplayerSynchronizer, nur bei Änderung) |
| Popcorn (Entstehen, Physik, Verschwinden) | Host | `PopcornSpawner` + `Sync` pro Popcorn (Position, nur bei Änderung) |
| Wie viel eine Figur trägt (`carried`), ob sie gerade ausleert (`dumping`), Aussehen (`appearance`) | Host | `StateSync` am Spieler (Aussehen auch beim Spawn) |
| Geld, Upgrades, geladene Säle (`active_halls`), Fortschritt und saubere Säle | Host | `GameState._sync_state` (RPC) |
| Wo eine Figur ist (`zone`: Mitarbeiterraum, Foyer oder Saal) | Host | `StateSync` am Spieler |
| Spielerfiguren (Spawnen, Entfernen) | Host | `PlayerSpawner` mit `spawn_function` |

Aktionen laufen immer als Anfrage an den Host, der sie prüft (Reichweite mit etwas
Toleranz für Verzögerung, Platz in der Hand, genug Geld):

- Aufheben: `Player._server_grab`
- Werfen: `Player._server_throw` (Host erzeugt das fliegende Popcorn)
- Ausleeren: `Player._server_dump` (startet das Ausleeren, der Host leert dann Stück für Stück)
- Aussehen ändern: `Player._server_set_appearance` (Host repariert ungültige Werte)
- Durch eine Tür gehen: `Player._server_travel` → `Main.travel` (Host lädt den Saal, setzt `zone` und teleportiert die Figur)
- Kaufen: `GameState.request_buy` → `_server_buy`

Allein spielen nutzt denselben Code mit Godots `OfflineMultiplayerPeer`; der Spieler
ist dann einfach gleichzeitig Host.

## Ablauf

1. Menü (`scenes/menu.tscn`): Name, „Allein spielen“, „Koop hosten“ oder IP + „Beitreten“.
2. Die Spielszene (`scenes/main.tscn`) lädt und startet erst dann das Netzwerk
   (`Net.start()`). So haben Clients die Szene schon, wenn der Host ihnen Spieler und
   Popcorn schickt.
3. Ein Client schickt nach dem Verbinden seinen Namen (`Net._register_name`), erst dann
   spawnt der Host seine Figur. Mehr als 6 Spieler werden abgewiesen.
4. Verliert ein Client die Verbindung zum Host, landet er mit einer Meldung im Menü.

## Steam später andocken

Alles Netzwerk-Spezifische steckt in `scripts/autoload/net.gd`, in
`_create_host_peer()` und `_create_client_peer()`. Für Steam:

1. [GodotSteam](https://godotsteam.com/) mit `SteamMultiplayerPeer` einbinden.
2. Dort im Zweig `Transport.STEAM` statt ENet einen Steam-Peer erzeugen
   (Host: Lobby anlegen, Client: Lobby beitreten).
3. Im Menü statt IP-Feld „Freunde einladen“ / Steam-Overlay anbieten.

Der Rest des Spiels (Spawner, Synchronizer, RPCs) bleibt unverändert, weil er nur
Godots MultiplayerAPI benutzt.

## Testen

- `tests/run_multiplayer_test.sh` startet Host und Gast als zwei Prozesse auf
  localhost und prüft Spawnen, Namen, Popcorn-Replikation, Kaufen, Aufheben,
  Ausleeren und Verlassen. Läuft auch in `./run_tests.sh` mit.
- Von Hand: Godot zweimal starten (im Editor unter „Debug → Mehrere Instanzen
  starten“ 2 auswählen), einmal hosten, einmal mit `127.0.0.1` beitreten.
- Im LAN muss der Host UDP-Port 24680 in der Firewall freigeben.
