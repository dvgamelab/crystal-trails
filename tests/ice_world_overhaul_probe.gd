extends Node
## Sonda de integración para la renovación visual del mundo de hielo.
##
## Cubre únicamente los contratos nuevos de arte y composición. Las capas físicas de
## FrostHopper/IceWisp/Yeti ya viven en world2_probe y el cierre de acciones táctiles al
## abrir un modal ya vive en gamefeel_probe; repetirlos aquí haría dos pruebas dueñas del
## mismo contrato.
##
## Ejecutar tras importar los assets generados:
##   godot --headless --path . "res://tests/ice_world_overhaul_probe.tscn"

const TILESET_PATH: String = "res://assets/tilesets/ice_tileset.tres"
const ATLAS_PATH: String = \
		"res://assets/environments/ice_world/tiles/ice_world_atlas.png"
const PALETTE_PATH: String = \
		"res://assets/environments/ice_world/palettes/ice_world.gpl"
const ICE_SKY_PATH: String = \
		"res://assets/environments/ice_world/backgrounds/ice_sky.png"
const PARALLAX_PATHS: Array[String] = [
	"res://assets/environments/ice_world/backgrounds/ice_aurora.png",
	"res://assets/environments/ice_world/backgrounds/ice_mountains_far.png",
	"res://assets/environments/ice_world/backgrounds/ice_ruins_mid.png",
	"res://assets/environments/ice_world/backgrounds/ice_spires_near.png",
]
const LEVEL_SCENE_PATH: String = "res://scenes/levels/level.tscn"
const FIRST_LEVEL_PATH: String = "res://resources/levels/ice_01.tres"
const FINAL_LEVEL_PATH: String = "res://resources/levels/ice_10.tres"

const SOURCE_ID: int = 0
const TILE_SIZE: Vector2i = Vector2i(32, 32)
const ATLAS_WIDTH: int = 256
const ATLAS_COLUMNS: int = 8
const MIN_ATLAS_HEIGHT: int = 800
const FIRST_DECOR_ROW: int = 14
const LAST_DECOR_ROW: int = 24
const MAX_ATLAS_COLORS: int = 64
const QUALITY_LOW: int = 0
const QUALITY_ULTRA: int = 3
const EXPECTED_AMBIENT_POOL: int = 40
const DECORATION_LAYERS: Array[StringName] = [
	&"BackDecorTiles", &"DecorTiles", &"FrontDecorTiles",
]

var _checks: int = 0
var _failures: int = 0
var _saved_quality: int
var _saved_parallax: bool
var _saved_particle_intensity: float
var _settings: Node
var _event_bus: Node
var _game_manager: Node


func _ready() -> void:
	_settings = get_node_or_null("/root/Settings")
	_event_bus = get_node_or_null("/root/EventBus")
	_game_manager = get_node_or_null("/root/GameManager")
	_check(_settings != null and _event_bus != null and _game_manager != null,
			"autoloads de configuración y nivel disponibles")
	if _settings == null or _event_bus == null or _game_manager == null:
		_finish()
		return
	_saved_quality = int(_settings.get("quality"))
	_saved_parallax = bool(_settings.get("parallax_enabled"))
	_saved_particle_intensity = float(_settings.get("particle_intensity"))

	await get_tree().process_frame
	_test_tileset_and_atlas()
	_test_background_contract()
	_test_vein_topology()

	var first: Node = await _instantiate_level(FIRST_LEVEL_PATH, &"ice_01")
	if first != null:
		_test_decorative_layers(first, &"ice_01")
		await _test_ice_parallax_and_fx(first)
		await _release_level(first)

	var final: Node = await _instantiate_level(FINAL_LEVEL_PATH, &"ice_10")
	if final != null:
		_test_decorative_layers(final, &"ice_10")
		await _release_level(final)

	await _restore_settings()
	await ProbeTeardown.silence_audio(get_tree())
	_finish()


