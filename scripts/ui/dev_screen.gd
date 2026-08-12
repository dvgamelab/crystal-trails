class_name DevScreen
extends MenuScreen
## Pantalla de desarrollador: calibrar el juego con el móvil en la mano.
##
## Se entra por un código de 4 cifras que se teclea en un teclado numérico DIBUJADO
## en la pantalla, no con el teclado del sistema. Tres motivos, y ninguno es estético:
##   1. En Android el teclado del sistema tapa media pantalla y en horizontal la tapa
##      entera, así que no se vería lo que se está escribiendo.
##   2. Un LineEdit de 8 px de alto es imposible de acertar con el pulgar.
##   3. Con botones propios funciona igual con mando y con teclado, sin código extra.
##
## La navegación es por páginas por el mismo motivo que las opciones: a 320x180 no
## caben veinte filas, y paginar se lee mejor que hacer scroll sobre filas de 13 px.

## Ancho mayor que el resto de menús: aquí las filas llevan etiqueta, valor y dos
## botones, y con 232 px el valor quedaba aplastado.
const DEV_PANEL_WIDTH: float = 292.0
const CODE_LENGTH: int = 4

enum Page {
	LOCKED,      ## teclado numérico
	MAIN,
	MOVEMENT,    ## PlayerStats en vivo
	TRAILS,      ## TrailStats en vivo
	TOUCH,       ## sensibilidad, recorrido, esquema
	VIDEO,       ## partículas, FPS, hitboxes, escala de tiempo
	RULES,       ## cristales, vidas, invulnerable, velocidades
	JUMP_TO,     ## ir a un nivel
	ACTIONS,     ## atajos destructivos
	CONFIRM_RESET, ## confirmación de "reiniciar progreso"
	DIAGNOSTICS, ## medidas en vivo
}

var _page: Page = Page.LOCKED
var _code: String = ""
var _code_label: Label
var _status_label: Label
var _diagnostics: Label

func _ready() -> void:
	panel_top = 6.0
	panel_bottom = 174.0
	# Catorce valores de movimiento no caben en un panel de 168 px. Con scroll caben
	# todos y el pie con "volver" se queda fijo abajo.
	scroll_rows = true
	super()

## Se ensancha el marco después de que la base lo haya construido: es más simple que
## parametrizar PANEL_WIDTH en las siete pantallas que no lo necesitan.
func _build_frame() -> void:
	super()
	var frame: PanelContainer = _find_frame()
	if frame != null:
		frame.offset_left = -round(DEV_PANEL_WIDTH * 0.5)
		frame.offset_right = round(DEV_PANEL_WIDTH * 0.5)

func _find_frame() -> PanelContainer:
	for child: Node in _root.get_children():
		if child is PanelContainer:
			return child as PanelContainer
	return null

## El retroceso sube una página; desde la principal (o desde el teclado del código)
## cierra. Igual que el botón "Volver" de cada página.
func go_back() -> void:
	if _page == Page.MAIN or _page == Page.LOCKED:
		close()
		return
	# Retroceder desde la confirmación es CANCELAR, y tiene que volver a Acciones, no
	# saltar a la principal: salir de una pregunta destructiva por la puerta de atrás no
	# puede dejar al usuario en otro sitio del que venía.
	if _page == Page.CONFIRM_RESET:
		_show_page(Page.ACTIONS)
		return
	_show_page(Page.MAIN)

func _build_content() -> void:
	_show_page(Page.LOCKED if not DevTools.unlocked else Page.MAIN)

func open() -> void:
	# Siempre se vuelve a pedir el código al abrir si no está desbloqueado en esta
	# sesión. Y si lo está, se entra directo: pedirlo dos veces solo molesta.
	_code = ""
	_show_page(Page.MAIN if DevTools.unlocked else Page.LOCKED)
	super()

