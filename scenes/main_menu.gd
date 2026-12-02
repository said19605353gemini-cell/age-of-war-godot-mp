extends Control

const FIRESTORE_URL := "https://firestore.googleapis.com/v1/projects/webrtcoyungerizekali/databases/(default)/documents/godot_rooms"

var mp_panel: PanelContainer = null
var mp_status_lbl: Label = null
var mp_code_input: LineEdit = null
var mp_pass_input: LineEdit = null
var mp_rooms_box: VBoxContainer = null
var mp_http_list: HTTPRequest = null
var mp_http_create: HTTPRequest = null
var mp_manager: Node = null

func _ready() -> void:
	var mp_script = load("res://scripts/multiplayer_manager.gd")
	if mp_script:
		mp_manager = mp_script.new()
		mp_manager.name = "MultiplayerManager"
		add_child(mp_manager)
		mp_manager.room_created.connect(_on_room_created)
		mp_manager.connection_failed.connect(_on_mp_failed)

	var mp_btn := Button.new()
	mp_btn.text = "1v1 Multiplayer (Oda Kur / Katıl)"
	mp_btn.position = Vector2(40, 40)
	mp_btn.custom_minimum_size = Vector2(280, 46)
	mp_btn.z_index = 100
	mp_btn.pressed.connect(_open_mp_lobby)
	add_child(mp_btn)

func _open_mp_lobby() -> void:
	if mp_panel:
		mp_panel.visible = true
		_refresh_rooms()
		return
	mp_http_list = HTTPRequest.new()
	add_child(mp_http_list)
	mp_http_list.request_completed.connect(_on_rooms_fetched)

	mp_http_create = HTTPRequest.new()
	add_child(mp_http_create)

	mp_panel = PanelContainer.new()
	mp_panel.position = Vector2(260, 80)
	mp_panel.custom_minimum_size = Vector2(640, 440)
	mp_panel.z_index = 101
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	mp_panel.add_child(vbox)

	var title := Label.new()
	title.text = "1v1 Online Odalar (Haxball Tarzı)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	mp_pass_input = LineEdit.new()
	mp_pass_input.placeholder_text = "Oda Şifresi / Key (İsteğe Bağlı)"
	mp_pass_input.secret = true
	vbox.add_child(mp_pass_input)

	var create_btn := Button.new()
	create_btn.text = "Oda Kur (Host)"
	create_btn.pressed.connect(_on_create_room)
	vbox.add_child(create_btn)

	var join_row := HBoxContainer.new()
	mp_code_input = LineEdit.new()
	mp_code_input.placeholder_text = "Oda Kodu / IP (Örn: 127.0.0.1)"
	mp_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(mp_code_input)

	var join_btn := Button.new()
	join_btn.text = "Key ile Katıl"
	join_btn.pressed.connect(_on_join_room)
	join_row.add_child(join_btn)
	vbox.add_child(join_row)

	var list_hdr := HBoxContainer.new()
	var list_lbl := Label.new()
	list_lbl.text = "Açık Odalar:"
	list_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_hdr.add_child(list_lbl)
	var refresh_btn := Button.new()
	refresh_btn.text = "Yenile"
	refresh_btn.pressed.connect(_refresh_rooms)
	list_hdr.add_child(refresh_btn)
	vbox.add_child(list_hdr)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, 160)
	mp_rooms_box = VBoxContainer.new()
	mp_rooms_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(mp_rooms_box)
	vbox.add_child(scroll)

	mp_status_lbl = Label.new()
	mp_status_lbl.text = ""
	mp_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(mp_status_lbl)

	var close_btn := Button.new()
	close_btn.text = "Kapat"
	close_btn.pressed.connect(func(): mp_panel.visible = false)
	vbox.add_child(close_btn)

	add_child(mp_panel)
	_refresh_rooms()

func _refresh_rooms() -> void:
	if mp_http_list:
		mp_http_list.request(FIRESTORE_URL)

func _on_rooms_fetched(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not mp_rooms_box: return
	for c in mp_rooms_box.get_children():
		c.queue_free()
	if code != 200:
		return
	var json = JSON.parse_string(body.get_string_from_utf8())
	if typeof(json) != TYPE_DICTIONARY or not json.has("documents"):
		var empty := Label.new()
		empty.text = "Şu an açık oda yok."
		mp_rooms_box.add_child(empty)
		return
	for doc in json["documents"]:
		var fields: Dictionary = doc.get("fields", {})
		var room_id: String = doc.get("name", "").get_file()
		var locked: bool = fields.get("hasPassword", {}).get("booleanValue", false)
		var pass_val: String = fields.get("password", {}).get("stringValue", "")
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = ("%s  %s" % ["[Şifreli]" if locked else "[Açık]", room_id])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn := Button.new()
		btn.text = "Katıl"
		btn.pressed.connect(func():
			if locked and mp_pass_input.text.strip_edges() != pass_val:
				mp_status_lbl.text = "Hata: Oda şifresi yanlış!"
				return
			mp_code_input.text = "127.0.0.1"
			_on_join_room()
		)
		row.add_child(btn)
		mp_rooms_box.add_child(row)

func _on_create_room() -> void:
	if not mp_manager: return
	GlobalVariables.current_stage = GlobalVariables.stage.cave
	GlobalVariables.player_exp = 0
	GlobalVariables.player_money = 175
	var err = mp_manager.create_room()
	if err != OK:
		mp_status_lbl.text = "Oda kurulamadı (Hata: %d)" % err

func _on_room_created(port: int) -> void:
	var room_code := "ODA-" + str(randi_range(1000, 9999))
	mp_status_lbl.text = "Oda kuruldu (%s | Port: %d). Rakip bekleniyor..." % [room_code, port]
	if mp_http_create:
		var pw := mp_pass_input.text.strip_edges() if mp_pass_input else ""
		var payload := JSON.stringify({
			"fields": {
				"hasPassword": {"booleanValue": not pw.is_empty()},
				"password": {"stringValue": pw}
			}
		})
		mp_http_create.request(FIRESTORE_URL + "?documentId=" + room_code, ["Content-Type: application/json"], HTTPClient.METHOD_POST, payload)

func _on_join_room() -> void:
	if not mp_manager: return
	GlobalVariables.current_stage = GlobalVariables.stage.cave
	GlobalVariables.player_exp = 0
	GlobalVariables.player_money = 175
	var addr = mp_code_input.text.strip_edges()
	if addr.is_empty():
		addr = "127.0.0.1"
	mp_status_lbl.text = "Bağlanılıyor: " + addr
	var err = mp_manager.join_room(addr)
	if err != OK:
		mp_status_lbl.text = "Bağlanılamadı (Hata: %d)" % err

func _on_mp_failed() -> void:
	if mp_status_lbl:
		mp_status_lbl.text = "Bağlantı başarısız oldu."

func _on_play_pressed():
	GlobalVariables.current_stage = GlobalVariables.stage.cave
	GlobalVariables.player_exp = 0
	GlobalVariables.player_money = 175
	get_tree().change_scene_to_file("res://scenes/difficulty_selection.tscn")

func _on_instructions_pressed():
	get_tree().change_scene_to_file("res://scenes/instructions_screen.tscn")

func _on_options_pressed():
	get_tree().change_scene_to_file("res://scenes/options_menu.tscn")

func _on_extra_pressed():
	get_tree().change_scene_to_file("res://scenes/extra_screen.tscn")

func _on_credits_pressed():
	get_tree().change_scene_to_file("res://scenes/credits_menu.tscn")

func _on_exit_pressed():
	get_tree().quit()
