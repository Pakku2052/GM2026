extends CharacterBody2D

# Bewegung
@export var speed := 30.0
@export var detection_range := 300.0

# Kampf
@export var attack_damage := 2
@export var attack_cooldown := 2.0
@export var attack_range := 200.0

# Health
@export var max_health := 20
@export var current_health := 20

# Spawn-Fähigkeit
@export var minion_scene: PackedScene
@export var spawn_count := 3
@export var spawn_interval := 5.0
@export var spawn_range := 200.0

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

# Manuelle Cooldowns
var attack_cooldown_timer := 0.0
var summon_cooldown_timer := 0.0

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
		attack_area.body_entered.connect(_on_attack_area_body_entered)
		print("✅ AttackArea verbunden")
	else:
		print("❌ AttackArea nicht gefunden!")
	
	# Animationen prüfen
	if animated_sprite and animated_sprite.sprite_frames:
		print("📊 Verfügbare Animationen: ", animated_sprite.sprite_frames.get_animation_names())
		if animated_sprite.sprite_frames.has_animation("attack"):
			print("✅ Attack-Animation gefunden")
		else:
			print("❌ Keine 'attack' Animation gefunden!")

func _physics_process(delta):
	if is_dead or not player:
		return
	
	# Cooldowns aktualisieren
	if not can_attack:
		attack_cooldown_timer += delta
		if attack_cooldown_timer >= attack_cooldown:
			can_attack = true
			attack_cooldown_timer = 0.0
			print("✅ Cooldown vorbei - kann wieder angreifen")
	
	# Spawn-Cooldown
	summon_cooldown_timer += delta
	if summon_cooldown_timer >= spawn_interval:
		_spawn_minions()
		summon_cooldown_timer = 0.0
	
	# Wenn der Boss angreift, soll er sich nicht bewegen
	if is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		return  # Während des Angriffs kein anderes Verhalten
	
	var distance = global_position.distance_to(player.global_position)
	var direction = (player.global_position - global_position).normalized()
	
	# === DEBUG AUSGABEN ===
	print("\n=== BOSS DEBUG ===")
	print("Position: ", global_position)
	print("Spieler Position: ", player.global_position)
	print("Distance: ", distance)
	print("Attack Range: ", attack_range)
	print("In range? ", distance <= attack_range)
	print("Can attack? ", can_attack)
	print("Is attacking? ", is_attacking)
	print("Current animation: ", animated_sprite.animation)
	
	# RayCast prüfen
	ray_cast.target_position = to_local(player.global_position)
	ray_cast.force_raycast_update()
	print("RayCast colliding? ", ray_cast.is_colliding())
	if ray_cast.is_colliding():
		print("Collider: ", ray_cast.get_collider())
		print("Is player? ", ray_cast.get_collider() == player)
	
	var can_see = true
	if ray_cast.is_colliding():
		can_see = ray_cast.get_collider() == player
	print("Can see player? ", can_see)
	print("===================\n")
	
	# Sprite flippen - basierend auf Spieler-Position
	if player.global_position.x < global_position.x:
		animated_sprite.flip_h = true
	else:
		animated_sprite.flip_h = false
	
	# Spieler in Reichweite?
	if distance <= detection_range and can_see:
		if distance <= attack_range and can_attack and not is_attacking:
			print("🔴🔴🔴 ANGRIFFSBEDINGUNG ERFÜLLT! 🔴🔴🔴")
			attack()
		else:
			# Zum Spieler bewegen
			velocity = direction * speed
			if animated_sprite.animation != "run":
				animated_sprite.play("run")
				print("🏃 Spiele Run-Animation")
	else:
		# Idle
		velocity = Vector2.ZERO
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")
			print("💤 Spiele Idle-Animation")
	
	move_and_slide()

func attack():
	print("🔴 ATTACK() WURDE AUFGERUFEN! 🔴")
	
	if not can_attack:
		print("❌ Attack abgebrochen: can_attack = false")
		return
	if is_attacking:
		print("❌ Attack abgebrochen: is_attacking = true")
		return
	if is_dead:
		print("❌ Attack abgebrochen: is_dead = true")
		return
	
	print("✅ Attack-Bedingungen erfüllt, führe Angriff aus!")
	
	can_attack = false
	is_attacking = true
	
	# Attack-Animation
	print("🎬 Spiele Attack-Animation")
	animated_sprite.play("attack")
	
	# Attack-Area aktivieren
	attack_area.monitoring = true
	print("⚔️ Attack-Area aktiviert")
	
	# Warte auf das Ende der Attack-Animation
	await animated_sprite.animation_finished
	
	# Attack-Area deaktivieren
	attack_area.monitoring = false
	is_attacking = false
	print("✅ Angriff beendet, Attack-Area deaktiviert")

func _on_attack_area_body_entered(body):
	print("💥 AttackArea Body entered: ", body.name)
	# Nur Schaden zufügen, wenn wir gerade angreifen
	if is_attacking and body == player and body.has_method("take_damage"):
		body.take_damage(attack_damage)
		print("💢 Boss hit player for ", attack_damage, " damage!")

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
