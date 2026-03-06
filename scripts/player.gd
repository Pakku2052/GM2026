extends CharacterBody2D

const SPEED = 130.0
const JUMP_VELOCITY = -380.0

@onready var animated_sprite = $AnimatedSprite2D
@onready var collision_idle = $CollisionIdle   # Normale Collision
@onready var collision_small = $CollisionSneak # Eine Collision für Sneak UND Crouch
@onready var invincibility_timer = $InvincibilityTimer  # Timer für Unsichtbarkeit nach Treffer
@onready var attack_area = $AttackArea  # NEU: Area2D für Angriff
@onready var attack_timer = $AttackTimer  # NEU: Timer für Schaden während Animation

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

# Jump-Animation Variablen
var original_scale: Vector2
var is_jumping := false

# NEUE VARIABLEN FÜR ANGRIFF
var attack_damage := 1
var has_dealt_damage := false  # Verhindert Mehrfachschaden pro Animation
var current_attack_animation := ""

# Signale für UI
signal coins_updated(coin_count)
signal health_updated(current_health)
signal player_died

func _ready():
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.frame_changed.connect(_on_animation_frame_changed)  # NEU: Frame-Change Signal
	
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
	
	# Nur bewegen wenn nicht angreifen
	if not is_attacking:
		if not is_on_floor():
			velocity += get_gravity() * delta

		if Input.is_action_just_pressed("ui_accept") and is_on_floor():
			velocity.y = JUMP_VELOCITY
			is_jumping = true  # Wir beginnen zu springen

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
	
	# Animationen mit Jump-Skalierung
	if not is_attacking and not is_dead:
		if not is_on_floor():
			# Jump-Animation mit Skalierung
			play_jump_animation()
		else:
			# Zurück zur normalen Skalierung wenn am Boden
			reset_sprite_scale()
			is_jumping = false
			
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
	
	# Sprite flippen
	if velocity.x != 0 and not is_crouching and not is_dead:
		animated_sprite.flip_h = velocity.x < 0
		# NEU: Auch AttackArea flippen wenn nötig
		if attack_area:
			attack_area.scale.x = -1 if velocity.x < 0 else 1
	
	# Unsichtbarkeits-Effekt (Blinken) wenn invincible
	if is_invincible:
		# Sinus-Welle für Blinken (0.3 bis 1.0)
		animated_sprite.modulate.a = 0.5 + sin(Time.get_ticks_msec() * 0.02) * 0.3
	else:
		animated_sprite.modulate.a = 1.0
	
	last_direction = velocity.x
	move_and_slide()

# NEUE FUNKTION: Wird bei jedem Frame-Wechsel der Animation aufgerufen
func _on_animation_frame_changed():
	if animated_sprite.animation == "attack_melee":
		# Definiere die Frames, in denen Schaden verursacht werden soll
		# Passe diese Werte an deine Animation an!
		var damage_frames = [2, 3, 4]  # Beispiel: Frames 2, 3 und 4 verursachen Schaden
		
		if animated_sprite.frame in damage_frames:
			attack_area.monitoring = true
			attack_area.monitorable = true
		else:
			attack_area.monitoring = false
			attack_area.monitorable = false
		
		# Optional: Schaden bei einem bestimmten Frame (zusätzlich zur Area)
		if animated_sprite.frame == 3 and not has_dealt_damage:
			deal_melee_damage()
			has_dealt_damage = true
	
	# Für andere Angriffsanimationen
	elif animated_sprite.animation == "attack_stab":
		var damage_frames = [2, 3]  # Stab hat vielleicht weniger Schadensframes
		if animated_sprite.frame in damage_frames:
			attack_area.monitoring = true
		else:
			attack_area.monitoring = false
	
	elif animated_sprite.animation == "attack_sword":
		var damage_frames = [3, 4, 5]  # Schwert hat vielleicht mehr Schadensframes
		if animated_sprite.frame in damage_frames:
			attack_area.monitoring = true
		else:
			attack_area.monitoring = false

# NEU: Timer-basierte Alternative (falls Frame-Changed nicht genau genug ist)
func _on_attack_timer_timeout():
	if is_attacking and not has_dealt_damage:
		deal_melee_damage()
		has_dealt_damage = true

# NEU: Schaden an Gegnern verursachen
func deal_melee_damage():
	if not attack_area:
		return
	
	# Überprüfe alle Körper in der AttackArea
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("enemy") and body.has_method("take_damage"):
			body.take_damage(attack_damage)
			print("Enemy hit! Damage dealt: ", attack_damage)
	
	# Überprüfe auch Areas (falls Gegner Areas verwenden)
	for area in attack_area.get_overlapping_areas():
		var parent = area.get_parent()
		if parent and parent.has_method("take_damage") and parent.is_in_group("enemy"):
			parent.take_damage(attack_damage)
			print("Enemy area hit! Damage dealt: ", attack_damage)

