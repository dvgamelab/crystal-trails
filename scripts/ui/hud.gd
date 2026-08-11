class_name Hud
extends CanvasLayer
## HUD del juego. §7 es explícito sobre qué lleva: vidas, fragmentos,
## multiplicador de cadena e indicador de marea. NADA MÁS.
##
## Se respeta al pie de la letra, y cuesta disciplina: la tentación de añadir
## puntuación y cronómetro es enorme. Pero la pantalla mide 320x180 y cada
## elemento que se añade se come el terreno de juego. La puntuación y el tiempo
## salen en la pantalla de resultados, que es donde el jugador de verdad los mira.
##
## ÚNICA excepción, añadida en H8: el cronómetro del modo contrarreloj. No es una
## grieta en la regla sino su confirmación — en ese modo el reloj no es información
## de apoyo, es el objetivo del que juega, y esconderlo haría el modo injugable.
## Fuera del contrarreloj no existe: ni el nodo se muestra ni se actualiza.

## Distancia (px) a la que la marea pasa a considerarse peligro inminente.
const TIDE_DANGER_DISTANCE: float = 56.0
const TIDE_BAR_SIZE: Vector2 = Vector2(72.0, 3.0)
const CHAIN_HOLD_TIME: float = 0.9

## Anchura reservada en la esquina superior derecha para los botones táctiles de pausa y
## ajustes. Sale de dónde los coloca TouchControls: el de pausa a 14 px del borde y el de
## ajustes a 40, más su radio. Se reserva SIEMPRE, también sin controles táctiles: dejar el
## HUD quieto vale más que recuperar 54 px que en un mando nadie está mirando.
const TOUCH_RESERVED: float = 54.0

## Cuántos potenciadores pueden mostrarse a la vez.
const POWERUP_SLOTS: int = 4
const POWERUP_BAR_SIZE: Vector2 = Vector2(10.0, 2.0)
## Barra de vida del jefe.
const BOSS_BAR_SIZE: Vector2 = Vector2(140.0, 4.0)

@export var life_texture: Texture2D
@export var fragment_texture: Texture2D
@export var powerup_texture: Texture2D
@export var clock_texture: Texture2D
@export var crystal_texture: Texture2D

var _lives_icons: Array[Sprite2D] = []
## Alto máximo de los paneles del HUD: 31 px normalmente, 42 con la fila extra del
## contrarreloj. Se usa el máximo para que lo que va debajo no se solape con el panel
## en su versión más alta, que es justo el caso que se olvida.
const HUD_PANEL_HEIGHT: float = 42.0

var _left_panel: HudFrame
var _right_panel: HudFrame
## Rejilla interna de las placas. Existe porque el ticket señala que iconos, números y
## textos no cuadraban dentro de su contenedor: cada fila se colocaba con su propia
## constante y bastaba tocar una para descuadrarla. Con una rejilla, una fila es un
## índice y no puede desalinearse de las demás.
const PAD: float = 4.0
const ROW_HEIGHT: float = 11.0
## Ancho de la columna de icono; los números empiezan justo después.
const ICON_COLUMN: float = 11.0
var _shield_label: Label
var _key_icon: KeyVisual
var _level_name_label: Label
var _fragment_icon: Sprite2D
var _fragment_label: Label
var _score_label: Label
var _chain_label: Label
var _tide_back: ColorRect
var _tide_fill: ColorRect
var _tide_arrow: Label

## Un hueco por potenciador: icono + barra de tiempo restante (§6.11 pide icono y
## temporizador visibles).
var _powerup_icons: Array[Sprite2D] = []
var _powerup_bars: Array[ColorRect] = []
var _powerup_kinds: Array[int] = []

var _boss_back: ColorRect
var _boss_fill: ColorRect
var _boss_phase_label: Label

var _secret_label: Label

## Contrarreloj. `_par_time` viene del LevelConfig: pasarse del objetivo tiñe el
## reloj, que es más claro que una cuenta atrás (el nivel no termina al llegar a
## cero, así que una cuenta atrás mentiría).
var _clock_icon: Sprite2D
var _time_label: Label
var _time_attack: bool = false
var _par_time: float = 0.0

