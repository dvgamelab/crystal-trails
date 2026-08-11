extends Node
## Regresión del terreno letal del Mundo 3 (Tierras Volcánicas).
##
## Comprueba juntas las dos mitades del contrato de la lava:
##
## - se DIBUJA: una capa de tiles animados cubre exactamente las celdas `L`;
## - MATA: cada tramo tiene su área en `lethal_zone`, el mismo grupo que ya usan el
##   vacío y la marea, para no inventar un peligro que el jugador deba reaprender;
## - y NO es suelo: el TileMap de colisión no registra ni una celda ahí, porque la
##   rejilla ASCII sigue siendo la única autoridad de geometría.
##
## También verifica lo contrario, que es donde estaría el coste escondido: un mapa
## sin lava no crea ni un nodo.
##
## Ejecutar:
##   godot --headless --path . "res://tests/world3_probe.tscn"

const LEVEL_SCENE_PATH: String = "res://scenes/levels/level.tscn"
const VOLCANO_CONFIG_PATH: String = "res://resources/levels/volcano_01.tres"
const WORLD_PATH: String = "res://resources/levels/world_volcano.tres"
const ICE_CONFIG_PATH: String = "res://resources/levels/ice_01.tres"
const LAVA_TEXTURE_PATH: String = "res://assets/environments/volcano/lava_flow.png"
const READY_FRAMES: int = 8
const TILE: int = 32
const FRAMES: int = 8

var _checks: int = 0
var _failures: int = 0
var _level_scene: PackedScene
var _saved_config: LevelConfig


func _ready() -> void:
	_level_scene = load(LEVEL_SCENE_PATH) as PackedScene
	var manager: Node = get_node_or_null("/root/GameManager")
	_check(_level_scene != null and manager != null,
			"escena de nivel y GameManager disponibles")
	if _level_scene == null or manager == null:
		_finish()
		return
	_saved_config = manager.get("pending_level_config") as LevelConfig

	_test_texture()
	_test_world_sequence()
	_test_world_is_reachable()
	_test_campaign_epilogues()
	await _test_volcano_level()
	await _test_level_without_lava()
	await _test_heat_shortens_the_trail()
	await _test_boss_arena()
	await _test_lava_warrior()
	_test_symbols_are_known()
	await _test_moving_platforms_survived()
	await _test_new_hazards()

	manager.set("pending_level_config", _saved_config)
	await ProbeTeardown.silence_audio(get_tree())
	_finish()


func _test_texture() -> void:
	var texture: Texture2D = load(LAVA_TEXTURE_PATH) as Texture2D
	var ok: bool = texture != null
	_check(ok, "la tira de lava está importada")
	if not ok:
		return
	_check(texture.get_width() == TILE * FRAMES and texture.get_height() == TILE,
			"mide %d×%d, es decir %d fotogramas de %d px" % [
				TILE * FRAMES, TILE, FRAMES, TILE])


