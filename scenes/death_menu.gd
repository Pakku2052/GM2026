extends CanvasLayer


func _ready():
	visible = false
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED

	var player = get_tree().get_first_node_in_group("player")
	if player:
		player.player_died.connect(_on_player_died)

func _on_player_died() -> void:
	visible = true
	get_tree().paused = true


func _on_restart_buttom_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene() # Replace with function body.


func _on_quit_button_pressed() -> void:
	get_tree().paused = false
	get_tree().quit()