## CT05: contador de cristales, visible SOLO si la salida los exige. Es la segunda
## excepción a la disciplina del HUD y por el mismo motivo que el reloj: cuando una
## cifra pasa de ser información de apoyo a ser el requisito para terminar el nivel,
## esconderla convierte una regla en un bug aparente. Con la regla apagada
## desaparece.
var _crystal_icon: Sprite2D
var _crystal_label: Label
var _crystal_total: int = 0
var _crystal_left: int = 0

var _chain_timer: float = 0.0
var _tide_visible: bool = false
var _tide_flash: float = 0.0
var _secret_timer: float = 0.0

func _ready() -> void:
	layer = 80
	transform = Transform2D.IDENTITY.scaled(Vector2.ONE * UiTheme.UI_SCALE)
	# Sigue visible con el juego en pausa: ver cuántas vidas quedan mientras
	# decides si continuar es información, no adorno.
	process_mode = Node.PROCESS_MODE_ALWAYS

	_build()
	GameManager.lives_changed.connect(_on_lives_changed)
	GameManager.fragments_changed.connect(_on_fragments_changed)
	GameManager.score_changed.connect(_on_score_changed)
	EventBus.chain_advanced.connect(_on_chain_advanced)
	EventBus.tide_progress.connect(_on_tide_progress)
	EventBus.powerup_started.connect(_on_powerup_started)
	EventBus.powerup_time_changed.connect(_on_powerup_time_changed)
	EventBus.powerup_ended.connect(_on_powerup_ended)
	EventBus.boss_health_changed.connect(_on_boss_health_changed)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	EventBus.secret_progress.connect(_on_secret_progress)
	EventBus.key_state_changed.connect(_on_key_state_changed)
	get_viewport().size_changed.connect(_layout)

func bind(config: LevelConfig) -> void:
	_tide_visible = config != null and config.has_tide
	_tide_back.visible = _tide_visible
	_tide_fill.visible = _tide_visible
	_tide_arrow.visible = _tide_visible

	# La barra del jefe solo existe en su arena: en un nivel normal sería ruido.
	var boss: bool = config != null and config.is_boss_arena
	_boss_back.visible = boss
	_boss_fill.visible = boss
	_boss_phase_label.visible = boss

	_time_attack = GameManager.time_attack
	_par_time = config.par_time if config != null else 0.0
	_clock_icon.visible = _time_attack
	_time_label.visible = _time_attack

	_on_lives_changed(GameManager.lives)
	_on_score_changed(GameManager.level_score)
	_bind_crystals()
	_on_fragments_changed(GameManager.level_fragments)
	_on_key_state_changed(GameManager.has_level_key())
	_show_level_name(config)
	_clear_powerups()

	# En la arena no hay fragmentos ni cristales que recoger. Mantener ese panel
	# vacío ocupaba justo el espacio de la barra de vida y ambos se pisaban en
	# pantalla. El combate conserva vidas, llave y barra del jefe; la columna de
	# puntuación vuelve automáticamente en cualquier nivel normal.
	_right_panel.visible = not boss
	_fragment_icon.visible = not boss
	_fragment_label.visible = not boss
	_score_label.visible = not boss
	if boss:
		_clock_icon.visible = false
		_time_label.visible = false
		_crystal_icon.visible = false
		_crystal_label.visible = false

# ---------------------------------------------------------------------------
# Construcción
# ---------------------------------------------------------------------------

