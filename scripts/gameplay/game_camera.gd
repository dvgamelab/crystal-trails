class_name GameCamera
extends Camera2D
## Camara de juego: seguimiento suavizado, look-ahead vertical, sacudida y
## zoom-out contextual (§6.12 y §3.2).
##
## El look-ahead vertical NO es un adorno: en 320x180 la visibilidad hacia
## arriba es el principal riesgo de diseno del juego. Cuando el jugador
## asciende, la camara se adelanta hasta 48 px para que el siguiente apoyo
## entre en pantalla antes de tener que saltar a el.
##
## Sobre el zoom-out del 10-15% que pide el GDD: viene DESACTIVADO por defecto.
## En un juego de pixel art a 320x180 con escalado entero, un zoom de 0.88
## convierte cada pixel logico en 0.88 pixeles de textura, y el resultado es
## que el arte "hierve" (shimmer) mientras la camara interpola. Es un coste
## visual alto para ganar 22 px de vision. La alternativa que si funciona sin
## artefactos es el look-ahead de arriba mas el indicador de borde superior.
## Se deja implementado y medible: activalo con climb_zoom_enabled y juzga.

@export_group("Seguimiento")
## Velocidad de convergencia. 8 = el lerp 8 del GDD, independiente de framerate.
@export var follow_speed: float = 8.0
## Cuanto se adelanta la camara al ascender, en px.
@export var look_ahead_up: float = 96.0
## Cuanto se adelanta al caer. Menor: caer a ciegas es menos grave que subir.
@export var look_ahead_down: float = 40.0
## Velocidad de convergencia del propio look-ahead (mas lenta que el follow,
## para que no dé bandazos al alternar subida y bajada).
@export var look_ahead_speed: float = 3.0
## Umbrales de velocidad vertical que activan el look-ahead.
@export var ascend_threshold: float = 40.0
@export var descend_threshold: float = 120.0

@export_group("Zoom en escalada")
@export var climb_zoom_enabled: bool = false
@export_range(0.7, 1.0, 0.01) var climb_zoom: float = 0.88
## Tiempo ascendiendo de forma sostenida antes de abrir el zoom.
@export var climb_zoom_delay: float = 0.6
@export var zoom_speed: float = 2.0

var target: Node2D

## Arena del jefe (§6.8): la cámara se queda quieta y el combate se lee entero.
var _locked: bool = false
var _look_offset: float = 0.0
var _climb_time: float = 0.0
var _shake_strength: float = 0.0
var _shake_decay: float = 0.0
var _world_rect: Rect2 = Rect2()
var _last_valid_target: Vector2 = Vector2.ZERO

func _ready() -> void:
	# El suavizado se calcula a mano para poder combinarlo con el look-ahead.
	position_smoothing_enabled = false
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS

func setup(new_target: Node2D, world_rect: Rect2i) -> void:
	target = new_target
	_world_rect = Rect2(world_rect)
	limit_left = world_rect.position.x
	limit_top = world_rect.position.y
	limit_right = world_rect.end.x
	limit_bottom = world_rect.end.y
	if target != null:
		global_position = target.global_position
		_last_valid_target = target.global_position
		reset_smoothing()

## Fija la cámara en un punto e ignora al jugador. §6.8 pide una arena de una
## pantalla SIN scroll: con la cámara siguiendo al jugador, un jefe de 48 px se
## saldría del encuadre justo cuando hay que mirarlo.
func lock_at(position: Vector2, arena_size: Vector2 = Vector2.ZERO) -> void:
	_locked = true
	target = null
	global_position = position
	if arena_size.x > 0.0 and arena_size.y > 0.0:
		var viewport_size: Vector2 = get_viewport_rect().size
		var fit: float = minf(
				viewport_size.x / arena_size.x,
				viewport_size.y / arena_size.y)
		# Nunca ampliamos una arena pequeña. En una grande, el zoom exacto
		# garantiza que jefe, jugador y límites permanezcan visibles sin scroll.
		fit = clampf(fit, 0.5, 1.0)
		zoom = Vector2(fit, fit)
	reset_smoothing()

func unlock() -> void:
	_locked = false
	zoom = Vector2.ONE

func _physics_process(delta: float) -> void:
	_update_shake(delta)

	if _locked or target == null:
		return

	var vertical_speed: float = 0.0
	if target is CharacterBody2D:
		vertical_speed = (target as CharacterBody2D).velocity.y

	# --- look-ahead vertical ---
	var desired_look: float = 0.0
	if vertical_speed < -ascend_threshold:
		desired_look = -look_ahead_up
	elif vertical_speed > descend_threshold:
		desired_look = look_ahead_down
	_look_offset = lerpf(_look_offset, desired_look, _smooth_factor(look_ahead_speed, delta))

	# --- seguimiento ---
	var desired: Vector2 = target.global_position
	if not desired.is_finite() or absf(desired.x) > 100000.0 or absf(desired.y) > 100000.0:
		desired = _last_valid_target
		if target is CharacterBody2D:
			(target as CharacterBody2D).global_position = desired
			(target as CharacterBody2D).velocity = Vector2.ZERO
	else:
		_last_valid_target = desired
	desired.y += _look_offset
	if _world_rect.size != Vector2.ZERO:
		desired.x = clampf(desired.x, _world_rect.position.x, _world_rect.end.x)
		desired.y = clampf(desired.y, _world_rect.position.y, _world_rect.end.y)
	global_position = global_position.lerp(desired, _smooth_factor(follow_speed, delta))

	# --- zoom contextual ---
	if climb_zoom_enabled:
		if vertical_speed < -ascend_threshold:
			_climb_time += delta
		else:
			_climb_time = maxf(_climb_time - delta * 2.0, 0.0)
		var target_zoom: float = climb_zoom if _climb_time > climb_zoom_delay else 1.0
		var z: float = lerpf(zoom.x, target_zoom, _smooth_factor(zoom_speed, delta))
		zoom = Vector2(z, z)

## Interpolacion exponencial independiente del framerate: con delta variable,
## lerp(a, b, speed * delta) no es estable; esto si.
func _smooth_factor(speed: float, delta: float) -> float:
	return 1.0 - exp(-speed * delta)

# ---------------------------------------------------------------------------
# Sacudida
# ---------------------------------------------------------------------------

## §6.1: contenida, 2-3 px como maximo. Respeta el ajuste de accesibilidad.
func shake(strength: float = 2.5, decay: float = 8.0) -> void:
	var scaled: float = strength * Settings.screen_shake
	if scaled <= 0.0:
		return
	_shake_strength = maxf(_shake_strength, scaled)
	_shake_decay = decay

func _update_shake(delta: float) -> void:
	if _shake_strength <= 0.01:
		offset = Vector2.ZERO
		return
	offset = Vector2(
		randf_range(-_shake_strength, _shake_strength),
		randf_range(-_shake_strength, _shake_strength)
	)
	_shake_strength = maxf(_shake_strength - _shake_decay * delta, 0.0)
