class_name Player
extends CharacterBody2D
## Controlador cinematico del jugador. Nada de RigidBody: todo determinista y
## ajustable desde PlayerStats (§6.1).
##
## Sobre la maquina de estados: es un enum explicito dentro de este archivo, no
## nodos-estado. En un plataformas la fisica horizontal, la gravedad, el coyote
## time y el buffer son identicos en TODOS los estados; separarlos en nodos
## obligaria a duplicar ese codigo o a compartirlo por herencia. Aqui el estado
## solo decide animacion y unas pocas transiciones, que es exactamente lo que un
## enum expresa mejor. Los enemigos (H4) SI usaran maquina de estados por nodos,
## porque ahi cada estado tiene comportamiento propio y se reparten entre 5 tipos.
##
## Sobre el input: se leen acciones del InputMap, nunca eventos tactiles
## directos. En H3 el joystick virtual llamara a Input.action_press("move_left",
## strength), asi que los controles tactiles entraran SIN tocar este archivo.

signal state_changed(new_state: State)
signal shield_consumed

enum State { IDLE, RUN, JUMP, FALL, LAND, HURT, DEAD }

## Fotogramas del sprite de Timy: 24 poses HD de 32×48, dibujadas a escala 0,5 para
## conservar exactamente el tamaño físico y las colisiones anteriores.
##
## CONTRATO CON EL ARTE. Estos índices apuntan a posiciones concretas de player.png, que se
## genera por script; reordenar las poses allí sin tocar esta tabla rompe las animaciones
## sin dar ningún error, solo animando lo que no toca. El generador lleva el mismo mapa
## escrito en un comentario, y una sonda comprueba que el sprite tenga los 24 fotogramas.
##
## Sigue siendo una tabla en código y no un AnimatedSprite2D con SpriteFrames: mientras el
## arte siga cambiando, ajustar un número aquí es más rápido que reautorar un recurso, y el
## coste es el mismo en tiempo de ejecución.
const _ANIM_FRAMES: Dictionary = {
	# Idle con respiración: el torso sube y baja 1 px, y parpadea en el último.
	State.IDLE: [0, 1, 2, 3],
	# Carrera de 8 fotogramas, el doble que antes: a 12 fps se lee el ciclo de piernas
	# completo en lugar de un aleteo de 4.
	State.RUN: [4, 5, 6, 7, 8, 9, 10, 11],
	# El salto tiene anticipación (12) antes del ascenso (13), como pide la Fase 7.
	State.JUMP: [12, 13, 14],
	State.FALL: [15],
	State.LAND: [16],
	State.HURT: [19],
	State.DEAD: [20, 21],
}
const _ANIM_FPS: Dictionary = {
	State.IDLE: 3.0,
	State.RUN: 12.0,
	# El salto pasa por sus tres poses una sola vez y se queda en el ápice: a 14 fps la
	# anticipación dura ~70 ms, justo lo que se percibe sin sentirse lento.
	State.JUMP: 14.0,
	State.FALL: 1.0,
	State.LAND: 1.0,
	State.HURT: 1.0,
	State.DEAD: 6.0,
}
## Frames de invocar sendero. No es un estado de la maquina: invocar NO
## interrumpe el movimiento, solo se superpone a la animacion (§6.2). Es la
## accion que el jugador hara miles de veces, asi que se lee en 2 frames (§7).
const _CAST_FRAMES: Array = [17, 18]
## Fotogramas de victoria, que usa `celebrate()` cuando se completa el nivel. Estuvieron
## dibujados y sin usar desde la v5 hasta que la Fase 19 los conectó.
const _VICTORY_FRAMES: Array = [22, 23]
## Lento a propósito: la celebración es una pose que se mira, no una animación que corre.
const VICTORY_ANIM_FPS: float = 4.0
## Cuántos fotogramas tiene el sprite. La sonda lo compara con el `hframes` real: si el
## arte se regenerase con otro número, los índices de arriba apuntarían a cualquier sitio.
const SPRITE_FRAMES: int = 24
const SPRITE_ART_SCALE: float = 0.5
const CAST_ANIM_TIME: float = 0.18
const CAST_ANIM_FPS: float = 14.0

## Duracion del estado LAND antes de volver a IDLE/RUN.
const LAND_STATE_TIME: float = 0.08
## Umbral de velocidad horizontal para considerar que corre.
const RUN_SPEED_THRESHOLD: float = 12.0

## Invulnerabilidad tras gastar el escudo. Sin ella, el mismo peligro que
## consumió el escudo mataría en el frame siguiente y el potenciador no serviría
## de nada.
const SHIELD_GRACE_TIME: float = 0.9
## Un respawn nunca devuelve el control dentro de una hitbox sin margen de
## reacción. El vacío y la marea siguen siendo letales durante esta gracia.
const RESPAWN_GRACE_TIME: float = 1.2

@export var stats: PlayerStats

