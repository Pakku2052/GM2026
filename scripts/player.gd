extends CharacterBody2D

const SPEED = 130.0

const JUMP_VELOCITY = -450.0
#test 


@onready var player = $Player
@onready var death_menu = $DeathMenu

@onready var animated_sprite = $AnimatedSprite2D
@onready var collision_idle = $CollisionIdle   # Normale Collision
@onready var collision_small = $CollisionSneak # Eine Collision für Sneak UND Roll
@onready var invincibility_timer = $InvincibilityTimer  # Timer für Unsichtbarkeit nach Treffer
@onready var attack_area = $AttackArea  # Area2D für Angriff
@onready var attack_timer = $AttackTimer  # Timer für Schaden während Animation

# NEUE AUDIO NODES
@onready var audio_player = $AudioStreamPlayer2D  # Haupt-Audio-Player
@onready var footsteps_player = $FootstepsPlayer  # Extra Player für Laufgeräusche (damit sie sich nicht überschneiden)

# Health Variablen
var health := 5
var max_health := 5
var is_invincible := false
var is_dead := false

var coins_collected := 0
var last_direction := 0
var is_attacking := false
var is_sneaking := false
var is_rolling := false  # Umbenannt von is_crouching
var roll_invincible := false  # NEU: Nur für die erste Hälfte der Roll-Animation

# Jump-Animation Variablen
var original_scale: Vector2
var is_jumping := false

# NEUE VARIABLEN FÜR ANGRIFF
var attack_damage := 1
var stab_damage := 1  # NEU: Höherer Schaden für Stab
var has_dealt_damage := false  # Verhindert Mehrfachschaden pro Animation
var current_attack_animation := ""

# NEUE SOUND VARIABLEN
@export var attack_sound: AudioStream  # Sound für Attacke (Melee)
@export var stab_sound: AudioStream    # NEU: Sound für Stab-Attacke
@export var jump_sound: AudioStream    # Sound für Sprung
@export var run_sound: AudioStream     # Sound für Laufen
@export var roll_sound: AudioStream    # NEU: Sound für Rollen
@export var footstep_interval := 0.3   # Zeit zwischen Fußschritten (Sekunden)

var footstep_timer := 0.0  # Timer für Fußschritte
var was_on_floor := true   # Prüft ob wir vorher am Boden waren

# Signale für UI
signal coins_updated(coin_count)
signal health_updated(current_health)
signal player_died

func _ready():
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.frame_changed.connect(_on_animation_frame_changed)
	
	# Speichere originale Skalierung
	original_scale = animated_sprite.scale
	
	# Starte mit Idle-Collision
	collision_idle.disabled = false
	collision_small.disabled = true
	
	# AttackArea initial deaktivieren
	if attack_area:
		attack_area.monitoring = false
		attack_area.monitorable = false
	else:
		print("Warning: AttackArea not found! Add an Area2D node named 'AttackArea'")
	
	# Timer Setup
	if invincibility_timer:
		invincibility_timer.timeout.connect(_on_invincibility_timer_timeout)
		invincibility_timer.one_shot = true
	else:
		print("Warning: InvincibilityTimer not found! Add a Timer node named 'InvincibilityTimer'")
	
	# Attack Timer Setup
	if attack_timer:
		attack_timer.timeout.connect(_on_attack_timer_timeout)
		attack_timer.one_shot = true
	else:
		print("Warning: AttackTimer not found! Add a Timer node named 'AttackTimer'")
	
	# Player zur Gruppe hinzufügen für einfaches Auffinden
	add_to_group("player")
	
	# Verbinde Area-Signale
	if attack_area:
		attack_area.body_entered.connect(_on_attack_area_body_entered)
		attack_area.area_entered.connect(_on_attack_area_area_entered)
	
	# Initial Health Signal senden
	health_updated.emit(health)

