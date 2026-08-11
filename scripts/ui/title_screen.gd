class_name TitleScreen
extends MenuScreen
## Pantalla de título: la puerta de entrada al juego.
##
## Hospeda como capas hijas la selección de nivel, las opciones, los récords y los
## créditos. Así hay solo DOS escenas de nivel superior en todo el juego —título y
## nivel— y navegar entre menús no recarga nada: se muestran y se ocultan.

## Entrada al modo desarrollador: toques seguidos sobre el logotipo de cristales.
## Es la convención retro de siempre, no ocupa una fila de menú y ningún jugador la
## encuentra por accidente. En escritorio está además en F8.
const DEV_TAPS_REQUIRED: int = 5
const DEV_TAP_WINDOW_MS: int = 2500

@export var crystal_texture: Texture2D
@export var level_select: LevelSelect
@export var options_menu: OptionsMenu
@export var records_screen: RecordsScreen
@export var credits_screen: CreditsScreen
@export var character_screen: CharacterScreen
@export var dev_screen: DevScreen
@export var story_screen: StoryScreen

## NADA de aquí se coloca con constantes calculadas sobre 320 px. Con `keep_height`
## la altura son siempre 180 px pero el ANCHO cambia con la pantalla: 320 en 16:9,
## 390 en 19,5:9, 400 en un móvil 20:9, 420 en 21:9. Nunca baja de 320, porque con
## escalado entero Godot no reduce por debajo del viewport base: un 4:3 sale con
## bandas arriba y abajo, no más estrecho.

## Iconos de las cinco filas del menú. Generados juntos por tools\gen_menu_icons.ps1
## con la misma receta: lo que hace que una fila de iconos se lea como un conjunto no
## es que cada uno sea bonito, sino que compartan grosor, paleta y dirección de luz.
const ICON_CONTINUE: String = "res://assets/ui/menu_continue.png"
const ICON_LEVELS: String = "res://assets/ui/menu_levels.png"
const ICON_OPTIONS: String = "res://assets/ui/menu_options.png"
const ICON_RECORDS: String = "res://assets/ui/menu_records.png"
const ICON_CREDITS: String = "res://assets/ui/menu_credits.png"
const BACKGROUND_PATH: String = "res://assets/backgrounds/title_menu_v18.png"

## Separación entre los 7 cristales del logotipo.
const LOGO_SPACING: float = 16.0
const LOGO_COUNT: int = 7

var _logo_rect: Rect2 = Rect2()
var _dev_taps: int = 0
var _dev_first_tap_ms: int = 0

## La marca (título, subtítulo y logotipo) se recoloca al cambiar el tamaño, así que
## hay que guardarla. Antes se posicionaba con constantes calculadas sobre 320 px de
## ancho y no se volvía a tocar.
var _brand_title: Label
var _brand_title2: Label
var _brand_shards: LogoShards
var _brand_subtitle: Label
var _background_art: TextureRect

## Tipografía del nombre del juego: grande y con contorno propio.
##
## Se DUPLICAN los ajustes en lugar de reutilizar los del tema porque `LabelSettings` es
## un recurso: escribirle el contorno al que devuelve `UiTheme` se lo pondría también a
## cualquier otra etiqueta que compartiese esa instancia.
func _brand_font(color: Color) -> LabelSettings:
	var settings: LabelSettings = UiTheme.label_settings(18, color).duplicate()
	settings.outline_size = 6
	settings.outline_color = Color(0.02, 0.05, 0.12, 0.95)
	settings.shadow_size = 2
	settings.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	settings.shadow_offset = Vector2(0.0, 2.0)
	return settings

## Parte `n` del nombre del juego. "Crystal Trails" se parte por el espacio para poder
## darle dos colores; si algún día el nombre no llevara espacio, la segunda queda vacía
## y se dibuja como una sola línea sin romperse.
func _brand_word(n: int) -> String:
	var parts: PackedStringArray = tr(&"GAME_TITLE").split(" ", false)
	if n < parts.size():
		return parts[n].to_upper()
	return ""

