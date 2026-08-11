class_name MenuScreen
extends CanvasLayer
## Base de todas las pantallas de menú: título, opciones, pausa, récords,
## créditos y selección de nivel.
##
## Existe para que las siete pantallas no sean siete implementaciones distintas.
## Cada una solo declara sus filas; el marco, el tema, el sonido, la navegación
## con mando y el botón de volver los pone esta clase.
##
## Navegación: se apoya en el foco nativo de Godot. Los botones en un
## VBoxContainer resuelven solos sus vecinos, así que arriba/abajo y el stick
## funcionan sin escribir ni una línea de gestión de foco (§5.4).

signal closed

## Ancho del panel. A 320x180 no da para más sin comerse la pantalla entera.
const PANEL_WIDTH: float = 232.0

## Iconos de la tarjeta de nivel. La hoja de medallas lleva 3 fotogramas en el mismo orden
## que LevelConfig.Medal, así que el índice de la medalla ES el fotograma.
const MEDAL_PATH: String = "res://assets/ui/medal.png"
const LOCK_PATH: String = "res://assets/ui/lock.png"

## Hueco reservado a la derecha para que la barra de desplazamiento no tape el contenido.
const SCROLLBAR_GUTTER: int = 8

## Geometría del panel, en el espacio LÓGICO de interfaz de 320×180.
##
## Ojo: NO son coordenadas del viewport. Toda la capa de menús se dibuja con
## `transform` escalado por `UiTheme.UI_SCALE` (=2), así que estos números ya cubren
## los 360 px del viewport y doblarlos empuja el panel fuera de la pantalla. Lo
## comprobé por las malas: el menú desapareció de la captura y los botones seguían ahí,
## navegables, simplemente dibujados más abajo del borde inferior.
@export var panel_top: float = 12.0
@export var panel_bottom: float = 168.0
@export var panel_width: float = PANEL_WIDTH
## Si es true, se dibuja un velo sobre lo que haya detrás (pausa, opciones).
@export var dim_background: bool = true
## Las filas van dentro de un ScrollContainer y el pie queda FUERA.
##
## Activado por defecto en TODAS las pantallas, y no solo en la de desarrollador como
## al principio. El motivo es aritmética simple: el panel deja 156 px útiles y cada
## fila ocupa 15, así que caben **diez filas**. La selección de nivel tiene doce (el
## interruptor de contrarreloj, nueve niveles, un separador y volver) y los récords
## trece. Todo lo que pasaba de la décima quedaba debajo del marco: invisible e
## inalcanzable, sin ninguna forma de llegar a él.
##
## Se puede desactivar en una pantalla concreta si alguna vez estorba, pero el valor
## por defecto tiene que ser este: una pantalla que no cabe es lo normal, no la
## excepción, y el fallo no avisa de ninguna manera.
@export var scroll_rows: bool = true

var _root: Control
var _rows: VBoxContainer
## El contenedor de scroll, si `scroll_rows`. Se guarda para poder consultarlo desde
## las sondas: "esto se puede desplazar" es comprobable, y hay que comprobarlo.
var _scroll: ScrollContainer
## Filas que NO se desplazan: el botón de volver tiene que estar siempre a la vista,
## o en una lista larga hay que hacer scroll hasta el fondo para poder salir.
var _footer: VBoxContainer
var _title_label: Label
var _refreshers: Array[Callable] = []
var _first_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	transform = Transform2D.IDENTITY.scaled(Vector2.ONE * UiTheme.UI_SCALE)
	_build_background()
	_build_frame()
	_build_content()
	get_viewport().size_changed.connect(_resize_logical_root)
	visible = false

## Gancho para lo que va DETRÁS del panel. Se llama antes del marco porque los
## hijos de un CanvasLayer se dibujan en orden de árbol.
func _build_background() -> void:
	pass

## Lo implementa cada pantalla: aquí se añaden sus filas.
func _build_content() -> void:
	pass

# ---------------------------------------------------------------------------
# Marco
# ---------------------------------------------------------------------------