func _build() -> void:
	# Placas minerales, no los paneles azules del menú. Ver `hud_frame.gd`.
	_left_panel = HudFrame.new()
	add_child(_left_panel)

	_right_panel = HudFrame.new()
	add_child(_right_panel)

	for i: int in GameManager.STARTING_LIVES:
		var icon: Sprite2D = Sprite2D.new()
		icon.texture = life_texture
		icon.centered = false
		add_child(icon)
		_lives_icons.append(icon)

	_shield_label = _make_label(HORIZONTAL_ALIGNMENT_LEFT)
	_shield_label.text = "◆"
	_shield_label.modulate = Color(0.45, 0.88, 1.0)
	_shield_label.visible = false

	_key_icon = KeyVisual.new()
	add_child(_key_icon)

	_level_name_label = _make_label(HORIZONTAL_ALIGNMENT_CENTER)
	_level_name_label.visible = false

	_fragment_icon = Sprite2D.new()
	_fragment_icon.texture = fragment_texture
	_fragment_icon.centered = false
	_fragment_icon.hframes = 4
	add_child(_fragment_icon)

	_score_label = _make_label(HORIZONTAL_ALIGNMENT_LEFT)
	_fragment_label = _make_label(HORIZONTAL_ALIGNMENT_LEFT)
	_chain_label = _make_label(HORIZONTAL_ALIGNMENT_CENTER)
	_chain_label.visible = false

	_tide_back = ColorRect.new()
	_tide_back.color = Color(0.08, 0.06, 0.18, 0.75)
	add_child(_tide_back)

	_tide_fill = ColorRect.new()
	_tide_fill.color = Color(0.55, 0.47, 1.0)
	add_child(_tide_fill)

	_tide_arrow = _make_label(HORIZONTAL_ALIGNMENT_CENTER)
	_tide_arrow.text = "^"

	for i: int in POWERUP_SLOTS:
		var icon: Sprite2D = Sprite2D.new()
		icon.texture = powerup_texture
		icon.centered = false
		icon.hframes = 4
		icon.visible = false
		add_child(icon)
		_powerup_icons.append(icon)

		var bar: ColorRect = ColorRect.new()
		bar.color = Color(0.85, 0.95, 1.0)
		bar.visible = false
		add_child(bar)
		_powerup_bars.append(bar)

	_boss_back = ColorRect.new()
	_boss_back.color = Color(0.1, 0.05, 0.12, 0.8)
	_boss_back.visible = false
	add_child(_boss_back)

	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(0.95, 0.35, 0.35)
	_boss_fill.visible = false
	add_child(_boss_fill)

	_boss_phase_label = _make_label(HORIZONTAL_ALIGNMENT_CENTER)
	_boss_phase_label.visible = false

	_secret_label = _make_label(HORIZONTAL_ALIGNMENT_CENTER)
	_secret_label.visible = false

	_clock_icon = Sprite2D.new()
	_clock_icon.texture = clock_texture
	_clock_icon.centered = false
	_clock_icon.visible = false
	add_child(_clock_icon)

	_time_label = _make_label(HORIZONTAL_ALIGNMENT_RIGHT)
	_time_label.visible = false

	_crystal_icon = Sprite2D.new()
	_crystal_icon.texture = crystal_texture
	_crystal_icon.centered = false
	# La hoja de cristales son 7 colores en horizontal, 10x10 cada uno.
	_crystal_icon.hframes = 7
	_crystal_icon.visible = false
	add_child(_crystal_icon)

	_crystal_label = _make_label(HORIZONTAL_ALIGNMENT_LEFT)
	_crystal_label.visible = false

	_layout()

func _make_label(alignment: int) -> Label:
	var settings: LabelSettings = LabelSettings.new()
	settings.font_size = 8
	settings.font_color = Color(1, 1, 1)
	settings.outline_size = 3
	settings.outline_color = Color(0.05, 0.04, 0.1, 0.9)

	var label: Label = Label.new()
	label.label_settings = settings
	label.horizontal_alignment = alignment
	add_child(label)
	return label