## Cristales del logotipo: esquirlas minerales que enmarcan el nombre SIN caja.
##
## Lo que había antes era una losa —un rectángulo opaco con borde y sombra— y ese era
## justo el problema del ticket: el nombre del juego parecía una etiqueta pegada encima
## de la ilustración en vez de formar parte de ella. Aquí no hay fondo: hay gemas que
## nacen detrás de las letras y sobresalen, más destellos que recorren sus caras.
##
## Se dibuja por código y no como PNG por una razón práctica: el logotipo se centra sobre
## el ANCHO REAL del viewport, que va de 320 a 420 px según el móvil, y las esquirlas
## tienen que repartirse a lo largo de un texto traducible cuyo ancho tampoco es fijo.
class LogoShards extends Control:
	const ICE_DARK: Color = Color("1b5f86")
	const ICE: Color = Color("58c6ef")
	const ICE_LIGHT: Color = Color("c8f4ff")
	const GOLD_DARK: Color = Color("9a6a1c")
	const GOLD: Color = Color("f0b849")
	const GOLD_LIGHT: Color = Color("ffe9a8")

	## Esquirlas: posición relativa al centro, media anchura, media altura y si es dorada.
	var shards: Array = []
	var glint: float = 0.0

	func _draw() -> void:
		for shard: Dictionary in shards:
			var at: Vector2 = shard["at"] as Vector2
			var half: Vector2 = shard["half"] as Vector2
			var golden: bool = bool(shard["gold"])
			var body: Color = GOLD if golden else ICE
			var dark: Color = GOLD_DARK if golden else ICE_DARK
			var light: Color = GOLD_LIGHT if golden else ICE_LIGHT
			# Rombo: cuatro vértices, sin contorno redondeado. Una gema tallada.
			var points := PackedVector2Array([
				at + Vector2(0.0, -half.y), at + Vector2(half.x, 0.0),
				at + Vector2(0.0, half.y), at + Vector2(-half.x, 0.0),
			])
			draw_colored_polygon(points, body)
			# Cara iluminada a la izquierda y canto oscuro a la derecha: la misma
			# dirección de luz que el resto del arte del juego.
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(0.0, -half.y), at + Vector2(0.0, 0.0),
				at + Vector2(-half.x, 0.0),
			]), light)
			draw_line(at + Vector2(half.x, 0.0), at + Vector2(0.0, half.y), dark, 1.0)

			# Destello que recorre la gema. Va desfasado por posición para que no
			# parpadeen todas a la vez, que se leería como un error de dibujo.
			var phase: float = fmod(glint + at.x * 0.02, 1.0)
			if phase < 0.18:
				draw_line(at + Vector2(-half.x * 0.5, -half.y * 0.5),
						at + Vector2(half.x * 0.5, half.y * 0.5), light, 1.0)

func _title_panel_style() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.018, 0.055, 0.15, 0.86)
	box.border_color = Color(0.28, 0.78, 0.98, 0.9)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.58)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 2.0)
	box.set_content_margin_all(2.0)
	return box

func _title_button_style(background: Color, border: Color,
		border_width: int = 1) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(3)
	box.set_content_margin_all(1.0)
	return box
var _logo_crystals: Array[Sprite2D] = []
var _backdrop: TitleBackdrop
var _brand_time: float = 0.0

## Si la intro que está abierta forma parte de empezar partida.
##
## Sin esta distinción, volver a ver la historia desde el menú **arrancaba un nivel**
## al terminarla: la conexión de `finished` se hacía una vez y se quedaba, así que
## reproducirla por gusto te metía en el juego. Y con la tecla de escape también.
var _story_starts_game: bool = false