func _show_page(page: Page) -> void:
	_page = page
	clear_rows()
	_code_label = null
	_status_label = null
	_diagnostics = null

	match page:
		Page.LOCKED: _build_locked()
		Page.MAIN: _build_main()
		Page.MOVEMENT: _build_stats_page(&"DEV_MOVEMENT", &"player", DevTools.PLAYER_FIELDS)
		Page.TRAILS: _build_stats_page(&"DEV_TRAILS", &"trail", DevTools.TRAIL_FIELDS)
		Page.TOUCH: _build_touch()
		Page.VIDEO: _build_video()
		Page.RULES: _build_rules()
		Page.JUMP_TO: _build_jump_to()
		Page.ACTIONS: _build_actions()
		Page.CONFIRM_RESET: _build_confirm_reset()
		Page.DIAGNOSTICS: _build_diagnostics()

	refresh()
	if _first_button != null:
		_first_button.grab_focus()

# ---------------------------------------------------------------------------
# Código de acceso
# ---------------------------------------------------------------------------

func _build_locked() -> void:
	set_title(&"DEV_TITLE")
	add_text(tr(&"DEV_ENTER_CODE"), UiTheme.TEXT_DIM, true)

	_code_label = add_text("____", UiTheme.TEXT_ACCENT, true)

	# Tres filas de teclas: 1-5, 6-0, borrar/aceptar. En horizontal caben de sobra y
	# se alcanzan las diez con el pulgar sin mover la mano.
	_add_keys(["1", "2", "3", "4", "5"])
	_add_keys(["6", "7", "8", "9", "0"])

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_rows.add_child(row)
	_add_key_button(row, tr(&"DEV_DELETE"), func() -> void:
		_code = _code.substr(0, maxi(_code.length() - 1, 0))
		_update_code_label(), 84.0)
	_add_key_button(row, tr(&"DEV_ENTER"), _submit_code, 84.0)

	_status_label = add_text("", Color(1.0, 0.5, 0.45), true)
	add_spacer()
	add_footer_action(&"UI_BACK", close)

func _add_keys(keys: Array) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	_rows.add_child(row)
	for key: String in keys:
		_add_key_button(row, key, func() -> void: _type(key), 32.0)

func _add_key_button(row: HBoxContainer, text: String, action: Callable,
		width: float) -> void:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, UiTheme.ROW_HEIGHT + 3.0)
	button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_move")
		action.call())
	row.add_child(button)
	if _first_button == null:
		_first_button = button

func _type(digit: String) -> void:
	if _code.length() >= CODE_LENGTH:
		return
	_code += digit
	_update_code_label()
	# Se valida solo al completar las 4 cifras: así no hace falta pulsar aceptar y
	# tampoco se puede sondear cifra a cifra viendo cuándo cambia algo.
	if _code.length() == CODE_LENGTH:
		_submit_code()

func _update_code_label() -> void:
	if _code_label == null:
		return
	# Se muestran puntos y no las cifras: alguien puede estar mirando.
	var shown: String = ""
	for i: int in CODE_LENGTH:
		shown += "*" if i < _code.length() else "_"
	_code_label.text = shown

func _submit_code() -> void:
	if DevTools.try_unlock(_code):
		AudioManager.play_sfx(&"secret_unlock")
		_show_page(Page.MAIN)
		return
	_code = ""
	_update_code_label()
	AudioManager.play_sfx(&"secret_fail")
	if _status_label != null:
		_status_label.text = tr(&"DEV_WRONG_CODE")

# ---------------------------------------------------------------------------
# Menú principal
# ---------------------------------------------------------------------------

