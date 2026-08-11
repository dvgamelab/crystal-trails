class_name Enemy
extends CharacterBody2D
## Base común de todos los enemigos.
##
## Contrato importante: expone `kill()` y `dead`, exactamente los mismos que usa
## TrailSystem para las cadenas (§6.3). Por eso un enemigo muere igual si le cae
## un sendero encima que si lo toca al formarse, sin que el sistema de senderos
## sepa qué es un enemigo.
##
## Cero instanciación en caliente: al morir el enemigo se oculta y se desactiva,
## no se libera. Y al reaparecer el jugador, todos los enemigos vuelven a su sitio
## como en cualquier arcade clásico. Así no hay que crear ni destruir nodos
## durante la partida (§8).

signal died(enemy: Enemy)

@export var stats: EnemyStats
## Sentido inicial: -1 izquierda, +1 derecha.
@export var initial_facing: int = -1

var dead: bool = false
var facing: int = -1
## El insecto trepador lo pone en false: calcula su posición a mano para poder
## pegarse a paredes y techos, y move_and_slide lo despegaría en cada esquina.
var uses_move_and_slide: bool = true
## Modificador ambiental del nivel (§6.9, "enemigos rápidos"). Lo pone Level.
## No se toca EnemyStats porque lo comparten todas las instancias del tipo.
var speed_multiplier: float = 1.0

@onready var _sprite: Sprite2D = $Sprite
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/Shape
@onready var _machine: StateMachine = $StateMachine

var _spawn_position: Vector2 = Vector2.ZERO
var _anim_frames: Array = [0]
var _anim_fps: float = 6.0
var _anim_time: float = 0.0
var _bounds_enabled: bool = false
var _bound_left: float = 0.0
var _bound_right: float = 0.0

func _ready() -> void:
	add_to_group(&"enemies")
	# Proyecta sombra de contacto. Es el grupo lo que apunta al enemigo a ShadowLayer, así
	# que el enemigo no sabe que las sombras existen (ver shadow_layer.gd).
	add_to_group(&"shadow_caster")
	if stats == null:
		push_warning("Enemy %s sin EnemyStats: se usan valores por defecto" % name)
		stats = EnemyStats.new()

	facing = signi(initial_facing) if initial_facing != 0 else -1
	_spawn_position = global_position
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED

	EventBus.player_respawned.connect(_on_player_respawned)
	_create_stomp_marker()
	_machine.setup(self)

## El aviso lo crea el enemigo a partir del DATO, no cada escena por su cuenta.
##
## Así marcar un enemigo como pisable en su `.tres` es lo único que hay que hacer: no
## existe la posibilidad de activar la mecánica y olvidarse de avisar al jugador, que es
## el error que convertiría el pisotón en una trampa.
func _create_stomp_marker() -> void:
	if not is_stompable():
		return
	var marker: StompMarker = StompMarker.new()
	marker.name = "StompMarker"
	add_child(marker)
	marker.setup(self)

func _physics_process(delta: float) -> void:
	if dead:
		return
	# El orden vive aquí y no en los estados, para que sea idéntico en todos los
	# enemigos: primero decide el estado, luego se mueve, luego se anima.
	_machine.physics_update(delta)
	if uses_move_and_slide:
		move_and_slide()
	_enforce_horizontal_bounds()
	_update_animation(delta)

func set_horizontal_bounds(left: float, right: float) -> void:
	_bound_left = minf(left, right)
	_bound_right = maxf(left, right)
	_bounds_enabled = _bound_right > _bound_left

func _enforce_horizontal_bounds() -> void:
	if not _bounds_enabled:
		return
	var clamped_x: float = clampf(global_position.x, _bound_left + 2.0,
			_bound_right - 2.0)
	if not is_equal_approx(clamped_x, global_position.x):
		global_position.x = clamped_x
		velocity.x = 0.0
		turn_around()

# ---------------------------------------------------------------------------
# Ayudas para los estados
# ---------------------------------------------------------------------------

func apply_gravity(delta: float) -> void:
	if is_on_floor():
		return
	velocity.y = minf(velocity.y + stats.gravity * delta, stats.max_fall_speed)

func walk(direction: int) -> void:
	facing = signi(direction) if direction != 0 else facing
	velocity.x = float(facing) * stats.move_speed * speed_multiplier

func stop() -> void:
	velocity.x = 0.0

func turn_around() -> void:
	facing = -facing

## ¿Hay suelo justo delante de los pies? Lo usan los que NO deben caerse.
func has_ground_ahead() -> bool:
	var probe: Vector2 = global_position + Vector2(float(facing) * 16.0, 8.0)
	var query: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	query.position = probe
	query.collision_mask = 1
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()

