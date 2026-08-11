class_name ParallaxSky
extends Node2D
## Fondo multicapa con parallax y perspectiva atmosférica (Fase 5).
##
## Sustituye al `ColorRect` azul plano más dos nubes que había. Ocho capas, cada una con
## su factor de desplazamiento, construidas por código desde una tabla.
##
## POR QUÉ POR CÓDIGO Y NO EN LA ESCENA: el número de capas dibujadas depende del preset
## de calidad (3 en bajo, 5 en medio, 8 en alto), así que la escena tendría que llevar las
## ocho y luego apagar unas cuantas. Construirlas desde la tabla deja un único sitio donde
## está escrito qué capa es cada cosa, y añadir una es añadir una línea.
##
## ORDEN DE RECORTE: las capas están ordenadas de la más lejana a la más cercana, y al
## bajar la calidad se recortan **por el final**. Eso quita primero la vegetación de primer
## plano y las partículas, que son lo más barato de perder: sin montañas el fondo se queda
## vacío, sin hojas colgando no se nota apenas.
##
## El cielo (capa 0) NUNCA se recorta. Sin él quedaría el color de fondo desnudo.

## Una capa: textura, factor de parallax, altura a la que se ancla y si se repite.
##
## `anchor_y` es la posición vertical dentro del viewport de 360 px de alto. Se doblaron
## con la migración: las capas seguían compuestas para 180 px mientras el viewport ya
## medía 360, así que el fondo se apilaba arriba y dejaba cielo desnudo sobre el terreno. Los números
## salen de componer el horizonte a ~2/3 de altura, que es donde el ojo lo espera.
## Ruta del degradado de cielo. Va aparte de la tabla porque NO es una capa de parallax:
## se dibuja en una CanvasLayer fija a la pantalla. Intentarlo con un Sprite2D en región
## repetida no funcionó —quedaba el color de fondo desnudo— y además conceptualmente no es
## una capa que se desplace: es el lienzo sobre el que se desplazan las demás.
const SKY_PATH: String = "res://assets/backgrounds/sky_gradient.png"

const ICE_SKY_PATH: String = \
		"res://assets/environments/ice_world/backgrounds/ice_sky.png"

const VOLCANO_SKY_PATH: String = \
		"res://assets/environments/volcano/backgrounds/volcano_sky.png"

## Planos del volcán. Solo dos, y a propósito: su panorama ya resuelve cielo,
## resplandor y cordillera, así que un plano lejano dibujaría un segundo horizonte a
## distinta altura —el fallo que hubo que corregir en el hielo—. Estos dos son
## siluetas bajas que cruzan por delante y aportan el movimiento que un panorama
## fijo a la pantalla no puede dar por sí solo.
const VOLCANO_LAYERS: Array[Dictionary] = [
	{"texture": "res://assets/environments/volcano/backgrounds/volcano_ridge_mid.png",
			"scroll": 0.18, "anchor_y": 184.0, "z": -86},
	{"texture": "res://assets/environments/volcano/backgrounds/volcano_flows_near.png",
			"scroll": 0.38, "anchor_y": 244.0, "z": -72},
]

## Planos exclusivos del hielo. Están ordenados de lejos a cerca para que el preset
## de calidad pueda recortar por el final sin dejar el horizonte vacío.
## Primer plano helado que sigue siendo válido cuando el nivel aporta un panorama
## pintado. Los dos primeros (aurora y montañas lejanas) dibujan un horizonte que la
## ilustración ya trae, y superponerlos deja dos cordilleras a distinta altura. Del
## índice 2 en adelante son siluetas bajas de primer término: no duplican nada y son
## las únicas que aportan movimiento real sobre un fondo que, por sí solo, está fijo
## a la pantalla.
const ICE_AUTHORED_FIRST_LAYER: int = 2

const ICE_LAYERS: Array[Dictionary] = [
	{"texture": "res://assets/environments/ice_world/backgrounds/ice_aurora.png",
			"scroll": 0.025, "anchor_y": 24.0, "z": -96},
	{"texture": "res://assets/environments/ice_world/backgrounds/ice_mountains_far.png",
			"scroll": 0.08, "anchor_y": 126.0, "z": -92},
	{"texture": "res://assets/environments/ice_world/backgrounds/ice_ruins_mid.png",
			"scroll": 0.18, "anchor_y": 184.0, "z": -86},
	{"texture": "res://assets/environments/ice_world/backgrounds/ice_spires_near.png",
			"scroll": 0.38, "anchor_y": 244.0, "z": -72},
]

