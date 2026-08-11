extends Node
## Regresión del horneado authored del mundo de hielo.
##
## El arte puede sustituir el dibujo procedural, pero no su geometría. Por eso esta
## sonda comprueba juntas las dos mitades del contrato:
##
## - los diez bundles terrain + foreground describen exactamente el mapa ASCII;
## - activar o rechazar el bundle no cambia ni una celda ni un polígono del TileMap.
##
## Ejecutar después de importar los PNG generados:
##   godot --headless --path . "res://tests/ice_world_authored_art_probe.tscn"

const WORLD_PATH: String = "res://resources/levels/world_ice.tres"
const LEVEL_SCENE_PATH: String = "res://scenes/levels/level.tscn"
const WRONG_SIZE_TEXTURE_PATH: String = \
		"res://assets/environments/ice_world/tiles/ice_world_atlas.png"
const MISSING_TEXTURE_PATH: String = \
		"res://assets/generated/__missing_ice_authored_probe.png"

const EXPECTED_LEVEL_COUNT: int = 10
const TILE_SIZE: int = 32
const ALPHA_EMPTY: int = 0
const ALPHA_SOLID: int = 255
## El polígono one-way ocupa los primeros cinco píxeles de la celda. Se inspecciona
## uno más para tolerar que la nieve dibuje el borde en cualquiera de esas filas sin
## aceptar una plataforma que visualmente empiece mucho más abajo.
const ONE_WAY_BAND_HEIGHT: int = 6
const RELEASE_FRAMES: int = 4
const READY_PHYSICS_FRAMES: int = 8

const DECORATION_LAYERS: Array[StringName] = [
	&"BackDecorTiles", &"DecorTiles", &"FrontDecorTiles",
]

var _checks: int = 0
var _failures: int = 0
var _game_manager: Node
var _level_scene: PackedScene
var _saved_pending_config: LevelConfig
var _first_valid_config: LevelConfig
var _first_fallback_snapshot: Dictionary = {}


func _ready() -> void:
	_game_manager = get_node_or_null("/root/GameManager")
	_level_scene = load(LEVEL_SCENE_PATH) as PackedScene
	_check(_game_manager != null and _level_scene != null,
			"autoload de nivel y escena genérica disponibles")
	if _game_manager == null or _level_scene == null:
		_finish()
		return
	_saved_pending_config = _game_manager.get("pending_level_config") as LevelConfig

	var world: LevelSequence = load(WORLD_PATH) as LevelSequence
	_check(world != null and world.size() == EXPECTED_LEVEL_COUNT,
			"world_ice registra exactamente 10 niveles")
	if world == null:
		await _teardown()
		return

	for index: int in EXPECTED_LEVEL_COUNT:
		var config: LevelConfig = world.get_level(index)
		var expected_id := StringName("ice_%02d" % (index + 1))
		_check(config != null and config.level_id == expected_id,
				"la entrada %02d carga %s" % [index + 1, expected_id])
		if config == null:
			continue
		var art_ready: bool = _test_static_bundle(config, expected_id)
		if art_ready:
			if _first_valid_config == null:
				_first_valid_config = config
			var fallback_snapshot: Dictionary = await _test_runtime_bundle(
					config, expected_id)
			if _first_fallback_snapshot.is_empty() and not fallback_snapshot.is_empty():
				_first_fallback_snapshot = fallback_snapshot

	if _first_valid_config != null and not _first_fallback_snapshot.is_empty():
		await _test_additional_fallbacks(_first_valid_config, _first_fallback_snapshot)

	await _teardown()