## Multiplicador de velocidad del potenciador de velocidad (§6.11).
var speed_multiplier: float = 1.0
## Modificadores ambientales del nivel (§6.9). Los pone Level al arrancar. Son
## variables y no campos de PlayerStats porque PlayerStats es un recurso
## compartido: escribir el viento de un nivel en él lo arrastraria a los demas.
var wind_force: float = 0.0
## Empuje VERTICAL de una corriente ascendente, en px/s². Lo ponen las corrientes del
## escenario mientras el jugador está dentro.
##
## Vive aquí y no en la corriente porque el orden en que Godot procesa dos nodos en el
## mismo frame no está garantizado: si el área escribiese `velocity.y` por su cuenta,
## unas veces lo haría antes de la gravedad y otras después, y la corriente empujaría
## distinto según el frame. Integrado en `_apply_gravity` la suma es siempre la misma.
var lift_force: float = 0.0
## Velocidad de ascenso máxima dentro de una corriente. Sin tope, una columna alta
## acelera sin límite y el jugador sale disparado fuera del nivel.
var lift_max_rise: float = 0.0
var gravity_multiplier: float = 1.0
var friction_multiplier: float = 1.0
## Escudo de un golpe (§6.11). No caduca por tiempo: se gasta al recibir el golpe.
var shield_active: bool = false

@onready var _sprite: Sprite2D = $Sprite
@onready var _adornment: AvatarAdornment = $Adornment
@onready var _shield_sprite: Sprite2D = $Shield
@onready var _light: PointLight2D = $Light
@onready var _hurtbox: Area2D = $Hurtbox

# --- Estado interno ---
var _state: State = State.IDLE
var _state_time: float = 0.0
var _facing: int = 1
var _anim_time: float = 0.0

# --- Temporizadores de game feel ---
var _coyote_timer: float = 0.0
var _buffer_timer: float = 0.0
var _apex_timer: float = 0.0
## Si la ventana de apex se abrió subiendo. Ver `_apply_gravity`.
var _apex_from_jump: bool = false

# --- Presentacion ---
var _squash: Vector2 = Vector2.ONE
var _spawn_position: Vector2 = Vector2.ZERO
var _input_axis: float = 0.0
var _last_jump_was_coyote: bool = false
## Margen extra al borde que da el accesorio. Se lee una vez al equiparse el
## personaje, no por fotograma.
var _coyote_bonus: float = 0.0

# --- Senderos (H2) ---
var _cast_timer: float = 0.0
## Celebrando la victoria. No es un State porque no cambia nada del movimiento ni de las
## colisiones: solo manda sobre qué fotograma se dibuja.
var _celebrating: bool = false
var _invulnerable_timer: float = 0.0
## Segmento de sendero propio sobre el que se esta apoyado, cacheado tras
## move_and_slide. Es lo que habilita el colapso con abajo + accion.
var _support_segment: TrailSegment = null
var _trail_system: TrailSystem = null
var _last_valid_position: Vector2 = Vector2.ZERO

func _ready() -> void:
	if stats == null:
		# Fallback defensivo: sin stats el jugador no se moveria y el fallo
		# seria dificil de diagnosticar en un movil sin consola.
		push_warning("Player: no hay PlayerStats asignado, se usan los valores por defecto")
		stats = PlayerStats.new()

	add_to_group(&"player")
	# Proyecta sombra de contacto (ver shadow_layer.gd). Para Timy es la que más importa de
	# todas: es la que dice si el salto va a caer sobre el enemigo o por delante de él.
	add_to_group(&"shadow_caster")
	_spawn_position = global_position
	_last_valid_position = global_position
	floor_snap_length = stats.floor_snap_length
	floor_max_angle = deg_to_rad(56.0)
	floor_constant_speed = true
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED

	_hurtbox.area_entered.connect(_on_hurtbox_area_entered)
	EventBus.player_respawned.connect(_on_respawned)
	_apply_saved_appearance()

## Apariencia persistente. La escena y todas sus colisiones siguen siendo IDÉNTICAS
## para cada protagonista —cuerpo 8×20, hurtbox 6×16—: lo que cambia son paleta, adorno
## de silueta y, desde la v38, los márgenes de tiempo que perdona el equipo. Nunca la
## geometría del salto, que es lo que mantiene medidos los 29 mapas.
func _apply_saved_appearance() -> void:
	var character: StringName = AppearanceCatalog.selected_character()
	var tunic: StringName = AppearanceCatalog.selected_tunic()
	var accessory: StringName = AppearanceCatalog.selected_accessory()
	_sprite.material = AppearanceCatalog.make_material(character, tunic)
	if _adornment != null:
		_adornment.configure(character, accessory)
	var loadout: Dictionary = AppearanceCatalog.loadout_of(character, tunic, accessory)
	_coyote_bonus = clampf(float(loadout.get("coyote_time_bonus", 0.0)), 0.0, 0.12)

