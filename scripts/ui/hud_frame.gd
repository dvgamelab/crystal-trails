class_name HudFrame
extends Control
## Marco del HUD: una placa de roca con el canto tallado en cristal.
##
## Sustituye al `Panel` azul translúcido genérico. El problema de aquel no era que
## estuviese mal hecho, sino que era el MISMO estilo que los menús: un rectángulo de
## interfaz apoyado sobre el juego. Un HUD que se lee como una ventana del sistema
## operativo no pertenece al mundo, y este está en pantalla durante toda la partida.
##
## Se dibuja por código y no con un `StyleBoxFlat` porque lo que lo hace mineral es
## justo lo que un StyleBox no sabe hacer: las esquinas CORTADAS en chaflán, como una
## gema tallada, en lugar de redondeadas o en ángulo recto. Y no con una textura porque
## el marco cambia de tamaño según la fila que toque mostrar; un bitmap habría que
## estirarlo o cortarlo en nueve trozos para nada.

## Píxeles que se comen las esquinas. 3 es suficiente para que la silueta deje de ser un
## rectángulo y poco para que el marco siga conteniendo texto sin recortarlo.
const CHAMFER: float = 3.0

const BODY: Color = Color(0.043, 0.078, 0.157, 0.84)
const OUTLINE: Color = Color(0.016, 0.027, 0.063, 0.94)
## Luz arriba-izquierda y sombra abajo-derecha: la misma dirección que el resto del arte.
const BEVEL_LIGHT: Color = Color(0.44, 0.83, 0.98, 0.55)
const BEVEL_DARK: Color = Color(0.05, 0.16, 0.32, 0.75)
## Vetas de cristal en dos esquinas. Dos y no cuatro: en las cuatro se lee como un marco
## de diploma, y la idea es que parezca mineral asomando, no una orla.
const VEIN: Color = Color(0.60, 0.93, 1.0, 0.9)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= CHAMFER * 2.0 or h <= CHAMFER * 2.0:
		return

	# Cuerpo octogonal: rectángulo con las cuatro esquinas cortadas.
	var body: PackedVector2Array = PackedVector2Array([
		Vector2(CHAMFER, 0.0), Vector2(w - CHAMFER, 0.0),
		Vector2(w, CHAMFER), Vector2(w, h - CHAMFER),
		Vector2(w - CHAMFER, h), Vector2(CHAMFER, h),
		Vector2(0.0, h - CHAMFER), Vector2(0.0, CHAMFER),
	])
	draw_colored_polygon(body, BODY)
	# Contorno cerrado sobre el mismo perfil.
	var outline: PackedVector2Array = body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, OUTLINE, 1.0)

	# Biseles interiores: dan el grosor de la placa sin dibujar un segundo marco.
	draw_line(Vector2(CHAMFER, 1.0), Vector2(w - CHAMFER, 1.0), BEVEL_LIGHT, 1.0)
	draw_line(Vector2(1.0, CHAMFER), Vector2(1.0, h - CHAMFER), BEVEL_LIGHT, 1.0)
	draw_line(Vector2(CHAMFER, h - 1.0), Vector2(w - CHAMFER, h - 1.0), BEVEL_DARK, 1.0)
	draw_line(Vector2(w - 1.0, CHAMFER), Vector2(w - 1.0, h - CHAMFER), BEVEL_DARK, 1.0)

	# Veta de cristal en las esquinas cortadas de arriba-izquierda y abajo-derecha.
	draw_line(Vector2(0.0, CHAMFER), Vector2(CHAMFER, 0.0), VEIN, 1.0)
	draw_line(Vector2(w - CHAMFER, h), Vector2(w, h - CHAMFER), VEIN, 1.0)
