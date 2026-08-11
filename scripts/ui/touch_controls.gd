class_name TouchControls
extends CanvasLayer
## Controles táctiles (§5). Este archivo tiene prioridad sobre el contenido:
## la causa número uno de malas reseñas en plataformas móviles son los controles.
##
## Principio de diseño que hace que todo lo demás funcione: aquí NO hay lógica de
## juego. Los toques se traducen a acciones del InputMap con Input.action_press(),
## así que el jugador, los enemigos y los senderos no saben si el input viene de
## un dedo, de un teclado o de un mando. Cambiar los controles nunca puede
## romper el gameplay.
##
## Esquema por defecto (§5.1 y §5.2):
##   - joystick FLOTANTE, aparece donde toca el pulgar, solo eje horizontal
##   - dos botones grandes: SALTAR y SENDERO
##   - movimiento a la IZQUIERDA y acciones a la DERECHA, la convención de la
##     industria; el conmutador zurdo/diestro intercambia los dos lados enteros
##   - zonas táctiles mayores que el gráfico, deadzone del 8%, respuesta lineal

signal settings_requested

## Radios base en píxeles de viewport (320x180). Se multiplican por
## Settings.touch_scale. A 320x180 escalado a un móvil de 1080p, 1 px de
## viewport son 6 px de pantalla: un botón de radio 16 son ~190 px reales, muy
## por encima del mínimo de 56 dp que exige §5.1.
const BUTTON_RADIUS: float = 16.0
const SMALL_RADIUS: float = 10.0
const JOY_BASE_RADIUS: float = 20.0
## Distancia del centro a la que el joystick da inclinación completa.
const JOY_MAX_DISTANCE: float = 22.0
## La zona táctil es mayor que el gráfico (§5.1): se acierta sin mirar.
const TOUCH_PAD: float = 7.0
## Franja superior reservada a pausa y ajustes: no captura movimiento.
const TOP_STRIP: float = 26.0
## Margen inferior sin usar: en Android el borde de abajo es del sistema (§5.5).
const BOTTOM_SAFE: float = 5.0

# --- Esquema de una mano ---
const TAP_MAX_MS: int = 220
const TAP_MAX_DISTANCE: float = 6.0
const DOUBLE_TAP_MS: int = 280
const SWIPE_UP_DISTANCE: float = 14.0

@onready var _joy_base: Sprite2D = $Joystick/Base
@onready var _joy_knob: Sprite2D = $Joystick/Knob
@onready var _btn_jump: Sprite2D = $Jump
@onready var _btn_trail: Sprite2D = $Trail
@onready var _btn_collapse: Sprite2D = $Collapse
@onready var _btn_pause: Sprite2D = $Pause
@onready var _btn_gear: Sprite2D = $Gear

## Forzar los controles en escritorio. Imprescindible para poder probarlos sin
## un móvil delante: con emulate_touch_from_mouse el ratón genera toques reales.
@export var force_visible: bool = false

var _active: bool = false
var _edit_mode: bool = false

# --- Geometría calculada ---
var _joy_home: Vector2 = Vector2.ZERO
var _jump_pos: Vector2 = Vector2.ZERO
var _trail_pos: Vector2 = Vector2.ZERO
var _collapse_pos: Vector2 = Vector2.ZERO
var _pause_pos: Vector2 = Vector2.ZERO
var _gear_pos: Vector2 = Vector2.ZERO
var _button_radius: float = BUTTON_RADIUS
var _small_radius: float = SMALL_RADIUS
var _joy_radius: float = JOY_BASE_RADIUS
var _joy_max_distance: float = JOY_MAX_DISTANCE
var _movement_on_left: bool = true

# --- Estado de los toques ---
var _joy_index: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_value: float = 0.0
## índice de toque -> acción que está manteniendo.
var _touch_actions: Dictionary[int, StringName] = {}
## Frame de física en el que se pulsó cada acción.
var _pressed_frames: Dictionary[StringName, int] = {}
## Acciones que el dedo ya ha soltado pero que aún no se pueden liberar.
var _pending_releases: Dictionary[StringName, bool] = {}

