extends StateNode
## Ave de ceniza: patrulla alto, se para en el aire y se deja caer en picado.
##
## POR QUE NO REUTILIZA `ice_wisp_state`. El resto del bestiario volcánico sí lo hace
## —la salamandra copia al saltador de escarcha, el ascua al espíritu de hielo— y esa
## fue la regla del mundo: parametrizar antes de añadir casos. Aquí no vale, y la
## razón es de diseño y no de código: el espíritu embiste EN LÍNEA RECTA hacia donde
## esté el jugador, así que se esquiva moviéndose en perpendicular. Si el ave hiciera
## lo mismo sería el ascua alada con otro dibujo, y el jugador ya tiene esa criatura
## en este mismo mundo.
##
## El picado es lo contrario: apunta a un PUNTO DEL SUELO, no al jugador, y lo elige
## en el instante del aviso. Se esquiva quedándose quieto y apartándose al final, que
## es justo el reflejo que el resto del bioma castiga. Es la única criatura que premia
## esperar, y por eso existe.
##
## Y sube a por aire después de cada pasada: el hueco entre picados es donde se cruza
## por debajo. Sin ese respiro sería una pared, no un enemigo.

## Altura de vuelo respecto a donde se colocó en el mapa.
const CRUISE_BOB: float = 7.0
const DIVE_SPEED: float = 250.0
const CLIMB_SPEED: float = 165.0
## Distancia a la que se decide a picar.
const STRIKE_RANGE: float = 210.0
## Cuánto por debajo del jugador apunta. Picar a la cabeza es imposible de esquivar
## sin saltar; picar a los pies deja el salto como respuesta correcta.
const AIM_BELOW: float = 14.0

var _phase: int = 0
var _clock: float = 1.0
var _origin_y: float = 0.0
var _origin_x: float = 0.0
var _time: float = 0.0
var _target: Vector2 = Vector2.ZERO


func enter(_previous: StringName) -> void:
	var enemy := body as Enemy
	enemy.uses_move_and_slide = true
	_origin_y = enemy.global_position.y
	_origin_x = enemy.global_position.x
	_phase = 0
	_clock = 1.1
	_time = 0.0


func physics_update(delta: float) -> void:
	var enemy := body as Enemy
	_time += delta
	_clock -= delta
	match _phase:
		0:
			_cruise(enemy, delta)
		1:
			_hover(enemy)
		2:
			_dive(enemy)
		3:
			_climb(enemy)


func _cruise(enemy: Enemy, _delta: float) -> void:
	# Aleteo: dos fotogramas, y el ritmo es lo que la hace legible de lejos.
	enemy.set_animation([0, 1], 6.0)
	var reach: float = enemy.stats.patrol_distance
	if absf(enemy.global_position.x - _origin_x) > reach:
		enemy.facing = -1 if enemy.global_position.x > _origin_x else 1
	var desired_y: float = _origin_y + sin(_time * 2.1) * CRUISE_BOB
	enemy.velocity = Vector2(float(enemy.facing) * enemy.stats.move_speed
			* enemy.speed_multiplier,
			(desired_y - enemy.global_position.y) * 4.0)
	if _clock > 0.0:
		return
	var player := enemy.get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null or enemy.global_position.distance_to(player.global_position) \
			> STRIKE_RANGE:
		_clock = 0.5
		return
	# Solo pica hacia ABAJO. Un picado hacia arriba no es un picado, y desde debajo
	# del jugador el ave no tendría por dónde caer.
	if player.global_position.y < enemy.global_position.y + 24.0:
		_clock = 0.5
		return
	_target = player.global_position + Vector2(0.0, AIM_BELOW)
	enemy.facing = 1 if _target.x > enemy.global_position.x else -1
	_phase = 1
	_clock = 0.5
	enemy.velocity = Vector2.ZERO


## Aviso: se para en seco con las alas plegadas. Medio segundo es lo que tarda el
## jugador en reaccionar, medido con el mismo criterio que el aviso de la ventisca.
func _hover(enemy: Enemy) -> void:
	enemy.set_animation([2], 1.0)
	enemy.velocity = Vector2.ZERO
	if _clock > 0.0:
		return
	_phase = 2
	_clock = 1.3
	AudioManager.play_sfx(&"enemy_telegraph", 1.6, -3.0)


func _dive(enemy: Enemy) -> void:
	enemy.set_animation([3], 1.0)
	var to_target: Vector2 = _target - enemy.global_position
	enemy.velocity = to_target.normalized() * DIVE_SPEED * enemy.speed_multiplier
	# Termina al llegar, al chocar o al agotarse el tiempo: las tres, porque el punto
	# puede haber quedado dentro de una pared y sin la tercera se quedaría empotrada.
	if to_target.length() < 12.0 or enemy.is_on_floor() or enemy.is_on_wall() \
			or _clock <= 0.0:
		_phase = 3
		_clock = 2.0


func _climb(enemy: Enemy) -> void:
	enemy.set_animation([0, 1], 9.0)
	var rise: float = _origin_y - enemy.global_position.y
	enemy.velocity = Vector2(float(enemy.facing) * enemy.stats.move_speed * 0.6,
			-CLIMB_SPEED if rise < -2.0 else signf(rise) * CLIMB_SPEED * 0.35)
	if absf(rise) < 6.0 or _clock <= 0.0:
		_phase = 0
		_clock = 1.4
		_origin_x = enemy.global_position.x
