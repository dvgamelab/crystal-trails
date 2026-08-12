class_name OptionsMenu
extends MenuScreen
## Opciones. Sustituye al panel provisional de H3 y añade audio, accesibilidad,
## idioma y consentimiento de telemetría.
##
## Está dividido en páginas porque a 320x180 no caben veinte filas: el menú
## principal lleva a Audio, Controles, Accesibilidad e Idioma. Dividir es mejor
## que hacer scroll con el pulgar sobre filas de 13 px.
##
## Todo se guarda al instante (§9: autoguardado al cambiar ajustes) y se aplica en
## vivo: cambiar la opacidad de los controles se ve mientras se ajusta.

enum Page { MAIN, VIDEO, AUDIO, CONTROLS, KEYS, ACCESSIBILITY, LANGUAGE, PRIVACY }

const PRIVACY_CONTACT_URI: String = \
		"mailto:dvgamelab@gmail.com?subject=Crystal%20Trails%20-%20Privacidad"

## Idiomas disponibles. Al añadir PT-BR, FR, DE o JA solo se toca esta lista y el
## CSV: nada de código (§7).
const LANGUAGES: Array[Dictionary] = [
	{"code": "", "key": &"OPT_LANGUAGE_SYSTEM"},
	{"code": "es", "key": &"OPT_LANGUAGE_ES"},
	{"code": "en", "key": &"OPT_LANGUAGE_EN"},
]

var _page: Page = Page.MAIN
## Acción cuya tecla se está esperando, o vacío si no hay ninguna.
var _listening: StringName = &""
var _touch_controls: TouchControls

func _build_content() -> void:
	if not AdService.privacy_options_requirement_changed.is_connected(
			_on_ad_privacy_requirement_changed):
		AdService.privacy_options_requirement_changed.connect(
				_on_ad_privacy_requirement_changed)
	_show_page(Page.MAIN)

func bind(controls: TouchControls) -> void:
	_touch_controls = controls
	if controls != null and not controls.settings_requested.is_connected(open):
		controls.settings_requested.connect(open)

func open() -> void:
	_show_page(Page.MAIN)
	super()

func _show_page(page: Page) -> void:
	_page = page
	clear_rows()
	match page:
		Page.MAIN:
			_build_main()
		Page.VIDEO:
			_build_video()
		Page.AUDIO:
			_build_audio()
		Page.CONTROLS:
			_build_controls()
		Page.KEYS:
			_build_keys()
		Page.ACCESSIBILITY:
			_build_accessibility()
		Page.LANGUAGE:
			_build_language()
		Page.PRIVACY:
			_build_privacy()
	refresh()
	if _first_button != null:
		_first_button.grab_focus()

# ---------------------------------------------------------------------------
# Páginas
# ---------------------------------------------------------------------------

## Página de teclas: una fila por acción con su tecla y un botón para cambiarla.
##
## Solo teclado. El mando ya funciona con sus botones de siempre y el móvil tiene los
## controles táctiles, que se reconfiguran en su propia página; reasignar botones de mando
## sería una tercera tabla que mantener para un caso que nadie ha pedido.
func _build_keys() -> void:
	set_title(&"OPT_KEYS")
	for action: StringName in InputRemap.REMAPPABLE:
		var row_action: StringName = action
		add_data_row_action(_action_label(action),
				func() -> String: return _key_text(row_action),
				func() -> void: _start_listening(row_action))

	add_spacer()
	add_footer_action(&"OPT_RESET", func() -> void:
		_confirm(&"UI_CONFIRM_RESET", &"UI_CONFIRM_RESET_DO", func() -> void:
			InputRemap.reset()
			_show_page(Page.KEYS)))
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.CONTROLS))


## Texto de la tecla de una acción, o el aviso de que está esperando una.
func _key_text(action: StringName) -> String:
	if _listening == action:
		return tr(&"OPT_PRESS_KEY")
	return InputRemap.get_key_name(action)


func _action_label(action: StringName) -> String:
	return tr(StringName("ACTION_%s" % String(action).to_upper()))


## Entra en modo escucha: la siguiente tecla que se pulse pasa a ser la de esta acción.
func _start_listening(action: StringName) -> void:
	_listening = action
	refresh()


