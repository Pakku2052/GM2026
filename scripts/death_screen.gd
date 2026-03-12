extends Control

func _ready() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED


func _ready():
	visible = false
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	
	# Finde den Player automatisch
	var player = get_tree().get_first_node_in_group("player")
	if player:
		player.player_died.connect(_on_player_died)
	else:
		# Fallback: Suche später nochmal
		await get_tree().process_frame
		player = get_tree().get_first_node_in_group("player")
		if player:
			player.player_died.connect(_on_player_died)
	
	if color_rect:
		color_rect.size = get_viewport().get_visible_rect().size
		color_rect.position = Vector2.ZERO
		color_rect.mouse_filter = Control.MOUSE_FILTER_STOP

func _on_player_died():
	show_death_screen()

func show_death_screen():
	visible = true
	
	if color_rect:
		color_rect.color = Color(0, 0, 0, 1)
	

func player_died() -> void:
	show()

	get_tree().paused = true

func _on_new_game_pressed() -> void:
	get_tree().paused = false

	get_tree().reload_current_scene()
	
func _on_quit_button_pressed():

	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _on_quit_pressed() -> void:

	get_tree().quit()
