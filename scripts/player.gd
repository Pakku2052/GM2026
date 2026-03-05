extends CharacterBody2D

const SPEED = 130.0
const JUMP_VELOCITY = -300.0

@onready var animated_sprite = $AnimatedSprite2D
@onready var collision_idle = $CollisionIdle   # Normale Collision
@onready var collision_small = $CollisionSneak # Eine Collision für Sneak UND Crouch

var coins_collected := 0
var last_direction := 0
var is_attacking := false
var is_sneaking := false
var is_crouching := false

signal coins_updated(coin_count)

func _ready():
	animated_sprite.animation_finished.connect(_on_animation_finished)
	
	# Starte mit Idle-Collision
	collision_idle.disabled = false
	collision_small.disabled = true

func _physics_process(delta: float) -> void:
	# Nur bewegen wenn nicht angreifen
	if not is_attacking:
		if not is_on_floor():
			velocity += get_gravity() * delta

		if Input.is_action_just_pressed("ui_accept") and is_on_floor():
			velocity.y = JUMP_VELOCITY

		var direction := Input.get_axis("ui_left", "ui_right")
		if direction:
			if is_crouching:
				velocity.x = direction * (SPEED * 0.3)  # Crouch am langsamsten
			elif is_sneaking:
				velocity.x = direction * (SPEED * 0.5)  # Sneak mittel
			else:
				velocity.x = direction * SPEED
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
	
	# Attack Inputs
	if Input.is_action_just_pressed("ui_1"):
		play_attack_animation("attack_melee")
	elif Input.is_action_just_pressed("ui_2"):
		play_attack_animation("attack_stab")
	elif Input.is_action_just_pressed("ui_3"):
		play_attack_animation("attack_sword")
	
	# SNEAK TOGGLE (Taste C)
	if Input.is_action_just_pressed("ui_c"):
		# Wenn crouch aktiv ist, erst crouch beenden
		if is_crouching:
			is_crouching = false
		
		# Sneak togglen
		is_sneaking = !is_sneaking
		
		# Collision anpassen
		if is_sneaking:
			collision_idle.disabled = true
			collision_small.disabled = false
		else:
			collision_idle.disabled = false
			collision_small.disabled = true
	
	# CROUCH (Strg-Taste)
	if Input.is_action_just_pressed("ui_ctrl"):
		# Wenn sneak aktiv ist, erst sneak beenden
		if is_sneaking:
			is_sneaking = false
		
		is_crouching = true
		collision_idle.disabled = true
		collision_small.disabled = false
		
	elif Input.is_action_just_released("ui_ctrl"):
		is_crouching = false
		# Nur zu Idle zurück wenn nicht sneaked
		if not is_sneaking:
			collision_idle.disabled = false
			collision_small.disabled = true
	
	# Animationen - KORRIGIERT: Sneak immer, Crouch immer
	if not is_attacking:
		if not is_on_floor():
			play_animation_if_changed("jump")
		elif is_crouching:
			play_animation_if_changed("crouch")  # Crouch immer, auch im Stand
		elif is_sneaking:
			play_animation_if_changed("sneak")   # Sneak IMMER, auch im Stand!
		elif velocity.x != 0:
			play_animation_if_changed("run")
			if last_direction == 0 and velocity.x != 0:
				animated_sprite.set_frame(1)
		else:
			play_animation_if_changed("idle")
	
	# Sprite flippen
	if velocity.x != 0:
		animated_sprite.flip_h = velocity.x < 0
	
	last_direction = velocity.x
	move_and_slide()

func play_attack_animation(anim_name: String):
	if not is_attacking:
		is_attacking = true
		play_animation_if_changed(anim_name)

func play_animation_if_changed(anim_name: String):
	if animated_sprite.animation != anim_name:
		animated_sprite.play(anim_name)

func _on_animation_finished():
	if animated_sprite.animation in ["attack_melee", "attack_stab", "attack_sword"]:
		is_attacking = false

func collect_coin(coin_value: int = 1):
	coins_collected += coin_value
	print("Coins gesammelt: ", coins_collected)
	coins_updated.emit(coins_collected)

func reset_coins():
	coins_collected = 0
	coins_updated.emit(coins_collected)
