extends Node

signal room_created(port: int)
signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_failed()
signal match_started()

const DEFAULT_PORT: int = 7777
var peer: ENetMultiplayerPeer = null

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)

func create_room(port: int = DEFAULT_PORT) -> Error:
	leave_room()
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(port, 1)
	if err != OK:
		peer = null
		return err
	multiplayer.multiplayer_peer = peer
	GlobalVariables.is_multiplayer = true
	GlobalVariables.is_host = true
	room_created.emit(port)
	return OK

func join_room(address: String, port: int = DEFAULT_PORT) -> Error:
	leave_room()
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		peer = null
		return err
	multiplayer.multiplayer_peer = peer
	GlobalVariables.is_multiplayer = true
	GlobalVariables.is_host = false
	return OK

func leave_room() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	peer = null
	GlobalVariables.is_multiplayer = false
	GlobalVariables.is_host = true

func _on_peer_connected(id: int) -> void:
	player_connected.emit(id)
	if GlobalVariables.is_host:
		_start_match_rpc.rpc()

func _on_peer_disconnected(id: int) -> void:
	player_disconnected.emit(id)

func _on_connected_to_server() -> void:
	pass

func _on_connection_failed() -> void:
	connection_failed.emit()
	leave_room()

@rpc("authority", "call_local", "reliable")
func _start_match_rpc() -> void:
	match_started.emit()
	get_tree().change_scene_to_file("res://main_game.tscn")
