extends StateNode
## Dispara y vuelve a vigilar tras un tiempo de recarga.

const FRAMES: Array = [2]
const FPS: float = 1.0
## Recarga entre disparos. No está en EnemyStats porque es exclusivo de este
## estado; si algún día otro enemigo dispara, se sube al recurso.
const RELOAD_TIME: float = 1.1

var _elapsed: float = 0.0
var _fired: bool = false

func enter(_previous: StringName) -> void:
	var enemy: Enemy = body as Enemy
	enemy.set_animation(FRAMES, FPS)
	enemy.stop()
	_elapsed = 0.0
	_fired = false

func physics_update(delta: float) -> void:
	var enemy: Enemy = body as Enemy
	enemy.apply_gravity(delta)
	enemy.stop()

	if not _fired:
		_fired = true
		if enemy.has_method(&"shoot"):
			enemy.call(&"shoot")

	_elapsed += delta
	if _elapsed >= RELOAD_TIME:
		transition_to(&"Watch")