func _physics_process(delta: float) -> void:
	_state_time += delta
	if not global_position.is_finite():
		global_position = _last_valid_position
		velocity = Vector2.ZERO
	elif absf(global_position.x) < 100000.0 and absf(global_position.y) < 100000.0:
		_last_valid_position = global_position

	if _state == State.DEAD:
		# Sigue cayendo pero sin control: la muerte tiene que leerse.
		velocity.x = move_toward(velocity.x, 0.0, stats.ground_friction * delta)
		_apply_gravity(delta)
		move_and_slide()
		_update_presentation(delta)
		return

	_input_axis = _read_move_axis()

	# LA LIANA SE RESUELVE ANTES QUE TODO LO DEMÁS Y SALE DEL BUCLE.
	#
	# Es la unica forma de meterla sin tocar nada de lo que ya funciona. Colgado no hay
	# gravedad, ni rozamiento, ni coyote, ni colchon del apex, ni apoyo en el sendero:
	# ninguna de esas reglas aplica, y dejarlas correr obligaria a poner una excepcion
	# dentro de cada una. Seis excepciones repartidas es como se rompe un controlador
	# que ha costado estabilizar; una salida temprana no puede romper nada de lo que
	# viene despues porque no llega a ejecutarse.
	if _vine != null and is_instance_valid(_vine):
		_update_vine(delta)
		return

	_update_timers(delta)
	_handle_trail_input()
	_apply_horizontal(_input_axis, delta)
	_apply_gravity(delta)
	_try_jump()
	_apply_jump_cut()
	_follow_trail_surface()

	var was_on_floor: bool = is_on_floor()

	# AnimatableBody2D puede comunicar una velocidad no finita durante un frame
	# si una plataforma cambia de dirección justo en la unión con una viga
	# inclinada. Nunca se entrega ese valor al solver: era lo que mandaba al
	# jugador/cámara fuera del mundo y dejaba únicamente el color de fondo.
	if not velocity.is_finite():
		velocity = Vector2.ZERO
	var platform_velocity: Vector2 = get_platform_velocity()
	var fall_speed: float = velocity.y
	if platform_velocity.is_finite():
		move_and_slide()
	else:
		# Godot puede conservar durante un frame la velocidad NaN de una
		# AnimatableBody2D al abandonar simultáneamente una plataforma y una
		# superficie one-way inclinada. Excluir capas de plataforma en ese paso
		# obliga al solver a recalcular el contacto sin heredar ese vector.
		var previous_platform_layers: int = platform_floor_layers
		platform_floor_layers = 0
		move_and_slide()
		platform_floor_layers = previous_platform_layers
	if not global_position.is_finite():
		global_position = _last_valid_position
		velocity = Vector2.ZERO

	_cache_support_segment()
	_check_hazards()

	if not was_on_floor and is_on_floor():
		_on_landed(fall_speed)

	_update_state()
	_update_presentation(delta)

# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

## Eje horizontal analogico. Solo eje X: el joystick del juego no tiene eje
## vertical (§5.1). "abajo" es una accion aparte, para el colapso (§6.3).
func _read_move_axis() -> float:
	return Input.get_axis(&"move_left", &"move_right")

# ---------------------------------------------------------------------------
# Senderos (§6.2 y §6.3)
# ---------------------------------------------------------------------------

## Una sola accion para dos cosas, como pide el GDD:
##   ACCION            -> invocar un sendero hacia donde miras
##   ABAJO + ACCION    -> derrumbar el sendero que tienes bajo los pies
## El colapso se comprueba PRIMERO: si estas sobre tu sendero pulsando abajo,
## la intencion es demoler, no invocar otro.
func _handle_trail_input() -> void:
	if not Input.is_action_just_pressed(&"trail"):
		return

	var system: TrailSystem = _get_trail_system()
	if system == null:
		return

	if Input.is_action_pressed(&"move_down") and _support_segment != null:
		if system.collapse_under(_support_segment):
			_support_segment = null
			_cast_timer = CAST_ANIM_TIME
			return

	if system.create_trail(global_position, _facing):
		_cast_timer = CAST_ANIM_TIME

## Se busca por grupo y no por ruta: el jugador no debe saber donde vive el
## sistema de senderos dentro del arbol del nivel (§8).
func _get_trail_system() -> TrailSystem:
	if _trail_system != null and is_instance_valid(_trail_system):
		return _trail_system
	_trail_system = get_tree().get_first_node_in_group(&"trail_system") as TrailSystem
	return _trail_system

## Debe llamarse justo despues de move_and_slide: las colisiones de
## deslizamiento solo son validas en ese momento.
func _cache_support_segment() -> void:
	_support_segment = null
	if not is_on_floor():
		return
	for i: int in get_slide_collision_count():
		var collision: KinematicCollision2D = get_slide_collision(i)
		var collider: Object = collision.get_collider()
		if collider is TrailSegment:
			_support_segment = collider as TrailSegment
			return

func is_standing_on_trail() -> bool:
	return _support_segment != null

func get_support_segment() -> TrailSegment:
	return _support_segment