func _test_volcano_level() -> void:
	var config: LevelConfig = load(VOLCANO_CONFIG_PATH) as LevelConfig
	_check(config != null, "volcano_01 carga como LevelConfig")
	if config == null:
		return

	var expected: Array[Vector2i] = []
	var rows: PackedStringArray = config.get_rows()
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] == "L":
				expected.append(Vector2i(x, y))
	_check(expected.size() > 0,
			"el mapa declara %d celdas de lava" % expected.size())

	var level: Level = await _instantiate(config)
	if level == null:
		_check(false, "volcano_01 se instancia")
		return

	var field: Node = level.get_node_or_null("LavaField")
	_check(field != null, "el nivel monta LavaField")
	if field == null:
		await _release(level)
		return

	var layer: TileMapLayer = field.get_node_or_null("LavaTiles") as TileMapLayer
	_check(layer != null, "LavaField crea su capa de tiles")
	if layer != null:
		var painted: Array[Vector2i] = layer.get_used_cells()
		_check(painted.size() == expected.size(),
				"la capa cubre las %d celdas declaradas (pintadas %d)" % [
					expected.size(), painted.size()])
		var mismatch: int = 0
		for cell: Vector2i in expected:
			if not painted.has(cell):
				mismatch += 1
		_check(mismatch == 0,
				"cada celda `L` del mapa tiene su tile (%d sin pintar)" % mismatch)
		_check(not layer.collision_enabled,
				"la capa de lava no aporta colisión")

		var source: TileSetAtlasSource = layer.tile_set.get_source(0) as TileSetAtlasSource
		_check(source != null
				and source.get_tile_animation_frames_count(Vector2i.ZERO) == FRAMES,
				"el tile declara sus %d fotogramas" % FRAMES)

	var hazards: int = int(field.call(&"get_hazard_count"))
	_check(hazards > 0 and hazards <= expected.size(),
			"agrupa la lava en %d áreas para %d celdas" % [hazards, expected.size()])

	var grouped: int = 0
	for child: Node in field.get_children():
		if child is Area2D and child.is_in_group(&"lethal_zone"):
			grouped += 1
	_check(grouped == hazards,
			"las %d áreas están en lethal_zone" % hazards)

	# EL GRUPO ES SOLO LA MITAD DEL CONTRATO. La otra mitad es la capa física, y sin
	# ella el área existe, está en su grupo y no la ve nadie: la lava estuvo dos
	# versiones sin matar porque se puso en la capa 8 —`trail`— en vez de en la 16
	# —`hazard`—, y esta sonda daba el visto bueno mirando solo el grupo. Se comprueba
	# contra la MÁSCARA REAL del jugador, no contra un 16 escrito a mano: si algún día
	# cambian las capas del proyecto, esto sigue diciendo la verdad.
	var player: Player = level.get_player()
	var hurtbox: Area2D = null
	if player != null:
		hurtbox = player.get_node_or_null("Hurtbox") as Area2D
	_check(hurtbox != null, "el jugador expone su hurtbox")
	var invisible: int = 0
	var lava_layer: int = 0
	for child: Node in field.get_children():
		var area := child as Area2D
		if area == null or not area.is_in_group(&"lethal_zone"):
			continue
		lava_layer = area.collision_layer
		if hurtbox != null and (area.collision_layer & hurtbox.collision_mask) == 0:
			invisible += 1
	_check(invisible == 0,
			"y su capa (%d) entra en la máscara de la hurtbox (%d): la lava MATA"
					% [lava_layer, hurtbox.collision_mask if hurtbox != null else 0])

	# Y la misma capa que la marea, que es lo que el comentario prometía y no cumplía.
	var tide_scene: PackedScene = load("res://scenes/levels/rising_tide.tscn") as PackedScene
	if tide_scene != null:
		var tide: Node = tide_scene.instantiate()
		var tide_area := tide.get_node_or_null("Area") as Area2D
		_check(tide_area != null and tide_area.collision_layer == lava_layer,
				"la lava comparte capa con la marea (%d)" % lava_layer)
		tide.queue_free()

	await _test_falling_into_lava_kills(level, expected)
	# `kill_zone` distingue el vacío; la lava no debe usurparlo o el motivo de muerte
	# y su mensaje dejarían de decir la verdad.
	var usurped: int = 0
	for child: Node in field.get_children():
		if child is Area2D and child.is_in_group(&"kill_zone"):
			usurped += 1
	_check(usurped == 0, "y ninguna se hace pasar por el vacío (kill_zone)")

	var tiles: TileMapLayer = level.get_node_or_null("Tiles") as TileMapLayer
	var solid_on_lava: int = 0
	if tiles != null:
		for cell: Vector2i in expected:
			if tiles.get_cell_source_id(cell) != -1:
				solid_on_lava += 1
	_check(solid_on_lava == 0,
			"el TileMap de colisión no registra ninguna celda de lava")

	await _release(level)


func _test_level_without_lava() -> void:
	var config: LevelConfig = load(ICE_CONFIG_PATH) as LevelConfig
	if config == null:
		return
	var level: Level = await _instantiate(config)
	if level == null:
		return
	_check(level.get_node_or_null("LavaField") == null,
			"un mapa sin lava no crea ni un nodo de colada")
	await _release(level)


