extends CharacterBody2D

const SPEED = 130.0
const JUMP_VELOCITY = -300.0

# NEU: Coin-Variable
var coins_collected := 0

# NEU: Signal für UI-Updates
signal coins_updated(coin_count)

func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var direction := Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	move_and_slide()

# NEU: Funktion zum Einsammeln von Coins
func collect_coin(coin_value: int = 1):
	coins_collected += coin_value
	print("Coins gesammelt: ", coins_collected)
	coins_updated.emit(coins_collected)  # Signal für UI

# NEU: Optional - Funktion zum Zurücksetzen
func reset_coins():
	coins_collected = 0
	coins_updated.emit(coins_collected)