## Los senderos son una sucesión de vigas inclinadas, no un terreno continuo
## generado por TileMap. Al caminar cuesta arriba, la velocidad horizontal pura
## puede chocar contra la junta microscópica entre dos vigas. Proyectarla sobre
## la tangente mantiene los pies pegados a la curva y deja el salto intacto.
func _follow_trail_surface() -> void:
	if _support_segment == null or not is_instance_valid(_support_segment):
		return
	if not is_on_floor() or _state == State.JUMP or absf(_input_axis) <= 0.01:
		return
	var shape: CollisionShape2D = _support_segment.get_node_or_null("Shape") as CollisionShape2D
	if shape == null:
		return
	var angle: float = shape.global_rotation
	velocity.y = tan(angle) * velocity.x

# ---------------------------------------------------------------------------
# Movimiento
# ---------------------------------------------------------------------------

func _update_timers(delta: float) -> void:
	# Espera antes de poder volver a agarrarse a una liana. Se descuenta aqui y no en
	# `_update_vine` a proposito: mientras se esta colgado no corre, y tiene que correr
	# justo cuando NO se esta.
	_vine_cooldown = maxf(_vine_cooldown - delta, 0.0)

	# Coyote time: se recarga al tocar suelo y se consume en el aire.
	#
	# La bufanda lo alarga. NO es geometría: no cambia ni la altura del salto ni la
	# distancia que se cubre, solo cuántas milésimas sigues teniendo derecho a saltar
	# después de pisar el vacío. Perdona un error de tiempo, no crea alcance nuevo.
	if is_on_floor():
		_coyote_timer = stats.coyote_time + _coyote_bonus
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)

	# Jump buffer: recuerda la pulsacion durante unos ms.
	if Input.is_action_just_pressed(&"jump"):
		_buffer_timer = stats.jump_buffer_time
	else:
		_buffer_timer = maxf(_buffer_timer - delta, 0.0)

func _apply_horizontal(axis: float, delta: float) -> void:
	if absf(axis) > 0.01:
		var target: float = axis * stats.move_speed * speed_multiplier
		var accel: float = stats.acceleration if is_on_floor() else stats.air_acceleration
		# Giro nitido: si el eje apunta al contrario de la velocidad actual, se
		# acelera mas para no arrastrar la inercia anterior.
		if signf(axis) != signf(velocity.x) and absf(velocity.x) > 1.0:
			accel *= stats.turn_multiplier
		velocity.x = move_toward(velocity.x, target, accel * delta)
		_facing = 1 if axis > 0.0 else -1
	else:
		var friction: float = stats.ground_friction if is_on_floor() else stats.air_friction
		velocity.x = move_toward(velocity.x, 0.0, friction * friction_multiplier * delta)

	# El viento empuja siempre, incluso mientras el jugador acelera en contra: es
	# lo que lo convierte en un obstáculo y no en un adorno. Se aplica al final
	# para que no lo borre el move_toward de arriba.
	if not is_zero_approx(wind_force):
		velocity.x += wind_force * delta
		var limit: float = stats.move_speed * speed_multiplier + absf(wind_force) * 0.4
		velocity.x = clampf(velocity.x, -limit, limit)

func _apply_gravity(delta: float) -> void:
	# Estando dentro de una corriente NO se sale por aquí aunque se pise suelo: si se
	# saliera, quedarse quieto sobre la rejilla de una corriente no despegaría al
	# jugador y el elemento parecería estropeado justo donde se entra a usarlo.
	if is_on_floor() and lift_force <= 0.0:
		_apex_timer = 0.0
		_apex_from_jump = false
		return

	var g: float = (stats.gravity if velocity.y < 0.0 else stats.fall_gravity) * gravity_multiplier

	# Apex hang: cerca del punto alto del salto la gravedad baja un instante.
	# Es lo que hace que el salto se sienta "flotante" y controlable justo
	# donde el jugador necesita precision.
	#
	# SOLO DESPUÉS DE SALTAR, y esto importa desde que el tiempo pasó de 0,06 a 0,20 s.
	#
	# La condición era solo «velocidad vertical pequeña», y eso se cumple en dos sitios
	# más que no son el apex de ningún salto:
	#
	#   - al asomarse a un borde, donde la caída empieza desde cero. El jugador recibía
	#     un tercio de segundo al 30 % de gravedad cada vez que se dejaba caer.
	#   - al CAMINAR CUESTA ARRIBA POR UN SENDERO, donde `move_and_slide` devuelve
	#     velocidad vertical negativa al seguir la pendiente del arco. Ahí el colchón
	#     despegaba al jugador de la superficie que estaba pisando, y la sonda lo cazó:
	#     «el sendero sigue reconocido como suelo tras caminar» dejó de cumplirse.
	#
	# A 0,06 s nada de esto se notaba —eran 60 ms—; a 0,20 s el personaje flota, que es
	# justo lo contrario de lo que pide el ajuste: «sin que el personaje se sienta
	# excesivamente flotante».
	#
	# La bandera se enciende en `_try_jump` y se apaga al tocar suelo, así que la ventana
	# pertenece a un salto de verdad. El colchón sigue cubriendo el vértice entero: se
	# abre al frenar la subida y continúa unos instantes en la bajada, porque el
	# temporizador no se reinicia al cambiar el signo de la velocidad.
	if _apex_from_jump and absf(velocity.y) < stats.apex_threshold:
		_apex_timer += delta
		if _apex_timer <= stats.apex_hang_time:
			g *= stats.apex_gravity_scale
	elif absf(velocity.y) >= stats.apex_threshold:
		_apex_timer = 0.0

	velocity.y = minf(velocity.y + (g - lift_force) * delta, stats.max_fall_speed)
	if lift_force > 0.0:
		velocity.y = maxf(velocity.y, -lift_max_rise)