## Captura la tecla. Va en _input y no en _unhandled_input a propósito: en modo escucha hay
## que quedarse con TODAS las teclas, incluidas las que ya tienen función de menú. Si no,
## intentar asignar la flecha derecha movería el foco en lugar de asignarla.
func _input(event: InputEvent) -> void:
	if _listening == &"":
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()

	var action: StringName = _listening
	_listening = &""

	# Escapar cancela sin cambiar nada. Es la salida que tiene que existir siempre: sin
	# ella, entrar en modo escucha por error obliga a reasignar algo a la fuerza.
	if key.keycode == KEY_ESCAPE:
		refresh()
		return

	var code: int = int(key.physical_keycode if key.physical_keycode != 0 else key.keycode)
	var swapped: StringName = InputRemap.rebind(action, code)
	AudioManager.play_sfx(&"ui_accept")
	_show_page(Page.KEYS)

	# Si hubo intercambio hay que decirlo: cambiar una tecla y que además se te mueva otra
	# sin avisar se lee como que el juego ha hecho algo raro.
	if swapped != &"":
		var notifier: Notifier = get_tree().get_first_node_in_group(&"notifier") as Notifier
		if notifier != null:
			notifier.notify(tr(&"OPT_KEY_SWAPPED") % _action_label(swapped))


## Pantallas a las que esta página puede saltar. Las inyecta quien la crea (el título),
## porque Opciones también vive dentro del nivel y allí no existen.
var _personalization_target: MenuScreen
var _story_target: MenuScreen

func bind_extra_screens(personalization: MenuScreen, story: MenuScreen) -> void:
	_personalization_target = personalization
	_story_target = story

func _build_main() -> void:
	set_title(&"UI_OPTIONS")
	# Personalización e Historia viven aquí desde que el título se quedó en cinco filas
	# (estructura de la referencia del autor). Ninguna de las dos compite con jugar:
	# una es cómo se ve tu partida y la otra se ve una vez.
	if _personalization_target != null:
		add_action(&"UI_PERSONALIZATION", func() -> void:
			close()
			_personalization_target.open())
	if _story_target != null:
		add_action(&"UI_STORY", func() -> void:
			close()
			_story_target.open())
	add_action(&"OPT_VIDEO", func() -> void: _show_page(Page.VIDEO))
	add_action(&"OPT_AUDIO", func() -> void: _show_page(Page.AUDIO))
	add_action(&"OPT_CONTROLS", func() -> void: _show_page(Page.CONTROLS))
	add_action(&"OPT_ACCESSIBILITY", func() -> void: _show_page(Page.ACCESSIBILITY))
	add_action(&"OPT_LANGUAGE", func() -> void: _show_page(Page.LANGUAGE))
	add_spacer()
	add_footer_action(&"UI_BACK", close)