func _layout() -> void:
	var rect: Rect2 = SafeArea.get_logical_rect(get_viewport())

	# --- Placa izquierda: SOLO el estado del jugador ---
	#
	# Vidas y escudo, nada más. Antes cargaba además con la llave, que es un objetivo del
	# nivel y no un estado del personaje; el ticket pide agrupar por significado y la
	# llave se ha ido a la columna de objetivos, con gemas y puntuación.
	# La fila del escudo solo ocupa sitio cuando hay escudo. Con la altura fija, la placa
	# se pasaba la partida entera enseñando media caja vacía bajo las vidas: un hueco
	# muerto llama la atención igual que un dato, y encima no dice nada.
	var left_rows: int = 2 if _shield_label.visible else 1
	var panel_left: Vector2 = rect.position - Vector2.ONE
	var content_left: Vector2 = panel_left + Vector2(PAD, PAD)
	_left_panel.position = panel_left
	_left_panel.size = Vector2(
			float(GameManager.STARTING_LIVES) * 9.0 + PAD * 2.0 - 1.0,
			PAD * 2.0 + ROW_HEIGHT * float(left_rows) - 2.0)

	for i: int in _lives_icons.size():
		_lives_icons[i].position = content_left + Vector2(float(i) * 9.0, 0.0)

	_shield_label.position = content_left + Vector2(0.0, ROW_HEIGHT)
	_shield_label.size = Vector2(56.0, 10.0)

	_chain_label.position = Vector2(rect.position.x + rect.size.x * 0.5 - 40.0,
			rect.position.y + 26.0)
	_chain_label.size = Vector2(80.0, 12.0)

	# §6.6: el indicador de marea va en el BORDE INFERIOR, y entre el joystick y
	# los botones táctiles para no pelearse con ninguno de los dos.
	var bar_x: float = rect.position.x + rect.size.x * 0.5 - TIDE_BAR_SIZE.x * 0.5
	var bar_y: float = rect.end.y - TIDE_BAR_SIZE.y - 1.0
	_tide_back.position = Vector2(bar_x, bar_y)
	_tide_back.size = TIDE_BAR_SIZE
	_tide_fill.position = Vector2(bar_x, bar_y)
	_tide_fill.size = Vector2(0.0, TIDE_BAR_SIZE.y)
	_tide_arrow.position = Vector2(bar_x + TIDE_BAR_SIZE.x * 0.5 - 20.0, bar_y - 11.0)
	_tide_arrow.size = Vector2(40.0, 10.0)

	# Potenciadores: fila bajo los fragmentos, en el mismo lado que el resto del
	# HUD para no invadir la zona de los controles táctiles.
	for i: int in _powerup_icons.size():
		var x: float = rect.position.x + float(i) * 12.0
		var y: float = rect.position.y + 31.0
		_powerup_icons[i].position = Vector2(x, y)
		_powerup_bars[i].position = Vector2(x, y + 9.0)
		_powerup_bars[i].size = POWERUP_BAR_SIZE

	# Barra del jefe: arriba y centrada, es la información dominante del combate.
	var boss_x: float = rect.position.x + rect.size.x * 0.5 - BOSS_BAR_SIZE.x * 0.5
	_boss_back.position = Vector2(boss_x, rect.position.y + 2.0)
	_boss_back.size = BOSS_BAR_SIZE
	_boss_fill.position = Vector2(boss_x, rect.position.y + 2.0)
	_boss_fill.size = BOSS_BAR_SIZE
	_boss_phase_label.position = Vector2(boss_x, rect.position.y + 7.0)
	_boss_phase_label.size = Vector2(BOSS_BAR_SIZE.x, 10.0)

	_secret_label.position = Vector2(rect.position.x + rect.size.x * 0.5 - 40.0,
			rect.position.y + 38.0)
	_secret_label.size = Vector2(80.0, 10.0)

	# Reloj y cristales arriba a la DERECHA: el lado izquierdo ya lo ocupan vidas,
	# puntuación, fragmentos y potenciadores, y el centro es de la barra del jefe.
	#
	# Pero desplazados a la izquierda por TOUCH_RESERVED, y esto no es un ajuste fino: los
	# botones de pausa y ajustes viven exactamente en esa esquina, así que el contador de
	# cristales se dibujaba ENCIMA del botón de ajustes. Se veía en cuanto se miraba una
	# captura con los controles táctiles puestos, y no lo cazaba nada porque los dos nodos
	# estaban donde su código decía: el problema era que su código no se conocía.
	# --- Placa derecha: los OBJETIVOS del nivel ---
	#
	# Fragmentos, puntuación, gemas, llave y el reloj del contrarreloj. Todo lo que mide
	# cómo va el nivel, junto y en filas de la misma altura. Las filas se cuentan antes
	# de dibujar para que la placa mida exactamente lo que contiene: la versión anterior
	# elegía entre dos alturas fijas y dejaba un hueco muerto abajo cuando faltaba una.
	var right_x: float = rect.end.x - TOUCH_RESERVED
	var panel_width: float = 76.0
	var rows: int = 2
	if _crystal_icon.visible:
		rows += 1
	if _time_attack:
		rows += 1

	var panel_right: Vector2 = Vector2(right_x - panel_width + 1.0, rect.position.y - 1.0)
	var content_right: Vector2 = panel_right + Vector2(PAD, PAD)
	_right_panel.position = panel_right
	_right_panel.size = Vector2(panel_width, PAD * 2.0 + ROW_HEIGHT * float(rows))

	var row: float = 0.0
	_fragment_icon.position = content_right + Vector2(0.0, row * ROW_HEIGHT + 1.0)
	_fragment_label.position = content_right + Vector2(ICON_COLUMN, row * ROW_HEIGHT - 1.0)
	_fragment_label.size = Vector2(26.0, 10.0)
	# La llave comparte fila con los fragmentos, pegada al canto derecho: es un sí/no y
	# no necesita una fila entera para ella sola.
	_key_icon.position = content_right + Vector2(
			panel_width - PAD * 2.0 - 8.0, row * ROW_HEIGHT + 5.0)

	row += 1.0
	_score_label.position = content_right + Vector2(0.0, row * ROW_HEIGHT - 1.0)
	_score_label.size = Vector2(panel_width - PAD * 2.0, 10.0)

	if _crystal_icon.visible:
		row += 1.0
		_crystal_icon.position = content_right + Vector2(0.0, row * ROW_HEIGHT + 1.0)
		_crystal_label.position = content_right + Vector2(ICON_COLUMN, row * ROW_HEIGHT - 1.0)
		_crystal_label.size = Vector2(37.0, 10.0)

	if _time_attack:
		row += 1.0
		_clock_icon.position = content_right + Vector2(0.0, row * ROW_HEIGHT + 1.0)
		_time_label.position = content_right + Vector2(ICON_COLUMN, row * ROW_HEIGHT - 1.0)
		_time_label.size = Vector2(38.0, 10.0)

	# El nombre del nivel va DEBAJO de los paneles, no en su misma banda.
	#
	# Estaba a `y + 7`, o sea a la altura de los dos paneles, y centrado con 140 px de
	# ancho: en un móvil 20:9 el panel derecho empieza antes de donde acaba el título y
	# el texto salía partido por encima del panel. Es el mismo tipo de solape que la v10
	# ya arregló entre el contador de cristales y el botón táctil, y por el mismo motivo:
	# dos elementos colocados respecto a bordes distintos y ninguno sabe del otro.
	#
	# Se aparta en vertical en lugar de estrecharse porque el título es texto traducible
	# y no se puede acotar su ancho: "Claro del bosque" y "Forest Clearing" no miden lo
	# mismo, y el mundo 2 traerá nombres más largos.
	# Bajo la placa MÁS ALTA de las dos, medida y no supuesta: ahora la derecha crece o
	# encoge con las filas que toque mostrar, así que una constante volvería a dejar el
	# título pisando el panel en cuanto apareciese una fila más.
	var panels_bottom: float = maxf(_left_panel.size.y, _right_panel.size.y)
	_level_name_label.position = Vector2(rect.position.x + rect.size.x * 0.5 - 90.0,
			rect.position.y + panels_bottom + 5.0)
	_level_name_label.size = Vector2(180.0, 14.0)


