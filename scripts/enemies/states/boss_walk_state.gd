extends StateNode
## Jefe: camina hacia el jugador. Es la fase de respiro del patrón.

const FRAMES: Array = [0, 1]
const FPS: float = 3.5

var _elapsed: float = 0.0

func enter(_previous: StringName) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.set_animation(FRAMES, FPS)
	boss.vulnerable = false
	_elapsed = 0.0

func physics_update(delta: float) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.apply_gravity(delta)

	# Persigue sin prisa: el jefe presiona por posición, no por velocidad.
	var player: Node = boss.get_tree().get_first_node_in_group(&"player")
	if player != null:
		var offset: float = (player as Node2D).global_position.x - boss.global_position.x
		if absf(offset) > 10.0:
			boss.facing = signi(int(signf(offset)))
	if boss.is_on_wall():
		boss.turn_around()
	boss.walk(boss.facing)

	_elapsed += delta
	if _elapsed >= boss.phase_value(boss.walk_time, 2.0):
		transition_to(boss.next_after_walk())