# NEU: Signal-Handler für wenn ein Körper die AttackArea betritt
func _on_attack_area_body_entered(body):
	# Direkter Schaden beim Betreten der Area (falls gewünscht)
	if is_attacking and body.is_in_group("enemy") and body.has_method("take_damage"):
		body.take_damage(attack_damage)
		print("Enemy hit on enter! Damage dealt: ", attack_damage)

# NEU: Signal-Handler für wenn eine Area die AttackArea betritt
func _on_attack_area_area_entered(area):
	var parent = area.get_parent()
	if is_attacking and parent and parent.has_method("take_damage") and parent.is_in_group("enemy"):
		parent.take_damage(attack_damage)
		print("Enemy area hit on enter! Damage dealt: ", attack_damage)

# NEUE FUNKTION: Jump-Animation mit Skalierung in beide Richtungen
func play_jump_animation():
	# Setze Skalierung für Jump-Animation (gleichmäßig in beide Richtungen)
	# Passe diesen Wert an bis die Größe stimmt!
	var jump_scale_factor = 1.3  # 90% der Originalgröße
	
	# Skaliere gleichmäßig in X und Y
	animated_sprite.scale = original_scale * jump_scale_factor
	
	# Verschiebe das Sprite leicht nach unten damit die Füße matchen
	# Passe diesen Wert an (positive Werte verschieben nach unten)
	animated_sprite.offset = Vector2(0, 10)  # Experimentiere mit diesem Wert!
	
	# Spiele Jump-Animation
	if animated_sprite.sprite_frames.has_animation("jump"):
		# Wenn wir gerade erst zu springen beginnen, starte vom ersten Frame
		if is_jumping:
			animated_sprite.play("jump")
			animated_sprite.frame = 0  # Setze auf ersten Frame
			is_jumping = false  # Zurücksetzen
		else:
			# Sonst normal weiterspielen
			if animated_sprite.animation != "jump":
				animated_sprite.play("jump")
	else:
		print("Warning: No 'jump' animation found!")

# Alternative mit unterschiedlicher Skalierung für X und Y (falls nötig)
func play_jump_animation_alternative():
	# Falls du X und Y unterschiedlich skalieren möchtest
	var scale_x = original_scale.x * 0.92  # 92% Breite
	var scale_y = original_scale.y * 0.88  # 88% Höhe
	
	animated_sprite.scale = Vector2(scale_x, scale_y)
	animated_sprite.offset = Vector2(0, 12)  # Nach unten verschieben
	
	if animated_sprite.sprite_frames.has_animation("jump"):
		if is_jumping:
			animated_sprite.play("jump")
			animated_sprite.frame = 0
			is_jumping = false
		else:
			if animated_sprite.animation != "jump":
				animated_sprite.play("jump")

# NEUE FUNKTION: Sprite-Skalierung zurücksetzen
func reset_sprite_scale():
	animated_sprite.scale = original_scale
	animated_sprite.offset = Vector2.ZERO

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
	
	# AttackArea deaktivieren
	if attack_area:
		attack_area.monitoring = false
		attack_area.monitorable = false
	
	# Skalierung zurücksetzen
	reset_sprite_scale()
	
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
	
	# Hier könntest du einen Respawn oder Game Over Screen triggern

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
	reset_sprite_scale()
	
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
		has_dealt_damage = false
		current_attack_animation = anim_name
		play_animation_if_changed(anim_name)
		reset_sprite_scale()  # Normale Skalierung für Attacken
		
		# Timer als Backup starten (falls Frame-Events nicht funktionieren)
		if attack_timer:
			attack_timer.start(0.3)  # Schaden nach 0.3 Sekunden

func play_animation_if_changed(anim_name: String):
	if animated_sprite.animation != anim_name:
		animated_sprite.play(anim_name)

func _on_animation_finished():
	if animated_sprite.animation in ["attack_melee", "attack_stab", "attack_sword"]:
		is_attacking = false
		has_dealt_damage = false
		# AttackArea deaktivieren
		if attack_area:
			attack_area.monitoring = false
			attack_area.monitorable = false

func collect_coin(coin_value: int = 1):
	if is_dead:
		return
	
	coins_collected += coin_value
	print("Coins gesammelt: ", coins_collected)
	coins_updated.emit(coins_collected)

func reset_coins():
	coins_collected = 0
	coins_updated.emit(coins_collected)