const LAYERS: Array[Dictionary] = [
	{"texture": "res://assets/backgrounds/clouds_far.png",
			"scroll": 0.05, "anchor_y": 30.0, "stretch_x": false, "z": -95},
	{"texture": "res://assets/backgrounds/mountains.png",
			"scroll": 0.15, "anchor_y": 96.0, "stretch_x": false, "z": -90},
	{"texture": "res://assets/backgrounds/hills.png",
			"scroll": 0.30, "anchor_y": 186.0, "stretch_x": false, "z": -85},
	{"texture": "res://assets/backgrounds/forest_silhouette.png",
			"scroll": 0.50, "anchor_y": 232.0, "stretch_x": false, "z": -80},
	{"texture": "res://assets/backgrounds/foliage_near.png",
			"scroll": 0.75, "anchor_y": 288.0, "stretch_x": false, "z": -70},
]

## Altura del viewport para la que están compuestas las capas. Si la resolución interna
## cambia, este número y los `anchor_y` de arriba cambian con ella.
const COMPOSED_HEIGHT: float = 360.0

var _layers: Array[Parallax2D] = []
var _sky_layer: CanvasLayer
var _sky_rect: TextureRect
## Capas 6 y 7 del plan: partículas ambientales y motas. Van aparte porque no son
## texturas repetidas sino nodos animados.
var _ambient: AmbientFx
## Si el nivel aporta un fondo propio, los cambios de calidad no deben volver a
## encender las capas genéricas encima de él.
var _custom_background_active: bool = false
var _ice_biome_active: bool = false
var _ice_authored_background_active: bool = false
## El volcan reutiliza la maquinaria de planos del hielo, pero NO su atmosfera: la
## nieve ambiental sobre una colada de lava es de otro mundo, literalmente.
var _snow_ambient_allowed: bool = false
var _ice_layers: Array[Parallax2D] = []
var _ice_ambient_layer: Parallax2D
var _ice_ambient: IceAmbientFx

func _ready() -> void:
	add_to_group(&"parallax_sky")
	_build()
	EventBus.settings_changed.connect(_on_settings_changed)
	_apply_quality()

func _build() -> void:
	_build_sky()
	for i: int in LAYERS.size():
		var data: Dictionary = LAYERS[i]
		var path: String = String(data["texture"])
		if not ResourceLoader.exists(path):
			push_warning("ParallaxSky: falta %s" % path)
			continue
		var texture: Texture2D = load(path) as Texture2D

		var layer: Parallax2D = Parallax2D.new()
		layer.scroll_scale = Vector2(float(data["scroll"]), 0.0)
		# Solo se repite en X. En Y no: cada capa está anclada a su altura del horizonte y
		# repetirla verticalmente pondría montañas en el cielo.
		layer.repeat_size = Vector2(float(texture.get_width()), 0.0)
		layer.repeat_times = 12
		# `ignore_camera_scroll` a false: la capa se mueve con la cámara, que es el punto.
		layer.z_index = int(data["z"])
		add_child(layer)

		var sprite: Sprite2D = Sprite2D.new()
		sprite.texture = texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.centered = false
		sprite.position = Vector2(0.0, float(data["anchor_y"]))

		layer.add_child(sprite)
		_layers.append(layer)

	_ambient = AmbientFx.new()
	_ambient.z_index = -75
	add_child(_ambient)

## El cielo va en su propia CanvasLayer, fija a la pantalla y por debajo de todo.
##
## Se estira a pantalla completa: es un degradado VERTICAL, así que estirarlo en X no
## deforma nada, y en Y va 1:1 con la altura del viewport. Es la única excepción a
## «nunca estirar» de la Fase 2, y está justificada porque no hay píxeles que deformar.
##
## Sustituye al color de fondo plano: antes el cielo era un único azul y el horizonte no
## existía. La bruma pálida de abajo es lo que hace que las montañas parezcan lejanas.
func _build_sky() -> void:
	if not ResourceLoader.exists(SKY_PATH):
		push_warning("ParallaxSky: falta %s" % SKY_PATH)
		return
	_sky_layer = CanvasLayer.new()
	_sky_layer.layer = -100
	add_child(_sky_layer)

	_sky_rect = TextureRect.new()
	_sky_rect.texture = load(SKY_PATH) as Texture2D
	_sky_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sky_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_sky_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_layer.add_child(_sky_rect)