func _test_tileset_and_atlas() -> void:
	var tile_set: TileSet = load(TILESET_PATH) as TileSet
	_check(tile_set != null, "el TileSet helado renovado carga")
	if tile_set == null:
		return

	var source: TileSetAtlasSource = tile_set.get_source(SOURCE_ID) as TileSetAtlasSource
	_check(source != null, "el source 0 sigue siendo un atlas")
	if source == null:
		return
	_check(source.texture_region_size == TILE_SIZE,
			"el módulo del atlas sigue siendo 32×32")

	var texture: Texture2D = source.texture
	_check(texture != null, "el atlas del TileSet tiene textura")
	if texture == null:
		return
	_check(texture.resource_path == ATLAS_PATH,
			"el TileSet usa el atlas authored del mundo helado")
	var image: Image = texture.get_image()
	var size: Vector2i = image.get_size()
	_check(size.x == ATLAS_WIDTH and size.y >= MIN_ATLAS_HEIGHT
			and size.y % TILE_SIZE.y == 0,
			"atlas 256×>=800 y alineado a tiles (actual %dx%d)" % [size.x, size.y])

	var colors: Dictionary = {}
	for y: int in image.get_height():
		for x: int in image.get_width():
			var color: Color = image.get_pixel(x, y)
			if color.a > 0.05:
				colors[color.to_rgba32()] = true
	_check(colors.size() >= 8 and colors.size() <= MAX_ATLAS_COLORS,
			"paleta del atlas limitada (%d colores opacos, máximo %d)" % [
				colors.size(), MAX_ATLAS_COLORS])
	_test_palette_file()

	var expected_tiles: int = (LAST_DECOR_ROW - FIRST_DECOR_ROW + 1) \
			* ATLAS_COLUMNS
	var registered: int = 0
	var without_physics: int = 0
	for row: int in range(FIRST_DECOR_ROW, LAST_DECOR_ROW + 1):
		for column: int in ATLAS_COLUMNS:
			var coordinates := Vector2i(column, row)
			if not source.has_tile(coordinates):
				continue
			registered += 1
			var data: TileData = source.get_tile_data(coordinates, 0)
			if data != null and (tile_set.get_physics_layers_count() == 0
					or data.get_collision_polygons_count(0) == 0):
				without_physics += 1
	_check(registered == expected_tiles,
			"las once filas decorativas están registradas (%d/%d tiles)" % [
				registered, expected_tiles])
	_check(without_physics == expected_tiles,
			"ningún tile decorativo registra polígonos físicos (%d/%d)" % [
				without_physics, expected_tiles])


func _test_palette_file() -> void:
	_check(FileAccess.file_exists(PALETTE_PATH),
			"la paleta de hielo está versionada junto al atlas")
	if not FileAccess.file_exists(PALETTE_PATH):
		return
	var file: FileAccess = FileAccess.open(PALETTE_PATH, FileAccess.READ)
	var entries: int = 0
	while file != null and not file.eof_reached():
		var line: String = file.get_line().strip_edges().replace("\t", " ")
		if line.is_empty() or line.begins_with("#"):
			continue
		var fields: PackedStringArray = line.split(" ", false)
		if fields.size() >= 3 and fields[0].is_valid_int() \
				and fields[1].is_valid_int() and fields[2].is_valid_int():
			entries += 1
	if file != null:
		file.close()
	_check(entries >= 8 and entries <= 32,
			"la paleta fuente sigue siendo acotada (%d entradas)" % entries)


func _test_background_contract() -> void:
	var sky: Texture2D = load(ICE_SKY_PATH) as Texture2D
	_check(sky != null and sky.get_width() == 840 and sky.get_height() == 360,
			"el cielo cubre 21:9 a escala 1:1 (840×360)")
	for path: String in PARALLAX_PATHS:
		var texture: Texture2D = load(path) as Texture2D
		var closes: bool = texture != null and texture.get_width() == 640
		if closes:
			closes = _plane_closes_without_seam(texture.get_image())
		_check(closes, "%s cierra sin costura horizontal" % path.get_file())


