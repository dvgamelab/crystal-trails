class_name TitleBackdrop
extends Node2D
## Escena de portada dibujada a píxel con formas nativas: cielo en bandas,
## archipiélago, ruinas y cristales. No depende de una relación de aspecto fija.

## Sprite real del jugador, no una figura dibujada aparte.
##
## Es lo que hace que la portada prometa el juego que hay dentro: si el personaje del
## título no es el que luego mueves, la primera impresión miente. Y de paso da ESCALA
## a la escena — sin una figura conocida, unas islas flotantes pueden medir cualquier
## cosa.
const HERO_PATH: String = "res://assets/sprites/player_hd.png"
## La hoja lleva 24 poses en horizontal; la 0 es el reposo.
const HERO_FRAMES: int = 24
## Tamaño lógico anterior. El CanvasLayer lo lleva a 32×48 físicos y aprovecha toda
## la definición de la nueva fuente sin hacer al protagonista más grande.
const HERO_DISPLAY_SIZE: Vector2 = Vector2(16.0, 24.0)

var logical_size: Vector2 = Vector2(320.0, 180.0)
var _time: float = 0.0
var _motes: Array[Vector2] = []
var _hero: Texture2D

func _ready() -> void:
	if ResourceLoader.exists(HERO_PATH):
		_hero = load(HERO_PATH) as Texture2D
	for i: int in 24:
		_motes.append(Vector2(
				fmod(float(i * 73 + 19), logical_size.x),
				fmod(float(i * 41 + 11), logical_size.y * 0.72)))
	queue_redraw()

func configure(size: Vector2) -> void:
	logical_size = size
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	var width: float = logical_size.x
	var height: float = logical_size.y
	# El paisaje vive en una textura de alta resolución colocada por TitleScreen.
	# Esta capa conserva únicamente lo que debe animarse: el protagonista real y
	# partículas. Así no se superponen dos paisajes ni se pierde resolución.
	_draw_hero(Vector2(width * 0.79, height - 17.0))

	for i: int in _motes.size():
		var mote: Vector2 = _motes[i]
		var y: float = fmod(
				mote.y - _time * (1.5 + float(i % 3)) + height,
				height * 0.82)
		var flicker: float = 0.18 + 0.28 * sin(_time * 2.4 + float(i))
		draw_circle(Vector2(roundf(mote.x), roundf(y)), 0.65,
				Color(0.72, 0.94, 1.0, maxf(flicker, 0.06)))

## Protagonista de pie sobre el primer plano ilustrado, mirando la escena.
##
## `feet` es donde apoya los pies, no el centro del sprite: así el personaje se
## coloca igual que en el juego y no queda flotando ni enterrado.
func _draw_hero(feet: Vector2) -> void:
	if _hero == null:
		return
	var frame_w: float = float(_hero.get_width()) / float(HERO_FRAMES)
	var frame_h: float = float(_hero.get_height())
	# Sombra de contacto: integra el sprite con la plataforma ya presente en el arte.
	draw_circle(Vector2(feet.x, feet.y - 1.0), 5.0, Color(0.0, 0.0, 0.0, 0.28))
	# Respiración: dos píxeles de subida y bajada. Basta para que no parezca un cromo.
	var breath: float = roundf(sin(_time * 1.6) * 1.0)
	var dst: Rect2 = Rect2(
			roundf(feet.x - HERO_DISPLAY_SIZE.x * 0.5),
			roundf(feet.y - HERO_DISPLAY_SIZE.y) + breath,
			HERO_DISPLAY_SIZE.x, HERO_DISPLAY_SIZE.y)
	draw_texture_rect_region(_hero, dst, Rect2(0.0, 0.0, frame_w, frame_h))

