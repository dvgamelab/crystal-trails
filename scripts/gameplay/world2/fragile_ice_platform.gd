class_name FragileIcePlatform
extends AnimatableBody2D

@export_group("Comportamiento")
@export var enabled: bool = true
@export_range(0.1, 3.0, 0.05) var warning_time: float = 0.75
@export_range(40.0, 600.0, 10.0) var fall_speed: float = 180.0
@export_range(0.0, 4.0, 0.1) var rotation_speed: float = 0.8
@export var reset_on_respawn: bool = true
@export var regenerate_automatically: bool = false
@export_range(0.25, 10.0, 0.25) var regeneration_delay: float = 3.0

var _timer: float = -1.0
var _falling: bool = false
var _start: Vector2
var _collision: CollisionShape2D
var _detector: Area2D
var _regeneration_timer: float = -1.0

func _ready() -> void:
	_start = global_position
	collision_layer = 1
	collision_mask = 0
	_collision = CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(30, 7)
	_collision.position.y = -3.5
	_collision.shape = shape
	add_child(_collision)
	_detector = Area2D.new()
	_detector.collision_mask = 2
	_detector.collision_layer = 0
	var detector_shape := CollisionShape2D.new()
	var area_shape := RectangleShape2D.new()
	area_shape.size = Vector2(28, 11)
	detector_shape.position.y = -8
	detector_shape.shape = area_shape
	_detector.add_child(detector_shape)
	add_child(_detector)
	_detector.body_entered.connect(func(body: Node) -> void:
		if enabled and body is Player and _timer < 0.0:
			_timer = warning_time)
	_detector.monitoring = enabled
	if reset_on_respawn:
		EventBus.player_respawned.connect(_reset)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if _timer >= 0.0 and not _falling:
		_timer -= delta
		queue_redraw()
		var pulse: bool = int(maxf(_timer, 0.0) * 16.0) % 2 == 0
		modulate = Color("d8f8ff") if pulse else Color.WHITE
		if _timer <= 0.0:
			_falling = true
			modulate = Color.WHITE
			_collision.set_deferred(&"disabled", true)
			if regenerate_automatically:
				_regeneration_timer = regeneration_delay
	if _falling:
		position.y += fall_speed * delta
		rotation += delta * rotation_speed
		if _regeneration_timer >= 0.0:
			_regeneration_timer -= delta
			if _regeneration_timer <= 0.0:
				_reset(Vector2.ZERO)

func _reset(_position: Vector2) -> void:
	global_position = _start
	rotation = 0.0
	_timer = -1.0
	_falling = false
	_regeneration_timer = -1.0
	modulate = Color.WHITE
	_collision.set_deferred(&"disabled", false)
	queue_redraw()

func _draw() -> void:
	var crack: bool = _timer >= 0.0
	var danger: float = 0.0 if not crack else 1.0 - clampf(_timer / warning_time, 0.0, 1.0)
	draw_polygon(PackedVector2Array([
		Vector2(-16, -7), Vector2(13, -7), Vector2(16, -3),
		Vector2(11, 2), Vector2(-13, 2), Vector2(-17, -2)]),
		PackedColorArray([Color("a9ecf7")]))
	draw_line(Vector2(-14, -6), Vector2(12, -6), Color("efffff"), 2)
	draw_line(Vector2(-15, 0), Vector2(12, 0), Color("3c91bd"), 2)
	if crack:
		draw_polyline(PackedVector2Array([
			Vector2(-2, -6), Vector2(2, -3), Vector2(-1, 0), Vector2(5, 2)]),
			Color("173c67"), 1.5)
		if danger > 0.45:
			draw_polyline(PackedVector2Array([
				Vector2(4, -6), Vector2(1, -4), Vector2(7, -1), Vector2(10, 1)]),
				Color("285b85"), 1.0)
		if danger > 0.78:
			draw_rect(Rect2(-10, 0, 2, 1), Color("efffff"))
			draw_rect(Rect2(8, -2, 2, 1), Color("8de3f5"))