func _build_frame() -> void:
	_root = Control.new()
	_root.position = Vector2.ZERO
	_root.size = UiTheme.logical_view_size(get_viewport())
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UiTheme.build()
	add_child(_root)

	if dim_background:
		var backdrop: ColorRect = ColorRect.new()
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		backdrop.color = UiTheme.BACKDROP
		_root.add_child(backdrop)

	# Centrado por ANCLAS, no por un offset calculado sobre 320.
	#
	# Antes se hacía `left = (320 - PANEL_WIDTH) / 2`, y eso solo estaba centrado en
	# una pantalla 16:9. Con `keep_height` la altura siempre es 180 pero el ancho
	# depende del móvil: en un 20:9 la vista mide ~400 px de ancho, así que el panel
	# se quedaba unos 40 px a la izquierda del centro real. En el PC no se veía,
	# porque la ventana es 16:9 exacto.
	#
	# Con las anclas al 0,5 el panel está centrado a cualquier ancho y sin recalcular
	# nada al rotar o cambiar de resolución. No se usa un preset porque un preset
	# reescribe los offsets y aquí hacen falta los dos: anclas centradas Y offsets de
	# media anchura.
	var frame: PanelContainer = PanelContainer.new()
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.0
	frame.anchor_bottom = 0.0
	frame.offset_left = -round(panel_width * 0.5)
	frame.offset_right = round(panel_width * 0.5)
	frame.offset_top = panel_top
	frame.offset_bottom = panel_bottom
	frame.add_theme_stylebox_override("panel", UiTheme.panel_style())
	_root.add_child(frame)

	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 4)
	frame.add_child(margin)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	margin.add_child(box)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.modulate = UiTheme.TEXT_ACCENT
	# Oculta si no hay título: una etiqueta vacía sigue ocupando 11 px, y en un
	# panel de 98 px eso se come la última fila. Le pasaba al botón de salir del
	# título, que se quedaba cortado por debajo del marco.
	_title_label.visible = false
	box.add_child(_title_label)

	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 2)
	_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL

	if scroll_rows:
		_scroll = ScrollContainer.new()
		_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		# Imprescindible para mando y teclado: sin esto se puede dar el foco a un
		# botón que está fuera de la parte visible y no se ve dónde estás.
		_scroll.follow_focus = true
		# Arrastrar con el dedo desplaza. La zona muerta evita que un toque destinado
		# a un botón se interprete como arrastre: con 0 px, pulsar un botón moviendo
		# el pulgar un píxel hacía scroll en lugar de activarlo.
		_scroll.scroll_deadzone = 6
		box.add_child(_scroll)
		_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Hueco a la derecha para la barra de desplazamiento. La barra se dibuja ENCIMA del
		# contenido, así que sin este margen tapa lo último de cada fila: en la selección de
		# nivel se comía justo la medalla, que es la única parte de la fila que no se puede
		# deducir del resto. Los botones no lo notaban porque su texto va a la izquierda.
		var gutter: MarginContainer = MarginContainer.new()
		gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gutter.add_theme_constant_override("margin_right", SCROLLBAR_GUTTER)
		_scroll.add_child(gutter)
		gutter.add_child(_rows)
	else:
		box.add_child(_rows)

	_footer = VBoxContainer.new()
	_footer.add_theme_constant_override("separation", 2)
	box.add_child(_footer)

func _resize_logical_root() -> void:
	if _root != null:
		_root.size = UiTheme.logical_view_size(get_viewport())

func set_title(key: StringName) -> void:
	_title_label.text = tr(key) if key != &"" else ""
	_title_label.visible = not _title_label.text.is_empty()

# ---------------------------------------------------------------------------
# Filas
# ---------------------------------------------------------------------------

## Botón de acción a todo lo ancho.
func add_action(key: StringName, action: Callable, enabled: bool = true,
		icon_path: String = "") -> Button:
	var button: Button = add_action_text(tr(key), action, enabled)
	if not icon_path.is_empty():
		set_row_icon(button, icon_path)
	return button

