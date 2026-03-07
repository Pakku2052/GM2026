extends Area2D
@onready var animation_player = $animation
# NEU: Variable für Coin-Wert (falls du verschiedene Coins haben willst)
@export var coin_value := 1

func _ready():
	# Stelle sicher, dass das Signal verbunden ist
	# Verbinde entweder body_entered ODER area_entered, je nachdem was du verwendest
	body_entered.connect(_on_body_entered)
	# area_entered.connect(_on_area_entered)  # falls nötig

func _on_body_entered(body: Node2D) -> void:
	# Prüfe ob der eintretende Body der Spieler ist
	if body.name == "Player" or body.is_in_group("player"):
		collect_coin(body)
		

func _on_area_entered(area: Area2D) -> void:
	# Falls du Area2D für den Spieler verwendest
	if area.name == "Player" or area.is_in_group("player"):
		var player = area.get_parent()  # oder direkt area, je nach Struktur
		collect_coin(player)

# NEU: Hauptfunktion zum Einsammeln
func collect_coin(player_node: Node2D):
	# Prüfe ob der Spieler die collect_coin Methode hat
	if player_node.has_method("collect_coin"):
		player_node.collect_coin(coin_value)
	
	animation_player.play("pickup")
	await animation_player.animation_finished
	# Coin entfernen
	queue_free()
