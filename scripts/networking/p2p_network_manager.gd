extends Node
## Host-Authoritative P2P Listen-Server Manager with Portable CreatureDNA Sync.

signal peer_list_changed(peers: Array)
signal world_meta_received(meta: Dictionary)
signal peer_dna_synced(peer_id: int, dna_dict: Dictionary)

const DEFAULT_PORT := 7777
const MAX_PEERS := 16

var connected_peers: Dictionary = {}
var peer_dna_registry: Dictionary = {}
var transport_mode: String = "enet"


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_host)
	multiplayer.server_disconnected.connect(_on_host_disconnected)


func host_lan_world(port: int = DEFAULT_PORT) -> Error:
	transport_mode = "enet"
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PEERS)
	if err != OK:
		push_error("Failed to host ENet listen-server on port %d: %s" % [port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	connected_peers.clear()
	peer_dna_registry.clear()
	connected_peers[1] = {"name": "Host", "ep": 50}
	if DNAStorage.active_player_dna:
		peer_dna_registry[1] = DNAStorage.active_player_dna.to_dict()
	peer_list_changed.emit(connected_peers.keys())
	return OK


func join_lan_world(address: String = "127.0.0.1", port: int = DEFAULT_PORT) -> Error:
	transport_mode = "enet"
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		push_error("Failed to connect to %s:%d: %s" % [address, port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	return OK


func init_webrtc_p2p_mesh(room_code: String, signaling_url: String = "") -> void:
	transport_mode = "webrtc"
	var rtc_peer := WebRTCMultiplayerPeer.new()
	var err := rtc_peer.create_server()
	if err == OK:
		multiplayer.multiplayer_peer = rtc_peer
		print("[WebRTC] Initialized P2P mesh for room '%s' (signaling=%s)" % [room_code, signaling_url])


func close_session() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	connected_peers.clear()
	peer_dna_registry.clear()


func _on_peer_connected(peer_id: int) -> void:
	connected_peers[peer_id] = {"name": "Peer_%d" % peer_id, "ep": 50}
	peer_list_changed.emit(connected_peers.keys())
	if multiplayer.is_server():
		_rpc_sync_world_meta.rpc_id(peer_id, WorldSaveManager.active_world_meta)
		for existing_id in peer_dna_registry.keys():
			_rpc_broadcast_peer_dna.rpc_id(peer_id, existing_id, peer_dna_registry[existing_id])


func _on_peer_disconnected(peer_id: int) -> void:
	connected_peers.erase(peer_id)
	peer_dna_registry.erase(peer_id)
	peer_list_changed.emit(connected_peers.keys())


func _on_connected_to_host() -> void:
	var my_id := multiplayer.get_unique_id()
	if DNAStorage.active_player_dna:
		_rpc_submit_player_dna.rpc_id(1, DNAStorage.active_player_dna.to_dict())
	print("[P2P] Connected to host as peer %d and submitted portable CreatureDNA." % my_id)


func _on_host_disconnected() -> void:
	close_session()


@rpc("authority", "reliable")
func _rpc_sync_world_meta(meta: Dictionary) -> void:
	WorldSaveManager.active_world_meta = meta
	var preset_path: String = meta.get("ecology_preset_path", "res://resources/ecology/coevolutionary_web.tres")
	WorldSaveManager.active_ruleset = load(preset_path) as EcologyRuleset
	world_meta_received.emit(meta)


@rpc("any_peer", "reliable")
func _rpc_submit_player_dna(dna_dict: Dictionary) -> void:
	## Host-authoritative DNA validation: recomputes stats & checks EcologyRuleset.
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var validated := CreatureDNA.from_dict(dna_dict)
	var stats := validated.compute_derived_stats()
	var rules := WorldSaveManager.active_ruleset
	# In Darwinian Crucible, cap imported starting EP unless Sandbox/Sanctuary allows any build
	if rules and not rules.zero_punishment_sandbox and int(stats["ep_cost"]) > 180:
		validated = CreatureDNA.create_default()
	var clean_dict := validated.to_dict()
	peer_dna_registry[sender_id] = clean_dict
	_rpc_broadcast_peer_dna.rpc(sender_id, clean_dict)


@rpc("authority", "call_local", "reliable")
func _rpc_broadcast_peer_dna(peer_id: int, dna_dict: Dictionary) -> void:
	peer_dna_registry[peer_id] = dna_dict
	peer_dna_synced.emit(peer_id, dna_dict)
