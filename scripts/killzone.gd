extends Area2D

@onready var timer: Timer = $Timer

func _on_body_entered(body: Node2D) -> void:
	print("tot")
	if body.name == "Player":
		# Richtige Pfade:
		var camera = get_node("../Player/Camera2D")      # Kamera ist unter Player
		var death_screen = get_node("../DeathScreen")    # DeathScreen ist direkt unter Game
		
		if death_screen and camera:
			# ENTFERNEN Sie diese Zeile:
			# death_screen.global_position = camera.global_position
			
			# Nur show_death_screen() aufrufen
			death_screen.show_death_screen()
			body.queue_free()
		else:
			print("Fehler: Kamera oder DeathScreen nicht gefunden!")
			timer.start()

func _on_timer_timeout() -> void:
	get_tree().reload_current_scene()