func _try_jump() -> void:
	if _buffer_timer <= 0.0 or _coyote_timer <= 0.0:
		return

	_last_jump_was_coyote = not is_on_floor()
	velocity.y = stats.get_jump_velocity()
	_buffer_timer = 0.0
	_coyote_timer = 0.0
	_apex_timer = 0.0
	# Este salto SÍ tiene derecho al colchón del apex. Ver `_apply_gravity`.
	_apex_from_jump = true
	_squash = Vector2(1.0 / stats.jump_stretch, stats.jump_stretch)
	_set_state(State.JUMP)
	EventBus.player_jumped.emit(_last_jump_was_coyote)
	AudioManager.play_sfx(&"jump")

## Salto de altura variable: soltar el boton durante la subida corta el salto.
func _apply_jump_cut() -> void:
	if Input.is_action_just_released(&"jump") and velocity.y < 0.0:
		velocity.y *= stats.jump_cut_multiplier

func _on_landed(fall_speed: float) -> void:
	_set_state(State.LAND)
	var hard: bool = fall_speed >= stats.hard_land_speed
	var intensity: float = clampf(fall_speed / stats.max_fall_speed, 0.0, 1.0)
	_squash = Vector2(1.0 + (stats.land_squash - 1.0) * intensity,
			1.0 / (1.0 + (stats.land_squash - 1.0) * intensity))

	EventBus.player_landed.emit(fall_speed)
	AudioManager.play_sfx(&"land")

	if hard:
		# Freeze frame corto + vibracion solo en aterrizajes fuertes: si se
		# dispara en cada salto pequeno se vuelve ruido y molesta.
		GameManager.freeze_frame(stats.land_freeze_time)
		GameManager.haptic(20, 0.35)

# ---------------------------------------------------------------------------
# Maquina de estados
# ---------------------------------------------------------------------------

func _update_state() -> void:
	if _state == State.HURT or _state == State.DEAD:
		return

	if is_on_floor():
		if _state == State.LAND and _state_time < LAND_STATE_TIME:
			return
		if absf(velocity.x) > RUN_SPEED_THRESHOLD and absf(_input_axis) > 0.01:
			_set_state(State.RUN)
		else:
			_set_state(State.IDLE)
	else:
		_set_state(State.JUMP if velocity.y < 0.0 else State.FALL)

func _set_state(next: State) -> void:
	if next == _state:
		return
	_state = next
	_state_time = 0.0
	_anim_time = 0.0
	state_changed.emit(_state)

# ---------------------------------------------------------------------------
# Presentacion: animacion + squash/stretch
# ---------------------------------------------------------------------------

func _update_presentation(delta: float) -> void:
	_anim_time += delta

	var frames: Array = _ANIM_FRAMES[_state]
	var fps: float = _ANIM_FPS[_state]

	# La animacion de invocar se superpone al estado actual: se puede lanzar un
	# sendero corriendo, saltando o cayendo sin que el movimiento se corte.
	if _cast_timer > 0.0:
		_cast_timer = maxf(_cast_timer - delta, 0.0)
		frames = _CAST_FRAMES
		fps = CAST_ANIM_FPS

	# La celebración manda por encima de todo y no caduca: el nivel ya ha terminado, así que
	# no hay ningún estado posterior que deba recuperar el control. Se quita al reaparecer.
	if _celebrating:
		frames = _VICTORY_FRAMES
		fps = VICTORY_ANIM_FPS

	var index: int = 0
	if frames.size() > 1:
		index = int(_anim_time * fps) % frames.size()
	_sprite.frame = int(frames[index])
	_sprite.flip_h = _facing < 0

	# La escala vuelve a 1 de forma exponencial: recuperacion suave e
	# independiente del framerate.
	var recovery: float = 1.0 - exp(-delta / maxf(stats.squash_recovery, 0.001))
	_squash = _squash.lerp(Vector2.ONE, recovery)
	_sprite.scale = _squash * SPRITE_ART_SCALE
	if _adornment != null:
		# Sprite2D.flip_h no transforma a sus hermanos. Se refleja el adorno con
		# escala para que la coleta, mochila o bufanda sigan mirando al mismo lado.
		_adornment.scale = Vector2(
				-_squash.x if _sprite.flip_h else _squash.x,
				_squash.y)

	_update_shield_visual(delta)