## Los diez mapas, su progresión y la regla que este bioma no puede romper: con calor
## al máximo el sendero vive 1,375 s y el foso más ancho cruzable pide 0,99 s, así que
## ningún hueco sobre lava puede pasar de seis celdas en un nivel caliente.
func _test_world_sequence() -> void:
	var world: LevelSequence = load(WORLD_PATH) as LevelSequence
	_check(world != null and world.size() == 10,
			"world_volcano registra diez niveles")
	if world == null:
		return

	var heated: int = 0
	var wide_gaps: PackedStringArray = PackedStringArray()
	var missing_art: PackedStringArray = PackedStringArray()
	var bad_crystals: PackedStringArray = PackedStringArray()

	for index: int in world.size():
		var config: LevelConfig = world.get_level(index)
		var expected := StringName("volcano_%02d" % (index + 1))
		_check(config != null and config.level_id == expected,
				"la entrada %02d carga %s" % [index + 1, expected])
		if config == null:
			continue
		if config.heat_rate > 0.0:
			heated += 1
		if not ResourceLoader.exists(config.terrain_art_path) \
				or not ResourceLoader.exists(config.foreground_art_path):
			missing_art.append(String(config.level_id))
		if config.validate_collectibles().size() > 0:
			bad_crystals.append(String(config.level_id))

		var limit: int = 6 if config.heat_rate > 0.0 else 8
		var rows: PackedStringArray = config.get_rows()
		for y: int in rows.size() - 1:
			if not rows[y + 1].contains("L"):
				continue
			var run: int = 0
			for x: int in rows[y].length():
				var over_lava: bool = x < rows[y + 1].length() and rows[y + 1][x] == "L"
				if rows[y][x] == "." and over_lava:
					run += 1
					if run > limit:
						wide_gaps.append("%s fila %d" % [config.level_id, y])
						break
				else:
					run = 0

	_check(missing_art.is_empty(),
			"los diez mapas tienen sus dos capas horneadas%s" % _suffix(missing_art))
	_check(bad_crystals.is_empty(),
			"y sus coleccionables validan%s" % _suffix(bad_crystals))
	_check(heated >= 5,
			"el calor aparece en %d de los diez niveles" % heated)
	_check(wide_gaps.is_empty(),
			"ningún hueco sobre lava supera lo que el arco cruza%s"
					% _suffix(wide_gaps))


## La regla que protege el mundo entero: por muy alto que suba el calor, el sendero
## nunca puede bajar del suelo medido, y el límite se aplica al PRODUCTO con la
## habilidad del personaje.
func _test_heat_shortens_the_trail() -> void:
	var config: LevelConfig = load("res://resources/levels/volcano_03.tres") as LevelConfig
	_check(config != null and config.heat_rate > 0.0,
			"volcano_03 declara calor")
	if config == null:
		return
	var level: Level = await _instantiate(config)
	if level == null:
		return
	var trails: TrailSystem = level.get_trail_system()
	var controller: Node = level.get_node_or_null("VolcanoWorldController")
	_check(controller != null, "el nivel monta VolcanoWorldController")
	_check(trails != null, "y expone su TrailSystem")
	if trails == null:
		await _release(level)
		return

	# Recién entrado al nivel el medidor ya corre, así que la escala no puede ser
	# exactamente 1: lo que se comprueba es que el calor entra POCO A POCO y no de
	# golpe, que es la diferencia entre una mecánica y un castigo.
	var initial: float = trails.get_environment_lifetime_scale()
	_check(initial > 0.9 and initial <= 1.0,
			"al entrar, el calor apenas ha recortado el sendero (%.3f)" % initial)
	# Se fuerza el peor caso posible y se comprueba el suelo, que es lo que impide
	# que un nivel caliente deje de poder cruzarse.
	trails.set_environment_lifetime_scale(0.05)
	_check(trails.get_effective_lifetime_scale() >= TrailSystem.MINIMUM_LIFETIME_SCALE,
			"el suelo de %.2f aguanta un factor ambiental extremo"
					% TrailSystem.MINIMUM_LIFETIME_SCALE)
	_check(TrailSystem.MINIMUM_LIFETIME_SCALE * 2.5 > 0.99,
			"y deja margen sobre los 0,99 s que pide el foso más ancho")
	trails.set_environment_lifetime_scale(1.0)
	await _release(level)


func _test_boss_arena() -> void:
	var config: LevelConfig = load("res://resources/levels/volcano_10.tres") as LevelConfig
	_check(config != null and config.is_boss_arena,
			"volcano_10 es arena de jefe")
	if config == null:
		return
	# Una arena no hace scroll (§6.8): tiene que caber en una pantalla de 20 celdas.
	_check(config.get_size_in_tiles().x <= 20,
			"la arena mide %d celdas de ancho" % config.get_size_in_tiles().x)
	var level: Level = await _instantiate(config)
	if level == null:
		return
	var boss: Node = level.get_boss()
	_check(boss != null, "el Gólem de Magma se instancia")
	if boss != null:
		var sprite: Sprite2D = boss.get_node_or_null("Sprite") as Sprite2D
		_check(sprite != null and sprite.hframes == 5,
				"y su hoja declara los cinco fotogramas del guion de jefe")
	await _release(level)