## Primera coordenada Y de viewport que queda por debajo de placas y nombre de
## nivel. Los directores de bioma la usan para avisos transitorios sin adivinar el
## alto variable del panel derecho ni duplicar la lógica de SafeArea/UI_SCALE.
func get_transient_message_y() -> float:
	if _left_panel == null or _right_panel == null:
		return -1.0
	var rect: Rect2 = SafeArea.get_logical_rect(get_viewport())
	var panels_bottom: float = maxf(_left_panel.size.y, _right_panel.size.y)
	var logical_y: float = rect.position.y + panels_bottom + 21.0
	return logical_y * UiTheme.UI_SCALE

# ---------------------------------------------------------------------------
# Actualizaciones
# ---------------------------------------------------------------------------

func _on_lives_changed(lives: int) -> void:
	for i: int in _lives_icons.size():
		_lives_icons[i].visible = i < lives
	if not _lives_icons.is_empty():
		_pulse(_lives_icons[clampi(lives - 1, 0, _lives_icons.size() - 1)])

func _on_fragments_changed(fragments: int) -> void:
	_fragment_label.text = "%d" % fragments
	_pulse(_fragment_icon)

## El multiplicador aparece solo mientras hay cadena y se va solo: es la única
## cifra que el jugador necesita ver en pleno colapso.
## La puntuación se dibuja con ceros a la izquierda, como en un recreativo. No es nostalgia
## porque sí: con anchura fija el número no baila de sitio al pasar de 999 a 1000, y un
## marcador que se mueve mientras juegas es un marcador que no se puede leer de reojo.
func _on_score_changed(score: int) -> void:
	if _score_label != null:
		_score_label.text = "%06d" % score
		_flash(_score_label)

