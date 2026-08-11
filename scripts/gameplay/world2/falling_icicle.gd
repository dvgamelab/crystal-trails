class_name FallingIcicle
extends Area2D

@export_group("Comportamiento")
@export var enabled: bool = true
@export_range(0.1, 2.0, 0.05) var warning_time: float = 0.55
@export_range(8.0, 96.0, 2.0) var detection_half_width: float = 30.0
@export_range(100.0, 1800.0, 20.0) var fall_gravity: float = 780.0
@export_range(100.0, 1600.0, 20.0) var max_fall_speed: float = 1200.0
@export var reset_on_respawn: bool = true
@export var regenerate_automatically: bool = false
@export_range(0.25, 10.0, 0.25) var regeneration_delay: float = 3.0
@export var damage_cause: StringName = &"icicle"

## Bioma del que toma el aspecto. La MECÁNICA no cambia con él: misma detección, mismo
## aviso, misma caída, mismo grupo.
##
## POR QUÉ ESTO NO ES UNA ESCENA APARTE. El Mundo 3 reutilizó el símbolo `q` porque
## «algo que cuelga del techo y cae cuando pasas por debajo» es exactamente el peligro
## que quería, y así heredaba un obstáculo que el jugador ya entiende. Lo que se le
## olvidó es que también heredaba el DIBUJO: en las capturas del volcán colgaban dos
## carámbanos de hielo celeste, y era la pieza que más gritaba «esto es el mundo
## equivocado». Un `FallingBasalt extends FallingIcicle` habría duplicado noventa
## líneas de física para cambiar cuatro colores y un polígono.
@export var biome_id: StringName = &"ice"

var _armed: bool = true
var _warning: float = -1.0
var _falling: bool = false
var _speed: float = 0.0
var _start: Vector2
var _collision: CollisionShape2D
var _regeneration_timer: float = -1.0

func _ready() -> void:
	_start = global_position
	collision_layer = 16
	collision_mask = 2
	_collision = CollisionShape2D.new()
	var shape := ConvexPolygonShape2D.new()
	shape.points = PackedVector2Array([
		Vector2(-6, -15), Vector2(6, -15), Vector2(2, 15), Vector2(0, 19), Vector2(-2, 15)])
	_collision.shape = shape
	add_child(_collision)
	body_entered.connect(func(body: Node) -> void:
		if enabled and body is Player:
			(body as Player).die(damage_cause))
	monitoring = enabled
	monitorable = enabled
	if reset_on_respawn:
		EventBus.player_respawned.connect(_reset)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if _armed:
		var target := get_tree().get_first_node_in_group(&"player") as Node2D
		if target != null \
				and absf(target.global_position.x - global_position.x) < detection_half_width \
				and target.global_position.y > global_position.y:
			_armed = false
			_warning = warning_time
			AudioManager.play_sfx(&"enemy_telegraph", 1.35, -4.0)
	if _warning > 0.0:
		_warning -= delta
		modulate = Color("ffb96c") if int(_warning * 14.0) % 2 == 0 else Color.WHITE
		queue_redraw()
		if _warning <= 0.0:
			_falling = true
			modulate = Color.WHITE
			if regenerate_automatically:
				_regeneration_timer = regeneration_delay
	if _falling:
		_speed = minf(_speed + fall_gravity * delta, max_fall_speed)
		position.y += _speed * delta
		if _regeneration_timer >= 0.0:
			_regeneration_timer -= delta
			if _regeneration_timer <= 0.0:
				_reset(Vector2.ZERO)

func _reset(_position: Vector2) -> void:
	global_position = _start
	_speed = 0.0
	_armed = true
	_warning = -1.0
	_falling = false
	_regeneration_timer = -1.0
	modulate = Color.WHITE
	queue_redraw()

func _draw() -> void:
	var tremble: float = 0.0
	if _warning > 0.0:
		tremble = -1.0 if int(_warning * 18.0) % 2 == 0 else 1.0
	draw_set_transform(Vector2(tremble, 0.0))
	if biome_id == &"volcano":
		_draw_basalt()
	else:
		_draw_ice()


func _draw_ice() -> void:
	draw_polygon(PackedVector2Array([
		Vector2(-6, -15), Vector2(6, -15), Vector2(2, 15),
		Vector2(0, 19), Vector2(-2, 15)]), PackedColorArray([Color("8de3f5")]))
	draw_line(Vector2(-3, -12), Vector2(0, 13), Color("efffff"), 2)
	if _warning > 0.0:
		draw_line(Vector2(-5, -14), Vector2(-9, -17), Color("b9f3ff"), 1.0)
		draw_line(Vector2(5, -14), Vector2(9, -17), Color("b9f3ff"), 1.0)


## Goterón de lava solidificada: la misma silueta y la lectura CONTRARIA.
##
## El carámbano es claro con una veta más clara todavía —hielo iluminado por dentro—.
## Aquí el cuerpo es basalto casi negro y lo que brilla es la PUNTA, porque un goterón
## se enfría de arriba abajo y lo último que queda caliente es la gota que cuelga. Es
## la misma inversión que gobierna el bioma entero: en el hielo ilumina la masa, aquí
## ilumina la grieta.
func _draw_basalt() -> void:
	draw_polygon(PackedVector2Array([
		Vector2(-6, -15), Vector2(6, -15), Vector2(2, 15),
		Vector2(0, 19), Vector2(-2, 15)]), PackedColorArray([Color("2a2123")]))
	# Canto iluminado a la izquierda, como toda la roca del mundo.
	draw_line(Vector2(-5, -14), Vector2(-1, 14), Color("4e3d3a"), 1.0)
	# La gota caliente de la punta.
	draw_polygon(PackedVector2Array([
		Vector2(-2, 9), Vector2(2, 9), Vector2(0, 19)]),
		PackedColorArray([Color("e0600f")]))
	draw_line(Vector2(0, 12), Vector2(0, 18), Color("ffd27a"), 1.0)
	if _warning > 0.0:
		# Al temblar suelta chispas, no esquirlas: es lo que dice «esto está caliente».
		draw_line(Vector2(-4, -13), Vector2(-7, -16), Color("ff9a3c"), 1.0)
		draw_line(Vector2(4, -13), Vector2(7, -16), Color("ff9a3c"), 1.0)
		draw_rect(Rect2(-1.0, 20.0, 2.0, 2.0), Color("ffc46a"))