## EL MUNDO ESTABA CONSTRUIDO Y CERRADO CON LLAVE. Los diez mapas, las criaturas y el
## jefe pasaban sus comprobaciones porque esta sonda cargaba `world_volcano.tres` por
## ruta directa, pero el volcán no estaba en `WORLD_PATHS` y ningún jefe llamaba a
## `_unlock_world(&"volcano")`: desde el juego no había forma de llegar. Por eso aquí
## no se mira el recurso, se mira lo que el jugador puede alcanzar.
func _test_world_is_reachable() -> void:
	var manager: Node = get_node_or_null("/root/GameManager")
	var worlds: Array = manager.get("worlds") as Array
	var ids: PackedStringArray = PackedStringArray()
	for world: LevelSequence in worlds:
		ids.append(String(world.world_id))
	_check(ids.has("volcano"),
			"GameManager carga el mundo volcánico (%s)" % ", ".join(ids))
	_check(ids.size() >= 3 and ids[2] == "volcano",
			"y lo ordena detrás del hielo, que es de donde se llega")

	var rewards: Dictionary = GameManager.BOSS_REWARDS
	var chain: PackedStringArray = PackedStringArray()
	var characters: PackedStringArray = PackedStringArray()
	for world_id: StringName in [&"forest", &"ice", &"volcano"]:
		var reward: Dictionary = rewards.get(world_id, {}) as Dictionary
		chain.append(String(reward.get("next_world", &"")))
		characters.append(String(reward.get("character", &"")))
	_check(chain[0] == "ice" and chain[1] == "volcano",
			"el jefe del bosque abre el hielo y el del hielo abre el volcán")
	_check(chain[2] == "",
			"y el volcán no promete un mundo que todavía no existe")
	_check(characters[2] == String(AppearanceCatalog.CHARACTER_LAVA),
			"el Gólem de Magma concede el Guerrero de Lava")

	# Tres premios distintos. Antes eran un ternario cuyo `else` mandaba cualquier
	# bioma no helado al Guardián del Bosque: el volcán habría regalado el premio
	# del mundo 1 y nadie lo habría notado hasta jugarlo entero.
	var unique: Dictionary = {}
	for id: String in characters:
		unique[id] = true
	_check(unique.size() == 3 and not unique.has(""),
			"cada mundo regala un personaje distinto (%s)" % ", ".join(characters))
	var known: bool = true
	for id: String in characters:
		if AppearanceCatalog.get_character(StringName(id))["id"] != StringName(id):
			known = false
	_check(known, "y los tres existen en el catálogo")


## Ningún mundo puede terminar en seco. El bosque tenía epílogo desde la v12 y el
## hielo y el volcán no, así que vencer al jefe del hielo abría el volcán sin decir
## una palabra de por qué se va al sur.
func _test_campaign_epilogues() -> void:
	var missing: PackedStringArray = PackedStringArray()
	for world_id: StringName in [&"forest", &"ice", &"volcano"]:
		if not ResultsPanel.EPILOGUES.has(world_id):
			missing.append(String(world_id))
			continue
		var chapter: Dictionary = ResultsPanel.EPILOGUES[world_id] as Dictionary
		var pages: Array = chapter["pages"] as Array
		if pages.size() != 3:
			missing.append("%s: %d páginas" % [world_id, pages.size()])
		for key: StringName in pages:
			# Una clave sin traducir se devuelve TAL CUAL. Comprobar solo que "hay
			# texto" daría por bueno un epílogo que dice EPILOGUE_VOLCANO_1.
			if tr(key) == String(key):
				missing.append(String(key))
	_check(missing.is_empty(),
			"los tres mundos cierran con su epílogo traducido%s" % _suffix(missing))


const PALETTE_KEYS: PackedStringArray = ["hair_dark", "hair_mid", "hair_light",
		"skin_light", "skin_mid", "skin_blush"]


