extends Area2D

func _on_body_entered(body: Node2D) -> void:
	print("Killzone touched")

	if body.is_in_group("player") and not body.is_dead:
		body.die()