# --- Reconocedor de gestos (una mano y joystick + toques) ---
var _gesture_index: int = -1
var _gesture_origin: Vector2 = Vector2.ZERO
var _gesture_start_ms: int = 0
var _gesture_moved: bool = false
## Si este gesto ademas mueve al jugador. Solo en el esquema de una mano.
var _gesture_moves_axis: bool = false
## Un gesto que ya disparo un swipe no debe contar tambien como toque al levantar.
var _gesture_consumed: bool = false
var _last_tap_ms: int = 0

# --- Modo de recolocación ---
var _edit_target: StringName = &""
var _edit_grab_offset: Vector2 = Vector2.ZERO

var _player: Player = null

## Último estado modal observado. Los menús pueden abrirse en respuesta al press
## táctil, antes de que llegue el release del mismo dedo.
var _modal_was_open: bool = false

func _ready() -> void:
	add_to_group(&"touch_controls")
	layer = 90
	transform = Transform2D.IDENTITY.scaled(Vector2.ONE * UiTheme.UI_SCALE)
	# Los controles siguen respondiendo con el juego en pausa para poder abrir
	# ajustes y volver.
	process_mode = Node.PROCESS_MODE_ALWAYS

	_active = DisplayServer.is_touchscreen_available() or force_visible
	_modal_was_open = GameManager.modal_open
	EventBus.settings_changed.connect(_on_settings_changed)
	get_viewport().size_changed.connect(_layout)

	_layout()
	_apply_visibility()

func _on_settings_changed(_section: StringName) -> void:
	_layout()
	# Y la visibilidad, no solo la posición. Faltaba: al cambiar de esquema desde
	# opciones se recolocaban los controles pero los botones del esquema anterior se
	# quedaban en pantalla hasta el siguiente cambio de escena. No daba ningún error;
	# simplemente se veían controles que ya no hacían nada.
	_apply_visibility()

# ---------------------------------------------------------------------------
# Distribución
# ---------------------------------------------------------------------------

## §5.2: un único conmutador intercambia los dos lados completos. El valor por
## defecto es la convención estándar (movimiento a la izquierda) porque la
## mayoría de jugadores nota lo contrario como incómodo; la disposición invertida
## está a un toque para quien la prefiera.
func _layout() -> void:
	var rect: Rect2 = _safe_rect()
	var s: float = maxf(Settings.touch_scale, 0.5)

	_button_radius = BUTTON_RADIUS * s
	_small_radius = SMALL_RADIUS * s
	_joy_radius = JOY_BASE_RADIUS * s
	# El recorrido sale de los ajustes y no de la constante: es una de las dos
	# palancas del tacto del joystick (la otra es la curva) y hay que poder afinarla
	# con el móvil en la mano, no recompilando.
	_joy_max_distance = clampf(Settings.joystick_travel, 12.0, 40.0) * s
	_movement_on_left = not Settings.left_handed

	var move_side: float = -1.0 if _movement_on_left else 1.0
	var action_side: float = -move_side

	_jump_pos = _bottom_anchor(rect, action_side, Vector2(30.0, 30.0) * s) + Settings.buttons_offset
	_trail_pos = _bottom_anchor(rect, action_side, Vector2(68.0, 44.0) * s) + Settings.buttons_offset
	_collapse_pos = _bottom_anchor(rect, action_side, Vector2(28.0, 74.0) * s) + Settings.buttons_offset
	_joy_home = _bottom_anchor(rect, move_side, Vector2(42.0, 38.0) * s) + Settings.joystick_offset
	_pause_pos = _top_anchor(rect, action_side, Vector2(14.0, 13.0) * s)
	_gear_pos = _top_anchor(rect, action_side, Vector2(40.0, 13.0) * s)

	_joy_base.position = _joy_home
	_joy_knob.position = _joy_home
	_btn_jump.position = _jump_pos
	_btn_trail.position = _trail_pos
	_btn_collapse.position = _collapse_pos
	_btn_pause.position = _pause_pos
	_btn_gear.position = _gear_pos

	var sprite_scale: Vector2 = Vector2(s, s)
	for sprite: Sprite2D in [_joy_base, _joy_knob, _btn_jump, _btn_trail,
			_btn_collapse, _btn_pause, _btn_gear]:
		sprite.scale = sprite_scale

	_apply_opacity()