func _test_static_bundle(config: LevelConfig, level_id: StringName) -> bool:
	var expected_terrain: String = \
			"res://assets/generated/%s_terrain.png" % level_id
	var expected_foreground: String = \
			"res://assets/generated/%s_foreground.png" % level_id
	_check(config.tile_size == TILE_SIZE,
			"%s conserva el módulo authored de 32 px" % level_id)
	_check(config.terrain_art_path == expected_terrain
			and config.foreground_art_path == expected_foreground,
			"%s declara las rutas terrain + foreground canónicas" % level_id)
	_check(not config.authored_collision_from_alpha,
			"%s mantiene authored_collision_from_alpha desactivado" % level_id)

	var resources_exist: bool = ResourceLoader.exists(config.terrain_art_path) \
			and ResourceLoader.exists(config.foreground_art_path)
	_check(resources_exist,
			"%s tiene los dos PNG del bundle importados" % level_id)
	if not resources_exist:
		return false

	var terrain_texture: Texture2D = load(config.terrain_art_path) as Texture2D
	var foreground_texture: Texture2D = load(config.foreground_art_path) as Texture2D
	var textures_load: bool = terrain_texture != null and foreground_texture != null
	_check(textures_load, "%s permite cargar ambas texturas" % level_id)
	if not textures_load:
		return false

	var expected_size: Vector2i = config.get_size_in_tiles() * TILE_SIZE
	var sizes_match: bool = Vector2i(terrain_texture.get_size()) == expected_size \
			and Vector2i(foreground_texture.get_size()) == expected_size
	_check(sizes_match,
			"%s hornea ambas capas a mapa×32 (%s)" % [level_id, expected_size])
	if not sizes_match:
		return false

	var terrain: Image = terrain_texture.get_image()
	var foreground: Image = foreground_texture.get_image()
	var images_readable: bool = terrain != null and foreground != null \
			and terrain.get_size() == expected_size \
			and foreground.get_size() == expected_size
	_check(images_readable, "%s expone el alfa de las dos capas" % level_id)
	if not images_readable:
		return false

	_test_image_footprint(config, terrain, foreground, level_id)
	return true


func _test_image_footprint(config: LevelConfig, terrain: Image,
		foreground: Image, level_id: StringName) -> void:
	var rows: PackedStringArray = config.get_rows()
	var incomplete_solid: Array[Vector2i] = []
	var painted_air: Array[Vector2i] = []
	var platform_issues: PackedStringArray = PackedStringArray()
	var platform_cells: int = 0

	for y: int in rows.size():
		for x: int in rows[y].length():
			var cell := Vector2i(x, y)
			var symbol: String = rows[y][x]
			if symbol == "#" or symbol == "S":
				if not _cell_has_exact_alpha(terrain, cell, ALPHA_SOLID):
					incomplete_solid.append(cell)
			elif not _cell_has_exact_alpha(terrain, cell, ALPHA_EMPTY):
				painted_air.append(cell)

			if symbol == "=":
				platform_cells += 1
				var visible_columns: int = _visible_columns_near_one_way(
						foreground, cell)
				if visible_columns != TILE_SIZE:
					platform_issues.append("%s:%d/32" % [cell, visible_columns])

	_check(incomplete_solid.is_empty(),
			"%s mantiene #/S completamente opacos%s" % [
				level_id, _cell_issue_suffix(incomplete_solid)])
	_check(painted_air.is_empty(),
			"%s no pinta terrain sobre aire, entidades ni =%s" % [
				level_id, _cell_issue_suffix(painted_air)])
	_check(platform_issues.is_empty(),
			("%s cubre las 32 columnas de cada = junto a la línea one-way " \
					+ "(%d plataformas)%s") % [
						level_id, platform_cells,
						_text_issue_suffix(platform_issues)])


func _cell_has_exact_alpha(image: Image, cell: Vector2i,
		expected_alpha: int) -> bool:
	var origin: Vector2i = cell * TILE_SIZE
	for local_y: int in TILE_SIZE:
		for local_x: int in TILE_SIZE:
			if image.get_pixel(origin.x + local_x, origin.y + local_y).a8 \
					!= expected_alpha:
				return false
	return true


func _visible_columns_near_one_way(image: Image, cell: Vector2i) -> int:
	var origin: Vector2i = cell * TILE_SIZE
	var visible_columns: int = 0
	for local_x: int in TILE_SIZE:
		var visible: bool = false
		for local_y: int in ONE_WAY_BAND_HEIGHT:
			if image.get_pixel(origin.x + local_x, origin.y + local_y).a8 > 0:
				visible = true
				break
		if visible:
			visible_columns += 1
	return visible_columns


