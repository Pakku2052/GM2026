extends Area2D

@export var speed: float = 400.0
@export var damage: int = 1

var direction: Vector2 = Vector2.ZERO  # Wichtig: Erst mal keine Richtung!

func _ready():
	# Signale verbinden
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

func _physics_process(delta):
	# Nur bewegen wenn es eine Richtung gibt
	if direction != Vector2.ZERO:
		position += direction * speed * delta

func set_direction(new_direction: Vector2):
	direction = new_direction.normalized()
	print("Kugel fliegt los! Richtung: ", direction)  # Debug
	
	# Nach 3 Sekunden automatisch löschen
	await get_tree().create_timer(3.0).timeout
	queue_free()

func _on_body_entered(body):
	if direction != Vector2.ZERO:  # Nur wenn sie fliegt
		if body.is_in_group("player"):
			if body.has_method("take_damage"):
				body.take_damage(damage)
			queue_free()
		elif not body.is_in_group("enemy"):
			queue_free()

func _on_area_entered(area):
	if direction != Vector2.ZERO:  # Nur wenn sie fliegt
		if area.is_in_group("player"):
			if area.has_method("take_damage"):
				area.take_damage(damage)
			queue_free()
