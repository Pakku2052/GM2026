extends CharacterBody2D

@export var speed := 50.0
@export var detection_range := 300.0
@export var shooting_range := 200.0
@export var shooting_cooldown := 1.5
@export var bullet_scene: PackedScene
@export var health := 3
@export var shoot_sound: AudioStream
@export var hit_sound: AudioStream
@export var death_sound: AudioStream

@onready var animated_sprite = $AnimatedSprite2D
@onready var ray_cast = $RayCast2D
@onready var shoot_timer = $ShootTimer
@onready var muzzle = $Muzzle
@onready var audio_player = $AudioStreamPlayer2D

var player: CharacterBody2D
var can_shoot := true
var is_dead := false
var last_direction := 1
var is_shooting := false
var current_animation := "idle"  # Track aktuelle Animation

signal enemy_died

func _ready():
	add_to_group("enemy")
	player = get_tree().get_first_node_in_group("player")
	if not player:
		print("Warning: No player found in group 'player'")
	
	if shoot_timer:
		shoot_timer.wait_time = shooting_cooldown
		shoot_timer.timeout.connect(_on_shoot_timer_timeout)
	
	if ray_cast:
		ray_cast.enabled = true
		ray_cast.collide_with_bodies = true
		ray_cast.collide_with_areas = false
		ray_cast.exclude_parent = true
		ray_cast.collision_mask = 1
	
	if audio_player:
		audio_player.max_distance = 800
		audio_player.panning_strength = 0.8
	
	# Startanimation
	play_animation("idle")

func play_animation(anim_name: String):
	if is_dead or not animated_sprite:
		return
	
	# Nur wechseln wenn es eine andere Animation ist
	if current_animation != anim_name:
		if animated_sprite.sprite_frames.has_animation(anim_name):
			animated_sprite.play(anim_name)
			current_animation = anim_name
		else:
			print("Warning: Animation '", anim_name, "' not found!")

func _physics_process(delta):
	if is_dead or not player:
		return
	
	var distance_to_player = global_position.distance_to(player.global_position)
	var direction_to_player = (player.global_position - global_position).normalized()
	
	# Update sprite direction
	if direction_to_player.x != 0:
		last_direction = sign(direction_to_player.x)
		animated_sprite.flip_h = last_direction < 0
	
	# Check if player is in detection range
	if distance_to_player <= detection_range:
		ray_cast.target_position = to_local(player.global_position)
		ray_cast.force_raycast_update()
		
		var can_see_player = not ray_cast.is_colliding() or ray_cast.get_collider() == player
		
		if distance_to_player <= shooting_range and can_see_player:
			# Stop moving
			velocity = Vector2.ZERO
			
			# Aim-Animation (nur wenn nicht schießt)
			if not is_shooting:
				play_animation("aim")
			
			# Schießen
			if can_shoot and not is_shooting:
				shoot()
		else:
			# Move towards player
			velocity = direction_to_player * speed
			if not is_shooting:
				play_animation("run")
	else:
		# Idle
		velocity = Vector2.ZERO
		if not is_shooting:
			play_animation("idle")
	
	move_and_slide()

func shoot():
	if not bullet_scene or not muzzle:
		print("Error: Bullet scene or muzzle not set!")
		return
	
	can_shoot = false
	is_shooting = true
	shoot_timer.start()
	
	# Schuss-Sound
	play_sound(shoot_sound)
	
	# Schuss-Animation
	if animated_sprite.sprite_frames.has_animation("shoot"):
		play_animation("shoot")
		# Kurz warten für die Animation
		await get_tree().create_timer(0.2).timeout
	else:
		await get_tree().create_timer(0.1).timeout
	
	# Kugel erstellen
	var bullet = bullet_scene.instantiate()
	get_parent().add_child(bullet)
	bullet.global_position = muzzle.global_position
	
	# Richtung zum Spieler
	var direction = (player.global_position - muzzle.global_position).normalized()
	bullet.set_direction(direction)
	
	# Schießzustand zurücksetzen
	is_shooting = false
	
	# Sofort die passende Animation setzen
	var distance = global_position.distance_to(player.global_position)
	if distance <= detection_range:
		if distance <= shooting_range:
			play_animation("aim")
		else:
			play_animation("run")
	else:
		play_animation("idle")

func _on_shoot_timer_timeout():
	can_shoot = true

func take_damage(damage_amount: int = 1):
	if is_dead:
		return
	
	health -= damage_amount
	print("Enemy took damage! Health: ", health)
	
	play_sound(hit_sound)
	
	# Hit-Animation
	if animated_sprite.sprite_frames.has_animation("hit"):
		play_animation("hit")
		await animated_sprite.animation_finished
		
		# Nach Treffer zur richtigen Animation zurück
		if not is_dead and player:
			var distance = global_position.distance_to(player.global_position)
			if distance <= detection_range:
				if distance <= shooting_range:
					play_animation("aim")
				else:
					play_animation("run")
			else:
				play_animation("idle")
	
	if health <= 0:
		die()

func die():
	if is_dead:
		return
	
	is_dead = true
	velocity = Vector2.ZERO
	
	play_sound(death_sound)
	
	if animated_sprite and animated_sprite.sprite_frames.has_animation("death"):
		play_animation("death")
		await animated_sprite.animation_finished
	else:
		visible = false
		await get_tree().create_timer(0.5).timeout
	
	enemy_died.emit()
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	queue_free()

func play_sound(sound: AudioStream):
	if not audio_player or not sound:
		return
	audio_player.pitch_scale = randf_range(0.95, 1.05)
	audio_player.stream = sound
	audio_player.play()