func _ready() -> void:
	# El título se ve entero: no lleva velo ni panel a pantalla completa.
	dim_background = false
	# En espacio lógico de interfaz (320×180), que la capa escala ×2. El logo y el
	# separador de cristales ocupan la mitad superior; el menú, la inferior.
	#
	# 74..172 son 98 px de alto: a 13 px de fila más 2 de separación caben unas seis
	# filas, y con la etiqueta del título, cinco. De ahí que siete entradas obligasen a
	# desplazar. La solución no era agrandar el panel —lo intenté y se salió de la
	# pantalla— sino quedarse en cinco, que es justo lo que muestra la referencia.
	# 68..176 son 108 px. Con 74..172 (98 px) la quinta fila salía cortada en cuanto
	# "Salir" pasó al pie, porque el pie también come del alto disponible: cinco filas
	# de 15 px más el pie no caben en 98.
	panel_top = 69.0
	panel_bottom = 158.0
	panel_width = 156.0
	scroll_rows = false
	_resolve_screens()
	super()
	_apply_title_styles()
	# Opciones necesita saber a dónde saltar para Personalización e Historia. Se le
	# inyecta desde aquí y no se resuelve allí por nombre, porque Opciones también vive
	# dentro del nivel y allí esas dos pantallas no existen.
	if options_menu != null:
		options_menu.bind_extra_screens(character_screen, story_screen)

	visible = true
	AudioManager.play_music_context(AudioManager.MUSIC_MENU)
	# Al volver al título no hay partida en curso: el estado vuelve a MENU para
	# que la pausa y el HUD no crean que se está jugando.
	GameManager.set_state(GameManager.GameState.MENU)
	GameManager.modal_open = false
	refresh()
	if _first_button != null:
		_first_button.grab_focus()

## Resuelve las pantallas hermanas POR NOMBRE.
##
## BUG QUE ARREGLA, y llevaba ahí desde H7: escribir `level_select =
## NodePath("../LevelSelect")` en el .tscn NO funciona cuando la propiedad está
## tipada como un nodo (`@export var level_select: LevelSelect`). Godot intenta
## asignar un NodePath a una propiedad de tipo LevelSelect, **falla en silencio** y
## la deja en null.
##
## Consecuencia: los seis botones de submenú del título llamaban a `_open(null)`, que
## hace `return` en la primera línea, así que niveles, opciones, récords, créditos, el
## modo desarrollador y la historia **no hacían absolutamente nada** al pulsarlos.
##
## No lo cazó ninguna sonda porque todas abrían las pantallas llamando a `open()`
## directamente. Un test que se salta el botón no prueba el botón. Ahora la sonda los
## pulsa.
##
## Se resuelve por nombre y no por export porque el nombre es lo que de verdad
## garantiza la escena; el export se respeta si alguien lo asigna a mano en el editor.
func _resolve_screens() -> void:
	if level_select == null:
		level_select = _sibling(&"LevelSelect") as LevelSelect
	if options_menu == null:
		options_menu = _sibling(&"OptionsMenu") as OptionsMenu
	if records_screen == null:
		records_screen = _sibling(&"RecordsScreen") as RecordsScreen
	if credits_screen == null:
		credits_screen = _sibling(&"CreditsScreen") as CreditsScreen
	if character_screen == null:
		character_screen = _sibling(&"CharacterScreen") as CharacterScreen
	if dev_screen == null:
		dev_screen = _sibling(&"DevScreen") as DevScreen
	if story_screen == null:
		story_screen = _sibling(&"StoryScreen") as StoryScreen

func _sibling(name: StringName) -> Node:
	var parent: Node = get_parent()
	if parent == null:
		return null
	var node: Node = parent.get_node_or_null(NodePath(name))
	if node == null:
		push_warning("TitleScreen: falta la pantalla hermana '%s'" % name)
	return node