func _on_chain_advanced(_links: int, multiplier: int, _position: Vector2) -> void:
	_chain_label.text = "x%d" % multiplier
	_chain_label.visible = true
	_chain_timer = CHAIN_HOLD_TIME

func _on_tide_progress(progress: float, distance_to_player: float) -> void:
	if not _tide_visible:
		return
	_tide_fill.size = Vector2(TIDE_BAR_SIZE.x * clampf(progress, 0.0, 1.0), TIDE_BAR_SIZE.y)
	# El peligro inminente se comunica con color y parpadeo, no con texto: no hay
	# sitio para texto y el color se lee de reojo.
	var danger: bool = distance_to_player < TIDE_DANGER_DISTANCE and distance_to_player > -INF
	_tide_flash = 0.0 if not danger else maxf(_tide_flash, 0.001)
	if not danger:
		_tide_fill.color = Color(0.55, 0.47, 1.0)
		_tide_arrow.modulate = Color(1, 1, 1, 0.7)

# ---------------------------------------------------------------------------
# Potenciadores (§6.11: icono y temporizador visibles)
# ---------------------------------------------------------------------------

func _on_powerup_started(kind: int, duration: float) -> void:
	if kind == PowerupSystem.Kind.SHIELD:
		_shield_label.visible = true
		# La placa crece para hacerle sitio, y encoge al gastarse.
		_layout()
		_pulse(_shield_label)
	var slot: int = _slot_of(kind)
	if slot < 0:
		slot = _free_slot()
	if slot < 0:
		return

	_powerup_kinds.resize(maxi(_powerup_kinds.size(), slot + 1))
	_powerup_kinds[slot] = kind
	_powerup_icons[slot].frame = kind
	_powerup_icons[slot].visible = true
	# El escudo no caduca por tiempo: caduca al recibir el golpe, así que no
	# tiene barra. Dibujarle una vacía haría creer que se está agotando.
	_powerup_bars[slot].visible = duration > 0.0
	_powerup_bars[slot].size = POWERUP_BAR_SIZE

