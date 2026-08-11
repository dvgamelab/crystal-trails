extends StateNode
## Patrulla en el suelo. La comparten los enemigos terrestres.
##
## Si `turn_at_ledges` está desactivado, camina fuera de los bordes y cae. La
## babosa eléctrica lo hace a propósito (§6.7): un enemigo que se despeña es
## predecible, y lo predecible es lo que el jugador puede aprovechar.

const FRAMES: Array = [0, 1]
const FPS: float = 4.0

func enter(_previous: StringName) -> void:
	var enemy: Enemy = body as Enemy
	enemy.set_animation(FRAMES, FPS)

func physics_update(delta: float) -> void:
	var enemy: Enemy = body as Enemy
	enemy.apply_gravity(delta)

	if not enemy.is_on_floor():
		transition_to(&"Fall")
		return

	# Chocar con una pared siempre da la vuelta.
	if enemy.is_on_wall():
		enemy.turn_around()
	elif enemy.stats.turn_at_ledges and not enemy.has_ground_ahead():
		enemy.turn_around()

	enemy.walk(enemy.facing)
