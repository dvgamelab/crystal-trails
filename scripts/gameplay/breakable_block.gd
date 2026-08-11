class_name BreakableBlock
extends StaticBody2D
## Bloque de raíces que el derrumbe de un sendero rompe, dejando ver lo que tapaba.
##
## Es el segundo elemento interactivo del Bosque, y está elegido para que EMPUJE HACIA LA
## MECÁNICA CENTRAL en lugar de competir con ella: no se rompe pisándolo ni golpeándolo,
## solo dejándole caer encima un sendero derrumbado (§6.3). Es la misma técnica que premia
## al jefe, aplicada a abrir rutas — así el juego enseña la mecánica con el escenario y no
## con un cartel.
##
## POR QUÉ NO VA EN LA CAPA DE LOS ENEMIGOS, que sería lo cómodo: la hurtbox del jugador
## vigila esa capa, así que un bloque ahí lo MATARÍA al tocarlo. Vive en una capa propia
## (64) que solo mira el área de daño del sendero.

## Capa de física de lo destructible. Ni el jugador ni los enemigos la consultan.
const DESTRUCTIBLE_LAYER: int = 64

const BARK: Color = Color("6b4626")
const BARK_LIGHT: Color = Color("9a6a3a")
const BARK_DARK: Color = Color("3d2716")
const MOSS: Color = Color("5f8f3c")
const OUTLINE: Color = Color("241609")

var broken: bool = false

@onready var _shape: CollisionShape2D = $Shape
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/Shape

class BlockVisual extends Node2D:
	var half: float = 16.0

	## Ruido estable a partir de una coordenada. Sin esto habria que elegir entre un
	## dibujo perfectamente regular —el rectangulo de antes— o uno que cambia cada
	## frame.
	func _noise(a: int, b: int) -> float:
		var n: int = absi(a * 73856093 + b * 19349663)
		return float(n % 1000) / 1000.0

	## Haz de raices con la silueta comida por los cantos.
	##
	## La version anterior era un rectangulo con vetas rectas, y en pantalla saltaba a
	## la vista: todo lo que lo rodea son macroformas con volumen, musgo y grano, y
	## esto era un bloque plano de otro juego. Aqui la silueta se estrecha de forma
	## irregular columna a columna y lleva el mismo remate de musgo que las cornisas.
	##
	## PERO SIGUE TENIENDO QUE LEERSE COMO ROMPIBLE. Si se integra del todo, deja de
	## distinguirse del terreno y el jugador no sabe que puede abrirlo. Por eso
	## conserva las GRIETAS marcadas y un contorno mas cerrado que el del escenario:
	## cuando continuidad y lectura del nivel se pelean, gana la lectura.
	func _draw() -> void:
		var s: float = half
		var top: float = -s * 2.0

		for column: int in int(s * 2.0):
			var x: float = -s + float(column)
			# Cantos comidos: las columnas de los extremos arrancan mas abajo.
			var edge: float = minf(float(column), s * 2.0 - 1.0 - float(column))
			var bite: float = 0.0
			if edge < 4.0:
				bite = (4.0 - edge) * 0.9 + _noise(column, 11) * 1.6
			var column_top: float = top + bite
			var column_bottom: float = -bite * 0.5

			draw_rect(Rect2(x, column_top, 1.0, column_bottom - column_top),
					BreakableBlock.BARK)
			# Luz arriba-izquierda y canto oscuro abajo-derecha, como el resto del arte.
			if column < 3:
				draw_rect(Rect2(x, column_top, 1.0, column_bottom - column_top),
						BreakableBlock.BARK_LIGHT)
			elif column > int(s * 2.0) - 4:
				draw_rect(Rect2(x, column_top, 1.0, column_bottom - column_top),
						BreakableBlock.BARK_DARK)

			# Vetas verticales de raiz, no franjas horizontales de ladrillo.
			if (column + int(_noise(column, 3) * 3.0)) % 5 == 0:
				draw_rect(Rect2(x, column_top + 2.0, 1.0,
						column_bottom - column_top - 3.0), BreakableBlock.BARK_DARK)
			if (column + 2) % 7 == 0:
				draw_rect(Rect2(x, column_top + 3.0, 1.0, 4.0),
						BreakableBlock.BARK_LIGHT)

			# Musgo en el canto superior, de grosor variable.
			var lip: float = 2.0 + _noise(column, 29) * 2.0
			draw_rect(Rect2(x, column_top, 1.0, lip), BreakableBlock.MOSS)
			draw_rect(Rect2(x, column_top, 1.0, 1.0), BreakableBlock.OUTLINE)

		# GRIETAS: la senal de que esto se rompe. Dos diagonales quebradas.
		for step: int in 9:
			var cx: float = -s + 6.0 + float(step) * 2.0
			var cy: float = top + 9.0 + float(step) * 1.6 + _noise(step, 41) * 2.0
			draw_rect(Rect2(cx, cy, 1.0, 2.0), BreakableBlock.OUTLINE)
			draw_rect(Rect2(cx + 1.0, cy, 1.0, 1.0), BreakableBlock.BARK_LIGHT)
		for step: int in 6:
			var cx2: float = s - 4.0 - float(step) * 2.0
			var cy2: float = top + 18.0 + float(step) * 1.4
			draw_rect(Rect2(cx2, cy2, 1.0, 2.0), BreakableBlock.OUTLINE)

func _ready() -> void:
	add_to_group(&"breakable_block")
	collision_layer = 1
	collision_mask = 0
	_hitbox.collision_layer = DESTRUCTIBLE_LAYER
	_hitbox.collision_mask = 0
	var visual := BlockVisual.new()
	visual.name = "Visual"
	add_child(visual)

## Contrato con TrailSystem, el mismo que usan los enemigos. `award` se ignora: un bloque
## no da puntos, da paso.
func kill(_award: bool = true) -> void:
	if broken:
		return
	broken = true
	_shape.set_deferred(&"disabled", true)
	_hitbox_shape.set_deferred(&"disabled", true)
	_hitbox.set_deferred(&"monitorable", false)
	var visual: Node2D = get_node_or_null("Visual") as Node2D
	if visual != null:
		visual.visible = false
	AudioManager.play_sfx(&"trail_collapse", 0.8, 1.0)
	GameManager.haptic(16, 0.35)
	# El mismo polvo que un derrumbe: lo que acaba de pasar ES un derrumbe.
	EventBus.trail_collapsed.emit(global_position, 3)