func _on_powerup_time_changed(kind: int, remaining: float, duration: float) -> void:
	var slot: int = _slot_of(kind)
	if slot < 0 or duration <= 0.0:
		return
	var ratio: float = clampf(remaining / duration, 0.0, 1.0)
	_powerup_bars[slot].size = Vector2(POWERUP_BAR_SIZE.x * ratio, POWERUP_BAR_SIZE.y)
	# Los últimos 3 segundos parpadean: avisan de que se va a acabar.
	if remaining < 3.0:
		var on: bool = fmod(remaining, 0.3) < 0.15
		_powerup_bars[slot].color = Color(1.0, 0.6, 0.4) if on else Color(0.85, 0.95, 1.0)
	else:
		_powerup_bars[slot].color = Color(0.85, 0.95, 1.0)

func _on_powerup_ended(kind: int) -> void:
	var slot: int = _slot_of(kind)
	if slot < 0:
		return
	_powerup_kinds[slot] = -1
	_powerup_icons[slot].visible = false
	_powerup_bars[slot].visible = false
	if kind == PowerupSystem.Kind.SHIELD:
		_shield_label.visible = false
		_layout()

func _on_key_state_changed(has_key: bool) -> void:
	if _key_icon == null:
		return
	_key_icon.modulate = Color.WHITE if has_key else Color(0.32, 0.38, 0.5, 0.65)
	if has_key:
		_pulse(_key_icon)

func _show_level_name(config: LevelConfig) -> void:
	if _level_name_label == null or config == null or config.is_boss_arena:
		if _level_name_label != null:
			_level_name_label.visible = false
		return
	_level_name_label.text = tr(config.name_key)
	_level_name_label.modulate = Color(0.78, 0.95, 1.0, 0.0)
	_level_name_label.visible = true
	var tween: Tween = create_tween()
	tween.tween_property(_level_name_label, "modulate:a", 1.0, 0.22)
	tween.tween_interval(2.1)
	tween.tween_property(_level_name_label, "modulate:a", 0.0, 0.35)
	tween.tween_callback(func() -> void: _level_name_label.visible = false)

## Destello breve, para lo que NO puede crecer sin salirse de su placa.
##
## `_pulse` escala desde la esquina superior izquierda, así que aplicado a un número de
## la columna derecha lo empujaría fuera del marco justo cuando el jugador lo está
## mirando. Los iconos se agrandan y las cifras destellan: las dos cosas se notan y
## ninguna descoloca la rejilla.
func _flash(item: CanvasItem) -> void:
	if item == null or not is_instance_valid(item):
		return
	item.modulate = Color(1.7, 1.7, 1.25)
	var tween: Tween = create_tween()
	tween.tween_property(item, "modulate", Color.WHITE, 0.22)

func _pulse(item: CanvasItem) -> void:
	if item == null or not is_instance_valid(item):
		return
	item.scale = Vector2(1.35, 1.35)
	var tween: Tween = create_tween()
	tween.tween_property(item, "scale", Vector2.ONE, 0.16)

func _slot_of(kind: int) -> int:
	for i: int in _powerup_kinds.size():
		if _powerup_kinds[i] == kind:
			return i
	return -1

func _free_slot() -> int:
	for i: int in POWERUP_SLOTS:
		if i >= _powerup_kinds.size() or _powerup_kinds[i] < 0:
			return i
	return -1

func _clear_powerups() -> void:
	_powerup_kinds.clear()
	_powerup_kinds.resize(POWERUP_SLOTS)
	_powerup_kinds.fill(-1)
	for i: int in POWERUP_SLOTS:
		_powerup_icons[i].visible = false
		_powerup_bars[i].visible = false

# ---------------------------------------------------------------------------
# Jefe y secreto
# ---------------------------------------------------------------------------

func _on_boss_health_changed(current: int, maximum: int) -> void:
	if maximum <= 0:
		return
	var ratio: float = clampf(float(current) / float(maximum), 0.0, 1.0)
	_boss_fill.size = Vector2(BOSS_BAR_SIZE.x * ratio, BOSS_BAR_SIZE.y)

func _on_boss_phase_changed(phase: int) -> void:
	_boss_phase_label.text = "%s %d" % [tr(&"UI_PHASE"), phase]

