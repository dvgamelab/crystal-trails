class_name VideoSettings
extends RefCounted
## Resolución, modo de ventana y calidad gráfica (Fase 2 del plan de modernización).
##
## Es una clase de utilidades estáticas, no un autoload: quien guarda los valores es
## `Settings` —que ya existe y ya persiste— y quien los aplica es esto. Añadir un
## autoload solo para envolver cuatro llamadas a `DisplayServer` sería un autoload que
## no justifica su sitio (§8).
##
## LO QUE NO SE TOCA, y conviene tenerlo escrito porque es lo que hace que el pixel art
## se vea nítido y es fácil romperlo por accidente:
##   - `content_scale_mode = CANVAS_ITEMS`: el mundo se escala, el texto se rasteriza a
##     resolución nativa. Se arregló en CT04 y no se vuelve atrás.
##   - `content_scale_stretch = INTEGER`: el factor de escala es entero, así que un
##     píxel de arte ocupa un número exacto de píxeles de pantalla. Sin esto aparece
##     el shimmering al mover la cámara.
##   - `content_scale_aspect = KEEP_HEIGHT`: 16:9 nativo. En pantallas más anchas se ve
##     más mundo a los lados en lugar de deformarse.
##   - Filtro nearest y snap 2D, que están en project.godot.

## Resoluciones de ventana ofrecidas. Todas 16:9 y todas múltiplos del viewport interno,
## para que el escalado sea entero y no haya letterboxing innecesario.
##
## Con viewport de 320x180: 1280x720 = x4, 1600x900 = x5, 1920x1080 = x6, 2560x1440 = x8.
## Con viewport de 640x360 (objetivo): x2, x2.5, x3 y x4. El x2.5 de 1600x900 no es
## entero, y el modo INTEGER lo resolverá bajando a x2 con letterbox; se deja porque es
## una resolución de monitor real y es mejor ofrecerla con banda que no ofrecerla.
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

enum ScreenMode { WINDOWED, FULLSCREEN, BORDERLESS }

## Presets de calidad. En un juego 2D lo caro no es la geometría: son las partículas, las
## luces y el relleno de pantalla. Cada preset mueve esas tres cosas de verdad, no es una
## etiqueta decorativa.
enum Quality { LOW, MEDIUM, HIGH, ULTRA }

## Perfil de arranque conservador para Android/iOS. Treinta fotogramas reducen el
## consumo, la temperatura y el fill-rate sin tocar la física, que sigue a 60 Hz.
## En escritorio se conserva el comportamiento sin límite porque no es el objetivo
## de compatibilidad de esta exportación.
const MOBILE_DEFAULT_FPS_LIMIT: int = 30
const DESKTOP_DEFAULT_FPS_LIMIT: int = 0

## Qué hace cada preset. `particles` y `lighting` son multiplicadores; `shadows` y
## `parallax_layers` son interruptores y contadores.
const QUALITY_PRESETS: Array[Dictionary] = [
	{"particles": 0.35, "lighting": 0.0, "shadows": false, "parallax_layers": 3,
			"ambient_fx": false},
	{"particles": 0.70, "lighting": 0.5, "shadows": false, "parallax_layers": 5,
			"ambient_fx": true},
	{"particles": 1.00, "lighting": 1.0, "shadows": true, "parallax_layers": 8,
			"ambient_fx": true},
	{"particles": 1.40, "lighting": 1.0, "shadows": true, "parallax_layers": 8,
			"ambient_fx": true},
]

# ---------------------------------------------------------------------------
# Aplicación
# ---------------------------------------------------------------------------

## Vuelca todo lo visual a la ventana y al motor. Se llama al arrancar y cada vez que
## se toca un ajuste de vídeo.
static func apply_all(window: Window) -> void:
	if window == null:
		return
	apply_screen_mode(window)
	apply_vsync()
	apply_fps_limit()
	apply_ui_scale(window)

## En móvil el modo de ventana no existe: la app siempre ocupa la pantalla. Intentar
## cambiarlo ahí no falla, simplemente no hace nada, así que se sale antes para no dar
## la impresión de que el ajuste sirve.
static func apply_screen_mode(window: Window) -> void:
	if OS.has_feature("mobile"):
		return

	match Settings.screen_mode:
		ScreenMode.FULLSCREEN:
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		ScreenMode.BORDERLESS:
			window.mode = Window.MODE_FULLSCREEN
		_:
			window.mode = Window.MODE_WINDOWED
			var size: Vector2i = resolution_of(Settings.resolution_index)
			window.size = size
			# Centrar: al bajar de resolución, una ventana anclada arriba-izquierda
			# parece que se ha movido sola.
			var screen: Vector2i = DisplayServer.screen_get_size(
					DisplayServer.window_get_current_screen())
			window.position = (screen - size) / 2

