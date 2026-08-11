class_name RisingTide
extends Node2D
## Marea de energía ascendente (§6.6). La tensión de ritmo del juego.
##
## Sube a 6 px/s y se acelera un 25 % en el último tercio. Mata al contacto.
##
## Va DESACTIVADA por defecto y solo se enciende en los niveles de escalada: §6.6
## dice explícitamente que no debe existir en los tramos de exploración
## horizontal, para que el ritmo alterne tensión y respiro. Un juego que va
## siempre con prisa cansa en diez minutos.

## Velocidad base de ascenso.
@export var speed: float = 6.0
## Multiplicador aplicado en el último tercio del recorrido.
@export var late_speed_multiplier: float = 1.25
## Fracción del recorrido a partir de la cual acelera.
@export_range(0.0, 1.0, 0.05) var accelerate_after: float = 0.6667
## Velocidad de desplazamiento horizontal del dibujo de la superficie.
@export var surface_scroll_speed: float = 14.0

@onready var _body: Sprite2D = $Body
@onready var _surface: Sprite2D = $Surface
@onready var _area: Area2D = $Area
@onready var _shape: CollisionShape2D = $Area/Shape

var active: bool = false

var _left: float = 0.0
var _width: float = 320.0
var _bottom: float = 0.0
var _start_y: float = 0.0
var _end_y: float = 0.0
var _top_y: float = 0.0
var _scroll: float = 0.0
var _player: Node2D = null
var _warning_cooldown: float = 0.0

func _ready() -> void:
	add_to_group(&"rising_tide")
	# Las texturas se repiten en lugar de estirarse: una marea estirada se ve
	# como un rectángulo de color, no como un fluido.
	_body.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_surface.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	set_active(false)

## `start_y` es la altura inicial de la superficie (normalmente el fondo del
## nivel) y `end_y` la altura a la que deja de subir (el techo del nivel).
func configure(world_rect: Rect2, start_y: float, end_y: float) -> void:
	_left = world_rect.position.x
	_width = world_rect.size.x
	_bottom = start_y + 64.0
	_start_y = start_y
	_end_y = end_y
	_top_y = start_y

	var height: float = 4000.0
	_shape.shape = _make_shape(_width, height)
	_area.position = Vector2(_left + _width * 0.5, 0.0)
	_update_visuals()

func _make_shape(width: float, height: float) -> RectangleShape2D:
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(width, height)
	return rect

func set_active(enabled: bool) -> void:
	active = enabled
	visible = enabled
	_shape.set_deferred(&"disabled", not enabled)
	_area.set_deferred(&"monitorable", enabled)

func reset() -> void:
	_top_y = _start_y
	_scroll = 0.0
	_update_visuals()

func _physics_process(delta: float) -> void:
	if not active or GameManager.state != GameManager.GameState.PLAYING:
		return

	var current_speed: float = speed
	if get_progress() >= accelerate_after:
		current_speed *= late_speed_multiplier

	_top_y = maxf(_top_y - current_speed * delta, _end_y)
	_scroll += surface_scroll_speed * delta
	_update_visuals()
	_report_progress()

## 0 = recién empezada, 1 = ha llegado arriba.
func get_progress() -> float:
	var total: float = _start_y - _end_y
	if total <= 0.0:
		return 0.0
	return clampf((_start_y - _top_y) / total, 0.0, 1.0)

func get_surface_y() -> float:
	return _top_y

func _update_visuals() -> void:
	var height: float = maxf(_bottom - _top_y, 0.0)

	_body.position = Vector2(_left, _top_y)
	_body.region_rect = Rect2(0.0, 0.0, _width, height)

	# La superficie se desplaza en lugar de animarse por frames: con la textura
	# repetida, mover el origen de la región da una ola continua y sin costuras.
	_surface.position = Vector2(_left, _top_y - 8.0)
	_surface.region_rect = Rect2(_scroll, 0.0, _width, 8.0)

	_shape.position = Vector2(0.0, _top_y + 2000.0)

## §6.6: el indicador del HUD debe verse SIEMPRE, incluso con la marea fuera de
## cámara. Por eso la distancia se emite aunque no se vea nada en pantalla.
func _report_progress() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node2D
	var distance: float = INF
	if _player != null:
		distance = _top_y - _player.global_position.y
	EventBus.tide_progress.emit(get_progress(), distance)

	# Aviso sonoro cuando la marea se acerca (§7 lo lista entre los efectos). Va
	# con cooldown para que sea una alarma y no un zumbido continuo.
	_warning_cooldown = maxf(_warning_cooldown - get_physics_process_delta_time(), 0.0)
	if distance < 64.0 and distance > -16.0 and _warning_cooldown <= 0.0:
		AudioManager.play_sfx(&"tide_warning")
		_warning_cooldown = 1.4