func _bottom_anchor(rect: Rect2, side: float, inset: Vector2) -> Vector2:
	var x: float = rect.end.x - inset.x if side > 0.0 else rect.position.x + inset.x
	return Vector2(x, rect.end.y - inset.y - BOTTOM_SAFE)

func _top_anchor(rect: Rect2, side: float, inset: Vector2) -> Vector2:
	var x: float = rect.end.x - inset.x if side > 0.0 else rect.position.x + inset.x
	return Vector2(x, rect.position.y + inset.y)

## Área segura obligatoria (§3.2 y §7): en móviles con notch o barra de gestos,
## los controles no pueden quedar debajo del recorte.
##
## Solo se consulta en móvil: en escritorio get_display_safe_area() devuelve la
## pantalla entera y no la ventana, así que daría un rectángulo sin sentido.
func _safe_rect() -> Rect2:
	return SafeArea.get_logical_rect(get_viewport())

func _apply_opacity() -> void:
	var alpha: float = clampf(Settings.touch_opacity, 0.15, 1.0)
	for sprite: Sprite2D in [_joy_base, _btn_jump, _btn_trail, _btn_collapse,
			_btn_pause, _btn_gear]:
		sprite.modulate.a = alpha
	# El pomo se ve algo más: es el elemento que da realimentación de posición.
	_joy_knob.modulate.a = clampf(alpha + 0.25, 0.0, 1.0)

func _apply_visibility() -> void:
	visible = _active
	if not _active:
		_release_everything()
		return
	# Qué se dibuja en cada esquema. Pausa y ajustes siempre: son necesarios.
	#
	#                joystick   botones salto/sendero
	#   TWO_THUMBS      sí            sí
	#   ONE_HAND        no            no   (toda la pantalla son gestos)
	#   JOY_AND_TAPS    sí            no   (un lado mueve, el otro son gestos)
	var scheme: int = Settings.control_scheme
	var has_joystick: bool = scheme != Settings.ControlScheme.ONE_HAND
	var has_buttons: bool = scheme == Settings.ControlScheme.TWO_THUMBS
	_joy_base.visible = has_joystick
	_joy_knob.visible = has_joystick
	_btn_jump.visible = has_buttons
	_btn_trail.visible = has_buttons

## Fuerza la visibilidad en escritorio (atajo de desarrollo).
func set_forced(force: bool) -> void:
	force_visible = force
	_active = DisplayServer.is_touchscreen_available() or force_visible
	_apply_visibility()

func is_active() -> bool:
	return _active

# ---------------------------------------------------------------------------
# Entrada táctil
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _active:
		return
	_sync_modal_state()
	# Con un panel modal abierto los toques son suyos, no del juego. La excepción
	# es el modo recolocar, que se activa DESDE el panel y necesita el arrastre.
	# Los releases sí se dejan pasar: el modal puede haberse abierto entre press y
	# release, y tragárselos dejaría acciones sintéticas pulsadas para siempre.
	if GameManager.modal_open and not _edit_mode:
		if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
			_handle_touch(event as InputEventScreenTouch)
		return
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)
	# El engranaje abre OptionsMenu de forma síncrona desde `_press_action`.
	# Detectarlo aquí libera el resto de dedos en el mismo ciclo de input.
	_sync_modal_state()

func _handle_touch(event: InputEventScreenTouch) -> void:
	var logical_position: Vector2 = event.position / UiTheme.UI_SCALE
	if event.pressed:
		_on_press(event.index, logical_position)
	else:
		_on_release(event.index, logical_position)

func _on_press(index: int, position: Vector2) -> void:
	if _edit_mode:
		_begin_edit(index, position)
		return

	var action: StringName = _button_at(position)
	if action != &"":
		_press_action(index, action)
		get_viewport().set_input_as_handled()
		return

	match Settings.control_scheme:
		Settings.ControlScheme.ONE_HAND:
			# Toda la pantalla es superficie de gestos.
			_begin_gesture(index, position, true)
		Settings.ControlScheme.JOY_AND_TAPS:
			# Un lado mueve con joystick, el otro son gestos. El axis lo lleva el
			# joystick, así que el gesto NO toca el movimiento.
			if _in_movement_zone(position):
				_begin_joystick(index, position)
			elif position.y >= TOP_STRIP:
				_begin_gesture(index, position, false)
		_:
			if _in_movement_zone(position):
				_begin_joystick(index, position)

