extends Control

func _enter_game(diff) -> void:
	print("[DEBUG] Difficulty selected: ", diff)
	MusicManager.audioStreamPlayer.play()
	GlobalVariables.current_difficulty = diff
	var err = get_tree().change_scene_to_file("res://main_game.tscn")
	print("[DEBUG] change_scene_to_file result: ", err)
	if err != OK:
		var lbl = Label.new()
		lbl.text = "Scene load error: " + str(err)
		add_child(lbl)

func _on_normal_pressed():
	_enter_game(GlobalVariables.difficulty.normal)

func _on_hard_pressed():
	_enter_game(GlobalVariables.difficulty.hard)

func _on_impossible_pressed():
	_enter_game(GlobalVariables.difficulty.impossible)

func _on_return_pressed():
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