func _build_main() -> void:
	set_title(&"DEV_TITLE")

	# Aviso permanente y deliberadamente visible: jugar con valores tocados y sacar
	# conclusiones sobre "el juego" es el error más fácil de cometer aquí.
	if DevTools.has_overrides():
		add_text(tr(&"DEV_OVERRIDES_ACTIVE"), Color(1.0, 0.72, 0.4), true)

	add_action(&"DEV_MOVEMENT", func() -> void: _show_page(Page.MOVEMENT))
	add_action(&"DEV_TRAILS", func() -> void: _show_page(Page.TRAILS))
	add_action(&"DEV_TOUCH", func() -> void: _show_page(Page.TOUCH))
	add_action(&"DEV_VIDEO", func() -> void: _show_page(Page.VIDEO))
	add_action(&"DEV_RULES", func() -> void: _show_page(Page.RULES))
	add_action(&"DEV_JUMP_TO", func() -> void: _show_page(Page.JUMP_TO))
	add_action(&"DEV_DIAGNOSTICS", func() -> void: _show_page(Page.DIAGNOSTICS))
	add_action(&"DEV_ACTIONS", func() -> void: _show_page(Page.ACTIONS))
	add_spacer()
	add_footer_action(&"UI_BACK", close)

# ---------------------------------------------------------------------------
# Páginas de recursos de balance
# ---------------------------------------------------------------------------

## Genera una fila por campo desde la tabla de DevTools. Añadir un valor calibrable
## es añadir una línea a esa tabla, no tocar esta pantalla: es lo que evita que las
## dos listas se desincronicen.
func _build_stats_page(title: StringName, section: StringName, fields: Array) -> void:
	set_title(title)
	for field: Array in fields:
		_add_stat_row(section, String(field[0]), float(field[1]), float(field[2]),
				float(field[3]))
	add_spacer()
	add_footer_action(&"DEV_RESET_PAGE", func() -> void:
		for field: Array in fields:
			DevTools.set_value(section, String(field[0]),
					DevTools.default_of(section, String(field[0])))
		_show_page(_page))
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

func _add_stat_row(section: StringName, key: String, minimum: float, maximum: float,
		step: float) -> void:
	var target: Object = DevTools.player_stats if section == &"player" else DevTools.trail_stats
	# Los enteros se muestran sin decimales: "6" se lee mejor que "6.00" y algunos
	# campos (segment_count, max_simultaneous) son enteros de verdad.
	var integral: bool = target.get(key) is int
	add_stepper(key.replace("_", " "),
		func() -> String:
			var value: Variant = target.get(key)
			var marker: String = "" if _is_default(section, key) else " *"
			return ("%d%s" % [int(value), marker] if integral
					else "%.2f%s" % [float(value), marker]),
		func(delta: float) -> void:
			var current: float = float(target.get(key))
			var next: float = clampf(current + delta * step, minimum, maximum)
			DevTools.set_value(section, key, int(round(next)) if integral else next))

func _is_default(section: StringName, key: String) -> bool:
	var target: Object = DevTools.player_stats if section == &"player" else DevTools.trail_stats
	var current: Variant = target.get(key)
	var original: Variant = DevTools.default_of(section, key)
	if current is float and original is float:
		return is_equal_approx(current as float, original as float)
	return current == original

# ---------------------------------------------------------------------------
# Táctil
# ---------------------------------------------------------------------------

func _build_touch() -> void:
	set_title(&"DEV_TOUCH")

	add_stepper(&"DEV_JOY_CURVE",
		func() -> String: return "%.2f" % Settings.joystick_curve,
		func(delta: float) -> void:
			Settings.joystick_curve = clampf(Settings.joystick_curve + delta * 0.1, 1.0, 3.0)
			Settings.commit(&"controls"))
	add_text(tr(&"DEV_JOY_CURVE_NOTE"), UiTheme.TEXT_DIM)

	add_stepper(&"DEV_JOY_TRAVEL",
		func() -> String: return "%d px" % int(Settings.joystick_travel),
		func(delta: float) -> void:
			Settings.joystick_travel = clampf(Settings.joystick_travel + delta * 2.0, 12.0, 40.0)
			Settings.commit(&"controls"))

	add_stepper(&"DEV_DEADZONE",
		func() -> String: return "%d%%" % int(round(Settings.joystick_deadzone * 100.0)),
		func(delta: float) -> void:
			Settings.joystick_deadzone = clampf(
					Settings.joystick_deadzone + delta * 0.01, 0.0, 0.3)
			Settings.commit(&"controls"))

	add_toggle(&"DEV_SCHEME",
		func() -> String: return _scheme_name(),
		func() -> void:
			Settings.control_scheme = int(Settings.control_scheme + 1) % 3
			Settings.commit(&"controls"))

	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