## El escudo se ve como una burbuja; durante la gracia el jugador parpadea, que es
## el lenguaje universal de "ahora mismo no te pueden tocar".
func _update_shield_visual(delta: float) -> void:
	if _invulnerable_timer > 0.0:
		_invulnerable_timer = maxf(_invulnerable_timer - delta, 0.0)
		_sprite.modulate.a = 0.35 if fmod(_invulnerable_timer, 0.16) < 0.08 else 1.0
	else:
		_sprite.modulate.a = 1.0
	if _adornment != null:
		_adornment.modulate.a = _sprite.modulate.a

	_shield_sprite.visible = shield_active
	if shield_active:
		_shield_sprite.frame = int(_anim_time * 8.0) % maxi(_shield_sprite.hframes, 1)

# ---------------------------------------------------------------------------
# Dano y respawn
# ---------------------------------------------------------------------------

## Los peligros se CONSULTAN cada frame en lugar de esperar area_entered.
##
## Motivo, encontrado por la sonda de H4: una explosión, un charco o la marea
## pueden aparecer justo encima del jugador. En ese caso no hay ningún evento de
## entrada que capturar y el jugador sobreviviría a algo que claramente le ha
## estallado en la cara. La hurtbox ya filtra por capas (enemigos, peligros y
## proyectiles), así que cualquier área solapada significa muerte.
func _check_hazards() -> void:
	if _state == State.DEAD or not _hurtbox.monitoring:
		return
	# El vacío y la marea se comprueban INCLUSO durante la invulnerabilidad, y por eso
	# no se sale antes de tiempo aquí. Ver el comentario de die().
	for area: Area2D in _hurtbox.get_overlapping_areas():
		if _is_lethal_zone(area):
			die(_lethal_cause(area))
			return
	if _invulnerable_timer > 0.0:
		return
	for area: Area2D in _hurtbox.get_overlapping_areas():
		if _is_active_hazard(area):
			# El pisotón se resuelve ANTES de morir y no interrumpe el barrido: se puede
			# caer sobre dos enemigos a la vez, y matar a uno no debe dejar vivo al otro
			# ni convertirlo en la muerte del jugador.
			if _try_stomp(area):
				continue
			die(&"contact")
			return

func _on_hurtbox_area_entered(area: Area2D) -> void:
	if _is_lethal_zone(area):
		die(_lethal_cause(area))
		return
	if _invulnerable_timer <= 0.0 and _is_active_hazard(area):
		if _try_stomp(area):
			return
		die(&"contact")

# ---------------------------------------------------------------------------
# Pisotón
# ---------------------------------------------------------------------------

## Impulso vertical del rebote tras pisar. Por debajo del salto normal a propósito: el
## rebote sirve para encadenar y para salir de encima del enemigo, no para llegar más
## alto que saltando —si superase al salto, pisar sería un atajo y el diseño de las
## alturas dejaría de valer.
const STOMP_BOUNCE_SPEED: float = 300.0
## Cuánto pueden bajar los pies del lomo del enemigo y seguir contando como pisotón.
##
## Sin margen no habría pisotón posible: entre dos frames de física el jugador recorre
## decenas de píxeles, así que el solape se detecta ya con los pies por debajo del lomo.
## Con demasiado, un roce lateral mataría al enemigo y la mecánica se sentiría arbitraria.
const STOMP_TOLERANCE: float = 10.0

# ---------------------------------------------------------------------------
# Lianas
# ---------------------------------------------------------------------------

## Velocidad de trepa, en px/s. Por debajo de la de carrera a propósito: una liana es un
## atajo vertical, no una forma más rápida de recorrer el nivel.
const VINE_CLIMB_SPEED: float = 118.0
## Impulso lateral al soltarse. Corto: sirve para alcanzar la repisa de al lado, no para
## cruzar medio mapa colgándose de una liana.
const VINE_RELEASE_PUSH: float = 130.0
## Tiempo tras soltarse durante el que no se puede volver a agarrar. Sin esto, saltar
## desde la liana vuelve a engancharla en el mismo frame y es imposible bajarse.
const VINE_REGRAB_TIME: float = 0.28

var _vine: Node2D = null
var _vine_cooldown: float = 0.0

## ¿Puede agarrarse a esta liana ahora mismo?
func can_grab_vine() -> bool:
	return _vine == null and _vine_cooldown <= 0.0 and _state != State.DEAD

func grab_vine(vine: Node2D) -> void:
	if not can_grab_vine() or vine == null:
		return
	_vine = vine
	velocity = Vector2.ZERO
	# Se centra en la liana: colgar descentrado hace que el sprite parezca flotar al
	# lado de la cuerda en vez de agarrado a ella.
	global_position.x = vine.global_position.x
	_squash = Vector2.ONE
	_set_state(State.FALL)
	AudioManager.play_sfx(&"land", 1.3, -4.0)

func release_vine(push: float = 0.0) -> void:
	if _vine == null:
		return
	_vine = null
	_vine_cooldown = VINE_REGRAB_TIME
	if not is_zero_approx(push):
		velocity.x = push

