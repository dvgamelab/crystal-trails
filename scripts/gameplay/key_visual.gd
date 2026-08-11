class_name KeyVisual
extends Node2D
## Llave dibujada con primitivas alineadas a píxel. Es deliberadamente código
## nativo: mantiene bordes perfectos en cualquier escala sin introducir un
## bitmap diminuto que se vuelva borroso.

const GOLD: Color = Color("ffd45a")
const LIGHT: Color = Color("fff2a6")
const SHADOW: Color = Color("a85d2a")
const OUTLINE: Color = Color("301b3f")

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2(-3.0, -1.0), 4.0, OUTLINE)
	draw_circle(Vector2(-3.0, -1.0), 2.0, GOLD)
	draw_circle(Vector2(-3.0, -1.0), 1.0, OUTLINE)
	draw_rect(Rect2(0.0, -2.0, 8.0, 4.0), OUTLINE)
	draw_rect(Rect2(0.0, -1.0, 7.0, 2.0), GOLD)
	draw_rect(Rect2(5.0, 1.0, 2.0, 4.0), OUTLINE)
	draw_rect(Rect2(6.0, 1.0, 1.0, 3.0), SHADOW)
	draw_rect(Rect2(-4.0, -4.0, 2.0, 1.0), LIGHT)
