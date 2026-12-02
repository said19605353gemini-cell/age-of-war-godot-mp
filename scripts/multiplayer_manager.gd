extends Node

signal room_created(room_code: String)
signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_failed()
signal match_started()
signal debug_msg(text: String)

const RTDB_URL := "https://webrtcoyungerizekali-default-rtdb.europe-west1.firebasedatabase.app/godot_rooms"

var rtc_mp: WebRTCMultiplayerPeer = null
var rtc_conn: WebRTCPeerConnection = null
var current_room_code: String = ""
var current_password: String = ""
var local_ice_list: Array = []
var remote_ice_applied: int = 0
var answer_applied: bool = false
var poll_timer: Timer = null
var http_req: HTTPRequest = null

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)

	http_req = HTTPRequest.new()
	add_child(http_req)
	http_req.request_completed.connect(_on_http_completed)

	poll_timer = Timer.new()
	poll_timer.wait_time = 1.5
	poll_timer.timeout.connect(_on_poll_timeout)
	add_child(poll_timer)

func create_room(password: String = "") -> Error:
	leave_room()
	current_room_code = "ODA-" + str(randi_range(1000, 9999))
	current_password = password
	GlobalVariables.is_multiplayer = true
	GlobalVariables.is_host = true

	rtc_mp = WebRTCMultiplayerPeer.new()
	var err := rtc_mp.create_server()
	if err != OK:
		return err
	multiplayer.multiplayer_peer = rtc_mp

	rtc_conn = WebRTCPeerConnection.new()
	rtc_conn.initialize({"iceServers": [{"urls": ["stun:stun.l.google.com:19302"]}]})
	rtc_conn.session_description_created.connect(_on_host_sdp_created)
	rtc_conn.ice_candidate_created.connect(_on_ice_created)
	rtc_mp.add_peer(rtc_conn, 2)
	rtc_conn.create_offer()

	room_created.emit(current_room_code)
	return OK

func join_room(room_code: String, password: String = "") -> Error:
	leave_room()
	current_room_code = room_code.strip_edges().to_upper()
	current_password = password
	if current_room_code.is_empty():
		return ERR_INVALID_PARAMETER

	GlobalVariables.is_multiplayer = true
	GlobalVariables.is_host = false

	rtc_mp = WebRTCMultiplayerPeer.new()
	var err := rtc_mp.create_client(2)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = rtc_mp

	http_req.request(RTDB_URL + "/" + current_room_code + ".json")
	return OK

func leave_room() -> void:
	if poll_timer:
		poll_timer.stop()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	rtc_mp = null
	rtc_conn = null
	local_ice_list.clear()
	remote_ice_applied = 0
	answer_applied = false
	GlobalVariables.is_multiplayer = false
	GlobalVariables.is_host = true

func _on_host_sdp_created(type: String, sdp: String) -> void:
	rtc_conn.set_local_description(type, sdp)
	var payload := JSON.stringify({
		"fields": {
			"hasPassword": {"booleanValue": not current_password.is_empty()},
			"password": {"stringValue": current_password},
			"offerType": {"stringValue": type},
			"offerSdp": {"stringValue": sdp},
			"answerType": {"stringValue": ""},
			"answerSdp": {"stringValue": ""},
			"hostIce": {"stringValue": "[]"},
			"guestIce": {"stringValue": "[]"}
		}
	})
	http_req.request(RTDB_URL + "?documentId=" + current_room_code, ["Content-Type: application/json"], HTTPClient.METHOD_POST, payload)
	poll_timer.start()

func _on_guest_sdp_created(type: String, sdp: String) -> void:
	rtc_conn.set_local_description(type, sdp)
	var url := RTDB_URL + "/" + current_room_code + "?updateMask.fieldPaths=answerType&updateMask.fieldPaths=answerSdp"
	var payload := JSON.stringify({
		"fields": {
			"answerType": {"stringValue": type},
			"answerSdp": {"stringValue": sdp}
		}
	})
	http_req.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_PATCH, payload)
	poll_timer.start()

func _on_ice_created(media: String, index: int, name: String) -> void:
	local_ice_list.append({"m": media, "i": index, "n": name})
	var field := "hostIce" if GlobalVariables.is_host else "guestIce"
	var url := RTDB_URL + "/" + current_room_code + "?updateMask.fieldPaths=" + field
	var payload := JSON.stringify({"fields": {field: {"stringValue": JSON.stringify(local_ice_list)}}})
	var ice_req := HTTPRequest.new()
	add_child(ice_req)
	ice_req.request_completed.connect(func(_r, _c, _h, _b): ice_req.queue_free())
	ice_req.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_PATCH, payload)

func _on_poll_timeout() -> void:
	if current_room_code.is_empty():
		return
	http_req.request(RTDB_URL + "/" + current_room_code + ".json")

func _on_http_completed(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		debug_msg.emit("RTDB HTTP %d: %s" % [code, body.get_string_from_utf8().left(80)])
		return
	if not rtc_conn:
		return
	var json = JSON.parse_string(body.get_string_from_utf8())
	if typeof(json) != TYPE_DICTIONARY or not json.has("fields"):
		return
	var f: Dictionary = json["fields"]

	if GlobalVariables.is_host:
		var ans_sdp: String = f.get("answerSdp", {}).get("stringValue", "")
		if not answer_applied and not ans_sdp.is_empty():
			answer_applied = true
			rtc_conn.set_remote_description(f.get("answerType", {}).get("stringValue", "answer"), ans_sdp)
		_apply_remote_ice(f.get("guestIce", {}).get("stringValue", "[]"))
	else:
		if not answer_applied:
			var locked: bool = f.get("hasPassword", {}).get("booleanValue", false)
			var pw: String = f.get("password", {}).get("stringValue", "")
			if locked and pw != current_password:
				connection_failed.emit()
				leave_room()
				return
			var off_sdp: String = f.get("offerSdp", {}).get("stringValue", "")
			if not off_sdp.is_empty():
				answer_applied = true
				rtc_conn = WebRTCPeerConnection.new()
				rtc_conn.initialize({"iceServers": [{"urls": ["stun:stun.l.google.com:19302"]}]})
				rtc_conn.session_description_created.connect(_on_guest_sdp_created)
				rtc_conn.ice_candidate_created.connect(_on_ice_created)
				rtc_mp.add_peer(rtc_conn, 1)
				rtc_conn.set_remote_description(f.get("offerType", {}).get("stringValue", "offer"), off_sdp)
		_apply_remote_ice(f.get("hostIce", {}).get("stringValue", "[]"))

func _apply_remote_ice(ice_json: String) -> void:
	var arr = JSON.parse_string(ice_json)
	if typeof(arr) != TYPE_ARRAY:
		return
	while remote_ice_applied < arr.size():
		var c: Dictionary = arr[remote_ice_applied]
		rtc_conn.add_ice_candidate(c.get("m", ""), int(c.get("i", 0)), c.get("n", ""))
		remote_ice_applied += 1

func _on_peer_connected(id: int) -> void:
	poll_timer.stop()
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
