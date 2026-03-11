extends Area2D

func _ready() -> void:
	# Wenn das Skript direkt am AttackArea hängt, ist "self" die Area
	monitoring = false  # Monitoring ausschalten
	body_entered.connect(_on_attack_area_body_entered)

func _on_attack_area_body_entered(body: Node2D) -> void:
	print("Body entered: ", body.name)
	# Hier Schaden zufügen
	if body.has_method("take_damage"):
		body.take_damage(1)