## Pone un icono a la izquierda del texto de una fila.
##
## Se usa `Button.icon`, que Godot ya coloca y alinea solo: meter un HBoxContainer con
## un TextureRect y un Label daría lo mismo con tres nodos más por fila y perdiendo el
## foco nativo del botón, que es lo que hace que el mando navegue sin escribir nada.
func set_row_icon(button: Button, icon_path: String) -> void:
	if not ResourceLoader.exists(icon_path):
		push_warning("MenuScreen: falta el icono %s" % icon_path)
		return
	button.icon = load(icon_path) as Texture2D
	# El texto alineado a la izquierda junto al icono: centrado, el icono queda
	# flotando lejos de su etiqueta y no se lee como una fila.
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override(&"h_separation", 6)

## Variante con texto ya resuelto. La galería de personajes la necesita para
## añadir selección, precios y requisitos sin inventar una clave de traducción
## para cada combinación posible.
func add_action_text(text: String, action: Callable, enabled: bool = true) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, UiTheme.ROW_HEIGHT)
	button.disabled = not enabled
	button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_accept")
		action.call())
	button.focus_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_move"))
	_rows.add_child(button)
	if _first_button == null and enabled:
		_first_button = button
	return button

## Fila de dos estados: etiqueta a la izquierda, botón que alterna a la derecha.
##
## Devuelve la fila para poder recolocarla con `_rows.move_child`: la selección de
## nivel necesita el interruptor arriba pero el foco inicial en el primer nivel, y
## eso solo se consigue creándolo después y moviéndolo antes.
func add_toggle(key: StringName, value_text: Callable, on_toggle: Callable) -> HBoxContainer:
	var row: HBoxContainer = _make_row(key)
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(78.0, UiTheme.ROW_HEIGHT)
	button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_accept")
		on_toggle.call()
		refresh())
	button.focus_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_move"))
	row.add_child(button)
	if _first_button == null:
		_first_button = button
	_refreshers.append(func() -> void: button.text = value_text.call())
	return row

## Fila numérica con - y +. Sin sliders: un slider de 8 px de alto es imposible
## de usar con el pulgar, y dos botones grandes son exactos y accesibles.
func add_stepper(key: StringName, value_text: Callable, on_step: Callable) -> void:
	var row: HBoxContainer = _make_row(key)

	var minus: Button = Button.new()
	minus.text = "-"
	minus.custom_minimum_size = Vector2(18.0, UiTheme.ROW_HEIGHT)
	minus.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_move")
		on_step.call(-1.0)
		refresh())
	row.add_child(minus)

	var value: Label = Label.new()
	value.custom_minimum_size = Vector2(38.0, 0.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value)

	var plus: Button = Button.new()
	plus.text = "+"
	plus.custom_minimum_size = Vector2(18.0, UiTheme.ROW_HEIGHT)
	plus.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_move")
		on_step.call(1.0)
		refresh())
	row.add_child(plus)

	if _first_button == null:
		_first_button = minus
	_refreshers.append(func() -> void: value.text = value_text.call())