## `repeat_size` vale el ancho de la textura, así que la columna `width - 1` de una
## copia queda pegada a la columna 0 de la siguiente.
##
## LO QUE SE MIDE ES EL SALTO, NO LA IGUALDAD. La versión anterior exigía que las dos
## columnas fuesen idénticas píxel a píxel, y eso NO es lo que significa que una
## textura cierre: una capa correctamente periódica muestrea f(width - 1) y
## f(0) = f(width) en dos píxeles CONSECUTIVOS de la misma función, luego sus valores
## son vecinos, no iguales. La regla vieja sólo la pasaban los planos vectoriales
## planos, porque sus bordes eran constantes; en cuanto la capa lleva relieve o
## tramado ordenado, rechaza texturas que cierran perfectamente.
##
## Lo que sí delata una costura de verdad es un escalón: la silueta cortada a media
## pieza —el alfa de las dos columnas deja de coincidir— o un salto de color mayor que
## el paso de tono de la propia rampa.
func _plane_closes_without_seam(image: Image) -> bool:
	const MAXIMUM_COLOR_STEP: int = 96
	var right_x: int = image.get_width() - 1
	for y: int in image.get_height():
		var left: Color = image.get_pixel(0, y)
		var right: Color = image.get_pixel(right_x, y)
		if left.a8 != right.a8:
			return false
		if left.a8 == 0:
			continue
		var delta: int = absi(left.r8 - right.r8) + absi(left.g8 - right.g8) \
				+ absi(left.b8 - right.b8)
		if delta > MAXIMUM_COLOR_STEP:
			return false
	return true


func _test_vein_topology() -> void:
	var center := Vector2i(4, 4)
	var cyan: Dictionary[Vector2i, int] = {center: 15}
	cyan[center + Vector2i.RIGHT] = 15
	_check(IceTerrainDecorator._vein_tile(center, cyan) == Vector2i(1, 22),
			"el terminal cian se orienta hacia su único vecino")

	cyan[center + Vector2i.UP] = 15
	cyan[center + Vector2i.DOWN] = 15
	_check(IceTerrainDecorator._vein_tile(center, cyan) == Vector2i(4, 22),
			"la unión T cian no inventa un cuarto brazo")

	var violet: Dictionary[Vector2i, int] = {center: 21}
	violet[center + Vector2i.DOWN] = 21
	_check(IceTerrainDecorator._vein_tile(center, violet) == Vector2i(3, 23),
			"el terminal violeta conserva color y orientación")

	var mixed: Dictionary[Vector2i, int] = {center: 15}
	mixed[center + Vector2i.LEFT] = 21
	_check(IceTerrainDecorator._vein_tile(center, mixed) == Vector2i(5, 18),
			"vetas de distinto color no se conectan entre sí")


func _instantiate_level(path: String, expected_id: StringName) -> Node:
	var config: LevelConfig = load(path) as LevelConfig
	_check(config != null, "%s carga su LevelConfig" % expected_id)
	if config == null:
		return null
	_game_manager.set("pending_level_config", config)

	var packed: PackedScene = load(LEVEL_SCENE_PATH) as PackedScene
	_check(packed != null, "%s encuentra la escena de nivel" % expected_id)
	if packed == null:
		return null
	var level: Node = packed.instantiate()
	add_child(level)
	for _i: int in 8:
		await get_tree().physics_frame

	var runtime_config: LevelConfig = null
	if level.has_method(&"get_config"):
		runtime_config = level.call(&"get_config") as LevelConfig
	_check(runtime_config != null and runtime_config.level_id == expected_id,
			"%s se instancia con la configuración correcta" % expected_id)
	return level


