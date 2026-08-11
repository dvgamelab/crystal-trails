class_name StudioSplash
extends Control
## Presentación del estudio antes del juego.
##
## LA IMAGEN NO SE TOCA. Es un asset que entrega el desarrollador y aquí solo se
## coloca: ni se redibuja, ni se recolorea, ni se recorta, ni se le añade nada encima.
## Por eso no hay una sola línea de `_draw()` en este archivo, y por eso se escala
## SIEMPRE con la proporción bloqueada. Es el único arte del juego que no se genera por
## script, y la diferencia es deliberada.
##
## Se muestra a `KEEP_ASPECT_CENTERED` dentro de un margen: la imagen entra entera,
## centrada, sin deformarse y sin llegar a los bordes en ninguna resolución.
##
## NO TOCA NADA DE LA PANTALLA DE TÍTULO. Es una escena aparte que se descarga antes de
## cargarla, así que la secuencia de cinco toques sobre el logotipo de Crystal Trails
## que abre el modo desarrollador sigue viviendo donde vivía y sin un intermediario
## nuevo. El toque que salta esta pantalla se consume aquí y no llega a la siguiente:
## sin eso, saltar el splash con el dedo contaría como el primer toque del código
## secreto, y quien tocase cinco veces seguidas por impaciencia acabaría en el modo de
## desarrollador sin saber cómo.

## SE CONSERVA EL ARCHIVO TAL CUAL LO ENTREGÓ EL DESARROLLADOR, extensión incluida.
## Convertirlo a PNG habría sido inofensivo —el JPEG ya perdió lo que tenía que
## perder— pero tocar un asset que el encargo dice explícitamente que no se toque es
## exactamente la clase de licencia que uno se toma sin avisar. El hash del archivo del
## proyecto es idéntico al del original.
const LOGO_PATH: String = "res://assets/ui/dv_game_lab_logo.jpg"
const TITLE_SCENE_PATH: String = "res://scenes/ui/title_screen.tscn"

## Tiempos. Suman 2,3 s: muy por debajo del tope de 5 que pide el encargo, porque una
## presentación de estudio se ve una vez con interés y el resto de las veces estorba.
const FADE_IN: float = 0.55
const HOLD: float = 1.20
const FADE_OUT: float = 0.55
## Antes de esto no se puede saltar. Sin la guarda, un toque que venga del arranque
## —o el jugador con el dedo ya apoyado— se comería la presentación entera antes de
## que llegase a verse un fotograma.
const SKIP_GUARD: float = 0.35

## Cuánto del alto de la pantalla ocupa como máximo el logotipo. El resto es aire: una
## imagen a sangre en una pantalla de arranque se lee como un error de escalado.
const MAX_HEIGHT_RATIO: float = 0.62
const MAX_WIDTH_RATIO: float = 0.78

var _logo: TextureRect
var _elapsed: float = 0.0
var _leaving: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# EL COLOR SALE DEL PROPIO LOGOTIPO: #0D0920, muestreado en sus cuatro esquinas.
	#
	# La imagen entregada no es transparente, trae su fondo. Con el color de arranque
	# del juego (#0D0B14) detrás, la diferencia era pequeña pero suficiente para que el
	# logotipo se viera como un RECTÁNGULO más claro pegado en mitad de la pantalla, con
	# su borde marcado. Se vio en la captura a 20:9.
	#
	# Igualar el fondo no es tocar el logotipo —la imagen sigue siendo byte por byte la
	# entregada—: es elegir el color del papel para que no se note dónde acaba el papel.
	backdrop.color = Color(0x0d / 255.0, 0x09 / 255.0, 0x20 / 255.0)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	_logo = TextureRect.new()
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# LINEAR y no NEAREST: el logotipo no es arte del juego a resolución nativa, es una
	# imagen grande que casi siempre se verá reducida, y con nearest una reducción no
	# entera le come filas de píxeles enteras y le rompe los bordes de las letras.
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.modulate.a = 0.0
	add_child(_logo)

	if ResourceLoader.exists(LOGO_PATH):
		_logo.texture = load(LOGO_PATH) as Texture2D
	else:
		# SIN LOGOTIPO SE PASA DE LARGO, no se muestra un hueco negro ni se para el
		# arranque. Que falte un asset de presentación no puede impedir jugar.
		push_warning("StudioSplash: falta %s; se salta la presentación" % LOGO_PATH)
		_go_to_title.call_deferred()
		return

	_layout()
	get_viewport().size_changed.connect(_layout)


func _layout() -> void:
	if _logo == null or _logo.texture == null:
		return
	var view: Vector2 = Vector2(get_viewport_rect().size)
	var box: Vector2 = Vector2(view.x * MAX_WIDTH_RATIO, view.y * MAX_HEIGHT_RATIO)
	_logo.size = box
	_logo.position = ((view - box) * 0.5).round()


func _process(delta: float) -> void:
	if _leaving or _logo == null or _logo.texture == null:
		return
	_elapsed += delta
	if _elapsed < FADE_IN:
		_logo.modulate.a = _elapsed / FADE_IN
		return
	if _elapsed < FADE_IN + HOLD:
		_logo.modulate.a = 1.0
		return
	var out: float = _elapsed - FADE_IN - HOLD
	if out < FADE_OUT:
		_logo.modulate.a = 1.0 - out / FADE_OUT
		return
	_logo.modulate.a = 0.0
	_go_to_title()


func _input(event: InputEvent) -> void:
	if _leaving or _elapsed < SKIP_GUARD:
		return
	var pressed: bool = (event is InputEventScreenTouch \
					and (event as InputEventScreenTouch).pressed) \
			or (event is InputEventMouseButton \
					and (event as InputEventMouseButton).pressed) \
			or (event is InputEventKey and (event as InputEventKey).pressed) \
			or (event is InputEventJoypadButton \
					and (event as InputEventJoypadButton).pressed)
	if not pressed:
		return
	# Se consume SIEMPRE, aunque el salto no llegue a ocurrir: es lo que impide que
	# este toque se cuele en la pantalla de título y cuente para el modo desarrollador.
	get_viewport().set_input_as_handled()
	_go_to_title()


func _go_to_title() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)