func _on_release(index: int, position: Vector2) -> void:
	if _edit_mode:
		_end_edit(index)
		return
	if index == _joy_index:
		_end_joystick()
		return
	if index == _gesture_index:
		_end_gesture(position)
		return
	if _touch_actions.has(index):
		_release_action(index)

func _handle_drag(event: InputEventScreenDrag) -> void:
	var logical_position: Vector2 = event.position / UiTheme.UI_SCALE
	if _edit_mode:
		_update_edit(event.index, logical_position)
		return
	if event.index == _joy_index:
		_update_joystick(logical_position)
	elif event.index == _gesture_index:
		_update_gesture(logical_position)

# ---------------------------------------------------------------------------
# Botones
# ---------------------------------------------------------------------------

## Devuelve la acción del botón que hay en `position`, o "" si no hay ninguno.
## Se comprueban de arriba abajo en orden de dibujado.
func _button_at(position: Vector2) -> StringName:
	if _hit(position, _pause_pos, _small_radius):
		return &"pause"
	if _hit(position, _gear_pos, _small_radius):
		return &"settings"
	if _btn_collapse.visible and _hit(position, _collapse_pos, _button_radius):
		return &"collapse"
	if _btn_jump.visible and _hit(position, _jump_pos, _button_radius):
		return &"jump"
	if _btn_trail.visible and _hit(position, _trail_pos, _button_radius):
		return &"trail"
	return &""

func _hit(position: Vector2, center: Vector2, radius: float) -> bool:
	return position.distance_to(center) <= radius + TOUCH_PAD

## Vibración corta y distinta por acción (§5.5).
func _press_action(index: int, action: StringName) -> void:
	_touch_actions[index] = action
	match action:
		&"jump":
			_press_input(&"jump")
			GameManager.haptic(12, 0.25)
		&"trail":
			_press_input(&"trail")
			GameManager.haptic(16, 0.35)
		&"collapse":
			# Equivale a ABAJO + ACCIÓN: las dos acciones se marcan en el mismo
			# frame, que es lo que el jugador comprueba.
			_press_input(&"move_down")
			_press_input(&"trail")
			GameManager.haptic(34, 0.7)
		&"pause":
			_press_input(&"pause")
		&"settings":
			settings_requested.emit()

func _release_action(index: int) -> void:
	var action: StringName = _touch_actions[index]
	_touch_actions.erase(index)
	match action:
		&"collapse":
			_queue_release(&"trail")
			_queue_release(&"move_down")
		&"settings":
			pass
		_:
			_queue_release(action)

func _press_input(action: StringName) -> void:
	Input.action_press(action)
	_pressed_frames[action] = Engine.get_physics_frames()

## Un toque puede empezar y acabar entre dos frames de física. Si se soltase la
## acción de inmediato, is_action_just_pressed() podría no verla nunca y el
## jugador percibiría que "el botón no responde a veces", que es exactamente el
## tipo de fallo que hunde las reseñas. Por eso la liberación se aplaza hasta que
## haya pasado un frame completo desde la pulsación.
func _queue_release(action: StringName) -> void:
	_pending_releases[action] = true

func _physics_process(_delta: float) -> void:
	# PauseMenu abre el modal por polling en otro nodo. TouchControls procesa aun
	# con el árbol pausado, así que esta transición siempre termina limpiándose.
	_sync_modal_state()
	_flush_pending_releases()
	_update_collapse_button()

## Abrir Y cerrar un modal son fronteras de input: ningún press táctil de un lado
## puede cruzarlas y reaparecer como una acción enganchada al otro lado.
func _sync_modal_state() -> void:
	var modal_open: bool = GameManager.modal_open
	if modal_open == _modal_was_open:
		return
	_modal_was_open = modal_open
	_release_everything()

func _flush_pending_releases() -> void:
	if _pending_releases.is_empty():
		return
	var now: int = Engine.get_physics_frames()
	for action: StringName in _pending_releases.keys():
		var pressed_frame: int = int(_pressed_frames.get(action, -100))
		if now > pressed_frame + 1:
			Input.action_release(action)
			_pending_releases.erase(action)
			_pressed_frames.erase(action)

