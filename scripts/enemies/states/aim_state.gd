extends StateNode
## Apunta y telegrafía antes de disparar (planta carnívora).
##
## Reutiliza el mismo principio que la telegrafía del hongo: el aviso es visible,
## dura lo que dice EnemyStats y no se cancela. Lo que cambia es el desenlace, y
## por eso son estados distintos y no uno con un booleano.

const FRAMES: Array = [1, 2]
const FPS: float = 10.0

var _elapsed: float = 0.0

func enter(_previous: StringName) -> void:
	var enemy: Enemy = body as Enemy
	enemy.set_animation(FRAMES, FPS)
	enemy.stop()
	_elapsed = 0.0
	AudioManager.play_sfx(&"plant_telegraph")

func physics_update(delta: float) -> void:
	var enemy: Enemy = body as Enemy
	enemy.apply_gravity(delta)
	enemy.stop()

	# Mira hacia el jugador mientras carga: así el disparo nunca sorprende por
	# venir de un lado que no estaba anunciado.
	var player: Node = enemy.get_tree().get_first_node_in_group(&"player")
	if player != null:
		var offset: float = (player as Node2D).global_position.x - enemy.global_position.x
		if absf(offset) > 4.0:
			enemy.facing = signi(int(signf(offset)))

	_elapsed += delta
	if _elapsed >= enemy.stats.telegraph_time:
		transition_to(&"Shoot")
