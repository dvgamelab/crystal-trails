class_name Vine
extends Area2D
## Liana: se agarra al tocarla en el aire, se trepa y se salta desde ella.
##
## Es el quinto elemento interactivo del Bosque y el unico que cambia como se controla
## al personaje, no solo por donde puede pasar. Por eso llego el ultimo y en su propio
## ticket: los demas se apoyan en el controlador y este lo sustituye durante un rato.
##
## SOLO SE AGARRA EN EL AIRE. Caminar rozando una liana y quedarse pegado seria un
## enganche accidental en mitad de una carrera; hay que llegar saltando o cayendo, que
## es cuando el jugador ya ha decidido usarla.
##
## Una celda `v` del mapa es un tramo de liana. La longitud se dibuja apilandolas, igual
## que las corrientes de aire: la forma vive en el ASCII y no en un numero aqui.

const ROPE: Color = Color("6b5a33")
const ROPE_LIGHT: Color = Color("9c8850")
const ROPE_DARK: Color = Color("3d3319")
const LEAF: Color = Color("4f7f34")
const LEAF_DARK: Color = Color("2f5220")

## Dibujo: una cuerda trenzada con hojas alternas. El trenzado se calcula con la
## posicion GLOBAL, no la local, para que dos tramos apilados continuen el mismo patron
## en vez de reiniciarlo cada 32 px y delatar la celda.
class VineVisual extends Node2D:
	var height: float = 32.0
	var seed_y: int = 0

	func _draw() -> void:
		for y: int in range(0, int(height)) :
			var wave: int = int(round(sin(float(seed_y + y) * 0.42) * 2.0))
			draw_rect(Rect2(float(wave) - 1.0, float(-y) - 1.0, 3.0, 1.0),
					Vine.ROPE_DARK)
			draw_rect(Rect2(float(wave), float(-y) - 1.0, 2.0, 1.0), Vine.ROPE)
			if (seed_y + y) % 6 == 0:
				draw_rect(Rect2(float(wave) - 1.0, float(-y) - 1.0, 1.0, 1.0),
						Vine.ROPE_LIGHT)
			# Hoja cada pocos pixeles, alternando lado.
			if (seed_y + y) % 11 == 0:
				var side: int = 1 if ((seed_y + y) % 22 == 0) else -1
				draw_rect(Rect2(float(wave + side * 3), float(-y) - 2.0, 3.0, 2.0),
						Vine.LEAF)
				draw_rect(Rect2(float(wave + side * 3), float(-y) - 1.0, 3.0, 1.0),
						Vine.LEAF_DARK)

var _visual: VineVisual

func _ready() -> void:
	add_to_group(&"vine")
	body_entered.connect(_on_body_entered)
	_visual = VineVisual.new()
	_visual.name = "Visual"
	var shape: CollisionShape2D = get_node_or_null("Shape") as CollisionShape2D
	var rectangle: RectangleShape2D = null
	if shape != null:
		rectangle = shape.shape as RectangleShape2D
	if rectangle != null:
		_visual.height = rectangle.size.y
	_visual.seed_y = int(global_position.y)
	add_child(_visual)

func _on_body_entered(body: Node2D) -> void:
	var player: Player = body as Player
	if player == null or not player.can_grab_vine():
		return
	# En el aire, no caminando: is_on_floor() distingue las dos situaciones sin
	# necesidad de leer la intencion del jugador.
	if player.is_on_floor():
		return
	player.grab_vine(self)
