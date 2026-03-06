extends CharacterBody2D

const SPEED = 130.0
const JUMP_VELOCITY = -300.0

@onready var animated_sprite = $AnimatedSprite2D
@onready var jump_node = $Jump  # Der Jump-Node (Parent)
@onready var jump_animated_sprite = $Jump/AnimatedSprite2D  # Jump-Animation aus dem Jump-Node
@onready var collision_idle = $CollisionIdle   # Normale Collision
@onready var collision_small = $CollisionSneak # Eine Collision für Sneak UND Crouch
@onready var invincibility_timer = $InvincibilityTimer  # Timer für Unsichtbarkeit nach Treffer

# Health Variablen
var health := 5
var max_health := 5
var is_invincible := false
var is_dead := false

var coins_collected := 0
var last_direction := 0
var is_attacking := false
var is_sneaking := false
var is_crouching := false

# Signale für UI
signal coins_updated(coin_count)
signal health_updated(current_health)
signal player_died

func _ready():
	animated_sprite.animation_finished.connect(_on_animation_finished)
	
	# Jump-Node Animation Finished verbinden
	if jump_animated_sprite:
		jump_animated_sprite.animation_finished.connect(_on_jump_animation_finished)
		jump_animated_sprite.visible = false  # Startet unsichtbar
	
	# Jump-Node Position zurücksetzen (damit er genau auf dem Player ist)
	if jump_node:
		# Setze die Position des Jump-Nodes auf 0,0 relativ zum Player
		jump_node.position = Vector2.ZERO
	
	# Starte mit Idle-Collision
	collision_idle.disabled = false
	collision_small.disabled = true
	
	# Timer Setup
	if invincibility_timer:
		invincibility_timer.timeout.connect(_on_invincibility_timer_timeout)
		invincibility_timer.one_shot = true
	else:
		print("Warning: InvincibilityTimer not found! Add a Timer node named 'InvincibilityTimer'")
	
	# Player zur Gruppe hinzufügen für einfaches Auffinden
	add_to_group("player")
	
	# Initial Health Signal senden
	health_updated.emit(health)

func _physics_process(delta: float) -> void:
	if is_dead:
		# Keine Eingaben mehr wenn tot
		velocity.x = move_toward(velocity.x, 0, SPEED)
		move_and_slide()
		return
	
	# Nur bewegen wenn nicht angreifen
	if not is_attacking:
		if not is_on_floor():
			velocity += get_gravity() * delta

		if Input.is_action_just_pressed("ui_accept") and is_on_floor():
			velocity.y = JUMP_VELOCITY

		var direction := Input.get_axis("ui_left", "ui_right")
		if direction:
			if is_crouching:
				# Keine Bewegung im Crouch!
				velocity.x = move_toward(velocity.x, 0, SPEED)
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
		update_collision()
	
	# CROUCH TOGGLE (Strg-Taste) - Jetzt als Toggle!
	if Input.is_action_just_pressed("ui_ctrl"):
		# Wenn sneak aktiv ist, erst sneak beenden
		if is_sneaking:
			is_sneaking = false
		
		# Crouch togglen (umschalten)
		is_crouching = !is_crouching
		
		# Collision anpassen
		update_collision()
	
	# Animationen - mit Jump-Node
	if not is_attacking and not is_dead:
		if not is_on_floor():
			# Jump-Animation vom Jump-Node abspielen
			play_jump_animation()
		else:
			# Am Boden: Jump-Animation ausblenden und normale Animation zeigen
			hide_jump_animation()
			
			if is_crouching:
				play_animation_if_changed("crouch")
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
	
	# Sprite flippen (beide Sprites)
	if velocity.x != 0 and not is_crouching and not is_dead:
		animated_sprite.flip_h = velocity.x < 0
		if jump_animated_sprite:
			jump_animated_sprite.flip_h = velocity.x < 0
	
	# Unsichtbarkeits-Effekt (Blinken) wenn invincible
	if is_invincible:
		# Sinus-Welle für Blinken (0.3 bis 1.0)
		animated_sprite.modulate.a = 0.5 + sin(Time.get_ticks_msec() * 0.02) * 0.3
		if jump_animated_sprite:
			jump_animated_sprite.modulate.a = animated_sprite.modulate.a
	else:
		animated_sprite.modulate.a = 1.0
		if jump_animated_sprite:
			jump_animated_sprite.modulate.a = 1.0
	
	last_direction = velocity.x
	move_and_slide()

