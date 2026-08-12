extends Node
## Ajustes del jugador: audio, controles tactiles, accesibilidad, idioma.
##
## Se guardan en user://settings.cfg (ConfigFile), APARTE del progreso.
## Motivo: si el save de progreso se corrompe o el jugador lo borra, no debe
## perder la configuracion de controles ni el idioma. Son datos con vidas
## distintas, no deben compartir archivo.
##
## Los valores de controles tactiles ya existen aunque los controles se
## implementen en H3: asi el HUD y las opciones leen siempre del mismo sitio.

const CONFIG_PATH: String = "user://settings.cfg"

## Version del archivo de ajustes. Sube cuando cambia un valor POR DEFECTO y hace
## falta que el cambio llegue a quien ya tiene ajustes guardados.
##
## Sin esto, cambiar un valor por defecto no sirve de nada mas que para instalaciones
## nuevas: load_settings() lee el valor viejo del disco y lo pisa. Es lo que paso al
## poner JOY_AND_TAPS como esquema por defecto en CT06, y no dio ningun error;
## simplemente el esquema nuevo no aparecia.
const SCHEMA_VERSION: int = 4
# El perfil móvil 30/MEDIUM no incrementa el esquema: es el punto de partida de una
# instalación nueva, no una migración que deba pisar elecciones ya guardadas.


enum ControlScheme {
	## Joystick flotante + BOTONES de salto y sendero, mas el boton contextual de
	## derrumbar. Es el que viene por defecto: los botones se ven, se entienden sin
	## que nadie los explique y no hay que descubrir ningun gesto.
	TWO_THUMBS,
	ONE_HAND,     ## swipe = mover, tap = sendero, doble tap = salto
	## Joystick para mover con un pulgar y GESTOS con el otro, sin botones:
	## toque = sendero, doble toque o swipe arriba = salto, swipe abajo = derrumbar.
	## Se anadio en CT06 y esta a un toque en Opciones > Controles.
	JOY_AND_TAPS,
}

# --- Audio (dB se derivan de estos 0..1) ---
var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 1.0

# --- Controles tactiles ---
## false = diestro: movimiento IZQUIERDA, acciones DERECHA (convencion de la
## industria, valor por defecto). true = invertido, un solo toque en Opciones.
var left_handed: bool = false
var control_scheme: ControlScheme = ControlScheme.TWO_THUMBS

## Teclas reasignadas por el jugador: nombre de acción -> código de tecla física.
##
## Solo se guardan las que HA CAMBIADO. Guardar también las de fábrica congelaría el mapa
## de teclas del proyecto: cambiar un valor por defecto en una versión futura no le llegaría
## a nadie que ya hubiera arrancado el juego una vez.
##
## Se guardan códigos y no InputEvent serializados a propósito: un evento serializado de una
## versión de Godot puede no cargar en otra, y entonces el jugador arranca sin controles.
var key_bindings: Dictionary = {}
var touch_scale: float = 1.0        # 0.7 .. 1.4
var touch_opacity: float = 0.5      # 0.2 .. 1.0
var joystick_deadzone: float = 0.08 # §5.1: 8% para el joystick virtual
## Curva de respuesta del joystick. 1.0 = lineal. Por encima de 1 la mitad
## interior del recorrido pide MENOS velocidad, asi que se puede ir despacio sin
## tener que sostener el pulgar en un punto exacto. Es el ajuste que arregla la
## sensacion de "sensibilidad demasiado alta" sin bajar la velocidad punta, que si
## se baja rompe las distancias de salto que ya tienen disenados los niveles.
var joystick_curve: float = 1.7     # 1.0 .. 3.0
## Distancia recorrida por el dedo que da inclinacion completa, en px de viewport.
## Mas distancia = mas recorrido para llegar al maximo = mas control fino.
var joystick_travel: float = 22.0   # 12 .. 40
var vibration_enabled: bool = true
## Offsets arrastrables, en coordenadas de viewport (320x180).
var joystick_offset: Vector2 = Vector2.ZERO
var buttons_offset: Vector2 = Vector2.ZERO