func _scheme_name() -> String:
	match Settings.control_scheme:
		Settings.ControlScheme.ONE_HAND: return tr(&"OPT_ONE_HAND")
		Settings.ControlScheme.JOY_AND_TAPS: return tr(&"OPT_JOY_TAPS")
		_: return tr(&"OPT_TWO_THUMBS")

# ---------------------------------------------------------------------------
# Vídeo y rendimiento
# ---------------------------------------------------------------------------

func _build_video() -> void:
	set_title(&"DEV_VIDEO")

	add_toggle(&"DEV_PARTICLES",
		func() -> String: return _on_off(DevTools.particles_enabled),
		func() -> void: DevTools.set_value(&"", "particles_enabled",
				not DevTools.particles_enabled))

	add_toggle(&"DEV_SHOW_FPS",
		func() -> String: return _on_off(DevTools.show_fps),
		func() -> void: DevTools.set_value(&"", "show_fps", not DevTools.show_fps))

	add_toggle(&"DEV_SHOW_HITBOXES",
		func() -> String: return _on_off(DevTools.show_hitboxes),
		func() -> void: DevTools.set_value(&"", "show_hitboxes",
				not DevTools.show_hitboxes))

	add_toggle(&"DEV_VSYNC",
		func() -> String: return _on_off(DevTools.vsync_enabled),
		func() -> void: DevTools.set_value(&"", "vsync_enabled",
				not DevTools.vsync_enabled))

	# Limitar los FPS es la forma de comprobar cómo se siente el juego en un móvil
	# de gama baja sin tener uno delante.
	add_stepper(&"DEV_FPS_LIMIT",
		func() -> String: return tr(&"DEV_USE_PLAYER_FPS") if DevTools.fps_limit <= 0 \
				else "%d" % DevTools.fps_limit,
		func(delta: float) -> void:
			var steps: Array[int] = [0, 30, 45, 60, 90, 120]
			var index: int = maxi(steps.find(DevTools.fps_limit), 0)
			index = clampi(index + int(delta), 0, steps.size() - 1)
			DevTools.set_value(&"", "fps_limit", steps[index]))

	add_stepper(&"DEV_TIME_SCALE",
		func() -> String: return "%.2fx" % DevTools.time_scale,
		func(delta: float) -> void:
			DevTools.set_value(&"", "time_scale",
					clampf(DevTools.time_scale + delta * 0.1, 0.2, 2.0)))

	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

# ---------------------------------------------------------------------------
# Reglas
# ---------------------------------------------------------------------------

func _build_rules() -> void:
	set_title(&"DEV_RULES")

	add_toggle(&"DEV_REQUIRE_CRYSTALS",
		func() -> String: return _on_off(DevTools.require_all_crystals),
		func() -> void: DevTools.set_value(&"", "require_all_crystals",
				not DevTools.require_all_crystals))
	add_text(tr(&"DEV_REQUIRE_CRYSTALS_NOTE"), UiTheme.TEXT_DIM)

	add_stepper(&"DEV_LIVES",
		func() -> String: return "%d" % DevTools.starting_lives,
		func(delta: float) -> void:
			DevTools.set_value(&"", "starting_lives",
					clampi(DevTools.starting_lives + int(delta), 1, 9)))

	add_toggle(&"DEV_INVINCIBLE",
		func() -> String: return _on_off(DevTools.invincible),
		func() -> void: DevTools.set_value(&"", "invincible", not DevTools.invincible))
	add_text(tr(&"DEV_INVINCIBLE_NOTE"), UiTheme.TEXT_DIM)

	add_toggle(&"DEV_INFINITE_TRAILS",
		func() -> String: return _on_off(DevTools.infinite_trails),
		func() -> void: DevTools.set_value(&"", "infinite_trails",
				not DevTools.infinite_trails))

	add_stepper(&"DEV_ENEMY_SPEED",
		func() -> String: return "%.2fx" % DevTools.enemy_speed,
		func(delta: float) -> void:
			DevTools.set_value(&"", "enemy_speed",
					clampf(DevTools.enemy_speed + delta * 0.1, 0.0, 3.0)))

	add_stepper(&"DEV_TIDE_SPEED",
		func() -> String: return "%.2fx" % DevTools.tide_speed,
		func(delta: float) -> void:
			DevTools.set_value(&"", "tide_speed",
					clampf(DevTools.tide_speed + delta * 0.1, 0.0, 3.0)))

	add_toggle(&"DEV_UNLOCK_ALL",
		func() -> String: return _on_off(DevTools.unlock_all_levels),
		func() -> void: DevTools.set_value(&"", "unlock_all_levels",
				not DevTools.unlock_all_levels))

	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