## Progreso del secreto, y NADA más: ni qué hay que hacer ni por qué. §6.10 dice
## que la regla se descubre y se comparte entre jugadores, no que se explique.
func _on_secret_progress(matched: int, total: int) -> void:
	if matched <= 0:
		_secret_label.visible = false
		return
	_secret_label.text = "%d/%d" % [matched, total]
	_secret_label.modulate = Color(1.0, 0.95, 0.6)
	_secret_label.visible = true
	_secret_timer = 2.0

## El HUD pregunta al nivel en lugar de contar por su cuenta: el nivel es el único
## que sabe cuántos cristales tiene su mapa y si la regla aplica.
func _bind_crystals() -> void:
	var level: Node = get_parent()
	var active: bool = (level != null and level.has_method(&"requires_all_crystals")
			and bool(level.call(&"requires_all_crystals")))
	_crystal_icon.visible = active
	_crystal_label.visible = active
	if not active:
		return
	_crystal_total = (level.call(&"get_crystals") as Array).size()
	_refresh_crystals(int(level.call(&"crystals_remaining")))
	# Se conecta aquí y no en _ready porque hasta bind() no se sabe si hará falta.
	if not EventBus.crystal_collected.is_connected(_on_crystal_collected_hud):
		EventBus.crystal_collected.connect(_on_crystal_collected_hud)
	_layout()

func _on_crystal_collected_hud(_color_index: int, _position: Vector2) -> void:
	# Diferido por el mismo motivo que en Level: el pickup aún no está marcado.
	_recount_crystals.call_deferred()

func _recount_crystals() -> void:
	var level: Node = get_parent()
	if level == null or not level.has_method(&"crystals_remaining"):
		return
	_refresh_crystals(int(level.call(&"crystals_remaining")), true)

func refresh_collectibles() -> void:
	_recount_crystals()

## `animate` distingue recoger una gema de pintar el contador al entrar al nivel. Sin esa
## distinción el HUD daba un respingo nada más empezar, anunciando algo que no ha pasado.
func _refresh_crystals(left: int, animate: bool = false) -> void:
	if animate and left != _crystal_left:
		# El icono, no la etiqueta: la etiqueta se tiñe de verde al completarlas y un
		# destello le pisaría el color justo en el momento que más importa.
		_pulse(_crystal_icon)
	_crystal_left = left
	_crystal_label.text = "%d/%d" % [_crystal_total - left, _crystal_total]
	# Verde cuando ya están todos: es el momento en que la salida se abre, y merece
	# leerse de un vistazo sin contar.
	_crystal_label.modulate = Color(0.6, 1.0, 0.65) if left == 0 else Color(1, 1, 1)
	# El icono recorre los 7 colores según lo que llevas: da sensación de avance.
	if _crystal_total > 0:
		_crystal_icon.frame = clampi(_crystal_total - left, 0, 6)

func _update_clock() -> void:
	var elapsed: float = GameManager.level_time
	_time_label.text = UiTheme.format_time(elapsed)
	# Pasado el objetivo el reloj se pone ámbar: el intento sigue siendo válido
	# (se puede terminar el nivel), pero el récord ya no cae.
	if _par_time > 0.0 and elapsed > _par_time:
		_time_label.modulate = Color(1.0, 0.55, 0.4)
	else:
		_time_label.modulate = Color(1, 1, 1)

func _process(delta: float) -> void:
	if _time_attack:
		_update_clock()

	if _secret_timer > 0.0:
		_secret_timer -= delta
		if _secret_timer <= 0.0:
			_secret_label.visible = false

	if _chain_timer > 0.0:
		_chain_timer -= delta
		if _chain_timer <= 0.0:
			_chain_label.visible = false

	if _tide_flash > 0.0:
		_tide_flash += delta
		var on: bool = fmod(_tide_flash, 0.24) < 0.12
		_tide_fill.color = Color(1.0, 0.35, 0.4) if on else Color(0.75, 0.3, 0.55)
		_tide_arrow.modulate = Color(1, 0.4, 0.4) if on else Color(1, 1, 1, 0.6)