func distance_to_player() -> float:
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player == null:
		return INF
	return global_position.distance_to((player as Node2D).global_position)

func set_animation(frames: Array, fps: float) -> void:
	if frames == _anim_frames and is_equal_approx(fps, _anim_fps):
		return
	_anim_frames = frames
	_anim_fps = fps
	_anim_time = 0.0

func _update_animation(delta: float) -> void:
	_anim_time += delta
	if _anim_frames.is_empty():
		return
	var index: int = 0
	if _anim_frames.size() > 1:
		index = int(_anim_time * _anim_fps) % _anim_frames.size()
	_sprite.frame = int(_anim_frames[index])
	_sprite.flip_h = facing > 0

# ---------------------------------------------------------------------------
# Muerte y reaparición
# ---------------------------------------------------------------------------

## Contrato compartido con TrailSystem: kill() + la propiedad `dead`.
##
## `award` distingue "lo ha matado el jugador" de "se ha autodestruido". El hongo
## explosivo se consume solo y no debe dar puntos por ello.
##
## Se oculta el SPRITE, no el nodo: si se ocultase el nodo se ocultarían también
## sus hijos, y el charco que deja la babosa es uno de ellos.
func kill(award: bool = true) -> void:
	if dead:
		return
	dead = true
	velocity = Vector2.ZERO
	# collision_layer se puede apagar en el mismo instante. Las formas se
	# deshabilitan de forma diferida porque kill() suele llegar desde una señal
	# de física, pero el área deja de ser peligrosa ya en este frame.
	_hitbox.collision_layer = 0
	_hitbox_shape.set_deferred(&"disabled", true)
	_hitbox.set_deferred(&"monitorable", false)
	_sprite.visible = false
	# Y deja de proyectar sombra. Hace falta decirlo explícitamente porque aquí se oculta el
	# SPRITE y no el nodo (ver arriba: el charco de la babosa es un hijo y tiene que seguir
	# viéndose), así que el nodo sigue «visible» y ShadowLayer no puede deducirlo solo.
	remove_from_group(&"shadow_caster")

	if award:
		GameManager.add_score(stats.score_value)
		if stats.fragments > 0:
			GameManager.add_fragments(stats.fragments)

	_on_killed()
	died.emit(self)

## Gancho para lo que cada enemigo deje al morir (el charco de la babosa).
func _on_killed() -> void:
	pass

## ¿Se le puede derrotar cayéndole encima?
##
## Los jefes lo niegan sobreescribiendo esto, no dejando el dato a cero: un `.tres` se
## edita sin querer y §6.8 no es una preferencia de balance — saltar sobre la tortuga
## mata al jugador, y que eso dependa de una casilla sería frágil.
func is_stompable() -> bool:
	return stats != null and stats.stompable

## Altura global del LOMO del enemigo: por encima de esta línea, un contacto viene de
## arriba y no de un lado.
##
## Se deriva de la hitbox real en lugar de un número fijo porque cada enemigo tiene la
## suya, y de eso depende que un roce lateral no se lea como un pisotón. Como el nivel
## escala las entidades, se usa la escala global y no la local.
func get_stomp_surface_y() -> float:
	if _hitbox_shape == null:
		return global_position.y
	var rectangle: RectangleShape2D = _hitbox_shape.shape as RectangleShape2D
	if rectangle == null:
		return global_position.y
	return _hitbox_shape.global_position.y \
			- rectangle.size.y * 0.5 * absf(_hitbox_shape.global_scale.y)

## Los enemigos se restauran cuando el jugador reaparece, como en el arcade
## clásico: si no, morir dejaría el nivel vacío y trivial.
func _on_player_respawned(_position: Vector2) -> void:
	revive()

func revive() -> void:
	dead = false
	global_position = _spawn_position
	velocity = Vector2.ZERO
	facing = signi(initial_facing) if initial_facing != 0 else -1
	_sprite.visible = true
	_hitbox.collision_layer = 4
	_hitbox_shape.set_deferred(&"disabled", false)
	_hitbox.set_deferred(&"monitorable", true)
	add_to_group(&"shadow_caster")
	# restart() y no transition_to(): hay que forzar la entrada al estado inicial
	# aunque ya sea el actual, o un enemigo que murió en un estado terminal
	# reaparecería inerte.
	_machine.restart()
	_on_revived()

func _on_revived() -> void:
	pass

func get_spawn_position() -> Vector2:
	return _spawn_position
