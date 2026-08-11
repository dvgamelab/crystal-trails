extends StateNode
## Explota: activa un área de daño en la capa de peligros y muere.
##
## El área es hija del propio enemigo y existe desde el principio, apagada. Así
## explotar no instancia nada (§8), y el radio se puede ver en el editor.

const FRAMES: Array = [2]
const FPS: float = 1.0

var _elapsed: float = 0.0
var _finished: bool = false

func enter(_previous: StringName) -> void:
	var enemy: Enemy = body as Enemy
	enemy.set_animation(FRAMES, FPS)
	enemy.stop()
	_elapsed = 0.0
	_finished = false

	if enemy.has_method(&"trigger_explosion"):
		enemy.call(&"trigger_explosion")

func physics_update(delta: float) -> void:
	var enemy: Enemy = body as Enemy
	enemy.apply_gravity(delta)
	enemy.stop()

	_elapsed += delta
	if _finished or _elapsed < enemy.stats.explode_active_time:
		return

	_finished = true
	# El hongo se consume al explotar: no da puntos por matarse solo, pero sí
	# desaparece, así que el jugador puede provocar la explosión para pasar.
	if enemy.has_method(&"finish_explosion"):
		enemy.call(&"finish_explosion")
