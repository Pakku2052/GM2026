extends CharacterBody2D

# Bewegung
@export var speed := 30.0
@export var detection_range := 300.0

# Kampf
@export var attack_damage := 2
@export var attack_cooldown := 2.0
@export var attack_range := 100

# Health
@export var max_health := 20
@export var current_health := 20

# Spawn-Fähigkeit
@export var minion_scene: PackedScene
@export var spawn_count := 3
@export var spawn_interval := 5.0
@export var spawn_range := 200.0

# Sound
@export var attack_sound: AudioStream
@export var death_sound: AudioStream  # 🔥 NEU: Death Sound

@onready var animated_sprite = $AnimatedSprite2D
@onready var ray_cast = $RayCast2D
@onready var attack_area = $AttackArea
@onready var audio_player = $AudioStreamPlayer2D
@onready var label = $Label

var player: CharacterBody2D
var can_attack := true
var is_attacking := false
var is_dead := false
var health := 20
var has_dealt_damage := false

# Manuelle Cooldowns
var attack_cooldown_timer := 0.0
var summon_cooldown_timer := 0.0

# 🔥 Speichert die letzte Blickrichtung
var last_facing_direction := 1  # 1 = rechts, -1 = links

func _ready():
	add_to_group("enemy")
	player = get_tree().get_first_node_in_group("player")
	label.text = "The Reaper"
	
	# Health initialisieren
	health = max_health
	
	# RayCast konfigurieren
	if ray_cast:
		ray_cast.enabled = true
		ray_cast.collide_with_bodies = true
		ray_cast.collide_with_areas = false
		ray_cast.exclude_parent = true
		ray_cast.collision_mask = 1
		print("✅ RayCast konfiguriert")
	
	# Attack Area Setup
	if attack_area:
		attack_area.monitoring = false
		print("✅ AttackArea bereit")
	else:
		print("❌ AttackArea nicht gefunden!")
	
	# Debug: AttackArea prüfen
	await get_tree().process_frame
	print("🔍 AttackArea Children: ", attack_area.get_children())
	for child in attack_area.get_children():
		if child is CollisionShape2D:
			print("   - CollisionShape2D gefunden: ", child.name)
			print("     Shape: ", child.shape)
			print("     Disabled: ", child.disabled)
	
	# ANIMATIONEN AUSFÜHRLICH PRÜFEN
	if animated_sprite and animated_sprite.sprite_frames:
		var animations = animated_sprite.sprite_frames.get_animation_names()
		print("\n=== ANIMATION DEBUG ===")
		print("📊 Verfügbare Animationen: ", animations)
		
		if "attack" in animations:
			print("✅ Attack-Animation gefunden")
			var frame_count = animated_sprite.sprite_frames.get_frame_count("attack")
			var anim_speed = animated_sprite.sprite_frames.get_animation_speed("attack")
			print("   - Frames: ", frame_count)
			print("   - Speed: ", anim_speed, " FPS")
			print("   - Dauer: ", frame_count / anim_speed, " Sekunden")
			
			# Prüfe jeden Frame einzeln
			for i in range(frame_count):
				var texture = animated_sprite.sprite_frames.get_frame_texture("attack", i)
				print("   - Frame ", i, ": Texture = ", texture)
			
			if frame_count >= 6:
				print("   ✅ Frame 6 (Index 5) existiert!")
			else:
				print("   ❌ Frame 6 existiert NICHT! Nur ", frame_count, " Frames")
		else:
			print("❌ Keine 'attack' Animation gefunden!")
		print("========================\n")
	
	# Test: Signal manuell verbinden (alternative Methode)
	if animated_sprite:
		# Verbinde mehrere Signale für besseres Debugging
		animated_sprite.connect("animation_started", _on_animation_started)
		animated_sprite.connect("animation_finished", _on_animation_finished)
		animated_sprite.connect("frame_changed", _on_frame_changed_debug)

func _physics_process(delta):
	if is_dead or not player:
		return
	
	# Cooldowns aktualisieren
	if not can_attack:
		attack_cooldown_timer += delta
		if attack_cooldown_timer >= attack_cooldown:
			can_attack = true
			attack_cooldown_timer = 0.0
	
	# Spawn-Cooldown
	summon_cooldown_timer += delta
	if summon_cooldown_timer >= spawn_interval:
		_spawn_minions()
		summon_cooldown_timer = 0.0
	
	# Wenn der Boss angreift, soll er sich nicht bewegen
	if is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	
	var distance = global_position.distance_to(player.global_position)
	var direction = (player.global_position - global_position).normalized()
	
	# RayCast prüfen
	ray_cast.target_position = to_local(player.global_position)
	ray_cast.force_raycast_update()
	
	var can_see = true
	if ray_cast.is_colliding():
		can_see = ray_cast.get_collider() == player
	
	# 🔥 FLIPP-LOGIK
	# Nur flippen, wenn der Spieler weiter als 30 Pixel entfernt ist
	var flip_threshold = 50.0
	
	if distance > flip_threshold and abs(player.global_position.x - global_position.x) > 10:
		if player.global_position.x < global_position.x:
			animated_sprite.flip_h = true
			last_facing_direction = -1
		else:
			animated_sprite.flip_h = false
			last_facing_direction = 1
	else:
		# Bei zu großer Nähe: Behalte die letzte Blickrichtung bei
		animated_sprite.flip_h = (last_facing_direction == -1)
	
	# Spieler in Reichweite?
	if distance <= detection_range and can_see:
		if distance <= attack_range and can_attack and not is_attacking:
			attack()
		elif distance < 30.0:  # Extra nah - stehen bleiben
			velocity = Vector2.ZERO
			if animated_sprite.animation != "idle":
				animated_sprite.play("idle")
		else:
			velocity = direction * speed
			if animated_sprite.animation != "run":
				animated_sprite.play("run")
	else:
		velocity = Vector2.ZERO
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")
	
	move_and_slide()