func _physics_process(delta: float) -> void:
	if is_dead:
		# Keine Eingaben mehr wenn tot
		velocity.x = move_toward(velocity.x, 0, SPEED)
		move_and_slide()
		return
	
	# Prüfe ob wir gerade springen (für Animation)
	var was_on_floor = is_on_floor()
	
	# Nur bewegen wenn nicht angreifen und nicht rollen
	if not is_attacking:
		if not is_on_floor():
			velocity += get_gravity() * delta

		if Input.is_action_just_pressed("ui_accept") and is_on_floor():
			velocity.y = JUMP_VELOCITY
			is_jumping = true  # Wir beginnen zu springen
			# NEU: Jump-Sound abspielen
			play_sound(jump_sound)
			
			# Fußschritt-Timer zurücksetzen (beim Abheben)
			footstep_timer = 0.0

		var direction := Input.get_axis("ui_left", "ui_right")
		if direction:
			if is_rolling:
				# Beim Rollen mit normaler Geschwindigkeit bewegen
				velocity.x = direction * SPEED
				footstep_timer = 0.0  # Keine Fußschritte beim Rollen
			elif is_sneaking:
				velocity.x = direction * (SPEED * 0.5)  # Sneak mittel
				# NEU: Fußschritte für Sneak (langsamer)
				handle_footsteps(delta, true)
			else:
				velocity.x = direction * SPEED
				# NEU: Normale Fußschritte
				handle_footsteps(delta, false)
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)
			footstep_timer = 0.0  # Timer zurücksetzen wenn wir stehen
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		footstep_timer = 0.0  # Keine Fußschritte während Angriff
	
	# Attack Inputs
	if Input.is_action_just_pressed("ui_1"):
		play_attack_animation("attack_melee")
	elif Input.is_action_just_pressed("ui_2"):
		play_attack_animation("attack_stab", true)  # NEU: True für Stab-Sound
	elif Input.is_action_just_pressed("ui_3"):
		play_attack_animation("attack_sword")
	
	# SNEAK TOGGLE (Taste C)
	if Input.is_action_just_pressed("ui_c"):
		# Wenn rollen aktiv ist, erst rollen beenden
		if is_rolling:
			is_rolling = false
			roll_invincible = false  # Invincibility ausschalten
		
		# Sneak togglen
		is_sneaking = !is_sneaking
		
		# Collision anpassen
		update_collision()
		footstep_timer = 0.0  # Timer zurücksetzen
	
	# ROLL TOGGLE (Strg-Taste) - Umbenannt von Crouch
	if Input.is_action_just_pressed("ui_ctrl") and is_on_floor() and not is_rolling:
		# Nur rollen wenn am Boden und nicht bereits rollend
		
		# Wenn sneak aktiv ist, erst sneak beenden
		if is_sneaking:
			is_sneaking = false
		
		# Rollen starten
		is_rolling = true
		roll_invincible = true  # NEU: Nur für erste Hälfte der Animation
		
		# Roll-Sound abspielen
		play_sound(roll_sound)
		
		# Collision anpassen
		update_collision()
		footstep_timer = 0.0  # Timer zurücksetzen
		
		# Roll-Animation abspielen
		if animated_sprite.sprite_frames.has_animation("roll"):
			play_animation_if_changed("roll")
	
	# Animationen mit Jump-Skalierung
	if not is_attacking and not is_dead:
		if not is_on_floor():
			# Jump-Animation mit Skalierung
			play_jump_animation()
		else:
			# Zurück zur normalen Skalierung wenn am Boden
			reset_sprite_scale()
			is_jumping = false
			
			if is_rolling:
				# Roll-Animation läuft bereits
				pass
			elif is_sneaking:
				if velocity.x != 0:
					play_animation_if_changed("sneak")
				else:
					play_animation_if_changed("sneak")
			elif velocity.x != 0:
				play_animation_if_changed("run")
				if last_direction == 0 and velocity.x != 0:
					animated_sprite.set_frame(1)
			else:
				play_animation_if_changed("idle")
	
	# Sprite flippen
	if velocity.x != 0 and not is_rolling and not is_dead:
		animated_sprite.flip_h = velocity.x < 0
		# Auch AttackArea flippen wenn nötig
		if attack_area:
			attack_area.scale.x = -1 if velocity.x < 0 else 1
	
	# Unsichtbarkeits-Effekt (Blinken) NUR wenn von Treffer invincible
	if is_invincible:
		# Sinus-Welle für Blinken (0.3 bis 1.0)
		animated_sprite.modulate.a = 0.5 + sin(Time.get_ticks_msec() * 0.02) * 0.3
	else:
		animated_sprite.modulate.a = 1.0
	
	last_direction = velocity.x
	move_and_slide()
	
	# NEU: Prüfe ob wir gelandet sind
	if not was_on_floor and is_on_floor():
		# Lando-Event (optional)
		pass
	was_on_floor = is_on_floor()