func is_on_vine() -> bool:
	return _vine != null and is_instance_valid(_vine)

## Trepa, baja y suelta. Sustituye al bucle normal mientras dura el agarre.
func _update_vine(delta: float) -> void:
	var vertical: float = Input.get_axis(&"move_up", &"move_down")
	velocity = Vector2(0.0, vertical * VINE_CLIMB_SPEED)
	global_position.x = _vine.global_position.x

	# Saltar suelta y empuja hacia donde se esté pulsando; sin direccion, salta recto.
	if Input.is_action_just_pressed(&"jump"):
		var push: float = _input_axis * VINE_RELEASE_PUSH
		release_vine(push)
		velocity.y = stats.get_jump_velocity()
		_apex_timer = 0.0
		_apex_from_jump = true
		_squash = Vector2(1.0 / stats.jump_stretch, stats.jump_stretch)
		_set_state(State.JUMP)
		EventBus.player_jumped.emit(false)
		AudioManager.play_sfx(&"jump")
		move_and_slide()
		_update_presentation(delta)
		return

	move_and_slide()
	# Tocar suelo estando colgado suelta sola: quedarse agarrado de pie sobre el suelo
	# es una postura sin sentido de la que el jugador no sabria como salir.
	if is_on_floor():
		release_vine()
	_update_presentation(delta)

## Impulso vertical externo: pisar un enemigo, una seta elástica, lo que venga.
##
## Es una sola función y no cada cosa poniendo `velocity.y` por su cuenta porque un
## rebote no es solo una velocidad: también estira al personaje, lo pasa a estado de
## salto y le da derecho al colchón del apex. Repartido, cada elemento nuevo se dejaría
## una de las tres y rebotaría distinto sin que nadie supiera por qué.
func bounce(speed: float) -> void:
	velocity.y = speed if speed < 0.0 else -speed
	_squash = Vector2(1.0 / stats.jump_stretch, stats.jump_stretch)
	_apex_timer = 0.0
	_apex_from_jump = true
	_set_state(State.JUMP)

## Intenta resolver un contacto como pisotón. Devuelve si lo ha sido.
##
## Las tres condiciones son las del plataformas de toda la vida, y cada una descarta un
## caso que el jugador leería como injusto: hay que estar CAYENDO (chocar subiendo es un
## cabezazo), hay que venir de ARRIBA (si no, un roce lateral mataría al enemigo) y el
## enemigo tiene que admitirlo (un hongo explosivo o una planta con dientes, no).
func _try_stomp(area: Area2D) -> bool:
	if velocity.y <= 0.0:
		return false
	var enemy: Enemy = _enemy_from_area(area)
	if enemy == null or enemy.dead or not enemy.is_stompable():
		return false
	if global_position.y > enemy.get_stomp_surface_y() + STOMP_TOLERANCE:
		return false

	enemy.kill(true)
	bounce(-STOMP_BOUNCE_SPEED)
	# Sonido propio: el ticket pide distinguir de oído un pisotón de una muerte por
	# arco. No hay un sample dedicado, así que se usa el del aterrizaje muy agudo — se
	# reconoce como impacto y no se confunde con `trail_collapse`.
	AudioManager.play_sfx(&"land", 1.5, 1.0)
	GameManager.haptic(14, 0.28)
	EventBus.enemy_stomped.emit(enemy.global_position)
	return true

## Sube desde el área hasta el enemigo dueño. La hitbox suele ser un nodo hijo, así que
## el área por sí sola no dice contra qué se ha chocado.
func _enemy_from_area(area: Area2D) -> Enemy:
	var node: Node = area
	while node != null:
		if node is Enemy:
			return node as Enemy
		node = node.get_parent()
	return null

func _is_active_hazard(area: Area2D) -> bool:
	if area == null or area.collision_layer == 0:
		return false
	if area.is_in_group(&"post_death_hazard"):
		return true
	var node: Node = area
	while node != null:
		if node is Projectile:
			return (node as Projectile).active
		if node is Enemy:
			return not (node as Enemy).dead
		node = node.get_parent()
	return true

## El vacío bajo el nivel y la marea comparten capa de física con los peligros de
## los enemigos, porque para la hurtbox son lo mismo: un área que mata. Se
## distinguen por grupo, que es lo único que las diferencia de verdad.
func _is_lethal_zone(area: Area2D) -> bool:
	return area != null and area.is_in_group(&"lethal_zone")

## Qué mató exactamente. Las tres son inevitables —ver `die()`—, pero se nombran
## distinto porque el motivo viaja en `EventBus.player_died` y decir «marea» cuando lo
## que hay debajo es una colada de lava es mentirle al que lea el registro.
func _lethal_cause(area: Area2D) -> StringName:
	if area.is_in_group(&"kill_zone"):
		return &"pit"
	if area.is_in_group(&"lava_zone"):
		return &"lava"
	return &"tide"