# NEUE FUNKTION: Jump-Animation abspielen
func play_jump_animation():
	if not jump_animated_sprite:
		return
	
	# Haupt-Sprite ausblenden
	animated_sprite.visible = false
	
	# Jump-Sprite einblenden und Animation abspielen
	jump_animated_sprite.visible = true
	
	# Stelle sicher dass die Position korrekt ist
	if jump_node:
		jump_node.position = Vector2.ZERO
	
	if jump_animated_sprite.sprite_frames.has_animation("jump"):
		# Prüfe ob die aktuelle Animation schon "jump" ist
		if jump_animated_sprite.animation != "jump":
			jump_animated_sprite.play("jump")
	else:
		print("Warning: No 'jump' animation in Jump node")

# NEUE FUNKTION: Jump-Animation ausblenden
func hide_jump_animation():
	if not jump_animated_sprite:
		return
	
	jump_animated_sprite.visible = false
	animated_sprite.visible = true

# NEUE FUNKTION: Wenn Jump-Animation fertig ist
func _on_jump_animation_finished():
	# Hier kannst du reagieren wenn die Jump-Animation fertig ist
	# Zum Beispiel zurück zu Idle wechseln wenn wieder am Boden
	if is_on_floor():
		hide_jump_animation()

# Schaden nehmen
func take_damage(damage_amount: int = 1):
	# Kein Schaden wenn tot, unsichtbar oder bereits in Unsichtbarkeitsphase
	if is_dead or is_invincible:
		return false
	
	health -= damage_amount
	print("Player took damage! Health: ", health)
	
	# Health-Signal für UI
	health_updated.emit(health)
	
	# Hit-Animation abspielen (falls vorhanden)
	if animated_sprite.sprite_frames.has_animation("hit"):
		animated_sprite.play("hit")
		# Warte nicht auf Animation, da sie sonst den Spieler blockiert
	
	# Kurze Unsichtbarkeit nach Treffer (Schutz vor Mehrfachtreffern)
	is_invincible = true
	if invincibility_timer:
		invincibility_timer.start(1.0)  # 1 Sekunde unsichtbar
	else:
		# Fallback wenn kein Timer
		await get_tree().create_timer(1.0).timeout
		is_invincible = false
	
	# Prüfen ob Spieler tot ist
	if health <= 0:
		die()
		return true
	
	return true

# Tod
func die():
	if is_dead:
		return
	
	is_dead = true
	print("Player died!")
	
	# Bewegung stoppen
	velocity = Vector2.ZERO
	
	# Alle States zurücksetzen
	is_attacking = false
	is_sneaking = false
	is_crouching = false
	
	# Jump-Animation ausblenden falls sichtbar
	hide_jump_animation()
	
	# Todesanimation abspielen
	if animated_sprite.sprite_frames.has_animation("death"):
		animated_sprite.play("death")
	else:
		# Wenn keine Todesanimation, einfach verschwinden
		animated_sprite.visible = false
	
	# Signal senden
	player_died.emit()
	
	# Collision deaktivieren
	collision_idle.disabled = true
	collision_small.disabled = true

# Leben heilen
func heal(heal_amount: int):
	if is_dead:
		return
	
	health = min(health + heal_amount, max_health)
	print("Player healed! Health: ", health)
	health_updated.emit(health)

# Leben zurücksetzen (für Neustart)
func reset_health():
	health = max_health
	is_dead = false
	is_invincible = false
	health_updated.emit(health)
	animated_sprite.modulate.a = 1.0
	animated_sprite.visible = true
	hide_jump_animation()
	
	# Collision wieder aktivieren
	update_collision()

# Timer Callback für Ende der Unsichtbarkeit
func _on_invincibility_timer_timeout():
	is_invincible = false
	print("Invincibility ended")

func update_collision():
	# Hilfsfunktion zur Aktualisierung der Collision
	if is_dead:
		collision_idle.disabled = true
		collision_small.disabled = true
	elif is_crouching or is_sneaking:
		collision_idle.disabled = true
		collision_small.disabled = false
	else:
		collision_idle.disabled = false
		collision_small.disabled = true

func play_attack_animation(anim_name: String):
	if not is_attacking and not is_dead:
		is_attacking = true
		play_animation_if_changed(anim_name)
		hide_jump_animation()  # Jump-Animation ausblenden beim Angriff

func play_animation_if_changed(anim_name: String):
	if animated_sprite.animation != anim_name:
		animated_sprite.play(anim_name)

func _on_animation_finished():
	if animated_sprite.animation in ["attack_melee", "attack_stab", "attack_sword"]:
		is_attacking = false

func collect_coin(coin_value: int = 1):
	if is_dead:
		return
	
	coins_collected += coin_value
	print("Coins gesammelt: ", coins_collected)
	coins_updated.emit(coins_collected)

func reset_coins():
	coins_collected = 0
	coins_updated.emit(coins_collected)