## Página de gráficos (Fase 2 y 16).
##
## Las opciones de ventana y resolución solo se muestran en escritorio: en Android la app
## siempre ocupa la pantalla y ofrecer un selector que no hace nada es peor que no
## ofrecerlo.
##
## La calidad va PRIMERA porque es la que mueve varias cosas de golpe; los ajustes finos
## que vienen después la matizan. Y se explica lo que hace cada preset, porque
## «media/alta» sin más no dice nada.
func _build_video() -> void:
	set_title(&"OPT_VIDEO")

	add_toggle(&"OPT_QUALITY",
		func() -> String: return tr(VideoSettings.quality_key(Settings.quality)),
		func() -> void:
			Settings.quality = (Settings.quality + 1) % VideoSettings.QUALITY_PRESETS.size()
			Settings.commit(&"video"))
	add_text(tr(&"OPT_QUALITY_NOTE"), UiTheme.TEXT_DIM)

	if not OS.has_feature("mobile"):
		add_toggle(&"OPT_SCREEN_MODE",
			func() -> String: return tr(VideoSettings.screen_mode_key(Settings.screen_mode)),
			func() -> void:
				Settings.screen_mode = (Settings.screen_mode + 1) % 3
				Settings.commit(&"video"))

		# La resolución solo tiene sentido en ventana: en pantalla completa la manda el
		# monitor. Se muestra desactivada en lugar de esconderse, para que no parezca
		# que la opción ha desaparecido.
		var windowed: bool = Settings.screen_mode == VideoSettings.ScreenMode.WINDOWED
		if windowed:
			add_stepper(&"OPT_RESOLUTION",
				func() -> String: return VideoSettings.resolution_label(Settings.resolution_index),
				func(delta: float) -> void:
					Settings.resolution_index = clampi(
							Settings.resolution_index + int(delta), 0,
							VideoSettings.RESOLUTIONS.size() - 1)
					Settings.commit(&"video"))
		else:
			add_data_row(tr(&"OPT_RESOLUTION"), tr(&"OPT_RESOLUTION_AUTO"), UiTheme.TEXT_DIM)

	add_toggle(&"OPT_VSYNC",
		func() -> String: return _on_off(Settings.vsync_enabled),
		func() -> void:
			Settings.vsync_enabled = not Settings.vsync_enabled
			Settings.commit(&"video"))

	add_stepper(&"OPT_FPS_LIMIT",
		func() -> String: return tr(&"OPT_UNLIMITED") if Settings.fps_limit <= 0 \
				else "%d" % Settings.fps_limit,
		func(delta: float) -> void:
			var steps: Array[int] = [0, 30, 45, 60, 90, 120, 144]
			var index: int = maxi(steps.find(Settings.fps_limit), 0)
			Settings.fps_limit = steps[clampi(index + int(delta), 0, steps.size() - 1)]
			Settings.commit(&"video"))

	add_stepper(&"OPT_UI_SCALE",
		func() -> String: return "%d%%" % int(round(Settings.ui_scale * 100.0)),
		func(delta: float) -> void:
			Settings.ui_scale = clampf(Settings.ui_scale + delta * 0.25, 0.75, 2.0)
			Settings.commit(&"video"))
	add_text(tr(&"OPT_UI_SCALE_NOTE"), UiTheme.TEXT_DIM)

	add_stepper(&"OPT_PARTICLES",
		func() -> String: return "%d%%" % int(round(Settings.particle_intensity * 100.0)),
		func(delta: float) -> void:
			Settings.particle_intensity = clampf(
					Settings.particle_intensity + delta * 0.25, 0.0, 1.5)
			Settings.commit(&"video"))

	add_stepper(&"OPT_LIGHTING",
		func() -> String: return "%d%%" % int(round(Settings.lighting_intensity * 100.0)),
		func(delta: float) -> void:
			Settings.lighting_intensity = clampf(
					Settings.lighting_intensity + delta * 0.25, 0.0, 1.0)
			Settings.commit(&"video"))

	add_toggle(&"OPT_SHADOWS",
		func() -> String: return _on_off(Settings.shadows_enabled),
		func() -> void:
			Settings.shadows_enabled = not Settings.shadows_enabled
			Settings.commit(&"video"))

	add_toggle(&"OPT_PARALLAX",
		func() -> String: return _on_off(Settings.parallax_enabled),
		func() -> void:
			Settings.parallax_enabled = not Settings.parallax_enabled
			Settings.commit(&"video"))

	# CRT y scanlines DESACTIVADOS por defecto, como pide el prompt. Van al final y con
	# aviso: en un móvil restan legibilidad, que es lo contrario de lo que se busca.
	add_toggle(&"OPT_CRT",
		func() -> String: return _on_off(Settings.crt_enabled),
		func() -> void:
			Settings.crt_enabled = not Settings.crt_enabled
			Settings.commit(&"video"))
	add_toggle(&"OPT_SCANLINES",
		func() -> String: return _on_off(Settings.scanlines_enabled),
		func() -> void:
			Settings.scanlines_enabled = not Settings.scanlines_enabled
			Settings.commit(&"video"))
	add_text(tr(&"OPT_RETRO_FX_NOTE"), UiTheme.TEXT_DIM)

	add_spacer()
	# Preguntando antes: restaurar borra toda la configuración de gráficos que el jugador
	# haya ajustado, y hasta ahora bastaba un toque. Con los dedos encima de la pantalla,
	# un resbalón sobre este botón era cuestión de tiempo.
	add_footer_action(&"OPT_RESET_VIDEO", func() -> void:
		_confirm(&"UI_CONFIRM_RESET", &"UI_CONFIRM_RESET_DO", _on_reset_video))
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