func configure_biome(config: LevelConfig) -> void:
	if config == null:
		return
	if config.biome_id == &"ice" and ResourceLoader.exists(ICE_SKY_PATH):
		_configure_ice_biome(config)
		return
	if config.biome_id == &"volcano" and ResourceLoader.exists(VOLCANO_SKY_PATH):
		_configure_volcano_biome()
		return
	if config.background_path.is_empty() \
			or not ResourceLoader.exists(config.background_path):
		return
	_custom_background_active = true
	_ice_biome_active = false
	_ice_authored_background_active = false
	_sky_rect.texture = load(config.background_path) as Texture2D
	_sky_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sky_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	for layer: Parallax2D in _layers:
		layer.visible = false
	if _ambient != null:
		_ambient.set_enabled(false)
	_set_ice_layers_visible(0)
	if _ice_ambient != null:
		_ice_ambient.set_enabled(false)


func _configure_ice_biome(config: LevelConfig) -> void:
	_custom_background_active = true
	_ice_biome_active = true
	_snow_ambient_allowed = true
	var background_path: String = ICE_SKY_PATH
	if not config.background_path.is_empty() \
			and ResourceLoader.exists(config.background_path):
		background_path = config.background_path
	_ice_authored_background_active = background_path != ICE_SKY_PATH
	_sky_rect.texture = load(background_path) as Texture2D
	# El fondo authored es mucho mayor que el viewport y se reduce una sola vez.
	# El filtrado lineal evita aliasing subpixel; terreno, sprites y UI conservan
	# nearest entero y siguen definiendo la silueta jugable.
	_sky_rect.texture_filter = (CanvasItem.TEXTURE_FILTER_LINEAR
			if _ice_authored_background_active
			else CanvasItem.TEXTURE_FILTER_NEAREST)
	_sky_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# La escena de nivel no conoce el bioma hasta después de `_ready`, por lo que las
	# capas genéricas ya existen. En hielo se liberan: ocultarlas aún dejaría texturas,
	# nodos y señales ocupando memoria durante todo el nivel.
	for layer: Parallax2D in _layers:
		layer.queue_free()
	_layers.clear()
	if _ambient != null:
		_ambient.queue_free()
		_ambient = null
	if _ice_layers.is_empty():
		_build_ice_layers()
	_apply_quality()


## El volcán sigue el mismo reparto que acabó funcionando en el hielo: panorama
## pintado de fondo y solo los planos cercanos encima. Reutiliza toda la maquinaria
## del bioma helado —construcción, recorte por calidad y consultas de sonda— porque
## la diferencia entre los dos es qué texturas usan, no cómo se comportan.
func _configure_volcano_biome() -> void:
	_custom_background_active = true
	_ice_biome_active = true
	_ice_authored_background_active = true
	_snow_ambient_allowed = false
	_sky_rect.texture = load(VOLCANO_SKY_PATH) as Texture2D
	# El panorama del volcán se dibuja a resolución nativa, así que conserva nearest:
	# el filtrado lineal solo hacía falta para reducir la ilustración del hielo.
	_sky_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sky_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	for layer: Parallax2D in _layers:
		layer.queue_free()
	_layers.clear()
	if _ambient != null:
		_ambient.queue_free()
		_ambient = null
	if _ice_layers.is_empty():
		_build_biome_layers(VOLCANO_LAYERS)
	_apply_quality()


func _build_ice_layers() -> void:
	_build_biome_layers(ICE_LAYERS)


func _build_biome_layers(table: Array[Dictionary]) -> void:
	for data: Dictionary in table:
		var path: String = String(data["texture"])
		if not ResourceLoader.exists(path):
			push_warning("ParallaxSky: falta plano de bioma %s" % path)
			continue
		var texture: Texture2D = load(path) as Texture2D
		var layer := Parallax2D.new()
		layer.scroll_scale = Vector2(float(data["scroll"]), 0.0)
		layer.repeat_size = Vector2(float(texture.get_width()), 0.0)
		layer.repeat_times = 8
		layer.z_index = int(data["z"])
		add_child(layer)

		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.centered = false
		sprite.position = Vector2(0.0, float(data["anchor_y"]))
		layer.add_child(sprite)
		_ice_layers.append(layer)

	# Un plano con scroll 0 mantiene el pool en coordenadas de pantalla, pero sigue
	# en el canvas del mundo: así la nieve cercana puede quedar delante del fondo y
	# detrás de jugador/peligros. Un CanvasLayer negativo la ocultaba tras TODO el
	# parallax, independientemente del z_index de cada copo.
	_ice_ambient_layer = Parallax2D.new()
	_ice_ambient_layer.scroll_scale = Vector2.ZERO
	_ice_ambient_layer.z_index = -60
	add_child(_ice_ambient_layer)
	_ice_ambient = IceAmbientFx.new()
	_ice_ambient_layer.add_child(_ice_ambient)

