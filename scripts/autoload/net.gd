extends Node
## Netzwerk (Autoload "Net").
##
## Modell: Der Host ist der Server und hat die Wahrheit über Wäsche, Maschinen, Geld und Upgrades.
## Jeder Spieler steuert seine eigene Figur und schickt Aktionen (nehmen, ablegen,
## arbeiten, bauen, kaufen) als Anfrage an den Host.
##
## Transport: Heute ENet (LAN/IP). Für Steam wird später nur `_create_host_peer` /
## `_create_client_peer` um einen Steam-Peer ergänzt (z. B. GodotSteam mit
## SteamMultiplayerPeer). Der Rest des Spiels kennt nur Godots MultiplayerAPI.

signal connection_failed(reason: String)
signal session_ended(reason: String)
## Nur auf dem Host: ein Spieler ist fertig verbunden und hat seinen Namen geschickt.
signal player_registered(id: int, player_name: String)
## Nur auf dem Host: ein Spieler hat das Spiel verlassen.
signal player_left(id: int)

enum Mode { OFFLINE, HOST, CLIENT }
enum Transport { ENET, STEAM }

const DEFAULT_PORT := 24680
const MAX_PLAYERS := 6

var mode := Mode.OFFLINE
var transport := Transport.ENET
var address := "127.0.0.1"
var port := DEFAULT_PORT
var player_name := "Spieler"
## Spielstand laden/speichern (nur Host bzw. offline). Das Menü schaltet es ein;
## Tests lassen es aus, damit sie keinen echten Spielstand überschreiben.
var use_save := false
## Beim nächsten Start einen vorhandenen Spielstand verwerfen.
var new_game := false
## Namen aller Spieler, vom Host verteilt: peer_id -> Name.
var player_names := {}


## Merkt sich, wie das nächste Spiel starten soll. Gestartet wird in `start()`,
## sobald die Spielszene geladen ist.
func configure(new_mode: Mode, new_address := "127.0.0.1", new_port := DEFAULT_PORT) -> void:
	mode = new_mode
	address = new_address
	port = new_port


## Startet Host, Client oder Offline-Spiel. Gibt bei Fehlern eine Meldung zurück, sonst "".
func start() -> String:
	stop()
	match mode:
		Mode.HOST:
			var peer := _create_host_peer()
			if peer == null:
				return "Konnte keinen Server auf Port %d öffnen." % port
			multiplayer.multiplayer_peer = peer
		Mode.CLIENT:
			var peer := _create_client_peer()
			if peer == null:
				return "Konnte keine Verbindung zu %s:%d aufbauen." % [address, port]
			multiplayer.multiplayer_peer = peer
		_:
			multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	player_names = {multiplayer.get_unique_id(): player_name} if mode != Mode.CLIENT else {}
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)
		multiplayer.server_disconnected.connect(_on_server_disconnected)
		multiplayer.connected_to_server.connect(_on_connected_to_server)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	return ""


func stop() -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	player_names = {}


func is_online() -> bool:
	return mode != Mode.OFFLINE


func _create_host_peer() -> MultiplayerPeer:
	match transport:
		Transport.ENET:
			var peer := ENetMultiplayerPeer.new()
			# MAX_PLAYERS - 1, weil der Host selbst mitspielt.
			if peer.create_server(port, MAX_PLAYERS - 1) != OK:
				return null
			return peer
		Transport.STEAM:
			push_error("Steam-Transport ist noch nicht eingebaut (siehe docs/multiplayer.md).")
	return null


func _create_client_peer() -> MultiplayerPeer:
	match transport:
		Transport.ENET:
			var peer := ENetMultiplayerPeer.new()
			if peer.create_client(address, port) != OK:
				return null
			return peer
		Transport.STEAM:
			push_error("Steam-Transport ist noch nicht eingebaut (siehe docs/multiplayer.md).")
	return null


func _on_connected_to_server() -> void:
	_register_name.rpc_id(1, player_name)


func _on_connection_failed() -> void:
	connection_failed.emit("Verbindung zu %s fehlgeschlagen." % address)


func _on_server_disconnected() -> void:
	session_ended.emit("Die Verbindung zum Host wurde getrennt.")


func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		player_names.erase(id)
		_sync_names.rpc(player_names)
		player_left.emit(id)


## Client → Host: „So heiße ich.“
@rpc("any_peer", "reliable")
func _register_name(new_name: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if player_names.size() >= MAX_PLAYERS:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	var clean := new_name.strip_edges().left(20)
	player_names[id] = clean if clean != "" else "Spieler %d" % (player_names.size() + 1)
	_sync_names.rpc(player_names)
	player_registered.emit(id, player_names[id])


@rpc("authority", "call_local", "reliable")
func _sync_names(names: Dictionary) -> void:
	player_names = names
