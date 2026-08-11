class_name WarmthBeacon
extends Node2D

var _time: float = 0.0

func _ready() -> void:
	add_to_group(&"warmth_beacon")
	z_index = 5

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	var pulse := 1.0 + sin(_time * 4.0) * 0.08
	draw_circle(Vector2(0, -11), 17.0 * pulse, Color(1.0, 0.63, 0.18, 0.09))
	draw_polygon(PackedVector2Array([
		Vector2(0, -28), Vector2(8, -15), Vector2(5, -2),
		Vector2(0, 2), Vector2(-6, -4), Vector2(-8, -16)]),
		PackedColorArray([Color("ff9d38")]))
	draw_polygon(PackedVector2Array([
		Vector2(0, -25), Vector2(4, -15), Vector2(0, -7), Vector2(-4, -15)]),
		PackedColorArray([Color("fff1a8")]))
	draw_rect(Rect2(-10, 2, 20, 4), Color("28476b"))
