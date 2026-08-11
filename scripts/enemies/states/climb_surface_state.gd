extends StateNode
## Reptar por cualquier superficie: suelo, paredes y techos (§6.7, insecto
## trepador).
##
## Es un seguidor de pared clásico con cuatro orientaciones cardinales. Se guarda
## una "normal" (hacia dónde apunta su arriba) y avanza en perpendicular a ella,
## girando en las esquinas:
##   - si desaparece la superficie bajo sus patas, gira hacia fuera y la sigue
##   - si se topa con un muro delante, gira hacia dentro
##
## Solo se usan las cuatro direcciones cardinales a propósito: con ángulos libres,
## un sprite de pixel art rotado queda hecho papilla, y además el recorrido deja
## de ser predecible. Y predecible es requisito: §6.9 exige que el jugador muera
## por su decisión, no por su ignorancia.

const FRAMES: Array = [0, 1, 2, 3]
const FPS: float = 9.0

## Normales posibles, en orden de giro horario.
const NORMALS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## A qué distancia se sondea la superficie y el muro de delante.
const PROBE_DISTANCE: float = 9.0

var _index: int = 0

func enter(_previous: StringName) -> void:
	var enemy: Enemy = body as Enemy
	enemy.set_animation(FRAMES, FPS)
	# Arranca pegado al suelo y avanzando en el sentido inicial del enemigo.
	_index = 0
	if enemy.facing > 0:
		_index = 0
	_apply_rotation(enemy)

func physics_update(delta: float) -> void:
	var enemy: Enemy = body as Enemy
	var normal: Vector2 = Vector2(NORMALS[_index])
	var forward: Vector2 = Vector2(NORMALS[(_index + 1) % 4]) * float(enemy.facing)
	var down: Vector2 = -normal

	var under_ahead: bool = _is_solid(enemy, enemy.global_position + forward * PROBE_DISTANCE
			+ down * PROBE_DISTANCE)
	var blocked: bool = _is_solid(enemy, enemy.global_position + forward * PROBE_DISTANCE)

	if not under_ahead:
		# Se acabó la superficie: gira siguiéndola por fuera de la esquina.
		_index = wrapi(_index + enemy.facing, 0, 4)
		_apply_rotation(enemy)
		return

	if blocked:
		# Muro delante: gira hacia dentro sin avanzar.
		_index = wrapi(_index - enemy.facing, 0, 4)
		_apply_rotation(enemy)
		return

	# La posición se asigna a mano: este enemigo no usa move_and_slide porque no
	# tiene gravedad ni suelo, y dejar que el motor lo resuelva lo despegaría de
	# las paredes.
	enemy.global_position += forward * enemy.stats.move_speed * enemy.speed_multiplier * delta

func _is_solid(enemy: Enemy, position: Vector2) -> bool:
	var query: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	query.position = position
	query.collision_mask = 1
	return not enemy.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()

## Gira el cuerpo entero para que su "arriba" coincida con la normal. Al ser
## múltiplos de 90 grados, el pixel art no se deforma.
func _apply_rotation(enemy: Enemy) -> void:
	enemy.rotation = Vector2(NORMALS[_index]).angle() + PI * 0.5
