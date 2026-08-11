extends StateNode
## Vuelo sinusoidal que ignora el suelo (§6.7, murciélago mecánico).
##
## No usa gravedad ni colisiona con el mundo: la posición vertical se calcula
## a partir de la altura de partida, así que el vuelo es 100% determinista y se
## puede aprender de memoria. Un enemigo volador impredecible en un plataformas
## de precisión produce muertes que se sienten injustas.

const FRAMES: Array = [0, 1, 2, 3]
const FPS: float = 10.0

var _base_y: float = 0.0
var _origin_x: float = 0.0
var _time: float = 0.0

func enter(_previous: StringName) -> void:
	var enemy: Enemy = body as Enemy
	enemy.set_animation(FRAMES, FPS)
	_base_y = enemy.get_spawn_position().y
	_origin_x = enemy.get_spawn_position().x
	_time = 0.0

func physics_update(delta: float) -> void:
	var enemy: Enemy = body as Enemy
	_time += delta

	# Da la vuelta al llegar al límite de su patrulla.
	var offset: float = enemy.global_position.x - _origin_x
	if absf(offset) >= enemy.stats.patrol_distance:
		enemy.facing = -1 if offset > 0.0 else 1

	enemy.velocity.x = float(enemy.facing) * enemy.stats.move_speed * enemy.speed_multiplier

	# La vertical se impone, no se integra: así la trayectoria no deriva.
	var target_y: float = _base_y + sin(_time * TAU * enemy.stats.fly_frequency) * enemy.stats.fly_amplitude
	enemy.velocity.y = (target_y - enemy.global_position.y) / maxf(delta, 0.0001)