## Pide confirmación si hay diálogo a mano, y si no ejecuta directamente.
##
## El respaldo importa: esta pantalla se usa desde el título y desde la pausa dentro de un
## nivel, y si en alguna de las dos faltase el diálogo, el botón tiene que seguir haciendo
## su trabajo en lugar de quedarse muerto sin decir nada.
func _confirm(question_key: StringName, verb_key: StringName, action: Callable) -> void:
	var dialog: ConfirmDialog = _find_dialog()
	if dialog == null:
		action.call()
		return
	dialog.ask(&"UI_CONFIRM_TITLE", tr(question_key), verb_key, action)

func _find_dialog() -> ConfirmDialog:
	var parent: Node = get_parent()
	while parent != null:
		var found: ConfirmDialog = parent.get_node_or_null("ConfirmDialog") as ConfirmDialog
		if found != null:
			return found
		parent = parent.get_parent()
	return null

func _on_reset_video() -> void:
	Settings.quality = VideoSettings.default_quality()
	Settings.screen_mode = VideoSettings.ScreenMode.WINDOWED
	Settings.resolution_index = 2
	Settings.vsync_enabled = true
	Settings.fps_limit = VideoSettings.default_fps_limit()
	Settings.ui_scale = 1.0
	Settings.particle_intensity = 1.0
	Settings.lighting_intensity = 1.0
	Settings.shadows_enabled = true
	Settings.parallax_enabled = true
	Settings.crt_enabled = false
	Settings.scanlines_enabled = false
	Settings.commit(&"video")
	_show_page(Page.VIDEO)

func _on_off(value: bool) -> String:
	return tr(&"OPT_ON") if value else tr(&"OPT_OFF")

func _build_audio() -> void:
	set_title(&"OPT_AUDIO")
	_add_volume(&"OPT_MASTER_VOLUME",
		func() -> float: return Settings.master_volume,
		func(value: float) -> void: Settings.master_volume = value)
	_add_volume(&"OPT_MUSIC_VOLUME",
		func() -> float: return Settings.music_volume,
		func(value: float) -> void: Settings.music_volume = value)
	_add_volume(&"OPT_SFX_VOLUME",
		func() -> float: return Settings.sfx_volume,
		func(value: float) -> void: Settings.sfx_volume = value)
	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

## Un paso del 10 %: con pasos más finos hacen falta demasiadas pulsaciones y con
## pasos más gruesos no se puede ajustar.
func _add_volume(key: StringName, getter: Callable, setter: Callable) -> void:
	add_stepper(key,
		func() -> String: return "%d%%" % int(round(float(getter.call()) * 100.0)),
		func(delta: float) -> void:
			setter.call(clampf(float(getter.call()) + delta * 0.1, 0.0, 1.0))
			Settings.commit(&"audio")
			# Se oye el resultado al momento: ajustar un volumen a ciegas no
			# tiene sentido.
			AudioManager.play_sfx(&"ui_move"))

