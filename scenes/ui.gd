extends CanvasLayer

@onready var coin_label = $CoinLabel
@onready var hp_bar = $HPBar  # Das ist ein ColorRect
@onready var hp_background = $HPBackground  # Der Hintergrund
@onready var animated_sprite = $AnimatedSprite
@onready var music_player = $Music

var original_hp_bar_width: float = 0.0

func _ready():
	await get_tree().process_frame
	
	# Finde alle UI-Elemente
	coin_label = get_node_or_null("CoinLabel")
	hp_bar = get_node_or_null("HPBar")
	hp_background = get_node_or_null("HPBackground")
	animated_sprite = get_node_or_null("AnimatedSprite")
	music_player = get_node_or_null("Music")
	
	# Überprüfe ob Label gefunden wurde
	if coin_label == null:
		coin_label = get_node_or_null("Panel/CoinLabel")
		if coin_label == null:
			print("FEHLER: Label 'CoinLabel' nicht gefunden!")
	else:
		print("CoinLabel gefunden!")
	
	# Überprüfe ob HP-Bar (ColorRect) gefunden wurde
	if hp_bar == null:
		hp_bar = get_node_or_null("Panel/HPBar")
	
	if hp_bar == null:
		print("FEHLER: HPBar (ColorRect) nicht gefunden!")
	else:
		print("HPBar (ColorRect) gefunden!")
		# Speichere die originale Breite der HP-Bar
		original_hp_bar_width = hp_bar.size.x
		print("Original HP Bar Breite: ", original_hp_bar_width)
	
	# Finde Player und verbinde Signale
	var player = get_tree().get_first_node_in_group("player")
	if player:
		print("Player gefunden!")
		
		# Initialisiere Coins
		if coin_label:
			coin_label.text = "Coins: " + str(player.coins_collected)
		
		# Initialisiere Health (als Breite des ColorRect)
		if hp_bar:
			update_hp_bar_width(player.health, player.max_health)
			update_hp_bar_color(player.health, player.max_health)
		
		# Verbinde Signale
		if player.has_signal("coins_updated"):
			player.coins_updated.connect(_on_coins_updated)
			print("Coins-Signal verbunden!")
		
		if player.has_signal("health_updated"):
			player.health_updated.connect(_on_health_updated)
			print("Health-Signal verbunden!")
		
		if player.has_signal("player_died"):
			player.player_died.connect(_on_player_died)
			print("Death-Signal verbunden!")
	else:
		print("FEHLER: Player nicht in Gruppe 'player' gefunden!")
	
	# Musik starten
	if music_player and not music_player.playing:
		music_player.play()
		print("Musik gestartet!")

# Coins aktualisieren
func _on_coins_updated(coin_count: int):
	if coin_label:
		coin_label.text = "Coins: " + str(coin_count)
		print("Coins aktualisiert: ", coin_count)

# Health aktualisieren (für ColorRect)
func _on_health_updated(current_health: int):
	if hp_bar:
		# Finde Player für max_health
		var player = get_tree().get_first_node_in_group("player")
		var max_health = player.max_health if player else 5
		
		# Aktualisiere die Breite des ColorRect basierend auf Gesundheit
		update_hp_bar_width(current_health, max_health)
		
		# Aktualisiere die Farbe
		update_hp_bar_color(current_health, max_health)
		
		print("Health aktualisiert: ", current_health)

# Hilfsfunktion: Breite der HP-Bar anpassen
func update_hp_bar_width(current: int, max_hp: int):
	if not hp_bar or original_hp_bar_width == 0:
		return
	
	var percentage = float(current) / float(max_hp)
	# Verhindere negative Breite
	percentage = max(0.0, min(1.0, percentage))
	
	# Setze neue Breite
	hp_bar.size.x = original_hp_bar_width * percentage
	
	# Optional: Position anpassen wenn die Bar von links nach rechts geht
	# Bei manchen Layouts muss die Position angepasst werden wenn die Breite sich ändert
	# hp_bar.position.x = hp_background.position.x + (original_hp_bar_width * (1.0 - percentage))

# Hilfsfunktion: Farbe der HP-Bar anpassen
func update_hp_bar_color(current: int, max_hp: int):
	if not hp_bar:
		return
	
	var percentage = float(current) / float(max_hp)
	
	if percentage < 0.3:
		hp_bar.color = Color.RED
	elif percentage < 0.6:
		hp_bar.color = Color.YELLOW
	else:
		hp_bar.color = Color.GREEN

# Spieler gestorben
func _on_player_died():
	print("UI: Player ist gestorben!")
	
	# HP-Bar auf Null setzen
	if hp_bar:
		hp_bar.size.x = 0
	
	# Animation abspielen falls vorhanden
	if animated_sprite:
		animated_sprite.visible = true
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("game_over"):
			animated_sprite.play("game_over")
		else:
			show_game_over_text()
	else:
		show_game_over_text()

# Einfache Game Over Anzeige
func show_game_over_text():
	var game_over = Label.new()
	game_over.text = "GAME OVER"
	game_over.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	game_over.add_theme_font_size_override("font_size", 48)
	game_over.modulate = Color.RED
	game_over.position = Vector2(300, 200)  # Anpassen an deine Bildschirmgröße
	add_child(game_over)
	
	# Nach 3 Sekunden verschwinden lassen
	await get_tree().create_timer(3.0).timeout
	game_over.queue_free()