func _test_decorative_layers(level: Node, level_id: StringName) -> void:
	var terrain: TileMapLayer = level.get_node_or_null("Tiles") as TileMapLayer
	_check(terrain != null and terrain.collision_enabled,
			"%s conserva la física exclusivamente en Tiles" % level_id)
	if terrain == null:
		return

	var terrain_uses_decor_rows: bool = false
	for cell: Vector2i in terrain.get_used_cells():
		if terrain.get_cell_atlas_coords(cell).y >= FIRST_DECOR_ROW:
			terrain_uses_decor_rows = true
			break
	_check(not terrain_uses_decor_rows,
			"%s no pinta filas decorativas en la capa física" % level_id)

	var total_cells: int = 0
	var new_row_cells: int = 0
	for layer_name: StringName in DECORATION_LAYERS:
		var layer: TileMapLayer = level.get_node_or_null(NodePath(layer_name)) as TileMapLayer
		_check(layer != null, "%s expone %s" % [level_id, layer_name])
		if layer == null:
			continue
		_check(not layer.collision_enabled,
				"%s/%s no tiene colisión" % [level_id, layer_name])
		_check(layer.tile_set == terrain.tile_set,
				"%s/%s comparte el TileSet renovado" % [level_id, layer_name])
		for cell: Vector2i in layer.get_used_cells():
			total_cells += 1
			if layer.get_cell_atlas_coords(cell).y >= FIRST_DECOR_ROW:
				new_row_cells += 1
	_check(total_cells > 0,
			"%s genera decoración determinista (%d celdas)" % [level_id, total_cells])
	_check(new_row_cells > 0,
			"%s utiliza las filas nuevas solo como decoración (%d celdas)" % [
				level_id, new_row_cells])