func _build_controls() -> void:
	set_title(&"OPT_CONTROLS")

	add_toggle(&"OPT_HANDEDNESS",
		func() -> String: return tr(&"OPT_LEFT_HANDED") if Settings.left_handed else tr(&"OPT_RIGHT_HANDED"),
		func() -> void:
			Settings.left_handed = not Settings.left_handed
			Settings.commit(&"controls"))

	# Selector de los TRES esquemas, no un interruptor de dos. Con la llegada de
	# joystick + toques en CT06, un interruptor binario dejaba el tercero accesible
	# solo desde el modo desarrollador, que no es donde el jugador lo va a buscar.
	#
	# El por defecto es el de botones: se ven, se entienden sin explicación y no hay
	# que descubrir ningún gesto. Los otros dos están a un toque de aquí.
	add_toggle(&"OPT_SCHEME",
		func() -> String: return _scheme_name(),
		func() -> void:
			Settings.control_scheme = int(Settings.control_scheme + 1) % 3
			Settings.commit(&"controls"))
	add_text(tr(&"OPT_SCHEME_NOTE"), UiTheme.TEXT_DIM)

	add_stepper(&"OPT_TOUCH_SIZE",
		func() -> String: return "%d%%" % int(round(Settings.touch_scale * 100.0)),
		func(delta: float) -> void:
			Settings.touch_scale = clampf(Settings.touch_scale + delta * 0.1, 0.7, 1.4)
			Settings.commit(&"controls"))

	add_stepper(&"OPT_TOUCH_OPACITY",
		func() -> String: return "%d%%" % int(round(Settings.touch_opacity * 100.0)),
		func(delta: float) -> void:
			Settings.touch_opacity = clampf(Settings.touch_opacity + delta * 0.1, 0.2, 1.0)
			Settings.commit(&"controls"))

	add_toggle(&"OPT_VIBRATION",
		func() -> String: return tr(&"OPT_ON") if Settings.vibration_enabled else tr(&"OPT_OFF"),
		func() -> void:
			Settings.vibration_enabled = not Settings.vibration_enabled
			Settings.commit(&"controls")
			GameManager.haptic(30, 0.6))

	if _touch_controls != null:
		add_action(&"OPT_MOVE_CONTROLS", _on_move_controls)
	# Las teclas van en su propia página: siete filas más aquí dejarían la de controles con
	# scroll obligatorio, y son cosas distintas —una es cómo se ve el mando táctil, la otra
	# qué tecla hace qué—.
	add_action(&"OPT_KEYS", func() -> void: _show_page(Page.KEYS))
	add_action(&"OPT_RESET", func() -> void:
		_confirm(&"UI_CONFIRM_RESET", &"UI_CONFIRM_RESET_DO", _on_reset_controls))
	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

func _build_accessibility() -> void:
	set_title(&"OPT_ACCESSIBILITY")

	# Poder apagar la sacudida de pantalla no es un lujo: hay gente a la que le
	# provoca mareo, y el juego la usa en cada colapso.
	add_stepper(&"OPT_SCREEN_SHAKE",
		func() -> String: return "%d%%" % int(round(Settings.screen_shake * 100.0)),
		func(delta: float) -> void:
			Settings.screen_shake = clampf(Settings.screen_shake + delta * 0.25, 0.0, 1.0)
			Settings.commit(&"accessibility"))

	# Los fogonazos van aparte del temblor: el mareo por movimiento y la
	# fotosensibilidad son problemas distintos, y quien tenga uno no debería
	# quedarse sin la respuesta visual del otro.
	add_stepper(&"OPT_FLASH",
		func() -> String: return "%d%%" % int(round(Settings.flash_intensity * 100.0)),
		func(delta: float) -> void:
			Settings.flash_intensity = clampf(
					Settings.flash_intensity + delta * 0.25, 0.0, 1.0)
			Settings.commit(&"accessibility"))

	# Consentimiento explícito y revocable, desactivado por defecto (§9).
	add_toggle(&"OPT_TELEMETRY",
		func() -> String: return tr(&"OPT_ON") if Settings.telemetry_enabled else tr(&"OPT_OFF"),
		func() -> void:
			Settings.telemetry_enabled = not Settings.telemetry_enabled
			Settings.commit(&"misc"))
	add_text(tr(&"OPT_TELEMETRY_NOTE"), UiTheme.TEXT_DIM)

	# La política completa siempre está disponible dentro de la app, aunque UMP no
	# necesite mostrar un formulario en la región o la audiencia no reciba anuncios.
	add_action(&"OPT_PRIVACY_POLICY", func() -> void: _show_page(Page.PRIVACY))
	add_text(tr(&"OPT_PRIVACY_POLICY_NOTE"), UiTheme.TEXT_DIM)

	# UMP exige una entrada revocable cuando la regulación aplicable la solicita.
	# No se enseña fuera de esos casos para no ofrecer un botón que no abriría nada.
	if AdService.is_privacy_options_required():
		add_action(&"OPT_AD_PRIVACY", func() -> void:
			AdService.present_privacy_options())
		add_text(tr(&"OPT_AD_PRIVACY_NOTE"), UiTheme.TEXT_DIM)

	# Recordatorios. El interruptor existe AUNQUE el sistema pueda no entregarlos: el
	# jugador tiene que poder decir que no sin salir del juego a buscar los ajustes del
	# teléfono, y apagarlo aquí retira en el acto lo que hubiera en cola.
	add_toggle(&"UI_REMINDERS",
		func() -> String: return tr(&"OPT_ON") if Settings.reminders_enabled \
				else tr(&"OPT_OFF"),
		func() -> void:
			ReminderService.set_enabled(not Settings.reminders_enabled))
	add_text(tr(&"UI_REMINDERS_HINT"), UiTheme.TEXT_DIM)

	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))


