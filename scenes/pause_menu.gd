extends Node2D

@onready var menu = $Menu

func _ready():
	menu.visible = false

func _unhandled_input(event):
	if event.is_action_pressed("pause"):
		if get_tree().paused:
			resume_game()
		else:
			pause_game()

func pause_game():
	menu.visible = true
	get_tree().paused = true

func resume_game():
	menu.visible = false
	get_tree().paused = false


func _on_resume_button_pressed() -> void:
	resume_game() # Replace with function body.


func _on_restart_button_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene() # Replace with function body.


func _on_quit_button_pressed() -> void:
	get_tree().paused = false
	get_tree().quit() # Replace with function body.
