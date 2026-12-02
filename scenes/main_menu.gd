extends Control

var mp_panel: PanelContainer = null
var mp_status_lbl: Label = null
var mp_code_input: LineEdit = null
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
		return
	mp_panel = PanelContainer.new()
	mp_panel.position = Vector2(320, 140)
	mp_panel.custom_minimum_size = Vector2(520, 320)
	mp_panel.z_index = 101
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	mp_panel.add_child(vbox)

	var title := Label.new()
	title.text = "1v1 Online Oda"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var create_btn := Button.new()
	create_btn.text = "Oda Kur (Host)"
	create_btn.pressed.connect(_on_create_room)
	vbox.add_child(create_btn)

	mp_code_input = LineEdit.new()
	mp_code_input.placeholder_text = "Oda Kodu / IP (Örn: 127.0.0.1)"
	vbox.add_child(mp_code_input)

	var join_btn := Button.new()
	join_btn.text = "Odaya Katıl"
	join_btn.pressed.connect(_on_join_room)
	vbox.add_child(join_btn)

	mp_status_lbl = Label.new()
	mp_status_lbl.text = ""
	mp_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(mp_status_lbl)

	var close_btn := Button.new()
	close_btn.text = "Kapat"
	close_btn.pressed.connect(func(): mp_panel.visible = false)
	vbox.add_child(close_btn)

	add_child(mp_panel)

func _on_create_room() -> void:
	if not mp_manager: return
	GlobalVariables.current_stage = GlobalVariables.stage.cave
	GlobalVariables.player_exp = 0
	GlobalVariables.player_money = 175
	var err = mp_manager.create_room()
	if err != OK:
		mp_status_lbl.text = "Oda kurulamadı (Hata: %d)" % err

func _on_room_created(port: int) -> void:
	mp_status_lbl.text = "Oda kuruldu (Port: %d). Rakip bekleniyor..." % port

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