## El premio del mundo: catálogo, silueta, paleta y la única habilidad que este bioma
## podía dar sin mentirle a `reach_probe`.
func _test_lava_warrior() -> void:
	var backup: Dictionary = SaveSystem.get_data().duplicate(true)
	var lava: StringName = AppearanceCatalog.CHARACTER_LAVA

	_check(AppearanceCatalog.get_character(lava)["id"] == lava,
			"el Guerrero de Lava está en el catálogo")
	_check(not AppearanceCatalog.is_character_unlocked(lava),
			"y empieza bloqueado")
	_check(tr(&"CHAR_LAVA") != "CHAR_LAVA" and tr(&"CHAR_LAVA_DESC") != "CHAR_LAVA_DESC",
			"tiene nombre y descripción traducidos")

	var ability: Dictionary = AppearanceCatalog.ability_of(lava)
	_check(tr(ability.get("description_key", &"") as StringName) != "ABILITY_LAVA",
			"y su habilidad se explica en la pantalla de personajes")
	_check(not ability.has("trail_lifetime_scale"),
			"no toca la vida del sendero: esa es la identidad del Guardián del Bosque")
	var intake: float = float(ability.get("heat_rate_scale", 1.0))
	_check(intake > 0.0 and intake < 1.0,
			"absorbe menos calor (%.2f)" % intake)

	# Tres rectángulos como los demás, y ninguno simétrico: es lo que le distingue a
	# 320×180, donde el color ya casi no se lee.
	var rects: Array[Dictionary] = AppearanceCatalog.adornment_rects(
			lava, AppearanceCatalog.ACCESSORY_NONE)
	_check(rects.size() == 3, "lleva sus tres rectángulos de silueta")
	var mirrored: bool = false
	for a: Dictionary in rects:
		for b: Dictionary in rects:
			var ra: Rect2 = a["rect"] as Rect2
			var rb: Rect2 = b["rect"] as Rect2
			if ra != rb and is_equal_approx(ra.position.x, -rb.end.x) \
					and is_equal_approx(ra.position.y, rb.position.y):
				mirrored = true
	_check(not mirrored, "y su cresta es asimétrica, no dos cuernos como el Yeti")

	# La paleta se lee por donde llega a la pantalla —los parámetros del shader—, no
	# leyendo la tabla: si el shader dejara de recibir un color, la tabla seguiría bien.
	var lava_colors: PackedColorArray = _palette_of(lava)
	_check(lava_colors.size() == PALETTE_KEYS.size(),
			"el shader recibe sus seis colores")
	var timy: PackedColorArray = _palette_of(AppearanceCatalog.CHARACTER_TIMY)
	var skin_gap: float = minf(
			_color_gap(lava_colors[3], timy[3]), _color_gap(lava_colors[4], timy[4]))
	_check(skin_gap > 0.35,
			("la piel de basalto se separa de la de Timy en %.2f: es lo que impide "
					+ "que parezca Timy con otro peinado") % skin_gap)
	var collisions: PackedStringArray = PackedStringArray()
	for other: Dictionary in AppearanceCatalog.CHARACTERS:
		var id: StringName = StringName(other["id"])
		if id == lava:
			continue
		var colors: PackedColorArray = _palette_of(id)
		var far: bool = false
		for i: int in PALETTE_KEYS.size():
			if _color_gap(lava_colors[i], colors[i]) > 0.25:
				far = true
		if not far:
			collisions.append(String(id))
	_check(collisions.is_empty(),
			"y ninguna otra paleta se le parece%s" % _suffix(collisions))

	await _test_heat_resistance(intake)

	var data: Dictionary = SaveSystem.get_data()
	data.clear()
	data.merge(backup, true)
	SaveSystem.save_game()
	_check(not AppearanceCatalog.is_character_unlocked(lava),
			"la sonda deja el guardado como estaba")


## Lo que hace y lo que NO hace. La resistencia multiplica solo lo que entra: puesta
## sobre `config.heat_rate` frenaría también la recuperación en sombra y la recompensa
## sería, a medias, un castigo. Se mide contra el controlador real, no contra la tabla.
func _test_heat_resistance(intake: float) -> void:
	AppearanceCatalog.unlock_character(AppearanceCatalog.CHARACTER_LAVA)
	AppearanceCatalog.select_character(AppearanceCatalog.CHARACTER_LAVA)
	var config: LevelConfig = load("res://resources/levels/volcano_03.tres") as LevelConfig
	var level: Level = await _instantiate(config)
	if level == null:
		return
	var controller: Node = level.get_node_or_null("VolcanoWorldController")
	var player: Player = level.get_player()
	if controller == null or player == null:
		_check(false, "el nivel monta controlador y jugador para medir el calor")
		await _release(level)
		return
	_check(is_equal_approx(float(controller.get("_heat_intake")), intake),
			"el controlador recoge la resistencia del personaje elegido")

	# Al sol, junto a la colada: se compara la MISMA situación con y sin resistencia.
	var hot: float = _heat_delta(controller, 1.0)
	var resistant: float = _heat_delta(controller, intake)
	_check(hot > 0.0 and resistant > 0.0 and resistant < hot,
			"al sol se calienta más despacio (%.4f frente a %.4f)" % [resistant, hot])
	_check(is_equal_approx(resistant, hot * intake),
			"exactamente en la proporción que promete la habilidad")

	# Y a la sombra: la recuperación tiene que ser IDÉNTICA.
	var shade := Node2D.new()
	shade.add_to_group(&"volcano_shade")
	level.add_child(shade)
	shade.global_position = player.global_position
	var cool_plain: float = _heat_delta(controller, 1.0)
	var cool_resistant: float = _heat_delta(controller, intake)
	_check(cool_plain < 0.0,
			"a la sombra el medidor baja (%.4f)" % cool_plain)
	_check(is_equal_approx(cool_plain, cool_resistant),
			"y baja lo mismo con resistencia que sin ella: el premio no frena el refugio")
	await _release(level)