func _test_runtime_bundle(config: LevelConfig,
		level_id: StringName) -> Dictionary:
	# La copia incompleta proporciona la referencia procedural de la MISMA geometría.
	# No se compara con otro mapa ni con un TileSet cargado aparte: se compara el estado
	# que realmente crea Level antes y después de aceptar el bundle.
	var fallback_config: LevelConfig = config.duplicate(true) as LevelConfig
	fallback_config.foreground_art_path = ""
	var fallback: Level = await _instantiate_level(fallback_config)
	if fallback == null:
		_check(false, "%s instancia el fallback procedural" % level_id)
		return {}

	var fallback_tiles: AuthoredTerrainLayer = \
			fallback.get_node_or_null("Tiles") as AuthoredTerrainLayer
	_check(_is_fallback_state(fallback),
			"%s rechaza atómicamente un bundle incompleto" % level_id)
	_check(_tile_cells_match_ascii(fallback_tiles, config),
			"%s/fallback conserva el conjunto ASCII de Tiles" % level_id)
	_check(fallback_tiles != null and fallback_tiles.get_custom_cell_count() == 0,
			"%s/fallback no crea polígonos alpha por celda" % level_id)
	var fallback_snapshot: Dictionary = _tilemap_snapshot(fallback_tiles)
	await _release_level(fallback)

	var authored: Level = await _instantiate_level(config)
	if authored == null:
		_check(false, "%s instancia el bundle authored" % level_id)
		return fallback_snapshot

	var authored_tiles: AuthoredTerrainLayer = \
			authored.get_node_or_null("Tiles") as AuthoredTerrainLayer
	_check(_is_authored_state(authored, config),
			"%s activa terrain + foreground como un bundle atómico" % level_id)
	_check(_tile_cells_match_ascii(authored_tiles, config),
			"%s/authored conserva el conjunto ASCII de Tiles" % level_id)
	_check(authored_tiles != null and authored_tiles.get_custom_cell_count() == 0,
			"%s/authored no deriva colisión del alfa" % level_id)
	var authored_snapshot: Dictionary = _tilemap_snapshot(authored_tiles)
	_check(_snapshots_match(fallback_snapshot, authored_snapshot),
			"%s no cambia celdas, atlas, one-way ni polígonos al activar arte" \
					% level_id)
	await _release_level(authored)
	return fallback_snapshot


func _test_additional_fallbacks(config: LevelConfig,
		expected_snapshot: Dictionary) -> void:
	var missing_config: LevelConfig = config.duplicate(true) as LevelConfig
	missing_config.foreground_art_path = MISSING_TEXTURE_PATH
	var missing: Level = await _instantiate_level(missing_config)
	_check(missing != null and _is_fallback_state(missing),
			"runtime conserva fallback si falta un miembro no vacío del bundle")
	if missing != null:
		_check(_snapshots_match(expected_snapshot,
				_tilemap_snapshot(missing.get_node_or_null("Tiles") as TileMapLayer)),
				"fallback por recurso ausente conserva la física")
		await _release_level(missing)

	var wrong_size_config: LevelConfig = config.duplicate(true) as LevelConfig
	wrong_size_config.terrain_art_path = WRONG_SIZE_TEXTURE_PATH
	var wrong_size: Level = await _instantiate_level(wrong_size_config)
	_check(wrong_size != null and _is_fallback_state(wrong_size),
			"runtime conserva fallback si una capa tiene dimensiones obsoletas")
	if wrong_size != null:
		_check(_snapshots_match(expected_snapshot,
				_tilemap_snapshot(wrong_size.get_node_or_null("Tiles") as TileMapLayer)),
				"fallback por tamaño incorrecto conserva la física")
		await _release_level(wrong_size)


func _instantiate_level(config: LevelConfig) -> Level:
	if config == null or _level_scene == null:
		return null
	_game_manager.set("pending_level_config", config)
	var level: Level = _level_scene.instantiate() as Level
	if level == null:
		_game_manager.set("pending_level_config", null)
		return null
	add_child(level)
	for _frame: int in READY_PHYSICS_FRAMES:
		await get_tree().physics_frame
	return level


func _release_level(level: Node) -> void:
	if level != null and is_instance_valid(level):
		level.queue_free()
	for _frame: int in RELEASE_FRAMES:
		await get_tree().process_frame
	_game_manager.set("pending_level_config", null)


func _is_authored_state(level: Level, config: LevelConfig) -> bool:
	if level == null:
		return false
	var terrain: Sprite2D = level.get_node_or_null("AuthoredTerrain") as Sprite2D
	var foreground: Sprite2D = level.get_node_or_null("AuthoredForeground") as Sprite2D
	var tiles: TileMapLayer = level.get_node_or_null("Tiles") as TileMapLayer
	if terrain == null or foreground == null or tiles == null:
		return false
	var bundle_visible: bool = terrain.visible and foreground.visible
	var textures_match: bool = terrain.texture != null and foreground.texture != null \
			and terrain.texture.resource_path == config.terrain_art_path \
			and foreground.texture.resource_path == config.foreground_art_path
	return bundle_visible and textures_match and tiles.collision_enabled \
			and tiles.self_modulate.a < 0.01 and _decor_visibility(level, false)


