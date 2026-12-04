# Koop-Multiplayer

Bis zu 6 Spieler. Einer hostet (spielt selbst mit), die anderen treten bei.

## Wer entscheidet was?

| Was | Wer hat die Wahrheit | Wie kommt es zu den anderen |
|---|---|---|
| Bewegung und Blickrichtung einer Figur | der Spieler selbst | `MoveSync` (MultiplayerSynchronizer, nur bei Änderung) |
| Was eine Figur trägt (`carried`), ob sie gerade von Hand arbeitet (`working`), Aussehen (`appearance`) | Host | `StateSync` am Spieler (Aussehen auch beim Spawn) |
| Aufbau der Anlage (welche Station wo, Richtung) | Host | `Factory._sync_layout` (zuverlässig, bei jeder Änderung und beim Beitreten) |
| Wäsche auf Bändern und in Stationen, Strombedarf | Host | `Factory._sync_items` (10× pro Sekunde, kompakt als Zahlenliste); Gäste schieben die Bänder dazwischen weich weiter |
| Verkäufe (für „+12 $“ und Kassen-Ton) | Host | `Factory._sold_remote` |
| Geld, Upgrades, Statistik, Ende | Host | `GameState._sync_state` (RPC) |
| Spielerfiguren (Spawnen, Entfernen) | Host | `PlayerSpawner` mit `spawn_function` |

Aktionen laufen immer als Anfrage an den Host, der sie prüft (Reichweite mit etwas
Toleranz für Verzögerung, Platz im Korb, genug Geld):

- Hineinlegen / Abgeben (E): `Player._server_use` (legt hinein, sonst nimmt es heraus)
- Herausnehmen (Rechtsklick): `Player._server_take`
- Handarbeit (Linksklick halten): `Player._server_work` (0,1 s pro Anfrage)
- Bauen und Abreißen: `Factory._server_build`, `Factory._server_remove`
- Aussehen ändern: `Player._server_set_appearance` (Host repariert ungültige Werte)
- Kaufen: `GameState.request_buy` → `_server_buy`

Die ganze Simulation (Annahme, Bänder, Maschinen, Strom, Verkauf) rechnet nur der Host
in `Factory.tick`.

Allein spielen nutzt denselben Code mit Godots `OfflineMultiplayerPeer`; der Spieler
ist dann einfach gleichzeitig Host.

## Ablauf

1. Menü (`scenes/menu.tscn`): Name, „Allein spielen“, „Koop hosten“ oder IP + „Beitreten“.
2. Die Spielszene (`scenes/main.tscn`) lädt und startet erst dann das Netzwerk
   (`Net.start()`). So haben Clients die Szene schon, wenn der Host ihnen Spieler und
   die Anlage schickt.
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
  localhost und prüft Spawnen, Namen, Aussehen, Anlage und Wäsche-Replikation,
  Nehmen, Hineinlegen, Schrubben, Verkaufen, Kaufen, Bauen und Verlassen. Läuft auch in `./run_tests.sh` mit.
- Von Hand: Godot zweimal starten (im Editor unter „Debug → Mehrere Instanzen
  starten“ 2 auswählen), einmal hosten, einmal mit `127.0.0.1` beitreten.
- Im LAN muss der Host UDP-Port 24680 in der Firewall freigeben.