## Tarjeta de nivel: número y nombre a la izquierda, y a la derecha lo que se ha conseguido.
##
## Antes esta fila era un botón de texto y ya está: «3. Nombre +» si estaba hecho, y
## «3. ---» si no. Eso tiene dos problemas. El primero es que no dice nada de CÓMO lo
## hiciste, con los récords guardados desde H5 sin que nadie los mirase. El segundo es que
## «---» no explica por qué no se puede pulsar; un candado sí, y ese es el estado
## «bloqueado» que la Fase 12 pedía y no existía —hasta ahora se veía igual que
## «desactivado», que es otra cosa—.
##
## No lleva miniatura del nivel. A 232 px de ancho una miniatura legible se comería la
## mitad de la fila y dejaría el nombre en tres letras; lo que de verdad ayuda a elegir es
## el nombre, si está hecho y cómo de bien.
func add_level_card(number: int, level_name: String, unlocked: bool, best_time: float,
		best_chain: int, medal: LevelConfig.Medal, action: Callable,
		config: LevelConfig = null) -> Button:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 3)
	_rows.add_child(row)

	var thumbnail: LevelThumbnail = LevelThumbnail.new()
	thumbnail.setup(config, unlocked)
	row.add_child(thumbnail)

	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(0.0, 34.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = not unlocked
	if unlocked:
		button.text = "%d. %s" % [number, level_name]
		button.pressed.connect(func() -> void:
			AudioManager.play_sfx(&"ui_accept")
			action.call())
		button.focus_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_move"))
		button.focus_entered.connect(func() -> void: thumbnail.set_selected(true))
		button.focus_exited.connect(func() -> void: thumbnail.set_selected(false))
		# Registrar el primer botón utilizable, igual que hace add_action. Sin esto el foco
		# inicial se lo queda el interruptor de contrarreloj, que se crea después: quien
		# abre esta pantalla viene a jugar, y pulsar aceptar tiene que arrancar un nivel,
		# no cambiar un modo.
		if _first_button == null:
			_first_button = button
	else:
		# El nombre de un nivel bloqueado no se enseña: saber cómo se llama el nivel 9 antes
		# de llegar es un pequeño destripe, y además el número ya lo sitúa.
		button.text = "%d." % number
	row.add_child(button)

	if not unlocked:
		row.add_child(_make_icon(LOCK_PATH, 0, 1))
		return button

	# Récords. Se muestran solo si existen: una fila de ceros en los niveles sin jugar
	# convierte la lista en ruido.
	if best_time > 0.0:
		var record: Label = Label.new()
		record.text = "%s  x%d" % [UiTheme.format_time_short(best_time), best_chain]
		record.label_settings = UiTheme.label_settings(UiTheme.FONT_SIZE, UiTheme.TEXT_DIM)
		record.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(record)

	if medal != LevelConfig.Medal.NONE:
		row.add_child(_make_icon(MEDAL_PATH, int(medal), 3))
	return button


## Icono de una hoja de fotogramas, recortado al fotograma pedido.
func _make_icon(path: String, frame: int, frames: int) -> TextureRect:
	var icon: TextureRect = TextureRect.new()
	var sheet: Texture2D = load(path) as Texture2D
	if sheet != null:
		var region: AtlasTexture = AtlasTexture.new()
		region.atlas = sheet
		var width: int = sheet.get_width() / maxi(frames, 1)
		region.region = Rect2(float(frame * width), 0.0, float(width), float(sheet.get_height()))
		icon.texture = region
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.custom_minimum_size = Vector2(9.0, UiTheme.ROW_HEIGHT)
	return icon


## Fila de «etiqueta a la izquierda, valor pulsable a la derecha».
##
## Se parece a `add_toggle`, pero el botón no alterna entre dos estados: abre algo. Lo usa
## la reasignación de teclas, donde el valor mostrado ES el botón que hay que pulsar para
## cambiarlo — que es más directo que una fila de texto con un botón «cambiar» al lado
## repetido siete veces.
func add_data_row_action(left_text: String, value_text: Callable,
		on_press: Callable) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_rows.add_child(row)

	var left: Label = Label.new()
	left.text = left_text
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(left)

	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(66.0, UiTheme.ROW_HEIGHT)
	button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_accept")
		on_press.call())
	button.focus_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_move"))
	row.add_child(button)

	if _first_button == null:
		_first_button = button
	_refreshers.append(func() -> void: button.text = value_text.call())
	return row