# --- Video (Fase 2) ---
## Indice dentro de VideoSettings.RESOLUTIONS. Solo aplica en modo ventana.
var resolution_index: int = 2                  # 1920x1080
var screen_mode: int = 0                       # VideoSettings.ScreenMode.WINDOWED
var vsync_enabled: bool = true
var fps_limit: int = VideoSettings.default_fps_limit() # móvil 30; escritorio sin límite
var quality: int = VideoSettings.default_quality()     # móvil/web MEDIUM; escritorio HIGH
## Escala de la interfaz, INDEPENDIENTE del escalado del mundo. Es lo que permite
## agrandar HUD y menus en una pantalla pequena sin tocar el tamano del pixel art.
var ui_scale: float = 1.0                      # 0.75 .. 2.0
var particle_intensity: float = 1.0            # 0 .. 1.5
var lighting_intensity: float = 1.0            # 0 .. 1
var shadows_enabled: bool = true
var parallax_enabled: bool = true
## Efecto CRT y lineas de barrido. DESACTIVADOS por defecto, como pide el prompt: en un
## movil restan legibilidad, y el juego ya se ve como se pretende sin ellos.
var crt_enabled: bool = false
var scanlines_enabled: bool = false

# --- Accesibilidad / varios ---
var screen_shake: float = 1.0        # 0 = desactivado, para sensibilidad al movimiento
## Intensidad de los fogonazos de pantalla. Ajuste SEPARADO del temblor a
## proposito: son dos necesidades distintas (mareo por movimiento vs
## fotosensibilidad) y quien necesita apagar una no tiene por que perder la otra.
var flash_intensity: float = 1.0     # 0 = desactivado
var language: String = ""            # "" = idioma del sistema
var telemetry_enabled: bool = false  # opt-in
## Recordatorios para volver a jugar. VIVE AQUÍ Y NO EN `save.json` a propósito: es una
## preferencia, no progreso, así que «reiniciar progreso» del modo desarrollador no
## puede llevárselo por delante. Por defecto activado, pero eso no envía nada por su
## cuenta: el sistema operativo sigue mandando sobre el permiso, y si el jugador lo
## niega este interruptor da igual.
var reminders_enabled: bool = true

func _ready() -> void:
	# Las teclas de fábrica se guardan ANTES de cargar nada: son las del project.godot, y si
	# se leyeran después de aplicar las del jugador, «restaurar» devolvería las del jugador.
	InputRemap.capture_defaults()
	load_settings()
	InputRemap.apply_saved()
	apply_all()

func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return  # primera ejecucion: se quedan los valores por defecto

	master_volume = cfg.get_value("audio", "master", master_volume)
	music_volume = cfg.get_value("audio", "music", music_volume)
	sfx_volume = cfg.get_value("audio", "sfx", sfx_volume)

	left_handed = cfg.get_value("controls", "left_handed", left_handed)
	control_scheme = int(cfg.get_value("controls", "scheme", control_scheme))
	key_bindings = cfg.get_value("controls", "keys", {}) as Dictionary
	touch_scale = cfg.get_value("controls", "touch_scale", touch_scale)
	touch_opacity = cfg.get_value("controls", "touch_opacity", touch_opacity)
	joystick_deadzone = cfg.get_value("controls", "deadzone", joystick_deadzone)
	joystick_curve = cfg.get_value("controls", "curve", joystick_curve)
	joystick_travel = cfg.get_value("controls", "travel", joystick_travel)
	vibration_enabled = cfg.get_value("controls", "vibration", vibration_enabled)
	joystick_offset = cfg.get_value("controls", "joystick_offset", joystick_offset)
	buttons_offset = cfg.get_value("controls", "buttons_offset", buttons_offset)

	resolution_index = int(cfg.get_value("video", "resolution", resolution_index))
	screen_mode = int(cfg.get_value("video", "screen_mode", screen_mode))
	vsync_enabled = cfg.get_value("video", "vsync", vsync_enabled)
	fps_limit = int(cfg.get_value("video", "fps_limit", fps_limit))
	quality = int(cfg.get_value("video", "quality", quality))
	ui_scale = cfg.get_value("video", "ui_scale", ui_scale)
	particle_intensity = cfg.get_value("video", "particles", particle_intensity)
	lighting_intensity = cfg.get_value("video", "lighting", lighting_intensity)
	shadows_enabled = cfg.get_value("video", "shadows", shadows_enabled)
	parallax_enabled = cfg.get_value("video", "parallax", parallax_enabled)
	crt_enabled = cfg.get_value("video", "crt", crt_enabled)
	scanlines_enabled = cfg.get_value("video", "scanlines", scanlines_enabled)

	screen_shake = cfg.get_value("accessibility", "screen_shake", screen_shake)
	flash_intensity = cfg.get_value("accessibility", "flash_intensity", flash_intensity)
	language = cfg.get_value("misc", "language", language)
	telemetry_enabled = cfg.get_value("misc", "telemetry", telemetry_enabled)
	reminders_enabled = cfg.get_value("misc", "reminders", reminders_enabled)

	_migrate(int(cfg.get_value("meta", "version", 1)))