static func apply_vsync() -> void:
	DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if Settings.vsync_enabled
			else DisplayServer.VSYNC_DISABLED)

## El límite de FPS del jugador y el del modo desarrollador son el mismo `Engine.max_fps`.
## Gana el del modo desarrollador cuando está puesto, porque ahí se está midiendo a
## propósito y un límite que se sobreescribe solo invalida la medición.
static func apply_fps_limit() -> void:
	if DevTools.fps_limit > 0:
		Engine.max_fps = DevTools.fps_limit
		return
	Engine.max_fps = Settings.fps_limit

## Escala de la interfaz, independiente de la del mundo.
##
## Es lo que permite que el HUD y los menús crezcan en una pantalla pequeña sin tocar el
## tamaño del pixel art. Se aplica sobre `content_scale_factor`, que Godot combina con el
## escalado del viewport.
static func apply_ui_scale(window: Window) -> void:
	window.content_scale_factor = clampf(Settings.ui_scale, 0.75, 2.0)

# ---------------------------------------------------------------------------
# Consulta
# ---------------------------------------------------------------------------

static func resolution_of(index: int) -> Vector2i:
	return RESOLUTIONS[clampi(index, 0, RESOLUTIONS.size() - 1)]

static func resolution_label(index: int) -> String:
	var size: Vector2i = resolution_of(index)
	return "%d x %d" % [size.x, size.y]

static func screen_mode_key(mode: int) -> StringName:
	match mode:
		ScreenMode.FULLSCREEN: return &"OPT_FULLSCREEN"
		ScreenMode.BORDERLESS: return &"OPT_BORDERLESS"
		_: return &"OPT_WINDOWED"

static func quality_key(quality: int) -> StringName:
	match quality:
		Quality.LOW: return &"OPT_QUALITY_LOW"
		Quality.MEDIUM: return &"OPT_QUALITY_MEDIUM"
		Quality.ULTRA: return &"OPT_QUALITY_ULTRA"
		_: return &"OPT_QUALITY_HIGH"

static func preset() -> Dictionary:
	return QUALITY_PRESETS[clampi(Settings.quality, 0, QUALITY_PRESETS.size() - 1)]

## Multiplicador final de partículas: el preset de calidad por el ajuste fino del
## jugador. Los dos existen porque responden a cosas distintas —el preset a la potencia
## del dispositivo, el ajuste al gusto— y multiplicarlos deja que quien quiera pocas
## partículas en ULTRA pueda tenerlas.
static func particle_scale() -> float:
	return float(preset()["particles"]) * Settings.particle_intensity

static func lighting_scale() -> float:
	return float(preset()["lighting"]) * Settings.lighting_intensity

static func shadows_enabled() -> bool:
	return bool(preset()["shadows"]) and Settings.shadows_enabled

## Cuántas capas de parallax dibujar. Las capas se ordenan de la más lejana a la más
## cercana, así que recortar por el final quita primero la vegetación de primer plano,
## que es la más barata de perder visualmente.
static func parallax_layers() -> int:
	if not Settings.parallax_enabled:
		return 1                      # solo el cielo
	return int(preset()["parallax_layers"])

static func ambient_fx_enabled() -> bool:
	return bool(preset()["ambient_fx"]) and Settings.parallax_enabled

## Detección de dispositivo modesto, para elegir un perfil inicial razonable en lugar de
## abrir el juego con más carga de la necesaria en un móvil antiguo.
##
## No hay forma fiable de medir la potencia de una GPU desde Godot, así que se usa lo
## único que se sabe con certeza: si es móvil o web, se empieza en MEDIUM.
static func default_quality() -> int:
	return default_quality_for_platform(
			OS.has_feature("mobile") or OS.has_feature("web"))

## Separar la política de la detección permite comprobar los dos caminos en una sonda
## de escritorio: el runner de CI no puede fingir que es un binario Android.
static func default_quality_for_platform(is_mobile_or_web: bool) -> int:
	return Quality.MEDIUM if is_mobile_or_web else Quality.HIGH

static func default_fps_limit() -> int:
	return default_fps_limit_for_platform(OS.has_feature("mobile"))

static func default_fps_limit_for_platform(is_mobile: bool) -> int:
	return MOBILE_DEFAULT_FPS_LIMIT if is_mobile else DESKTOP_DEFAULT_FPS_LIMIT