## Texto informativo, sin interacción.
func add_text(text: String, color: Color = UiTheme.TEXT, centered: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.modulate = color
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows.add_child(label)
	return label

## Fila de dos columnas para listados (récords, resultados).
##
## Devuelve la etiqueta de la DERECHA, que es la del valor: el panel de resultados la
## necesita para hacer subir el número en lugar de ponerlo ya puesto.
func add_data_row(left_text: String, right_text: String,
		color: Color = UiTheme.TEXT) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_rows.add_child(row)

	var left: Label = Label.new()
	left.text = left_text
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.modulate = color
	row.add_child(left)

	var right: Label = Label.new()
	right.text = right_text
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.modulate = color
	row.add_child(right)
	return right

## Texto largo con scroll. Lo necesita la pantalla de créditos: el aviso de
## licencia MIT de Godot es obligatorio incluirlo completo y no cabe en una
## pantalla de 320x180.
func add_scroll_text(text: String) -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows.add_child(scroll)

	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.modulate = UiTheme.TEXT_DIM
	scroll.add_child(label)

func add_spacer() -> void:
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows.add_child(spacer)

func _make_row(key: StringName) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, UiTheme.ROW_HEIGHT)
	row.add_theme_constant_override("separation", 2)
	_rows.add_child(row)

	var label: Label = Label.new()
	label.text = tr(key)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	return row

## Fila de acción en el pie, fuera del scroll. Siempre visible.
func add_footer_action(key: StringName, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = tr(key)
	button.custom_minimum_size = Vector2(0.0, UiTheme.ROW_HEIGHT)
	button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_accept")
		action.call())
	button.focus_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_move"))
	_footer.add_child(button)
	# Si no hay ningún botón en las filas, el foco inicial tiene que caer aquí. Sin
	# esto, una pantalla cuyo único botón es "volver" (los récords, los créditos) se
	# abría sin foco y no había forma de salir con mando ni con teclado.
	if _first_button == null:
		_first_button = button
	return button

## Fila horizontal vacía en el pie, para pantallas cuyos botones van en línea.
## La usa la intro, que lleva "Continuar" y "Saltar" uno al lado del otro.
func add_footer_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_footer.add_child(row)
	return row

## Devuelve true si el contenido no cabe y hace falta desplazarse.
func needs_scroll() -> bool:
	if _scroll == null:
		return false
	return _rows.size.y > _scroll.size.y

## Alto total del contenido de las filas, para las sondas.
func get_content_height() -> float:
	return _rows.size.y if _rows != null else 0.0

func get_viewport_height() -> float:
	return _scroll.size.y if _scroll != null else 0.0

func clear_rows() -> void:
	_refreshers.clear()
	_first_button = null
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for child: Node in _footer.get_children():
		_footer.remove_child(child)
		child.queue_free()

func refresh() -> void:
	for refresher: Callable in _refreshers:
		refresher.call()

# ---------------------------------------------------------------------------
# Apertura y cierre
# ---------------------------------------------------------------------------

func open() -> void:
	visible = true
	refresh()
	GameManager.modal_open = true
	# Se da el foco al primer botón para que el mando pueda navegar desde el
	# primer instante, sin obligar a tocar la pantalla.
	if _first_button != null:
		_first_button.grab_focus()
	# Y se sube el scroll al principio. Hace falta DESPUÉS del foco: `follow_focus`
	# desplaza la lista para enseñar el botón enfocado, y eso dejaba la primera fila
	# justo por encima del área visible. En la selección de nivel era el interruptor de
	# contrarreloj el que desaparecía, y no había nada que indicase que estaba ahí.
	if _scroll != null:
		_scroll.set_deferred(&"scroll_vertical", 0)

func close() -> void:
	visible = false
	GameManager.modal_open = false
	closed.emit()

func toggle() -> void:
	if visible:
		close()
	else:
		open()

## Retroceder con el botón del mando o con Escape.
##
## Las pantallas paginadas (opciones, desarrollador) sobreescriben `go_back()` para
## subir UNA página en lugar de cerrarse enteras. Antes no lo hacían, y estando en
## "Opciones > Audio" el botón de retroceso te sacaba del todo mientras el botón
## "Volver" de la misma pantalla te subía una página: dos gestos de retroceso con dos
## comportamientos distintos, que es exactamente lo que enseña a no fiarse de ninguno.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		AudioManager.play_sfx(&"ui_back")
		go_back()
		get_viewport().set_input_as_handled()

## Qué hace el retroceso. Por defecto cerrar; las paginadas suben una página.
func go_back() -> void:
	close()