# ---------------------------------------------------------------------------
# Saltar a un nivel
# ---------------------------------------------------------------------------

func _build_jump_to() -> void:
	set_title(&"DEV_JUMP_TO")
	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		add_text(tr(&"UI_NO_LEVELS"), UiTheme.TEXT_DIM, true)
		add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))
		return

	for i: int in sequence.size():
		var config: LevelConfig = sequence.get_level(i)
		if config == null:
			continue
		# Aquí se entra a cualquier nivel, desbloqueado o no: es el atajo que
		# convierte "probar el jefe" en dos toques en vez de ocho niveles.
		var button: Button = add_action(&"", func() -> void:
			close()
			GameManager.start_level_from_config(config))
		button.text = "%d. %s" % [i + 1, tr(config.name_key)]

	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

# ---------------------------------------------------------------------------
# Acciones
# ---------------------------------------------------------------------------

func _build_actions() -> void:
	set_title(&"DEV_ACTIONS")

	add_action(&"DEV_RESET_TUTORIAL", func() -> void:
		(SaveSystem.get_data()["tutorial"] as Dictionary).clear()
		SaveSystem.save_game()
		_flash_status(tr(&"DEV_DONE")))

	add_action(&"DEV_UNLOCK_LEVELS", func() -> void:
		var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
		progress["unlocked_levels"] = GameManager.sequence.size() if GameManager.sequence != null else 1
		SaveSystem.save_game()
		_flash_status(tr(&"DEV_DONE")))

	add_action(&"DEV_CLEAR_RECORDS", func() -> void:
		(SaveSystem.get_data()["records"] as Dictionary).clear()
		(SaveSystem.get_data()["secrets"] as Dictionary).clear()
		SaveSystem.save_game()
		_flash_status(tr(&"DEV_DONE")))

	# Recordatorios en minutos. Va en Acciones y no en Reglas porque no cambia cómo se
	# juega: cambia cuánto hay que esperar para comprobar una cosa.
	add_toggle(&"DEV_REMINDER_TEST",
		func() -> String: return tr(&"OPT_ON") if DevTools.reminder_test_mode \
				else tr(&"OPT_OFF"),
		func() -> void:
			DevTools.reminder_test_mode = not DevTools.reminder_test_mode
			DevTools.save_config()
			_flash_status(tr(&"DEV_REMINDER_TEST_HINT")))

	add_action(&"DEV_RESET_CALIBRATION", func() -> void:
		DevTools.reset_all()
		_flash_status(tr(&"DEV_DONE"))
		_show_page(Page.ACTIONS))

	# Borrar la partida va al final y separado: es lo único de aquí que no se puede
	# deshacer, y tenerlo pegado a los demás lo convertiría en un accidente.
	#
	# ES UNA SOLA ACCIÓN Y PIDE CONFIRMACIÓN. Antes había un `DEV_WIPE_SAVE` que
	# borraba la partida al primer toque, en una lista donde todo lo demás se deshace.
	# Añadir al lado un «reiniciar progreso» con pregunta habría dejado dos botones que
	# hacen lo mismo y solo uno preguntando: el usuario acaba pulsando el que no debe.
	add_spacer()
	add_text(tr(&"DEV_DANGER"), Color(1.0, 0.55, 0.45))
	add_action(&"DEV_RESET_PROGRESS", func() -> void:
		_show_page(Page.CONFIRM_RESET))

	_status_label = add_text("", UiTheme.TEXT_ACCENT, true)
	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))


