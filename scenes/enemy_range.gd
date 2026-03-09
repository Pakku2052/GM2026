extends Area2D

# NICHT export verwenden, sondern direkt laden!
var bullet_scene = preload("res://scenes/bullet.tscn")
var player = null
var can_shoot = true

func _ready():
	print("Bullet geladen: ", bullet_scene)
	await get_tree().process_frame
	player = get_tree().get_first_node_in_group("player")

func _process(delta):
	if player and can_shoot:
		shoot()
		can_shoot = false
		await get_tree().create_timer(2).timeout
		can_shoot = true

func shoot():
	print("Schieße!")
	var bullet = bullet_scene.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = global_position + Vector2(50, 0)