func _build_background() -> void:
	# La imagen se dibuja a resolución NATIVA del viewport. TitleScreen vive en
	# una CanvasLayer 2x; compensar aquí con 0,5 evita reducir primero el fondo a
	# 320x180 y volverlo a ampliar, que destruía el detalle de la ilustración.
	_background_art = TextureRect.new()
	_background_art.name = "HighResolutionBackground"
	_background_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_background_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(BACKGROUND_PATH):
		_background_art.texture = load(BACKGROUND_PATH) as Texture2D
	else:
		push_error("TitleScreen: falta el fondo %s" % BACKGROUND_PATH)
	add_child(_background_art)

	_backdrop = TitleBackdrop.new()
	_backdrop.configure(UiTheme.logical_view_size(get_viewport()))
	add_child(_backdrop)

	# Las esquirlas van ANTES que el texto para quedar detrás: los hijos de un
	# CanvasLayer se dibujan en orden de árbol. Antes aquí había una losa opaca.
	_brand_shards = LogoShards.new()
	_brand_shards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_brand_shards)

	# El título va en DOS etiquetas y dos colores, como en la referencia: CRYSTAL en
	# azul hielo —el color del sendero— y TRAILS en dorado. Una sola etiqueta blanca
	# no dice nada del juego; estas dos son sus dos ideas, el cristal y el recorrido.
	_brand_title = Label.new()
	# Contorno grueso, y ahora es obligatorio: sin la losa detrás, el nombre se apoya
	# directamente en la ilustración nocturna y sin borde se perdería sobre las zonas
	# claras. Es lo que sustituye al panel, no un adorno.
	_brand_title.label_settings = _brand_font(Color("9fd8f5"))
	_brand_title.text = _brand_word(0)
	_brand_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_brand_title)

	_brand_title2 = Label.new()
	_brand_title2.label_settings = _brand_font(Color("f0b849"))
	_brand_title2.text = _brand_word(1)
	_brand_title2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_brand_title2)

	_brand_subtitle = Label.new()
	_brand_subtitle.label_settings = UiTheme.label_settings(8, UiTheme.TEXT_ACCENT)
	# El antiguo subtítulo parecía texto provisional. Lo sustituye un divisor
	# mineral que refuerza la marca sin prometer contenido ni competir con ella.
	_brand_subtitle.text = "◆  ·  ◆  ·  ◆"
	_brand_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_brand_subtitle)

	# Los 7 cristales en orden cromático: es el logotipo y, de paso, la única
	# pista que el juego da sobre el secreto de §6.10.
	if crystal_texture != null:
		for i: int in LOGO_COUNT:
			var crystal: Sprite2D = Sprite2D.new()
			crystal.texture = crystal_texture
			crystal.hframes = LOGO_COUNT
			crystal.frame = i
			add_child(crystal)
			_logo_crystals.append(crystal)

	_layout_branding()
	get_viewport().size_changed.connect(_layout_branding)

func _apply_title_styles() -> void:
	if _root == null:
		return
	for node: Node in _descendants(_root):
		if node is PanelContainer:
			(node as PanelContainer).add_theme_stylebox_override(
					&"panel", _title_panel_style())
		elif node is Button:
			var button: Button = node as Button
			button.add_theme_stylebox_override(&"normal", _title_button_style(
					Color(0.035, 0.12, 0.28, 0.94),
					Color(0.20, 0.58, 0.82, 0.92)))
			button.add_theme_stylebox_override(&"hover", _title_button_style(
					Color(0.06, 0.25, 0.48, 0.98),
					Color(0.40, 0.92, 1.0), 2))
			button.add_theme_stylebox_override(&"focus", _title_button_style(
					Color(0.07, 0.30, 0.55, 0.98),
					Color(0.72, 0.98, 1.0), 2))
			button.add_theme_stylebox_override(&"pressed", _title_button_style(
					Color(0.16, 0.55, 0.68, 1.0),
					Color.WHITE, 2))
			button.add_theme_color_override(&"font_color", Color("f4fbff"))
			button.add_theme_color_override(&"font_hover_color", Color.WHITE)
			button.add_theme_color_override(&"font_focus_color", Color.WHITE)