func _on_ad_privacy_requirement_changed(_required: bool) -> void:
	if visible and _page == Page.ACCESSIBILITY:
		_show_page(Page.ACCESSIBILITY)


func _build_privacy() -> void:
	set_title(&"OPT_PRIVACY_POLICY")
	var locale: String = TranslationServer.get_locale().to_lower()
	var path: String = "res://legal/privacy_es.txt" if locale.begins_with("es") \
			else "res://legal/privacy_en.txt"
	var policy: String = FileAccess.get_file_as_string(path)
	if policy.is_empty():
		policy = tr(&"OPT_PRIVACY_POLICY_UNAVAILABLE")
	add_text(policy, UiTheme.TEXT)
	add_spacer()
	add_action(&"OPT_PRIVACY_EMAIL", func() -> void:
		var err: Error = OS.shell_open(PRIVACY_CONTACT_URI)
		if err != OK:
			push_warning("OptionsMenu: no se pudo abrir el correo de privacidad (%d)" % err))
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.ACCESSIBILITY))

func _build_language() -> void:
	set_title(&"OPT_LANGUAGE")
	for entry: Dictionary in LANGUAGES:
		var code: String = String(entry["code"])
		var marker: String = " *" if Settings.language == code else ""
		var button: Button = add_action(entry["key"], func() -> void:
			Settings.language = code
			if code == "":
				TranslationServer.set_locale(OS.get_locale())
			else:
				TranslationServer.set_locale(code)
			Settings.commit(&"misc")
			# La pantalla se reconstruye: los textos ya cargados no se traducen
			# solos, y dejarlos en el idioma anterior se ve como un bug.
			_show_page(Page.LANGUAGE))
		button.text = tr(entry["key"]) + marker
	add_spacer()
	add_footer_action(&"UI_BACK", func() -> void: _show_page(Page.MAIN))

# ---------------------------------------------------------------------------
# Acciones de controles
# ---------------------------------------------------------------------------

## Modo recolocar: el panel se aparta para poder arrastrar los controles.
func _on_move_controls() -> void:
	if _touch_controls == null:
		return
	_touch_controls.set_edit_mode(true)
	clear_rows()
	set_title(&"OPT_MOVE_CONTROLS")
	add_text(tr(&"OPT_MOVE_CONTROLS_HINT"), UiTheme.TEXT_ACCENT, true)
	add_spacer()
	add_action(&"UI_DONE", func() -> void:
		_touch_controls.set_edit_mode(false)
		_root.modulate.a = 1.0
		_show_page(Page.CONTROLS))
	# Casi transparente: hay que ver dónde se sueltan los controles.
	_root.modulate.a = 0.25
	if _first_button != null:
		_first_button.grab_focus()

## El retroceso sube una página; solo cierra estando ya en la principal. Es lo mismo
## que hace el botón "Volver" de cada página, y tenerlos de acuerdo importa.
func go_back() -> void:
	if _page == Page.MAIN:
		close()
		return
	_show_page(Page.MAIN)

func _scheme_name() -> String:
	match Settings.control_scheme:
		Settings.ControlScheme.ONE_HAND: return tr(&"OPT_ONE_HAND")
		Settings.ControlScheme.JOY_AND_TAPS: return tr(&"OPT_JOY_TAPS")
		_: return tr(&"OPT_TWO_THUMBS")

func _on_reset_controls() -> void:
	Settings.touch_scale = 1.0
	Settings.touch_opacity = 0.5
	Settings.left_handed = false
	Settings.control_scheme = Settings.ControlScheme.TWO_THUMBS
	Settings.vibration_enabled = true
	Settings.screen_shake = 1.0
	Settings.flash_intensity = 1.0
	if _touch_controls != null:
		_touch_controls.reset_positions()
	Settings.commit(&"controls")
	refresh()

func close() -> void:
	if _touch_controls != null and _touch_controls.is_edit_mode():
		_touch_controls.set_edit_mode(false)
	_root.modulate.a = 1.0
	super()