func _test_ice_parallax_and_fx(level: Node) -> void:
	var sky: Node = level.get_node_or_null("ParallaxSky")
	_check(sky != null, "ice_01 instancia ParallaxSky")
	if sky == null:
		return
	var api_ready: bool = sky.has_method(&"get_ice_layer_count") \
			and sky.has_method(&"get_visible_ice_layer_count") \
			and sky.has_method(&"get_ice_scroll_factors") \
			and sky.has_method(&"get_ice_ambient_fx") \
			and sky.has_method(&"is_ice_authored_background_active") \
			and sky.has_method(&"get_first_visible_ice_layer")
	_check(api_ready, "ParallaxSky expone la API de prueba del bioma helado")
	if not api_ready:
		return

	# El nivel puede traer su propio panorama pintado. Cuando lo hace, la ilustración
	# ya resuelve cielo, aurora y cordillera, y encender encima los dos planos lejanos
	# deja dos horizontes a distinta altura. La escalera de calidad pasa entonces a
	# contar SOLO los planos cercanos, que cruzan por delante del panorama y son los
	# que aportan movimiento a un fondo que de otro modo estaría fijo a la pantalla.
	var authored: bool = bool(sky.call(&"is_ice_authored_background_active"))

	await _set_video_quality(QUALITY_ULTRA, true)
	var layer_count: int = int(sky.call(&"get_ice_layer_count"))
	var visible_ultra: int = int(sky.call(&"get_visible_ice_layer_count"))
	var expected_ultra: int = 2 if authored else layer_count
	_check(layer_count >= 3 and layer_count <= 4,
			"el hielo construye 3–4 planos de parallax (actual %d)" % layer_count)
	_check(visible_ultra == expected_ultra,
			"Ultra conserva todos los planos helados aplicables (%d/%d)" % [
				visible_ultra, expected_ultra])
	if authored:
		_check(int(sky.call(&"get_first_visible_ice_layer")) == 2,
				"el panorama pintado no admite planos lejanos que dupliquen el horizonte")
	if sky.has_method(&"get_visible_layer_count"):
		_check(int(sky.call(&"get_visible_layer_count")) == 0,
				"el bioma helado apaga los planos genéricos")

	var factors: Array = sky.call(&"get_ice_scroll_factors") as Array
	var factors_increase: bool = factors.size() == layer_count
	for i: int in factors.size():
		var factor: float = float(factors[i])
		if factor <= 0.0 or (i > 0 and factor <= float(factors[i - 1])):
			factors_increase = false
	_check(factors_increase,
			"los factores helados son positivos y crecen de lejos a cerca: %s" % [
				str(factors)])

	var ambient: Node = sky.call(&"get_ice_ambient_fx") as Node
	_check(ambient != null, "ParallaxSky instancia IceAmbientFx")
	var high_pool_size: int = 0
	if ambient != null:
		var fx_api_ready: bool = ambient.has_method(&"get_pool_size") \
				and ambient.has_method(&"get_visible_particle_count") \
				and ambient.has_method(&"get_first_far_position") \
				and ambient.has_method(&"get_effect_area")
		_check(fx_api_ready, "IceAmbientFx expone contadores de pool")
		if fx_api_ready:
			high_pool_size = int(ambient.call(&"get_pool_size"))
			_check(high_pool_size == EXPECTED_AMBIENT_POOL and high_pool_size > 0,
					"el pool ambiental está acotado (%d partículas)" % high_pool_size)
			var visible_particles: int = int(ambient.call(&"get_visible_particle_count"))
			_check(visible_particles > 0 and visible_particles <= high_pool_size,
					"Ultra activa un subconjunto acotado del pool (%d/%d)" % [
						visible_particles, high_pool_size])
			var position_before: Vector2 = ambient.call(&"get_first_far_position")
			for _frame: int in 12:
				ambient.call(&"_process", 1.0 / 60.0)
			var position_after: Vector2 = ambient.call(&"get_first_far_position")
			_check(position_after.distance_to(position_before) > 1.0,
					"la nieve lenta conserva movimiento subpíxel")
			var effect_area: Rect2 = ambient.call(&"get_effect_area")
			_check(effect_area.size.x >= get_viewport().get_visible_rect().size.x,
					"la atmósfera cubre también viewports ultrapanorámicos")

	_settings.set("particle_intensity", 0.0)
	_event_bus.emit_signal(&"settings_changed", &"video")
	await get_tree().process_frame
	if ambient != null:
		_check(not ambient.visible and not ambient.is_processing(),
				"intensidad cero apaga el pool sin partículas mínimas forzadas")
	_settings.set("particle_intensity", 1.0)
	_event_bus.emit_signal(&"settings_changed", &"video")
	await get_tree().process_frame

	await _set_video_quality(QUALITY_LOW, true)
	var visible_low: int = int(sky.call(&"get_visible_ice_layer_count"))
	var expected_low: int = 1 if authored else mini(layer_count, 2)
	_check(visible_low == expected_low,
			"Low recorta el parallax helado por cercanía (%d/%d)" % [
				visible_low, expected_low])
	if ambient != null:
		_check(not ambient.visible and not ambient.is_processing(),
				"Low apaga y deja de procesar IceAmbientFx")
		if high_pool_size > 0:
			_check(int(ambient.call(&"get_pool_size")) == high_pool_size,
					"cambiar calidad no redimensiona el pool")

	await _set_video_quality(QUALITY_LOW, false)
	var visible_off: int = int(sky.call(&"get_visible_ice_layer_count"))
	# Sin panorama pintado el plano esencial es la cordillera lejana. Con panorama,
	# el plano esencial ES la propia ilustración, que nunca se apaga.
	var expected_off: int = 0 if authored else mini(layer_count, 1)
	_check(visible_off == expected_off,
			"desactivar parallax conserva solo el plano esencial (%d/%d)" % [
				visible_off, expected_off])


func _set_video_quality(quality: int, parallax_enabled: bool) -> void:
	_settings.set("quality", quality)
	_settings.set("parallax_enabled", parallax_enabled)
	_settings.set("particle_intensity", 1.0)
	_event_bus.emit_signal(&"settings_changed", &"video")
	await get_tree().process_frame


func _restore_settings() -> void:
	_settings.set("quality", _saved_quality)
	_settings.set("parallax_enabled", _saved_parallax)
	_settings.set("particle_intensity", _saved_particle_intensity)
	_event_bus.emit_signal(&"settings_changed", &"video")
	await get_tree().process_frame


func _release_level(level: Node) -> void:
	if is_instance_valid(level):
		level.queue_free()
	for _i: int in 4:
		await get_tree().process_frame
	_game_manager.set("pending_level_config", null)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("[ OK ] " + label)
	else:
		_failures += 1
		print("[FALLO] " + label)


func _finish() -> void:
	print("=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
