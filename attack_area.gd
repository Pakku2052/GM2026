extends Area2D

func _ready() -> void:
	# Monitoring bleibt aus, bis der Boss es aktiviert
	monitoring = false
	# WICHTIG: Das Signal NICHT hier verbinden!
	# Der Boss kümmert sich um die Schadensabwicklung im Frame 5
	# body_entered.connect(_on_attack_area_body_entered) # AUSKOMMENTIERT/ENTFERNT

# Diese Methode kann komplett entfernt werden, da der Boss den Schaden im Frame 5 auslöst
# func _on_attack_area_body_entered(body: Node2D) -> void:
#     print("Body entered: ", body.name)
#     if body.has_method("take_damage"):
#         body.take_damage(1)