## El cielo authored vive en CanvasLayer y no recibe el CanvasModulate del nivel.
## Esta gradación mantiene la profundidad en el mapa oscuro sin convertir el
## fondo en una pantalla brillante detrás de terreno casi negro.
func set_darkness(enabled: bool) -> void:
	if _sky_rect == null:
		return
	if enabled:
		_sky_rect.modulate = Color(0.42, 0.48, 0.56)
	elif _ice_authored_background_active:
		# El panorama fuente contiene mucho microcontraste. Graduarlo como plano
		# lejano mantiene su riqueza sin competir con jugador, peligros o HUD.
		_sky_rect.modulate = Color(0.50, 0.56, 0.68)
	else:
		_sky_rect.modulate = Color.WHITE

func _on_settings_changed(_section: StringName) -> void:
	_apply_quality()

## Recorta capas según el preset de calidad. El cielo siempre se queda.
func _apply_quality() -> void:
	var allowed: int = maxi(VideoSettings.parallax_layers(), 1)
	for i: int in _layers.size():
		_layers[i].visible = not _custom_background_active and i < allowed
	if _ambient != null:
		_ambient.set_enabled(not _custom_background_active
				and VideoSettings.ambient_fx_enabled())
	if _ice_biome_active:
		if _ice_authored_background_active:
			# El panorama pintado ya resuelve cielo, aurora y cordillera, pero vive en
			# una CanvasLayer fija: por sí solo el mundo no tiene ni un píxel de
			# movimiento de fondo. Se conservan únicamente los planos cercanos, que
			# cruzan por delante sin repetir el horizonte ya dibujado.
			var near_allowed: int = 0
			if Settings.parallax_enabled:
				near_allowed = [1, 1, 2, 2][clampi(Settings.quality, 0, 3)]
			_set_ice_layers_visible(near_allowed, ICE_AUTHORED_FIRST_LAYER)
		else:
			var ice_allowed: int = 1
			if Settings.parallax_enabled:
				ice_allowed = [2, 3, 4, 4][clampi(Settings.quality, 0, 3)]
			_set_ice_layers_visible(mini(allowed, ice_allowed))
	elif not _ice_layers.is_empty():
		_set_ice_layers_visible(0)
	if _ice_ambient != null:
		_ice_ambient.set_enabled(_ice_biome_active and _snow_ambient_allowed)


func _set_ice_layers_visible(count: int, first: int = 0) -> void:
	for i: int in _ice_layers.size():
		_ice_layers[i].visible = _ice_biome_active \
				and i >= first and i < first + count

# ---------------------------------------------------------------------------
# Consulta (sondas)
# ---------------------------------------------------------------------------

func get_layer_count() -> int:
	return _layers.size()

func get_visible_layer_count() -> int:
	var total: int = 0
	for layer: Parallax2D in _layers:
		if layer.visible:
			total += 1
	return total

## Los factores de parallax en orden. Una sonda comprueba que sean crecientes: si una capa
## lejana se moviese más rápido que una cercana, la profundidad se leería invertida y el
## fondo parecería estar delante del jugador.
func get_scroll_factors() -> Array[float]:
	var factors: Array[float] = []
	for layer: Parallax2D in _layers:
		factors.append(layer.scroll_scale.x)
	return factors

func get_ambient_fx() -> AmbientFx:
	return _ambient


func get_ice_layer_count() -> int:
	return _ice_layers.size()


func get_visible_ice_layer_count() -> int:
	var total: int = 0
	for layer: Parallax2D in _ice_layers:
		if layer.visible:
			total += 1
	return total


func get_ice_scroll_factors() -> Array[float]:
	var factors: Array[float] = []
	for layer: Parallax2D in _ice_layers:
		factors.append(layer.scroll_scale.x)
	return factors


func get_ice_ambient_fx() -> IceAmbientFx:
	return _ice_ambient


## `true` cuando el cielo lo aporta la ilustración del nivel en vez de `ice_sky.png`.
## La sonda lo consulta para exigir la escalera de calidad correcta: con panorama
## pintado solo pueden encenderse los planos cercanos.
func is_ice_authored_background_active() -> bool:
	return _ice_authored_background_active


## Índice del primer plano helado visible. Con panorama pintado no puede ser 0: los
## dos lejanos duplicarían el horizonte ilustrado.
func get_first_visible_ice_layer() -> int:
	for i: int in _ice_layers.size():
		if _ice_layers[i].visible:
			return i
	return -1
