extends StateNode
## Caída. La comparten todos los enemigos terrestres.

const FRAMES: Array = [1]
const FPS: float = 1.0

func enter(_previous: StringName) -> void:
	var enemy: Enemy = body as Enemy
	enemy.set_animation(FRAMES, FPS)

func physics_update(delta: float) -> void:
	var enemy: Enemy = body as Enemy
	enemy.apply_gravity(delta)
	# Conserva algo de avance al caer: soltarse en vertical se ve antinatural.
	enemy.walk(enemy.facing)

	if enemy.is_on_floor():
		transition_to(&"Patrol")