## Confirmación de «reiniciar progreso».
##
## Es una PÁGINA y no un diálogo emergente por dos razones prácticas: el resto del modo
## de desarrollador ya se navega por páginas, así que funciona igual con pulgar, mando y
## teclado sin código nuevo; y a 320×180 un diálogo encima de un panel de 292 px de
## ancho no cabe sin taparlo entero, que es exactamente cuando la gente pulsa a ciegas.
##
## CANCELAR va PRIMERO y es el que recibe el foco. En una pregunta destructiva, el
## botón que el mando tiene ya seleccionado no puede ser el que borra.
func _build_confirm_reset() -> void:
	set_title(&"DEV_RESET_PROGRESS")
	add_text(tr(&"DEV_RESET_CONFIRM"), UiTheme.TEXT, true)
	add_text(tr(&"DEV_RESET_CONFIRM_DETAIL"), UiTheme.TEXT_DIM, true)
	add_spacer()

	add_action(&"UI_CANCEL", func() -> void:
		AudioManager.play_sfx(&"ui_back")
		_show_page(Page.ACTIONS))

	add_text(tr(&"DEV_DANGER"), Color(1.0, 0.55, 0.45))
	add_action(&"DEV_RESET_CONFIRM_ACCEPT", func() -> void:
		# Solo el progreso. `DevTools.reset_all()` NO se llama aquí a propósito: la
		# calibración de desarrollador no es progreso de partida, y borrarla obligaría a
		# reajustar el juego cada vez que se quiere probar la campaña desde cero, que es
		# justo lo contrario de lo que esta herramienta existe para permitir.
		GameManager.reset_progress()
		_show_page(Page.ACTIONS)
		_flash_status(tr(&"DEV_RESET_DONE")))

	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.ACTIONS))

func _flash_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text
	AudioManager.play_sfx(&"ui_accept")

# ---------------------------------------------------------------------------
# Diagnóstico
# ---------------------------------------------------------------------------

func _build_diagnostics() -> void:
	set_title(&"DEV_DIAGNOSTICS")
	_diagnostics = add_text("", UiTheme.TEXT_DIM)
	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

func _process(_delta: float) -> void:
	if not visible or _diagnostics == null:
		return
	# Se lee del motor en vivo. Es la única página que se refresca cada frame, y por
	# eso el resto no gasta nada mientras está abierta.
	var lines: Array[String] = [
		"FPS: %d" % Engine.get_frames_per_second(),
		"proceso: %.2f ms" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0),
		"fisica: %.2f ms" % (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0),
		"nodos: %d" % Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"objetos: %d" % Performance.get_monitor(Performance.OBJECT_COUNT),
		"dibujadas: %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"memoria: %.1f MB" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		"resolucion: %s" % str(DisplayServer.window_get_size()),
		"viewport: %s" % str(get_viewport().get_visible_rect().size),
	]

	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		lines.append("jugador: %s" % str(player.global_position.round()))
		lines.append("velocidad: %.1f, %.1f" % [player.velocity.x, player.velocity.y])
	var level: Node = get_tree().get_first_node_in_group(&"level")
	if level != null and level.has_method(&"crystals_remaining"):
		lines.append("cristales pendientes: %d" % int(level.call(&"crystals_remaining")))

	_diagnostics.text = "\n".join(lines)

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _on_off(value: bool) -> String:
	return tr(&"OPT_ON") if value else tr(&"OPT_OFF")
