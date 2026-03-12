extends Control

func _ready():
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_play_pressed():
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _on_highscore_pressed():
	get_tree().change_scene_to_file("res://scenes/highscore.tscn")

func _on_settings_pressed():
	get_tree().change_scene_to_file("res://scenes/settings.tscn")

func _on_exit_pressed():
	get_tree().quit()