func _descendants(node: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in node.get_children():
		found.append(child)
		found.append_array(_descendants(child))
	return found

func _process(delta: float) -> void:
	if not visible:
		return
	_brand_time += delta
	# El logotipo entero flota como una pieza: losa, las dos palabras y el subtítulo se
	# mueven juntos. Animando solo el texto, la losa se quedaba quieta detrás y el
	# título parecía despegarse de ella.
	var bob: float = roundf(sin(_brand_time * 1.6))
	if _brand_title != null:
		_brand_title.position.y = 8.0 + bob
		var shine: float = 0.88 + 0.12 * sin(_brand_time * 2.2)
		_brand_title.modulate = Color(0.82 + shine * 0.18, 0.94, 1.0)
	if _brand_title2 != null:
		_brand_title2.position.y = 24.0 + bob
	if _brand_shards != null:
		_brand_shards.position.y = bob
		_brand_shards.glint = fmod(_brand_time * 0.35, 1.0)
		_brand_shards.queue_redraw()
	if _brand_subtitle != null:
		_brand_subtitle.position.y = 42.0 + bob
	for i: int in _logo_crystals.size():
		_logo_crystals[i].position.y = 56.0 + roundf(sin(_brand_time * 2.4 + float(i) * 0.7))
		_logo_crystals[i].modulate.a = 0.78 + 0.22 * sin(
				_brand_time * 3.0 + float(i) * 0.8)

## Centra la marca sobre el ANCHO REAL del viewport, no sobre los 320 de diseño.
##
## Esto era un fallo de verdad y estaba en la primera pantalla que ve cualquiera: el
## título, el subtítulo y el logotipo se colocaban con constantes centradas sobre 320
## px (etiquetas de ancho fijo 320, cristales en x = 112 + i·16, zona de toque en
## x = 104). Con `keep_height`, un móvil 20:9 da 400 px de ancho lógico, así que toda
## la marca aparecía **40 px a la izquierda del centro**. Y como casi ningún móvil
## actual es 16:9, se veía torcida en casi todos.
##
## De paso arrastraba la zona de toque del logotipo, que es la entrada al modo
## desarrollador: había que pulsar donde el logotipo *no* estaba.
func _layout_branding() -> void:
	var width: float = UiTheme.logical_view_size(get_viewport()).x
	var center: float = width * 0.5
	if _background_art != null:
		_background_art.position = Vector2.ZERO
		_background_art.scale = Vector2.ONE / UiTheme.UI_SCALE
		_background_art.size = UiTheme.logical_view_size(get_viewport()) * UiTheme.UI_SCALE
	if _backdrop != null:
		_backdrop.configure(UiTheme.logical_view_size(get_viewport()))

	# Las esquirlas se reparten alrededor del nombre, no lo encierran. Las grandes
	# flanquean las dos palabras y las pequeñas asoman entre ellas; ninguna se pone
	# delante del texto, que es lo que hay que poder leer.
	if _brand_shards != null:
		_brand_shards.size = Vector2(width, 60.0)
		_brand_shards.position = Vector2.ZERO
		_brand_shards.shards = [
			{"at": Vector2(center - 62.0, 17.0), "half": Vector2(7.0, 12.0), "gold": false},
			{"at": Vector2(center + 62.0, 17.0), "half": Vector2(6.0, 10.0), "gold": false},
			{"at": Vector2(center - 52.0, 33.0), "half": Vector2(5.0, 8.0), "gold": true},
			{"at": Vector2(center + 54.0, 33.0), "half": Vector2(6.0, 9.0), "gold": true},
			{"at": Vector2(center - 74.0, 27.0), "half": Vector2(4.0, 6.0), "gold": false},
			{"at": Vector2(center + 76.0, 25.0), "half": Vector2(4.0, 7.0), "gold": true},
		]
		_brand_shards.queue_redraw()
	if _brand_title != null:
		_brand_title.size = Vector2(width, 18.0)
		_brand_title.position = Vector2(0.0, 8.0)
	if _brand_title2 != null:
		_brand_title2.size = Vector2(width, 18.0)
		_brand_title2.position = Vector2(0.0, 24.0)
	if _brand_subtitle != null:
		_brand_subtitle.size = Vector2(width, 12.0)
		_brand_subtitle.position = Vector2(0.0, 42.0)

	if _logo_crystals.is_empty():
		return

	# Los sprites están centrados en su posición, así que el primero va a media
	# separación del borde izquierdo del conjunto.
	var span: float = float(LOGO_COUNT - 1) * LOGO_SPACING
	var first_x: float = center - span * 0.5
	for i: int in _logo_crystals.size():
		_logo_crystals[i].position = Vector2(first_x + float(i) * LOGO_SPACING, 56.0)

	# Zona de toque del logotipo, generosa: hay que poder acertar cinco veces con el
	# pulgar sin apuntar.
	# La zona de toque cubre el logotipo NUEVO, esquirlas incluidas. Es la entrada al
	# modo desarrollador y ya se descuadró una vez: si el logotipo cambia de forma y
	# esto no, hay que pulsar donde el logotipo no está.
	_logo_rect = Rect2(center - 88.0, 2.0, 176.0, 64.0)

func _build_content() -> void:
	var records: Dictionary = SaveSystem.get_data()["records"] as Dictionary
	var started: bool = not records.is_empty()

	# CINCO ENTRADAS, y caben sin scroll. Es la estructura de la referencia que fijó el
	# autor, y resuelve el problema real: había siete filas más el logo en un panel
	# donde caben cinco, así que la última salía cortada y había que desplazar.
	#
	# Personalización e Historia BAJAN a Opciones. No desaparecen: la primera es
	# «cómo se ve tu partida» y la segunda solo se ve una vez, así que ninguna de las
	# dos compite con jugar. Lo que no cabía era tenerlo todo en el primer nivel.
	#
	# Cada fila lleva icono. Con siete filas de texto sin más, el ojo tiene que leerlas
	# todas para encontrar la que busca; con icono se localizan de un vistazo, que es
	# justo lo que se pierde en una pantalla de móvil.
	if started:
		add_action(&"UI_CONTINUE", GameManager.continue_game, true, ICON_CONTINUE)
		add_action(&"UI_LEVEL_SELECT", func() -> void: _open(level_select),
				true, ICON_LEVELS)
	else:
		add_action(&"UI_PLAY", _start_new_game, true, ICON_CONTINUE)
		add_action(&"UI_LEVEL_SELECT", func() -> void: _open(level_select),
				true, ICON_LEVELS)

	add_action(&"UI_OPTIONS", func() -> void: _open(options_menu), true, ICON_OPTIONS)
	add_action(&"UI_RECORDS", func() -> void: _open(records_screen), true, ICON_RECORDS)
	add_action(&"UI_CREDITS", func() -> void: _open(credits_screen), true, ICON_CREDITS)

	# En móvil no se pone un botón de salir: en Android se sale con el gesto del
	# sistema, y una app que se cierra sola desde un menú es motivo de rechazo en
	# la revisión de la tienda.
	# No se añade "Salir": móvil usa el gesto del sistema y escritorio tiene el
	# control de la ventana. La portada mantiene exactamente cinco acciones.

func _story_seen() -> bool:
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	return bool(progress.get("story_seen", false))

## Partida nueva: primero la intro (CT08), y al terminarla o saltarla se entra al
## nivel 1. Si ya se vio antes, se entra directo: la intro se cuenta una vez.
func _start_new_game() -> void:
	if story_screen == null or _story_seen():
		GameManager.continue_game()
		return
	_story_starts_game = true
	if not story_screen.finished.is_connected(_on_story_finished):
		story_screen.finished.connect(_on_story_finished)
	_open(story_screen)

## Solo arranca partida si la intro venía de "Jugar". Si se estaba viendo desde el
## menú, terminarla devuelve al título y nada más.
func _on_story_finished() -> void:
	if not _story_starts_game:
		return
	_story_starts_game = false
	GameManager.continue_game()

## El título se oculta mientras hay un submenú abierto, para que no se vean dos
## paneles superpuestos en 320x180.
func _open(screen: MenuScreen) -> void:
	if screen == null:
		return
	visible = false
	if not screen.closed.is_connected(_on_screen_closed):
		screen.closed.connect(_on_screen_closed)
	screen.open()

func _on_screen_closed() -> void:
	visible = true
	GameManager.modal_open = false
	# Se reconstruye: puede haber cambiado el idioma o haberse desbloqueado algo.
	clear_rows()
	_build_content()
	_apply_title_styles()
	refresh()
	if _first_button != null:
		_first_button.grab_focus()

## El título no se cierra con Escape: no hay nada detrás.
##
## Lo único que escucha es la entrada al modo desarrollador.
func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).keycode == KEY_F8:
		_open_dev()
		return

	var point: Vector2 = Vector2.INF
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		point = (event as InputEventScreenTouch).position / UiTheme.UI_SCALE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		point = (event as InputEventMouseButton).position / UiTheme.UI_SCALE
	if point == Vector2.INF or not _logo_rect.has_point(point):
		return

	# Ventana de tiempo: cinco toques SEGUIDOS. Sin ella, cinco toques repartidos a lo
	# largo de una sesión abrirían el modo sin que nadie lo pretendiera.
	var now: int = Time.get_ticks_msec()
	if _dev_taps == 0 or now - _dev_first_tap_ms > DEV_TAP_WINDOW_MS:
		_dev_taps = 0
		_dev_first_tap_ms = now
	_dev_taps += 1
	if _dev_taps < DEV_TAPS_REQUIRED:
		return
	_dev_taps = 0
	_open_dev()

func _open_dev() -> void:
	if dev_screen == null:
		return
	AudioManager.play_sfx(&"secret_step")
	_open(dev_screen)
