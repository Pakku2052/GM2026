extends CanvasLayer

func _ready():
	await get_tree().process_frame
	
	# Finde Label über eindeutigen Namen
	var coin_label = get_node_or_null("CoinLabel")  # oder $CoinLabel
	if coin_label == null:
		coin_label = get_node_or_null("Panel/CoinLabel")  # je nach Struktur
	
	if coin_label == null:
		print("FEHLER: Label 'CoinLabel' nicht gefunden!")
		return
	
	var player = get_tree().get_first_node_in_group("player")
	if player:
		coin_label.text = str(player.coins_collected)
		player.coins_updated.connect(_on_coins_updated.bind(coin_label))

# Wichtig: Parameter anpassen!
func _on_coins_updated(coin_count: int, label: Label):
	label.text = str(coin_count)