## El botón de derrumbar solo existe cuando tiene sentido: estando de pie sobre
## tu propio sendero.
##
## Desviación consciente de §6.3, que pide ABAJO + ACCIÓN: el joystick de este
## juego no tiene eje vertical (§5.1), así que en táctil no hay "abajo" que
## combinar. Un botón contextual es descubrible, no colisiona con nada y además
## enseña la mecánica al aparecer. Con teclado y mando se sigue usando abajo +
## acción, que es lo natural ahí.
## En los esquemas de gestos no hay botón: se derrumba con swipe abajo, que es el
## mismo gesto y no ocupa pantalla.
func _update_collapse_button() -> void:
	if not _active or Settings.control_scheme != Settings.ControlScheme.TWO_THUMBS:
		_btn_collapse.visible = false
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	_btn_collapse.visible = _player != null and _player.is_standing_on_trail()

# ---------------------------------------------------------------------------
# Joystick flotante
# ---------------------------------------------------------------------------

## Zona de movimiento: la mitad de pantalla del lado del pulgar de movimiento,
## sin la franja superior (pausa y ajustes) ni el borde inferior del sistema.
func _in_movement_zone(position: Vector2) -> bool:
	var rect: Rect2 = Rect2(Vector2.ZERO, UiTheme.logical_view_size(get_viewport()))
	if position.y < TOP_STRIP or position.y > rect.end.y - BOTTOM_SAFE:
		return false
	var middle: float = rect.position.x + rect.size.x * 0.5
	return position.x < middle if _movement_on_left else position.x > middle

## §5.1: FLOTANTE. La base aparece donde el pulgar toca, no en una posición fija.
## Es la diferencia entre acertar sin mirar y tener que buscar el control.
func _begin_joystick(index: int, position: Vector2) -> void:
	_joy_index = index
	_joy_origin = position
	_joy_value = 0.0
	_joy_base.position = position
	_joy_knob.position = position
	_apply_axis(0.0)

func _update_joystick(position: Vector2) -> void:
	var delta: float = position.x - _joy_origin.x
	_joy_value = clampf(delta / _joy_max_distance, -1.0, 1.0)
	_joy_knob.position = Vector2(
			_joy_origin.x + _joy_value * _joy_max_distance, _joy_origin.y)
	_apply_axis(_joy_value)

func _end_joystick() -> void:
	_joy_index = -1
	_joy_value = 0.0
	_joy_base.position = _joy_home
	_joy_knob.position = _joy_home
	_apply_axis(0.0)

## Deadzone y curva de respuesta. La fuerza se reescala fuera de la deadzone para
## que no haya un salto brusco de 0 a 0,08 al cruzar el umbral.
##
## Hasta CT01 la respuesta era estrictamente LINEAL, como pedía §5.1. En pruebas de
## mano resultó demasiado sensible: con el joystick a media inclinación ya se iba
## casi a tope, así que caminar despacio hasta el borde de una plataforma era
## imposible y todo el juego se sentía nervioso.
##
## La curva (`joystick_curve`, por defecto 1,7) resuelve eso SIN tocar la velocidad
## punta, que es importante: bajar `move_speed` acortaría el salto con carrerilla y
## los fosos de 3 tiles ya diseñados dejarían de ser cruzables. Con exponente 1,7,
## medio recorrido da ~31% de velocidad en vez del 50%, y el tope sigue siendo el
## mismo cuando el pulgar llega al final.
##
## Con `joystick_curve = 1.0` se recupera exactamente el comportamiento anterior.
func _apply_axis(value: float) -> void:
	var deadzone: float = clampf(Settings.joystick_deadzone, 0.0, 0.5)
	var magnitude: float = absf(value)
	if magnitude <= deadzone:
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		return

	var strength: float = clampf((magnitude - deadzone) / (1.0 - deadzone), 0.0, 1.0)
	var curve: float = clampf(Settings.joystick_curve, 1.0, 3.0)
	if not is_equal_approx(curve, 1.0):
		strength = pow(strength, curve)
	if value < 0.0:
		Input.action_release(&"move_right")
		Input.action_press(&"move_left", strength)
	else:
		Input.action_release(&"move_left")
		Input.action_press(&"move_right", strength)

