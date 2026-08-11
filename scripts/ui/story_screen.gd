class_name StoryScreen
extends MenuScreen
## Intro: qué le ha pasado a Timy y por qué está subiendo por el bosque (CT08).
##
## Se muestra UNA vez, al empezar partida nueva, y luego queda como fila del título
## para quien la quiera volver a ver. Que se pueda saltar desde la primera página no
## es negociable: nadie debería tener que leer cuatro pantallas para reintentar un
## nivel, y una intro obligatoria es la forma más rápida de que alguien desinstale.
##
## La ilustración es una sola imagen fija de 320x116 generada por script, igual que
## el resto del arte del juego: cero assets de terceros (§2). La historia también es
## original y se apoya en cosas que YA existen en el juego —los siete cristales de
## §6.10, la marea de §6.6 y la tortuga del nivel 9— para que la intro explique la
## mecánica en lugar de ser un adorno pegado por delante.

signal finished

const IMAGE_PATH: String = "res://assets/ui/story_scene.png"
const STORY_PANEL_WIDTH: float = 300.0
## Alto reservado a la ilustración. Coincide con `panel_top`: la viñeta ocupa todo lo
## que hay por encima del panel y ni un píxel más.
const ART_HEIGHT: float = 96.0
## Claves de las páginas, en orden. Añadir una página es añadir una clave aquí y su
## fila al CSV; no hay nada más que tocar.
const PAGES: Array[StringName] = [
	&"STORY_1", &"STORY_2", &"STORY_3", &"STORY_4",
]
## Si se eligió Nia, la misma historia intercambia quién fue capturado. La
## elección deja de ser una capa cosmética que contradice la introducción.
const PAGES_NIA: Array[StringName] = [
	&"STORY_1", &"STORY_2", &"STORY_NIA_3", &"STORY_NIA_4",
]

var _page: int = 0
var _text: Label
var _counter: Label
var _art_frame: Control
var _art: TextureRect
var _backdrop: ColorRect
## Ilustración del capítulo en curso. Vacía = la de la introducción.
var _chapter_image: String = ""

## Capítulo distinto de la introducción: el epílogo de un mundo, por ejemplo.
##
## Se reutiliza esta pantalla en lugar de escribir otra porque lo único que cambia es la
## LISTA DE PÁGINAS. Paginar, saltar, la tecla de cancelar y la maquetación en cinco
## relaciones de aspecto ya funcionan y están verificados aquí; duplicarlos para mostrar
## tres párrafos habría sido duplicar también sus fallos futuros.
var _chapter: Array[StringName] = []
var _chapter_nia: Array[StringName] = []

func _ready() -> void:
	# El panel ocupa la mitad inferior: la imagen se ve entera encima.
	dim_background = false
	panel_top = 96.0
	panel_bottom = 178.0
	super()

func _build_frame() -> void:
	super()
	for child: Node in _root.get_children():
		if child is PanelContainer:
			(child as PanelContainer).offset_left = -round(STORY_PANEL_WIDTH * 0.5)
			(child as PanelContainer).offset_right = round(STORY_PANEL_WIDTH * 0.5)

## Fondo: cielo oscuro a pantalla completa más la ilustración arriba, centrada.
##
## Se centra con anclas y no con una posición fija por lo mismo que el marco de los
## menús (CT07): con `keep_height` el ancho de la vista depende del móvil, y una x
## fija dejaría la imagen descuadrada en cualquier pantalla que no fuese 16:9.
func _build_background() -> void:
	_backdrop = ColorRect.new()
	_backdrop.position = Vector2.ZERO
	_backdrop.color = Color(0.05, 0.04, 0.14)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	# La viñeta vive dentro de un marco RECORTADO. Es lo que impide que la ilustración
	# se meta por debajo del panel de texto: antes se colocaba con `offset_bottom` igual
	# al alto de la textura (116 px) mientras el panel empieza en 96, así que los
	# últimos 20 px de dibujo quedaban tapados a medias y el borde del panel cortaba la
	# escena por la mitad de un objeto.
	_art_frame = Control.new()
	_art_frame.clip_contents = true
	_art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art_frame)

	_art = TextureRect.new()
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_frame.add_child(_art)

	_apply_image()
	_layout_art()
	# La primera versión no se reenganchaba al cambio de tamaño, así que girar el móvil
	# o abrirla en una pantalla distinta de 16:9 dejaba la viñeta descolocada.
	get_viewport().size_changed.connect(_layout_art)


func _apply_image() -> void:
	if _art == null:
		return
	var path: String = _chapter_image if not _chapter_image.is_empty() else IMAGE_PATH
	if not ResourceLoader.exists(path):
		# Con la del capítulo ausente se vuelve a la de la introducción antes que
		# dejar el hueco negro: una viñeta genérica se lee peor que la correcta, pero
		# muchísimo mejor que nada.
		if path != IMAGE_PATH and ResourceLoader.exists(IMAGE_PATH):
			push_warning("StoryScreen: falta %s, se usa la ilustración base" % path)
			path = IMAGE_PATH
		else:
			push_warning("StoryScreen: falta %s" % path)
			_art.texture = null
			return
	_art.texture = load(path) as Texture2D
	_layout_art()