## Un segundo de calor desde el mismo punto de partida, con la resistencia dada.
func _heat_delta(controller: Node, intake: float) -> float:
	controller.set("_heat_intake", intake)
	controller.set("_heat", 0.5)
	controller.call(&"_update_heat", 1.0)
	return float(controller.get("_heat")) - 0.5


func _palette_of(id: StringName) -> PackedColorArray:
	var material: ShaderMaterial = AppearanceCatalog.make_material(
			id, AppearanceCatalog.TUNIC_AQUA)
	var colors: PackedColorArray = PackedColorArray()
	for key: String in PALETTE_KEYS:
		colors.append(material.get_shader_parameter(StringName(key)) as Color)
	return colors


func _color_gap(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


const ALL_WORLDS: PackedStringArray = [
	"res://resources/levels/world_forest.tres",
	"res://resources/levels/world_ice.tres",
	"res://resources/levels/world_volcano.tres",
]


## Ninguna letra de ningún mapa puede caer en el `_:` del `match`.
##
## Es la comprobación que faltaba cuando el Gólem de Magma se quedó con la `M` de las
## plataformas móviles. No la habría cazado ella sola —las dos letras existían—, pero
## sí caza a su hermana: la letra que alguien pone en un mapa y que el código no
## atiende. Las dos fallan igual de callado, porque el nivel carga perfectamente.
func _test_symbols_are_known() -> void:
	var unknown: Dictionary = {}
	var levels: int = 0
	for path: String in ALL_WORLDS:
		var world: LevelSequence = load(path) as LevelSequence
		if world == null:
			continue
		for index: int in world.size():
			var config: LevelConfig = world.get_level(index)
			if config == null:
				continue
			levels += 1
			for row: String in config.get_rows():
				for i: int in row.length():
					var symbol: String = row[i]
					if not Level.SYMBOL_TABLE.has(symbol):
						unknown["%s:%s" % [config.level_id, symbol]] = true
	var offenders: PackedStringArray = PackedStringArray()
	for key: String in unknown:
		offenders.append(key)
	_check(levels >= 29,
			"la tabla se comprueba contra los %d niveles de los tres mundos" % levels)
	_check(offenders.is_empty(),
			"ningún mapa usa una letra que el código ignore%s" % _suffix(offenders))


## `level_07` es el ÚNICO mapa con plataformas móviles del juego, así que era el único
## sitio donde el choque de símbolos se veía: durante la v33 y la v34 generó tres
## Gólems de Magma en mitad del bosque, y la suite entera siguió en verde.
func _test_moving_platforms_survived() -> void:
	var config: LevelConfig = load("res://resources/levels/level_07.tres") as LevelConfig
	if config == null:
		_check(false, "level_07 carga")
		return
	var expected: int = 0
	for row: String in config.get_rows():
		for i: int in row.length():
			if row[i] == "M" or row[i] == "N":
				expected += 1
	_check(expected > 0, "level_07 declara %d plataformas móviles" % expected)

	var level: Level = await _instantiate(config)
	if level == null:
		return
	_check(level.get_platforms().size() == expected,
			"y el nivel monta exactamente esas %d (montó %d)"
					% [expected, level.get_platforms().size()])
	_check(level.get_boss() == null,
			"sin ningún jefe volcánico de propina en mitad del bosque")
	await _release(level)


## Los tres peligros nuevos: gas, bombas y el ave.
func _test_new_hazards() -> void:
	# Fumarolas. El gas manda sobre la sombra, y eso hay que medirlo contra el
	# controlador: es la única regla del medidor que no se ve leyendo el mapa.
	var config: LevelConfig = load("res://resources/levels/volcano_04.tres") as LevelConfig
	var level: Level = await _instantiate(config)
	if level == null:
		return
	var vents: Array = level.get_tree().get_nodes_in_group(&"sulfur_vent")
	_check(vents.size() >= 3, "volcano_04 monta %d fumarolas" % vents.size())

	var offsets: Dictionary = {}
	for node: Node in vents:
		offsets[snappedf((node as SulfurVent).phase_offset, 0.01)] = true
	_check(offsets.size() == vents.size(),
			"y ninguna comparte compás con otra: son un camino, no una pared")

	var controller: Node = level.get_node_or_null("VolcanoWorldController")
	var player: Player = level.get_player()
	if controller != null and player != null and not vents.is_empty():
		var vent := vents[0] as SulfurVent
		# Se fuerza la emisión y se mete al jugador dentro, con un refugio encima:
		# es el caso que decide si la fumarola es un peligro o un adorno.
		vent.set("_phase", SulfurVent.Phase.VENTING)
		vent.set("_time", SulfurVent.DORMANT + SulfurVent.HISS + 0.1)
		player.global_position = vent.global_position - Vector2(0.0, 20.0)
		var shade := Node2D.new()
		shade.add_to_group(&"volcano_shade")
		level.add_child(shade)
		shade.global_position = player.global_position
		controller.set("_heat", 0.5)
		controller.call(&"_update_heat", 1.0)
		var inside: float = float(controller.get("_heat")) - 0.5
		_check(inside > 0.0,
				"dentro del gas el calor SUBE aunque haya sombra (%.3f)" % inside)
		vent.set("_phase", SulfurVent.Phase.DORMANT)
		vent.set("_time", 0.0)
		controller.set("_heat", 0.5)
		controller.call(&"_update_heat", 1.0)
		var outside: float = float(controller.get("_heat")) - 0.5
		_check(outside < 0.0,
				"y con la fumarola dormida el refugio vuelve a enfriar (%.3f)" % outside)
	await _release(level)

	# Bocas de fuego: sus bombas viven dentro y salen apagadas, porque disparar no
	# puede instanciar nada (§8).
	config = load("res://resources/levels/volcano_08.tres") as LevelConfig
	level = await _instantiate(config)
	if level == null:
		return
	var spouts: Array = level.get_tree().get_nodes_in_group(&"fire_spout")
	_check(spouts.size() >= 3, "volcano_08 monta %d bocas de fuego" % spouts.size())
	var pooled: int = _count_bombs(spouts)
	_check(pooled == spouts.size() * FireSpout.POOL,
			"con sus %d bombas en reserva" % pooled)
	if not spouts.is_empty():
		var spout := spouts[0] as FireSpout
		_check(spout.get_charge() >= 0.0 and spout.get_charge() <= 1.0,
				"la carga de la boca vive entre 0 y 1")
		# DISPARAR NO PUEDE INSTANCIAR NADA (§8). Se fuerzan más disparos que bombas
		# tiene el pool: si alguno creara una, el recuento subiría.
		for _shot: int in FireSpout.POOL + 2:
			spout.call(&"_fire")
		_check(_count_bombs(spouts) == pooled,
				"y disparar %d veces no crea ni un nodo nuevo" % (FireSpout.POOL + 2))
		var flying: int = 0
		for child: Node in spout.get_children():
			if child is Projectile and (child as Projectile).active:
				flying += 1
		_check(flying == FireSpout.POOL,
				"las %d salen de la reserva, no de la nada" % flying)
	await _release(level)

	# El ave: mitológica, sí, pero comparte los contratos de cualquier enemigo.
	config = load("res://resources/levels/volcano_07.tres") as LevelConfig
	level = await _instantiate(config)
	if level == null:
		return
	# Se cuenta por la TEXTURA y no por el nombre del nodo ni por el grupo: el nombre
	# lo puede cambiar Godot al desduplicar y el grupo es un contrato que no verifica
	# de qué criatura se trata. La hoja sí.
	var birds: int = 0
	var flyer: Enemy = null
	for node: Node in _all_descendants(level):
		var sprite := node.get_node_or_null("Sprite") as Sprite2D
		if sprite != null and sprite.texture != null \
				and sprite.texture.resource_path.ends_with("ash_bird.png"):
			birds += 1
			if node is Enemy:
				flyer = node as Enemy
	_check(birds >= 2, "volcano_07 monta %d aves de ceniza" % birds)
	_check(flyer != null and flyer.stats != null and flyer.stats.gravity == 0.0,
			"vuela: no le afecta la gravedad")
	_check(flyer != null and flyer.get_node_or_null("Hitbox") != null,
			"y comparte el contrato de cualquier enemigo: se puede aplastar")
	await _release(level)

	_test_every_creature_has_a_brain()


## TODA CRIATURA TIENE QUE TENER MAQUINA DE ESTADOS.
##
## `scoria_golem.tscn` se quedó sin ella. `Enemy._ready` hace `_machine.setup(self)`
## sobre un `null`, así que el gólem no se movía ni un píxel y escupía un error de
## script POR FOTOGRAMA. Nada de eso bajaba una comprobación: el nivel cargaba, el
## bicho salía dibujado y la suite seguía en verde con los errores pasando por
## stderr, que es donde nadie mira. Se descubrió leyendo la salida de esta sonda.
func _test_every_creature_has_a_brain() -> void:
	var scenes: PackedStringArray = [
		"res://scenes/enemies/magma_salamander.tscn",
		"res://scenes/enemies/ember_wisp.tscn",
		"res://scenes/enemies/scoria_golem.tscn",
		"res://scenes/enemies/ash_bird.tscn",
		"res://scenes/bosses/boss_magma_golem.tscn",
	]
	var brainless: PackedStringArray = PackedStringArray()
	for path: String in scenes:
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			brainless.append(path.get_file() + " (no carga)")
			continue
		var node: Node = packed.instantiate()
		var machine: Node = node.get_node_or_null("StateMachine")
		var states: int = 0
		if machine != null:
			for child: Node in machine.get_children():
				if child is StateNode:
					states += 1
		if machine == null or states == 0:
			brainless.append(path.get_file())
		node.queue_free()
	_check(brainless.is_empty(),
			"las cinco criaturas del bioma tienen máquina de estados%s"
					% _suffix(brainless))


## LA PRUEBA QUE FALTABA: METER AL JUGADOR EN LA LAVA Y VER SI MUERE.
##
## Todo lo demás que esta sonda comprobaba sobre la lava era cierto y no servía de
## nada. Las áreas existían, estaban donde tocaba, agrupadas por tramos y en
## `lethal_zone`; simplemente vivían en una capa física que la hurtbox del jugador no
## mira, así que se podía caer dentro y seguir andando. Dos versiones enteras.
##
## La lección no es «faltaba una comprobación», es CUÁL faltaba: verificar las piezas
## de un mecanismo no verifica el mecanismo. Esta comprobación no sabe nada de capas
## ni de grupos —los deja pasar sin mirarlos— y por eso no se la puede engañar
## cambiando la implementación.
func _test_falling_into_lava_kills(level: Level, cells: Array[Vector2i]) -> void:
	var player: Player = level.get_player()
	if player == null or cells.is_empty():
		_check(false, "hay jugador y lava con la que probarlo")
		return

	# El motivo se recoge en un ARRAY, no en una variable suelta: GDScript captura los
	# locales por VALOR en las lambdas, así que asignar dentro no cambia nada fuera y
	# la comprobación leía siempre la cadena vacía. Los contenedores se capturan por
	# referencia y sí traen el dato de vuelta.
	var reported: Array[StringName] = []
	var listener: Callable = func(cause: StringName) -> void: reported.append(cause)
	EventBus.player_died.connect(listener)

	# Centro exacto de una celda de lava. Se cae dentro, no se roza el borde.
	var cell: Vector2i = cells[0]
	player.global_position = Vector2(
			(float(cell.x) + 0.5) * float(TILE), (float(cell.y) + 0.5) * float(TILE))
	player.velocity = Vector2.ZERO
	for _frame: int in 6:
		await get_tree().physics_frame

	_check(player.is_dead(), "caer dentro de la lava MATA")
	_check(reported.size() == 1 and reported[0] == &"lava",
			"y el motivo que se emite es «lava», no «marea» (fue %s)" % str(reported))

	EventBus.player_died.disconnect(listener)


func _count_bombs(spouts: Array) -> int:
	var total: int = 0
	for node: Node in spouts:
		for child: Node in node.get_children():
			if child is Projectile:
				total += 1
	return total


func _all_descendants(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		for child: Node in node.get_children():
			found.append(child)
			pending.append(child)
	return found


func _suffix(entries: PackedStringArray) -> String:
	if entries.is_empty():
		return ""
	return " (%s)" % ", ".join(entries)


func _instantiate(config: LevelConfig) -> Level:
	var manager: Node = get_node_or_null("/root/GameManager")
	manager.set("pending_level_config", config)
	var level: Level = _level_scene.instantiate() as Level
	if level == null:
		manager.set("pending_level_config", null)
		return null
	add_child(level)
	for _frame: int in READY_FRAMES:
		await get_tree().physics_frame
	return level


func _release(level: Node) -> void:
	if level != null and is_instance_valid(level):
		level.queue_free()
	for _frame: int in 4:
		await get_tree().process_frame
	var manager: Node = get_node_or_null("/root/GameManager")
	manager.set("pending_level_config", null)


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