## Luna con cráteres y halo. Va descentrada y alta, como en la referencia: una luna
## centrada competiría con el logotipo por el mismo sitio.
func _draw_moon(center: Vector2, radius: float) -> void:
	# Tres halos de fuera a dentro. Sin ellos la luna es un círculo pegado al cielo.
	draw_circle(center, radius * 2.6, Color(0.72, 0.90, 1.0, 0.05))
	draw_circle(center, radius * 1.7, Color(0.78, 0.93, 1.0, 0.08))
	draw_circle(center, radius, Color("dfeeff"))
	# Cara iluminada arriba-izquierda, como todo lo demás del juego.
	draw_circle(center + Vector2(-radius * 0.22, -radius * 0.22), radius * 0.70,
			Color("f4faff"))
	# Cráteres: tres discos algo más oscuros, de tamaños distintos para que no
	# parezcan un patrón.
	draw_circle(center + Vector2(radius * 0.30, -radius * 0.10), radius * 0.26,
			Color("c3d8f0"))
	draw_circle(center + Vector2(-radius * 0.10, radius * 0.38), radius * 0.19,
			Color("c3d8f0"))
	draw_circle(center + Vector2(radius * 0.42, radius * 0.40), radius * 0.13,
			Color("c3d8f0"))

## Enredaderas colgando del borde superior dentro de un tramo horizontal.
##
## `direction` decide hacia dónde se inclinan: hacia dentro de la pantalla en cada
## esquina, que es como cuelga una planta agarrada al marco.
func _draw_vines(from_x: float, to_x: float, direction: int) -> void:
	var leaf: Color = Color("2f6b3f")
	var leaf_light: Color = Color("489455")
	var span: float = to_x - from_x
	# Masa de follaje pegada al borde de arriba: de donde salen las enredaderas.
	draw_rect(Rect2(from_x, 0.0, span, 5.0), Color("24522f"))
	var count: int = 7
	for i: int in count:
		var t: float = float(i) / float(count - 1)
		var x: float = from_x + t * span
		# Las de la esquina cuelgan más; las del centro, casi nada. Así el marco se
		# abre hacia el medio en lugar de ser una cortina uniforme.
		var edge: float = 1.0 - t if direction > 0 else t
		var length: float = 6.0 + edge * edge * 34.0
		# Cada una con su longitud propia, para que no queden a la misma altura.
		length *= 0.65 + 0.35 * fmod(float(i * 37 % 11) / 11.0 + 0.4, 1.0)
		for k: int in int(length):
			var sway: float = sin(_time * 0.8 + float(i) + float(k) * 0.18) * 1.4
			var px: float = x + float(direction) * float(k) * 0.10 + sway
			draw_rect(Rect2(roundf(px), float(k) + 4.0, 1.0, 1.0), leaf)
			if k % 6 == 4:
				draw_rect(Rect2(roundf(px) + float(direction), float(k) + 4.0, 2.0, 1.0),
						leaf_light)

func _draw_island(center: Vector2, half_width: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array([
		center + Vector2(-half_width, 0.0),
		center + Vector2(-half_width * 0.68, -8.0),
		center + Vector2(half_width * 0.72, -8.0),
		center + Vector2(half_width, 0.0),
		center + Vector2(half_width * 0.35, 19.0),
		center + Vector2(0.0, 31.0),
		center + Vector2(-half_width * 0.35, 18.0),
	])
	draw_colored_polygon(points, color)
	draw_line(center + Vector2(-half_width * 0.7, -8.0),
			center + Vector2(half_width * 0.72, -8.0), Color("5dc47a"), 3.0)

func _draw_crystal(base: Vector2, color: Color, size: float) -> void:
	var outline: PackedVector2Array = PackedVector2Array([
		base + Vector2(0.0, -size),
		base + Vector2(size * 0.55, -size * 0.2),
		base + Vector2(size * 0.35, size),
		base + Vector2(-size * 0.35, size),
		base + Vector2(-size * 0.55, -size * 0.2),
	])
	draw_colored_polygon(outline, Color("251a4a"))
	var inner: PackedVector2Array = PackedVector2Array([
		base + Vector2(0.0, -size + 1.0),
		base + Vector2(size * 0.38, -size * 0.1),
		base + Vector2(size * 0.22, size * 0.72),
		base + Vector2(-size * 0.22, size * 0.72),
		base + Vector2(-size * 0.38, -size * 0.1),
	])
	draw_colored_polygon(inner, color)
	draw_line(base + Vector2(-1.0, -size * 0.65),
			base + Vector2(-1.0, size * 0.35), Color(1.0, 1.0, 1.0, 0.65), 1.0)