# NEUE FUNKTION: Fußschritte verwalten
func handle_footsteps(delta: float, is_sneaking_mode: bool):
	# Nur Fußschritte wenn wir uns bewegen und am Boden sind
	if velocity.x != 0 and is_on_floor() and not is_attacking and not is_rolling:
		var interval = footstep_interval
		if is_sneaking_mode:
			interval = footstep_interval * 1.5  # Langsamere Fußschritte beim Schleichen
		
		footstep_timer += delta
		if footstep_timer >= interval:
			footstep_timer = 0.0
			play_sound(run_sound, true)  # Fußschritte über footsteps_player abspielen

# NEUE FUNKTION: Sounds abspielen
func play_sound(sound: AudioStream, use_footsteps_player: bool = false):
	if not sound:
		return
	
	var player = audio_player
	if use_footsteps_player and footsteps_player:
		player = footsteps_player
	
	# Kleine Tonhöhen-Variation für realistischeren Sound
	player.pitch_scale = randf_range(0.95, 1.05)
	player.stream = sound
	player.play()

func _on_animation_frame_changed():
	if animated_sprite.animation == "attack_melee":
		# Definiere die Frames, in denen Schaden verursacht werden soll
		var damage_frames = [2, 3, 4]  # Beispiel: Frames 2, 3 und 4 verursachen Schaden
		
		if animated_sprite.frame in damage_frames:
			attack_area.monitoring = true
			attack_area.monitorable = true
		else:
			attack_area.monitoring = false
			attack_area.monitorable = false
		
		# Schaden bei einem bestimmten Frame
		if animated_sprite.frame == 3 and not has_dealt_damage:
			deal_melee_damage()
			has_dealt_damage = true
	
	# Für andere Angriffsanimationen
	elif animated_sprite.animation == "attack_stab":
		var damage_frames = [4, 10, 18, 24, 31]
		if animated_sprite.frame in damage_frames:
			attack_area.monitoring = true
		else:
			attack_area.monitoring = false
		
		# Schaden bei einem bestimmten Frame
		if animated_sprite.frame == 2 and not has_dealt_damage:
			deal_melee_damage()
			has_dealt_damage = true
	
	elif animated_sprite.animation == "attack_sword":
		var damage_frames = [14, 22, 35]
		if animated_sprite.frame in damage_frames:
			attack_area.monitoring = true
		else:
			attack_area.monitoring = false
		
		# Schaden bei einem bestimmten Frame
		if animated_sprite.frame == 14 and not has_dealt_damage:
			deal_melee_damage()
			has_dealt_damage = true
	
	# Roll-Animation - Invincibility nur in den ersten Frames
	elif animated_sprite.animation == "roll":
		var total_frames = animated_sprite.sprite_frames.get_frame_count("roll")
		var half_frames = total_frames / 2
		
		# Nur in der ersten Hälfte der Animation unverwundbar
		if animated_sprite.frame < half_frames:
			roll_invincible = true
		else:
			roll_invincible = false

func _on_attack_timer_timeout():
	if is_attacking and not has_dealt_damage:
		deal_melee_damage()
		has_dealt_damage = true

func deal_melee_damage():
	if not attack_area:
		return
	
	# Bestimme den Schaden basierend auf der aktuellen Animation
	var current_damage = attack_damage
	if current_attack_animation == "attack_stab":
		current_damage = stab_damage
		print("Stab attack with damage: ", current_damage)  # Debug
	
	# Überprüfe alle Körper in der AttackArea
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("enemy") and body.has_method("take_damage"):
			body.take_damage(current_damage)
			print("Enemy hit! Damage dealt: ", current_damage)
	
	# Überprüfe auch Areas
	for area in attack_area.get_overlapping_areas():
		var parent = area.get_parent()
		if parent and parent.has_method("take_damage") and parent.is_in_group("enemy"):
			parent.take_damage(current_damage)
			print("Enemy area hit! Damage dealt: ", current_damage)

func _on_attack_area_body_entered(body):
	if is_attacking and body.is_in_group("enemy") and body.has_method("take_damage"):
		var current_damage = stab_damage if current_attack_animation == "attack_stab" else attack_damage
		body.take_damage(current_damage)
		print("Enemy hit on enter! Damage dealt: ", current_damage)

func _on_attack_area_area_entered(area):
	var parent = area.get_parent()
	if is_attacking and parent and parent.has_method("take_damage") and parent.is_in_group("enemy"):
		var current_damage = stab_damage if current_attack_animation == "attack_stab" else attack_damage
		parent.take_damage(current_damage)
		print("Enemy area hit on enter! Damage dealt: ", current_damage)

