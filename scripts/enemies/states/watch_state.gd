extends StateNode
## Espera quieto hasta que el jugador entra en su radio (§6.7, hongo explosivo).

const FRAMES: Array = [0]
const FPS: float = 1.0

## Estado al que pasa cuando detecta al jugador. Se exporta para que el mismo
## estado sirva al hongo (que va a Telegraph) y a la planta (que va a Aim), sin
## duplicar el código de detección.
@export var next_state: StringName = &"Telegraph"

func enter(_previous: StringName) -> void:
	var enemy: Enemy = body as Enemy
	enemy.set_animation(FRAMES, FPS)
	enemy.stop()

func physics_update(delta: float) -> void:
	var enemy: Enemy = body as Enemy
	enemy.apply_gravity(delta)
	enemy.stop()

	if enemy.distance_to_player() <= enemy.stats.detect_radius:
		transition_to(next_state)