# ---------------------------------------------------------------------------
# Gestos: una mano (§5.3) y joystick + toques (CT06)
# ---------------------------------------------------------------------------
##
## El mismo reconocedor de gestos sirve a los dos esquemas, y la única diferencia
## es si además mueve:
##
##   ONE_HAND      toda la pantalla. El arrastre horizontal MUEVE.
##   JOY_AND_TAPS  solo el lado de acciones. El movimiento es del joystick del otro
##                 pulgar, así que aquí el arrastre no toca el eje.
##
## En ambos: toque = sendero, doble toque = salto, swipe arriba = salto,
## swipe abajo = derrumbar.
##
## Aviso honesto sobre el doble toque: para que un toque dispare el sendero sin
## retardo hay que ejecutarlo al soltar, así que un doble toque dispara sendero y
## DESPUÉS salto. La alternativa sería esperar la ventana del doble toque (280 ms)
## antes de cada sendero, y meterle 280 ms de latencia a la acción más repetida del
## juego es peor. Por eso existe también SWIPE ARRIBA para saltar, que es
## instantáneo y no arrastra ese efecto: es la forma recomendada de saltar.

func _begin_gesture(index: int, position: Vector2, moves: bool) -> void:
	_gesture_index = index
	_gesture_origin = position
	_gesture_start_ms = Time.get_ticks_msec()
	_gesture_moved = false
	_gesture_moves_axis = moves
	_gesture_consumed = false

func _update_gesture(position: Vector2) -> void:
	var offset: Vector2 = position - _gesture_origin
	if offset.length() > TAP_MAX_DISTANCE:
		_gesture_moved = true

	if offset.y <= -SWIPE_UP_DISTANCE:
		_press_input(&"jump")
		_queue_release(&"jump")
		# El origen se reancla para no disparar dos saltos con el mismo gesto.
		_gesture_origin = position
		_gesture_consumed = true
		GameManager.haptic(12, 0.25)
		return

	# Swipe ABAJO derrumba. Es el equivalente gestual de ABAJO + ACCIÓN, y solo hace
	# algo si estás de pie sobre tu propio sendero, igual que el botón contextual.
	if offset.y >= SWIPE_UP_DISTANCE and _player_on_own_trail():
		_press_input(&"move_down")
		_press_input(&"trail")
		_queue_release(&"move_down")
		_queue_release(&"trail")
		_gesture_origin = position
		_gesture_consumed = true
		GameManager.haptic(22, 0.5)
		return

	if _gesture_moves_axis:
		_apply_axis(clampf(offset.x / _joy_max_distance, -1.0, 1.0))

func _end_gesture(_position: Vector2) -> void:
	_gesture_index = -1
	if _gesture_moves_axis:
		_apply_axis(0.0)

	var duration: int = Time.get_ticks_msec() - _gesture_start_ms
	# Un gesto que ya disparó un swipe no vuelve a contar como toque al levantar.
	if _gesture_consumed or _gesture_moved or duration > TAP_MAX_MS:
		return

	var now: int = Time.get_ticks_msec()
	if now - _last_tap_ms <= DOUBLE_TAP_MS:
		_press_input(&"jump")
		_queue_release(&"jump")
		GameManager.haptic(12, 0.25)
		_last_tap_ms = 0
		return

	_last_tap_ms = now
	_press_input(&"trail")
	_queue_release(&"trail")
	GameManager.haptic(16, 0.35)

## Si el jugador está sobre un sendero propio: lo mismo que decide si el botón
## contextual de derrumbar se muestra.
func _player_on_own_trail() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	return _player != null and _player.is_standing_on_trail()

# ---------------------------------------------------------------------------
# Recolocación por arrastre (§5.3)
# ---------------------------------------------------------------------------

func set_edit_mode(enabled: bool) -> void:
	_edit_mode = enabled
	_release_everything()
	# En modo edición se ven todos los controles aunque no toquen jugarse.
	if enabled:
		_btn_collapse.visible = true

func is_edit_mode() -> bool:
	return _edit_mode