## Migracion de ajustes guardados. Cada salto se encadena aqui.
##
## v1 -> v2 (CT06): se puso JOY_AND_TAPS como esquema por defecto y la migracion lo
## forzaba a quien tuviera el valor por defecto anterior.
##
## v2 -> v3: REVERTIDO. Quitar los botones de salto y de sendero por defecto fue un
## error: dejaba la pantalla sin nada visible que pulsar y las dos acciones
## principales del juego pasaban a depender de gestos que hay que descubrir. Los
## botones vuelven a ser el valor por defecto y el esquema de gestos se queda a un
## toque en Opciones > Controles, que es donde le corresponde estar.
##
## En v3 se deshace lo que hizo v2. Solo puede tocar a quien venia de la v2 —esto es,
## a quien nunca eligio nada— y ademas la v2 solo estuvo viva unas horas. Quien elija
## los gestos a mano a partir de ahora ya escribe version 3 y no vuelve a tocarse.
func _migrate(version: int) -> void:
	if version == 2 and control_scheme == ControlScheme.JOY_AND_TAPS:
		control_scheme = ControlScheme.TWO_THUMBS
	# v3 -> v4: llegan los ajustes de video. Al no existir antes, se elige el preset por
	# plataforma en vez de dejar HIGH para todos.
	if version < 4:
		quality = VideoSettings.default_quality()
	if version < SCHEMA_VERSION:
		save_settings()

func save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("meta", "version", SCHEMA_VERSION)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)

	cfg.set_value("controls", "left_handed", left_handed)
	cfg.set_value("controls", "scheme", control_scheme)
	cfg.set_value("controls", "keys", key_bindings)
	cfg.set_value("controls", "touch_scale", touch_scale)
	cfg.set_value("controls", "touch_opacity", touch_opacity)
	cfg.set_value("controls", "deadzone", joystick_deadzone)
	cfg.set_value("controls", "curve", joystick_curve)
	cfg.set_value("controls", "travel", joystick_travel)
	cfg.set_value("controls", "vibration", vibration_enabled)
	cfg.set_value("controls", "joystick_offset", joystick_offset)
	cfg.set_value("controls", "buttons_offset", buttons_offset)

	cfg.set_value("video", "resolution", resolution_index)
	cfg.set_value("video", "screen_mode", screen_mode)
	cfg.set_value("video", "vsync", vsync_enabled)
	cfg.set_value("video", "fps_limit", fps_limit)
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "ui_scale", ui_scale)
	cfg.set_value("video", "particles", particle_intensity)
	cfg.set_value("video", "lighting", lighting_intensity)
	cfg.set_value("video", "shadows", shadows_enabled)
	cfg.set_value("video", "parallax", parallax_enabled)
	cfg.set_value("video", "crt", crt_enabled)
	cfg.set_value("video", "scanlines", scanlines_enabled)

	cfg.set_value("accessibility", "screen_shake", screen_shake)
	cfg.set_value("accessibility", "flash_intensity", flash_intensity)
	cfg.set_value("misc", "language", language)
	cfg.set_value("misc", "telemetry", telemetry_enabled)
	cfg.set_value("misc", "reminders", reminders_enabled)

	var err: int = cfg.save(CONFIG_PATH)
	if err != OK:
		push_error("Settings: no se pudieron guardar los ajustes (error %d)" % err)

func apply_all() -> void:
	AudioManager.apply_volumes()
	# El video se aplica sobre la ventana raiz. Se comprueba que exista porque en las
	# sondas headless el arbol puede no tener ventana todavia.
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		VideoSettings.apply_all(tree.root)
	if language != "":
		TranslationServer.set_locale(language)
	EventBus.settings_changed.emit(&"all")

## Cambiar un ajuste y persistirlo de inmediato (§9: autoguardado al cambiar
## ajustes). Son escrituras pequenas y poco frecuentes: no hace falta debounce.
func commit(section: StringName = &"all") -> void:
	save_settings()
	AudioManager.apply_volumes()
	if section == &"video" or section == &"all":
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		if tree != null and tree.root != null:
			VideoSettings.apply_all(tree.root)
	EventBus.settings_changed.emit(section)
