class_name Notifier
extends CanvasLayer
## Avisos breves: «nivel desbloqueado», «secreto encontrado», «récord batido» (Fase 21).
##
## POR QUÉ HACE FALTA. Hasta ahora estas tres cosas pasaban en silencio o se contaban al
## final. Desbloquear un nivel no lo dice nada mientras juegas; el secreto cromático solo
## aparece en el panel de resultados, cuando ya no puedes disfrutarlo; y batir un récord no
## se entera nadie hasta que termina el nivel. Son justo los momentos que dan ganas de
## seguir, y llegaban tarde o no llegaban.
##
## POR QUÉ NO ES UN MENÚ. Un aviso no se pulsa, no roba el foco y no detiene el juego. Si
## fuese un MenuScreen heredaría panel, scroll y navegación que aquí sobran, y además
## pararía la partida, que es exactamente lo contrario de lo que quiere: informar SIN
## interrumpir.
##
## Se alimenta solo de señales del EventBus. Como FxPool, ni el nivel ni el jugador saben
## que existe, y borrarlo del árbol no rompe nada.

## Cuánto se queda cada aviso en pantalla, sin contar entrada ni salida.
const HOLD_TIME: float = 1.7
const SLIDE_TIME: float = 0.22
## Altura de la caja. Deliberadamente pequeña: a 320x180 un aviso alto tapa la mitad de lo
## que el jugador necesita ver para no morir mientras lo lee.
const BOX_HEIGHT: float = 15.0
## A qué altura descansa, medida desde arriba. Debajo del HUD de vidas y fragmentos.
const REST_Y: float = 22.0
## Cuántos avisos se guardan en cola. Más de tres seguidos es ruido: se descartan los
## últimos en lugar de encadenar una fila que nadie va a leer.
const QUEUE_LIMIT: int = 3

var _panel: PanelContainer
var _label: Label
var _queue: Array[String] = []
var _tween: Tween
var _showing: bool = false

## Para las sondas: cuántos avisos se han enseñado y cuál fue el último.
var shown_count: int = 0
var last_message: String = ""


func _ready() -> void:
	add_to_group(&"notifier")
	layer = 15
	# Sigue funcionando con el juego en pausa: un aviso disparado justo al abrir el menú
	# se quedaría congelado a medio entrar.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()

	EventBus.secret_unlocked.connect(_on_secret_unlocked)
	EventBus.powerup_started.connect(_on_powerup_started)
	EventBus.checkpoint_reached.connect(_on_checkpoint_reached)


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override(&"panel", UiTheme.panel_style())
	_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_panel.custom_minimum_size = Vector2(0.0, BOX_HEIGHT)
	_panel.offset_left = 40.0
	_panel.offset_right = -40.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Empieza fuera de la pantalla, por arriba.
	_panel.offset_top = -BOX_HEIGHT
	_panel.offset_bottom = 0.0
	_panel.modulate.a = 0.0
	add_child(_panel)

	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.label_settings = UiTheme.label_settings(UiTheme.FONT_SIZE, UiTheme.TEXT_ACCENT)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)


## Encola un aviso ya traducido.
func notify(message: String) -> void:
	if message.is_empty():
		return
	if _queue.size() >= QUEUE_LIMIT:
		return
	_queue.append(message)
	if not _showing:
		_next()


## Encola un aviso por clave de traducción, que es lo normal.
func notify_key(key: StringName) -> void:
	notify(tr(key))


func _next() -> void:
	if _queue.is_empty():
		_showing = false
		return
	_showing = true
	var message: String = _queue.pop_front()
	_label.text = message
	last_message = message
	shown_count += 1
	AudioManager.play_sfx(&"ui_accept", 1.25, -4.0)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	# El tween tiene que correr con el árbol pausado por el mismo motivo que el nodo.
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.parallel().tween_property(_panel, "offset_top", REST_Y, SLIDE_TIME)
	_tween.parallel().tween_property(_panel, "offset_bottom", REST_Y + BOX_HEIGHT, SLIDE_TIME)
	_tween.parallel().tween_property(_panel, "modulate:a", 1.0, SLIDE_TIME)
	_tween.tween_interval(HOLD_TIME)
	_tween.set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_panel, "offset_top", -BOX_HEIGHT, SLIDE_TIME)
	_tween.parallel().tween_property(_panel, "offset_bottom", 0.0, SLIDE_TIME)
	_tween.parallel().tween_property(_panel, "modulate:a", 0.0, SLIDE_TIME)
	_tween.finished.connect(_next, CONNECT_ONE_SHOT)


# ---------------------------------------------------------------------------
# De dónde salen los avisos
# ---------------------------------------------------------------------------

func _on_secret_unlocked(_level_id: StringName) -> void:
	notify_key(&"NOTIFY_SECRET")

func _on_powerup_started(_kind: int, _duration: float) -> void:
	notify_key(&"NOTIFY_POWERUP")

func _on_checkpoint_reached(_position: Vector2) -> void:
	notify_key(&"NOTIFY_CHECKPOINT")