func _begin_edit(index: int, position: Vector2) -> void:
	if _hit(position, _joy_home, _joy_radius):
		_edit_target = &"joystick"
		_edit_grab_offset = _joy_home - position
	elif _hit(position, _jump_pos, _button_radius) or _hit(position, _trail_pos, _button_radius) \
			or _hit(position, _collapse_pos, _button_radius):
		_edit_target = &"buttons"
		_edit_grab_offset = _jump_pos - position
	else:
		_edit_target = &""
	_joy_index = index if _edit_target == &"joystick" else -1

func _update_edit(_index: int, position: Vector2) -> void:
	if _edit_target == &"":
		return
	# Se guarda el desplazamiento respecto a la posición base, no la absoluta:
	# así la personalización sobrevive a un cambio de resolución o de zurdo.
	var rect: Rect2 = _safe_rect()
	if _edit_target == &"joystick":
		var desired: Vector2 = position + _edit_grab_offset
		Settings.joystick_offset += desired - _joy_home
		Settings.joystick_offset = _clamp_offset(Settings.joystick_offset, rect)
	else:
		var desired_buttons: Vector2 = position + _edit_grab_offset
		Settings.buttons_offset += desired_buttons - _jump_pos
		Settings.buttons_offset = _clamp_offset(Settings.buttons_offset, rect)
	_layout()

func _clamp_offset(offset: Vector2, rect: Rect2) -> Vector2:
	var limit: Vector2 = rect.size * 0.45
	return Vector2(clampf(offset.x, -limit.x, limit.x), clampf(offset.y, -limit.y, limit.y))

func _end_edit(_index: int) -> void:
	if _edit_target != &"":
		Settings.commit(&"controls")
	_edit_target = &""

func reset_positions() -> void:
	Settings.joystick_offset = Vector2.ZERO
	Settings.buttons_offset = Vector2.ZERO
	Settings.commit(&"controls")

# ---------------------------------------------------------------------------
# Limpieza
# ---------------------------------------------------------------------------

## Al ocultar los controles o cambiar de esquema hay que soltar TODO: una acción
## que se quede pulsada deja al jugador corriendo solo contra una pared.
func _release_everything() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_down",
			&"jump", &"trail", &"pause"]:
		Input.action_release(action)
	_pressed_frames.clear()
	_pending_releases.clear()
	_touch_actions.clear()
	_joy_index = -1
	_gesture_index = -1
	_joy_value = 0.0
	_joy_base.position = _joy_home
	_joy_knob.position = _joy_home

func _notification(what: int) -> void:
	# Perder el foco con el dedo apoyado no debe dejar el movimiento enganchado
	# (§13: sobrevivir a llamada entrante, minimizar, etc.).
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_everything()

# ---------------------------------------------------------------------------
# Consulta (depuración y pruebas)
# ---------------------------------------------------------------------------

## Posición actual de un control, en unidades lógicas de UI. La usan las pruebas
## y la usará el tutorial sin texto de H8 para señalar el botón correcto.
func get_control_position(which: StringName) -> Vector2:
	match which:
		&"jump":
			return _jump_pos
		&"trail":
			return _trail_pos
		&"collapse":
			return _collapse_pos
		&"pause":
			return _pause_pos
		&"settings":
			return _gear_pos
		&"joystick":
			return _joy_home
	return Vector2.ZERO

## Punto libre dentro de la zona de movimiento, para pruebas y tutoriales.
func get_movement_zone_point() -> Vector2:
	var rect: Rect2 = Rect2(Vector2.ZERO, UiTheme.logical_view_size(get_viewport()))
	var x: float = rect.size.x * 0.25 if _movement_on_left else rect.size.x * 0.75
	return Vector2(rect.position.x + x, rect.end.y - 40.0)

func get_debug_info() -> Dictionary:
	return {
		"active": _active,
		"scheme": ["dos pulgares", "una mano", "joystick + toques"][int(Settings.control_scheme)],
		"handed": "zurdo" if Settings.left_handed else "diestro",
		"joy_value": _joy_value,
		"joy_touch": _joy_index,
		"collapse_visible": _btn_collapse.visible,
		# Los tres botones se exponen porque su visibilidad depende del esquema, y
		# "los botones han desaparecido" fue un fallo real que ninguna sonda medía.
		"jump_visible": _btn_jump.visible,
		"trail_visible": _btn_trail.visible,
		"joystick_visible": _joy_base.visible,
		"edit": _edit_mode,
	}