## Coloca la ilustración A TAMAÑO NATIVO, centrada y apoyada en el borde del panel.
##
## NI SE ESCALA NI SE ESTIRA, y es una decisión, no un descuido. Con `keep_height` el
## ancho lógico va de 320 px (16:9) a 420 (21:9), así que cualquier ajuste automático
## obliga a elegir entre tres males: estirar —deforma—, encajar por dentro —barras
## negras a los lados— o recortar por fuera con escala no entera, que en pixel art
## produce filas de píxeles de distinto grosor y se ve como un dibujo sucio.
##
## Las viñetas se dibujan a 420 px de ancho con lo importante en los 320 centrales.
## En un móvil estrecho lo que sobra se sale por los lados sin cortar nada que
## importe; en uno ancho se ve entero. Cero escalado y cero barras.
##
## Y se apoya ABAJO, no arriba: si la ilustración es más baja que el hueco, lo que
## tiene que quedar pegado al texto es el suelo de la escena, no el cielo.
func _layout_art() -> void:
	var view: Vector2 = UiTheme.logical_view_size(get_viewport())
	if _backdrop != null:
		_backdrop.size = view
	if _art_frame == null or _art == null:
		return
	_art_frame.position = Vector2.ZERO
	_art_frame.size = Vector2(view.x, ART_HEIGHT)
	if _art.texture == null:
		return
	var texture_size: Vector2 = _art.texture.get_size()
	_art.size = texture_size
	_art.position = Vector2(
			roundf((view.x - texture_size.x) * 0.5),
			roundf(ART_HEIGHT - texture_size.y))

func _build_content() -> void:
	_text = add_text("", UiTheme.TEXT)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_counter = add_text("", UiTheme.TEXT_DIM)

	# Los botones van al pie FIJO: el texto de una página puede ser largo y con scroll
	# "Continuar" se quedaría fuera de la parte visible. Y no poder avanzar la intro es
	# no poder empezar a jugar.
	var row: HBoxContainer = add_footer_row()

	var next: Button = Button.new()
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next.custom_minimum_size = Vector2(0.0, UiTheme.ROW_HEIGHT)
	next.text = tr(&"UI_CONTINUE")
	next.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_accept")
		_advance())
	row.add_child(next)
	_first_button = next

	var skip: Button = Button.new()
	skip.custom_minimum_size = Vector2(76.0, UiTheme.ROW_HEIGHT)
	skip.text = tr(&"STORY_SKIP")
	skip.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_back")
		_finish())
	row.add_child(skip)

	# En la última página el botón dice a dónde lleva. "Jugar" solo es cierto en la
	# introducción; al cerrar el epílogo de un mundo lo que viene es el mundo siguiente.
	_refreshers.append(func() -> void:
		if _page < _pages().size() - 1:
			next.text = tr(&"UI_CONTINUE")
		else:
			next.text = tr(&"UI_CONTINUE_NEXT") if is_playing_chapter() else tr(&"UI_PLAY"))

func open() -> void:
	_page = 0
	_show_page()
	super()

func _show_page() -> void:
	var pages: Array[StringName] = _pages()
	if _text != null:
		_text.text = tr(pages[_page])
	if _counter != null:
		_counter.text = "%d / %d" % [_page + 1, pages.size()]
	refresh()

func _advance() -> void:
	if _page < _pages().size() - 1:
		_page += 1
		_show_page()
		return
	_finish()

## Reproduce un capítulo suelto. `pages_nia` permite que la misma escena cambie quién
## rescata a quién, igual que hace la introducción.
## `image` es la viñeta del capítulo. Sin ella se usaba SIEMPRE la de la introducción,
## así que el epílogo del hielo y el del volcán enseñaban el bosque nocturno del
## prólogo: la pantalla decía «has liberado al guardián de las cumbres» sobre un dibujo
## de árboles. Era el fallo más visible de los tres que tenía esta pantalla.
func play_chapter(pages: Array[StringName], pages_nia: Array[StringName] = [],
		image: String = "") -> void:
	_chapter = pages
	_chapter_nia = pages_nia if not pages_nia.is_empty() else pages
	_chapter_image = image
	_apply_image()
	open()

func is_playing_chapter() -> bool:
	return not _chapter.is_empty()

func _pages() -> Array[StringName]:
	var playing_nia: bool = AppearanceCatalog.selected_character() \
			== AppearanceCatalog.CHARACTER_NIA
	if is_playing_chapter():
		return _chapter_nia if playing_nia else _chapter
	return PAGES_NIA if playing_nia else PAGES

## Se marca como vista y se avisa. Quien decide qué pasa después es el título, no
## esta pantalla: aquí no se sabe si se venía de empezar partida o de volver a verla.
func _finish() -> void:
	# `story_seen` solo lo marca la INTRODUCCIÓN. Marcarlo desde un epílogo haría que
	# empezar una partida nueva después de terminar un mundo se saltase la intro entera.
	if not is_playing_chapter():
		var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
		progress["story_seen"] = true
		SaveSystem.save_game()
	_chapter = []
	_chapter_nia = []
	_chapter_image = ""
	_apply_image()
	close()
	finished.emit()

## Saltar con la tecla de cancelar equivale a saltar la intro, no a volver atrás:
## detrás no hay ninguna pantalla a la que volver.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		_finish()
		get_viewport().set_input_as_handled()