func attack():
	print("\n🔴 ATTACK() WURDE AUFGERUFEN! 🔴")
	
	if not can_attack:
		print("❌ Attack abgebrochen: can_attack = false")
		return
	if is_attacking:
		print("❌ Attack abgebrochen: is_attacking = true")
		return
	if is_dead:
		print("❌ Attack abgebrochen: is_dead = true")
		return
	
	print("✅ Attack-Bedingungen erfüllt!")
	
	can_attack = false
	is_attacking = true
	has_dealt_damage = false
	
	# Attack-Sound abspielen
	if attack_sound and audio_player:
		audio_player.stream = attack_sound
		audio_player.play()
		print("🔊 Attack-Sound abgespielt")
	
	# Attack-Animation
	print("🎬 Spiele Attack-Animation")
	animated_sprite.play("attack")
	
	# Aktuelle Animation prüfen
	print("   - Aktuelle Animation: ", animated_sprite.animation)
	print("   - Frame: ", animated_sprite.frame)
	
	# Attack-Area aktivieren
	attack_area.monitoring = true
	print("⚔️ Attack-Area aktiviert")
	
	# Debug: Zeige alle Bodies in der Area sofort
	var bodies = attack_area.get_overlapping_bodies()
	print("   - Bodies in Area sofort: ", bodies.size())
	for body in bodies:
		print("     • ", body.name)
	
	# MANUELLE FRAME-ÜBERPRÜFUNG mit Timer
	for frame in range(10):
		await get_tree().create_timer(0.1).timeout
		var current_frame = animated_sprite.frame
		var current_animation = animated_sprite.animation
		print("   ⏱️ Timer-Check: Animation = ", current_animation, ", Frame = ", current_frame)
		
		if current_animation == "attack" and current_frame == 5 and not has_dealt_damage:
			print("⚔️⚔️⚔️ FRAME 6 über Timer erkannt! ⚔️⚔️⚔️")
			_deal_damage_now()
			break
	
	# Warte auf das Ende der Attack-Animation
	await animated_sprite.animation_finished
	print("✅ Attack-Animation beendet")
	
	attack_area.monitoring = false
	is_attacking = false
	print("✅ Angriff komplett beendet\n")

func _on_animation_started():
	print("🎬 ANIMATION GESTARTET: ", animated_sprite.animation)

func _on_animation_finished():
	print("🎬 ANIMATION BEENDET: ", animated_sprite.animation)

func _on_frame_changed_debug():
	print("🎬 FRAME CHANGED SIGNAL: Animation = ", animated_sprite.animation, ", Frame = ", animated_sprite.frame)

func _deal_damage_now():
	var bodies = attack_area.get_overlapping_bodies()
	print("   - Bodies in Area bei Schaden: ", bodies.size())
	for body in bodies:
		print("     • ", body.name)
		if body == player:
			print("   ✅ SPIELER GEFUNDEN!")
	
	for body in bodies:
		if body == player and body.has_method("take_damage"):
			body.take_damage(attack_damage)
			has_dealt_damage = true
			print("💢💢💢 SCHADEN VERURSACHT! 💢💢💢")
			print("   - Spieler: ", body.name)
			print("   - Schaden: ", attack_damage)
			return
	
	print("   - Kein Schaden verursacht (Spieler nicht in Area)")

func _spawn_minions():
	if is_dead or not minion_scene:
		return
	
	print("👾 Boss spawning ", spawn_count, " minions!")
	
	for i in spawn_count:
		var angle = randf_range(0, TAU)
		var offset = Vector2(cos(angle), sin(angle)) * randf_range(50, spawn_range)
		var spawn_pos = global_position + offset
		
		var minion = minion_scene.instantiate()
		get_parent().add_child(minion)
		minion.global_position = spawn_pos
		minion.add_to_group("enemy")
		
		if minion.has_method("set_target"):
			minion.set_target(player)
		
		print("  👾 Minion ", i+1, " gespawnt bei ", spawn_pos)

func take_damage(damage: int):
	if is_dead:
		return
	
	health -= damage
	print("💔 Boss took damage! Health: ", health, "/", max_health)
	
	if animated_sprite.sprite_frames.has_animation("hit"):
		animated_sprite.play("hit")
		await animated_sprite.animation_finished
	
	if health <= 0:
		die()
	else:
		if not is_attacking:
			animated_sprite.play("idle")

func die():
	if is_dead:
		return
	
	print("💀 Boss died!")
	is_dead = true
	velocity = Vector2.ZERO
	
	# 🔥🔥🔥 DEATH SOUND 🔥🔥🔥
	if death_sound and audio_player:
		audio_player.stream = death_sound
		audio_player.play()
		print("🔊 Death-Sound abgespielt")
	
	if attack_area:
		attack_area.monitoring = false
	
	if animated_sprite.sprite_frames.has_animation("death"):
		animated_sprite.play("death")
		await animated_sprite.animation_finished
	else:
		await get_tree().create_timer(0.5).timeout
	
	queue_free()
	print("🗑️ Boss entfernt")

# Hilfsfunktionen
func get_health():
	return health

func set_max_health(new_max: int):
	max_health = new_max
	health = min(health, max_health)

func heal(amount: int):
	health = min(health + amount, max_health)
	print("💚 Boss healed! Health: ", health, "/", max_health)