func play_jump_animation():
	var jump_scale_factor = 1
	
	animated_sprite.scale = original_scale * jump_scale_factor
	animated_sprite.offset = Vector2(0, 0)
	
	if animated_sprite.sprite_frames.has_animation("jump"):
		if is_jumping:
			animated_sprite.play("jump")
			animated_sprite.frame = 0
			is_jumping = false
		else:
			if animated_sprite.animation != "jump":
				animated_sprite.play("jump")
	else:
		print("Warning: No 'jump' animation found!")

func reset_sprite_scale():
	animated_sprite.scale = original_scale
	animated_sprite.offset = Vector2.ZERO

func take_damage(damage_amount: int = 1):
	if is_dead or is_invincible or roll_invincible:  # NEU: roll_invincible hinzugefügt
		return false
	
	health -= damage_amount
	print("Player took damage! Health: ", health)
	
	health_updated.emit(health)
	
	
	
	is_invincible = true
	if invincibility_timer:
		invincibility_timer.start(1.0)
	else:
		await get_tree().create_timer(1.0).timeout
		is_invincible = false
	
	if health <= 0:
		die()
		return true
	
	return true

func die():
	if is_dead:
		return
	
	is_dead = true
	print("Player died!")
	
	velocity = Vector2.ZERO
	is_attacking = false
	is_sneaking = false
	is_rolling = false  # Umbenannt
	roll_invincible = false  # NEU: zurücksetzen
	
	if attack_area:
		attack_area.monitoring = false
		attack_area.monitorable = false
	
	reset_sprite_scale()
	
	if animated_sprite.sprite_frames.has_animation("death"):
		animated_sprite.play("death")
	else:
		animated_sprite.visible = false
	
	player_died.emit()
	
	collision_idle.disabled = true
	collision_small.disabled = true

func heal(heal_amount: int):
	if is_dead:
		return
	
	health = min(health + heal_amount, max_health)
	print("Player healed! Health: ", health)
	health_updated.emit(health)

func reset_health():
	health = max_health
	is_dead = false
	is_invincible = false
	roll_invincible = false  # NEU: zurücksetzen
	health_updated.emit(health)
	animated_sprite.modulate.a = 1.0
	animated_sprite.visible = true
	reset_sprite_scale()
	update_collision()

func _on_invincibility_timer_timeout():
	is_invincible = false
	print("Invincibility ended")

func update_collision():
	if is_dead:
		collision_idle.disabled = true
		collision_small.disabled = true
	elif is_rolling or is_sneaking:  # Sowohl Rollen als auch Sneaken nutzen kleine Collision
		collision_idle.disabled = true
		collision_small.disabled = false
	else:
		collision_idle.disabled = false
		collision_small.disabled = true

func play_attack_animation(anim_name: String, use_stab_sound: bool = false):  # NEU: Parameter für Stab-Sound
	if not is_attacking and not is_dead:
		is_attacking = true
		has_dealt_damage = false
		current_attack_animation = anim_name
		play_animation_if_changed(anim_name)
		reset_sprite_scale()
		
		# NEU: Unterschiedliche Sounds für verschiedene Attacken
		if use_stab_sound and stab_sound:
			play_sound(stab_sound)
		else:
			play_sound(attack_sound)
		
		if attack_timer:
			attack_timer.start(0.3)

func play_animation_if_changed(anim_name: String):
	if animated_sprite.animation != anim_name:
		animated_sprite.play(anim_name)

func _on_animation_finished():
	if animated_sprite.animation in ["attack_melee", "attack_stab", "attack_sword"]:
		is_attacking = false
		has_dealt_damage = false
		if attack_area:
			attack_area.monitoring = false
			attack_area.monitorable = false
	
	# Wenn Roll-Animation endet
	elif animated_sprite.animation == "roll":
		is_rolling = false
		roll_invincible = false  # Invincibility ausschalten
		update_collision()  # Collision zurücksetzen

func collect_coin(coin_value: int = 1):
	if is_dead:
		return
	
	coins_collected += coin_value
	print("Coins gesammelt: ", coins_collected)
	coins_updated.emit(coins_collected)

func reset_coins():
	coins_collected = 0
	coins_updated.emit(coins_collected)


func _on_menu_button_pressed() -> void:
	pass # Replace with function body.