## Un solo golpe mata (§6.1). Idempotente: varios impactos en el mismo frame
## cuentan como una sola muerte.
##
## Hay causas de las que NO protege nada, ni el escudo ni la invulnerabilidad:
## caerse del nivel y quedar bajo la marea. No son un golpe que puedas encajar, son
## una posición de la que no hay vuelta.
##
## Antes de arreglarlo, coger un escudo y tirarse al vacío dejaba al jugador VIVO y
## bloqueado para siempre: el escudo se comía la muerte y daba 0,9 s de gracia, el
## rebote de 140 px/s no bastaba para volver al nivel, y cada frame siguiente la
## invulnerabilidad hacía que die() saliera sin hacer nada. Se caía eternamente.
func die(cause: StringName) -> void:
	if _state == State.DEAD:
		return

	# La lava entra aquí con el vacío y la marea: son las tres muertes por INMERSIÓN.
	# Un escudo no te saca de dentro de una colada, y si se la comiera, el jugador se
	# quedaría flotando en lava con 0,9 s de gracia y volvería a morir al acabarse —o
	# peor, con invulnerabilidad de desarrollador, para siempre—, que es exactamente
	# el fallo documentado arriba para el vacío.
	var unavoidable: bool = cause == &"pit" or cause == &"tide" or cause == &"lava"
	# La invulnerabilidad del modo desarrollador tampoco salva del vacío: si salvase,
	# se quedaría cayendo eternamente, que es justo el fallo que se acaba de arreglar.
	if DevTools.invincible and not unavoidable:
		return
	if _invulnerable_timer > 0.0 and not unavoidable:
		return

	# El escudo se come el golpe de un ENEMIGO y da unos instantes de gracia. Sin la
	# gracia, el mismo peligro volvería a golpear en el frame siguiente y el
	# potenciador no habría servido para nada.
	if shield_active and not unavoidable:
		shield_active = false
		_invulnerable_timer = SHIELD_GRACE_TIME
		velocity.y = minf(velocity.y, -280.0)
		AudioManager.play_sfx(&"shield_break")
		GameManager.haptic(70, 0.8)
		GameManager.freeze_frame(0.06)
		shield_consumed.emit()
		return

	_set_state(State.DEAD)
	velocity.y = minf(velocity.y, -240.0)  # pequeno rebote de muerte
	# set_deferred obligatorio: die() llega desde area_entered, y Godot prohibe
	# tocar monitoring mientras se esta emitiendo una senal del propio Area2D.
	_hurtbox.set_deferred(&"monitoring", false)
	GameManager.haptic(120, 0.9)
	AudioManager.play_sfx(&"death")
	EventBus.player_died.emit(cause)

## Celebrar la victoria. La llama el panel de resultados al completar el nivel.
func celebrate() -> void:
	_celebrating = true
	_anim_time = 0.0

func is_celebrating() -> bool:
	return _celebrating

func _on_respawned(position_override: Vector2) -> void:
	global_position = position_override
	_last_valid_position = position_override
	velocity = Vector2.ZERO
	# Reaparecer cancela la celebración: si no, reintentar un nivel ya completado dejaría a
	# Timy con los brazos en alto durante toda la partida siguiente.
	_celebrating = false
	_coyote_timer = 0.0
	_buffer_timer = 0.0
	_apex_timer = 0.0
	_apex_from_jump = false
	# Reaparecer fuera de una corriente sin limpiar esto dejaría al jugador flotando
	# para siempre: nadie volvería a llamar a `_on_body_exited` del área que ya no toca.
	lift_force = 0.0
	lift_max_rise = 0.0
	_squash = Vector2.ONE
	_invulnerable_timer = RESPAWN_GRACE_TIME
	_sprite.modulate.a = 1.0
	_hurtbox.set_deferred(&"monitoring", true)
	_set_state(State.IDLE)

## Si el jugador está muerto.
##
## Existe porque el estado es privado y fuera de aquí se escribía `player.dead`, que en
## un Player NO EXISTE: los enemigos tienen esa propiedad y el jugador no. GDScript lo
## resuelve en tiempo de ejecución, así que no falla al compilar — falla el día que se
## ejecuta esa línea. Estaba en el medidor de frío del mundo 2, donde solo se evalúa al
## llenarse la barra: la muerte por congelación lanzaba un error en lugar de matar.
func is_dead() -> bool:
	return _state == State.DEAD

func get_spawn_position() -> Vector2:
	return _spawn_position

## La luz propia de los niveles a oscuras (§6.9). La enciende el nivel.
func set_light_enabled(enabled: bool) -> void:
	_light.enabled = enabled

# ---------------------------------------------------------------------------
# Depuracion
# ---------------------------------------------------------------------------

func get_debug_info() -> Dictionary:
	return {
		"state": State.keys()[_state],
		"vel": velocity,
		"on_floor": is_on_floor(),
		"coyote": _coyote_timer,
		"buffer": _buffer_timer,
		"apex": _apex_timer,
		"axis": _input_axis,
		"on_trail": _support_segment != null,
	}
