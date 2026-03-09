extends CanvasLayer

@onready var color_rect = $ColorRect
@onready var button = $Button

func _ready():
	visible = false
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	
	# ColorRect auf volle Größe setzen (KEINE Positionierung des CanvasLayer selbst)
	if color_rect:
		# Das ColorRect wird über Layout im Editor auf "Full Rect" gesetzt
		# oder per Code:
		color_rect.size = get_viewport().get_visible_rect().size
		color_rect.position = Vector2.ZERO
		color_rect.mouse_filter = Control.MOUSE_FILTER_STOP

func show_death_screen():
	visible = true
	
	if color_rect:
		color_rect.color = Color(0, 0, 0, 1)
	
	get_tree().paused = true

func _on_restart_button_pressed():
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_main_menu_button_pressed():
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	
		
func _on_quit_button_pressed():
	get_tree().quit() 