func _is_fallback_state(level: Level) -> bool:
	if level == null:
		return false
	var terrain: Sprite2D = level.get_node_or_null("AuthoredTerrain") as Sprite2D
	var foreground: Sprite2D = level.get_node_or_null("AuthoredForeground") as Sprite2D
	var tiles: TileMapLayer = level.get_node_or_null("Tiles") as TileMapLayer
	if terrain == null or foreground == null or tiles == null:
		return false
	return not terrain.visible and not foreground.visible \
			and tiles.visible and tiles.collision_enabled \
			and tiles.self_modulate.a > 0.99 and _decor_visibility(level, true)


func _decor_visibility(level: Level, expected: bool) -> bool:
	for layer_name: StringName in DECORATION_LAYERS:
		var layer: TileMapLayer = level.get_node_or_null(NodePath(layer_name)) \
				as TileMapLayer
		if layer == null or layer.visible != expected:
			return false
	return true


func _tile_cells_match_ascii(layer: TileMapLayer, config: LevelConfig) -> bool:
	if layer == null or config == null:
		return false
	var expected: Dictionary[Vector2i, bool] = {}
	var rows: PackedStringArray = config.get_rows()
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] in ["#", "S", "="]:
				expected[Vector2i(x, y)] = true
	var actual: Array[Vector2i] = layer.get_used_cells()
	if actual.size() != expected.size():
		return false
	for cell: Vector2i in actual:
		if not expected.has(cell):
			return false
	return true


func _tilemap_snapshot(layer: TileMapLayer) -> Dictionary:
	var snapshot: Dictionary[Vector2i, String] = {}
	if layer == null:
		return snapshot
	var physics_layers: int = 0 if layer.tile_set == null \
			else layer.tile_set.get_physics_layers_count()
	for cell: Vector2i in layer.get_used_cells():
		var parts: PackedStringArray = PackedStringArray([
			"source=%d" % layer.get_cell_source_id(cell),
			"atlas=%s" % layer.get_cell_atlas_coords(cell),
			"alternative=%d" % layer.get_cell_alternative_tile(cell),
			"physics_layers=%d" % physics_layers,
		])
		var data: TileData = layer.get_cell_tile_data(cell)
		if data == null:
			parts.append("tile_data=null")
		else:
			for physics_layer: int in physics_layers:
				var polygon_count: int = data.get_collision_polygons_count(
						physics_layer)
				parts.append("layer=%d;polygons=%d" % [
					physics_layer, polygon_count])
				for polygon_index: int in polygon_count:
					parts.append("l%dp%d=%s;one_way=%s;margin=%.4f" % [
						physics_layer,
						polygon_index,
						data.get_collision_polygon_points(
								physics_layer, polygon_index),
						data.is_collision_polygon_one_way(
								physics_layer, polygon_index),
						data.get_collision_polygon_one_way_margin(
								physics_layer, polygon_index),
					])
		snapshot[cell] = "|".join(parts)
	return snapshot


func _snapshots_match(before: Dictionary, after: Dictionary) -> bool:
	if before.size() != after.size():
		return false
	for cell: Variant in before:
		if not after.has(cell) or before[cell] != after[cell]:
			return false
	return true


func _cell_issue_suffix(cells: Array[Vector2i]) -> String:
	if cells.is_empty():
		return ""
	var sample: PackedStringArray = PackedStringArray()
	for index: int in mini(cells.size(), 8):
		sample.append(str(cells[index]))
	var remainder: String = "" if cells.size() <= 8 \
			else ", +%d" % (cells.size() - 8)
	return " (%d celdas: %s%s)" % [cells.size(), ", ".join(sample), remainder]


func _text_issue_suffix(issues: PackedStringArray) -> String:
	if issues.is_empty():
		return ""
	var sample: PackedStringArray = PackedStringArray()
	for index: int in mini(issues.size(), 8):
		sample.append(issues[index])
	var remainder: String = "" if issues.size() <= 8 \
			else ", +%d" % (issues.size() - 8)
	return " (%s%s)" % [", ".join(sample), remainder]


func _teardown() -> void:
	_game_manager.set("pending_level_config", _saved_pending_config)
	await ProbeTeardown.silence_audio(get_tree())
	_finish()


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
