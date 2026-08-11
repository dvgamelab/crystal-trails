class_name Level
extends Node2D
## Nivel genérico: pinta un LevelConfig y coloca todo lo que contiene.
##
## Hay UNA escena de nivel y N configuraciones. Añadir un nivel es escribir un
## .tres, no duplicar una escena; y la selección de nivel de H7 solo tendrá que
## asignar `GameManager.pending_level_config` y cargar esta misma escena.

## Tiles base. Estas cuatro coordenadas conservan su significado desde H5 y son el
## respaldo de la selección automática: si a la tabla de vecindad le faltase un caso,
## sale un tile correcto en lugar de un hueco vacío.
const TILE_GRASS: Vector2i = Vector2i(0, 0)
const TILE_DIRT: Vector2i = Vector2i(1, 0)
const TILE_WOOD: Vector2i = Vector2i(2, 0)
const TILE_STONE: Vector2i = Vector2i(3, 0)
const TILE_SECRET: Vector2i = Vector2i(0, 0)
const SOURCE_ID: int = 0

# --- Tiles de la Fase 4: 48 piezas donde antes había 4 ---
#
# Nombres por función, no por posición en el atlas: si mañana se reordena la hoja, se
# cambian estas constantes y nada más.
const TILE_GRASS_LEFT_VARIANTS: Array[Vector2i] = [
	Vector2i(4, 0), Vector2i(0, 10),
]
const TILE_GRASS_RIGHT_VARIANTS: Array[Vector2i] = [
	Vector2i(5, 0), Vector2i(1, 10),
]
const TILE_GRASS_SINGLE_VARIANTS: Array[Vector2i] = [
	Vector2i(6, 0), Vector2i(2, 10),
]
## Variantes de superficie con césped. Se eligen al azar con semilla derivada de la celda,
## así que el mismo mapa se pinta siempre igual pero no se ve un patrón.
## Variantes de superficie. La fila 6 son las piezas "con vida" del catalogo ampliado:
## flores, musgo, guijarros asomando, vetas de cristal y raices.
##
## De 5 a 13 variantes, y el motivo es medible: un tramo llano del nivel 1 tiene 30
## celdas de ancho. Con 5 variantes cada una sale seis veces y el ojo pilla el patron
## enseguida — se lee como papel pintado. Con 13 el patron deja de existir a la
## escala en la que se juega.
const TILE_GRASS_VARIANTS: Array[Vector2i] = [
	Vector2i(0, 0), Vector2i(7, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
	Vector2i(0, 6), Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6),
	Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6),
]
## Y la fila 7 para la tierra: raices gruesas, vetas de cristal y bolsas de grava.
const TILE_DIRT_VARIANTS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(3, 1), Vector2i(4, 1), Vector2i(5, 1),
	Vector2i(0, 7), Vector2i(1, 7), Vector2i(2, 7), Vector2i(3, 7), Vector2i(4, 7),
]
const TILE_DIRT_LEFT: Vector2i = Vector2i(6, 1)
const TILE_DIRT_RIGHT: Vector2i = Vector2i(7, 1)
const TILE_DIRT_COLUMN: Vector2i = Vector2i(0, 2)
## Tierra profunda: se usa a partir de cierta hondura para que el subsuelo no sea un
## bloque plano del mismo color de arriba abajo.
const TILE_DEEP_VARIANTS: Array[Vector2i] = [
	Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2),
]
const TILE_CORNER_OUT_LEFT_VARIANTS: Array[Vector2i] = [
	Vector2i(4, 2), Vector2i(0, 10),
]
const TILE_CORNER_OUT_RIGHT_VARIANTS: Array[Vector2i] = [
	Vector2i(5, 2), Vector2i(1, 10),
]
const TILE_CORNER_IN_LEFT: Vector2i = Vector2i(6, 2)
const TILE_CORNER_IN_RIGHT: Vector2i = Vector2i(7, 2)
const TILE_PLATFORM_LEFT_VARIANTS: Array[Vector2i] = [
	Vector2i(0, 3), Vector2i(3, 10),
]
const TILE_PLATFORM_MID_VARIANTS: Array[Vector2i] = [
	Vector2i(1, 3), Vector2i(4, 10),
]
const TILE_PLATFORM_RIGHT_VARIANTS: Array[Vector2i] = [
	Vector2i(2, 3), Vector2i(5, 10),
]
const TILE_PLATFORM_SINGLE_VARIANTS: Array[Vector2i] = [
	Vector2i(3, 3), Vector2i(6, 10),
]
const TILE_WOOD_LEFT: Vector2i = Vector2i(4, 3)
const TILE_WOOD_RIGHT: Vector2i = Vector2i(5, 3)
const TILE_WOOD_SINGLE: Vector2i = Vector2i(6, 3)
const TILE_STONE_TOP_VARIANTS: Array[Vector2i] = [
	Vector2i(7, 3), Vector2i(7, 10),
]
const TILE_STONE_TOP_LEFT_VARIANTS: Array[Vector2i] = [Vector2i(3, 12)]
const TILE_STONE_TOP_RIGHT_VARIANTS: Array[Vector2i] = [Vector2i(4, 12)]
const TILE_STONE_TOP_SINGLE_VARIANTS: Array[Vector2i] = [Vector2i(5, 12)]
const TILE_STONE_VARIANTS: Array[Vector2i] = [
	Vector2i(3, 0), Vector2i(0, 4), Vector2i(1, 4),
	Vector2i(6, 12), Vector2i(7, 12),
]
const TILE_STONE_LEFT_VARIANTS: Array[Vector2i] = [
	Vector2i(0, 12), Vector2i(3, 12),
]
const TILE_STONE_RIGHT_VARIANTS: Array[Vector2i] = [
	Vector2i(1, 12), Vector2i(4, 12),
]
const TILE_STONE_SINGLE_VARIANTS: Array[Vector2i] = [
	Vector2i(2, 12), Vector2i(5, 12),
]
const TILE_WOOD_LEFT_VARIANTS: Array[Vector2i] = [
	Vector2i(0, 13), Vector2i(4, 13),
]
const TILE_WOOD_MID_VARIANTS: Array[Vector2i] = [
	Vector2i(1, 13), Vector2i(5, 13),
]
const TILE_WOOD_RIGHT_VARIANTS: Array[Vector2i] = [
	Vector2i(2, 13), Vector2i(6, 13),
]
const TILE_WOOD_SINGLE_VARIANTS: Array[Vector2i] = [
	Vector2i(3, 13), Vector2i(7, 13),
]
const TILE_BRICK_VARIANTS: Array[Vector2i] = [
	Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4),
]
const TILE_DIRT_BOTTOM: Vector2i = Vector2i(6, 4)
const TILE_CONTACT_SHADOW: Vector2i = Vector2i(7, 4)
## Decoración, sin colisión. Va en su propia capa.
const TILE_DECOR: Array[Vector2i] = [
	Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5),
	Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5),
]
## Tres familias transparentes y sin colision: pared retrasada, remate colgante y
## transicion superpuesta entre materiales.
const TILE_BACK_WALLS: Array[Vector2i] = [
	Vector2i(0, 8), Vector2i(1, 8), Vector2i(2, 8), Vector2i(3, 8),
	Vector2i(4, 8), Vector2i(5, 8), Vector2i(6, 8), Vector2i(7, 8),
]
const TILE_HANGING: Array[Vector2i] = [
	Vector2i(0, 9), Vector2i(1, 9), Vector2i(2, 9), Vector2i(3, 9),
	Vector2i(4, 9), Vector2i(5, 9), Vector2i(6, 9),
]
const TILE_TRANSITIONS: Array[Vector2i] = [
	Vector2i(0, 11), Vector2i(1, 11), Vector2i(2, 11), Vector2i(3, 11),
	Vector2i(4, 11), Vector2i(5, 11), Vector2i(6, 11), Vector2i(7, 11),
]
## A partir de cuántas celdas de hondura la tierra pasa a ser tierra profunda.
const DEEP_DIRT_DEPTH: int = 3
## Probabilidad de que una celda de superficie despejada lleve un adorno. Baja a
## propósito: la decoración se nota cuando es ocasional, y a un 40% sería un jardín.
const DECOR_CHANCE: float = 0.14
const HANGING_CHANCE: float = 0.42
const SURFACE_OVERLAY_CHANCE: float = 0.055

## Margen bajo el nivel donde se coloca la zona mortal.
const KILL_ZONE_MARGIN: float = 96.0
## Colores de fondo. El de día coincide con el de project.godot.
const SKY_DAY: Color = Color(0.094, 0.22, 0.847)
const SKY_DARK: Color = Color(0.03, 0.05, 0.13)
## Recorrido de las plataformas móviles según su símbolo.
const PLATFORM_TRAVEL_H: Vector2 = Vector2(96.0, 0.0)
const PLATFORM_TRAVEL_V: Vector2 = Vector2(0.0, -80.0)

@export var config: LevelConfig

@export_group("Escenas")
@export var player_scene: PackedScene
@export var checkpoint_scene: PackedScene
@export var goal_scene: PackedScene
@export var fragment_scene: PackedScene
@export var crystal_scene: PackedScene
@export var bonus_scene: PackedScene
@export var key_scene: PackedScene
@export var powerup_scene: PackedScene
@export var platform_scene: PackedScene
@export var slug_scene: PackedScene
@export var bat_scene: PackedScene
@export var shroom_scene: PackedScene
@export var climber_scene: PackedScene
@export var plant_scene: PackedScene
@export var boss_scene: PackedScene
@export var yeti_boss_scene: PackedScene
@export var frost_hopper_scene: PackedScene
@export var ice_wisp_scene: PackedScene
@export var fragile_ice_scene: PackedScene
@export var warmth_beacon_scene: PackedScene
@export var falling_icicle_scene: PackedScene
@export var magma_salamander_scene: PackedScene
@export var ember_wisp_scene: PackedScene
@export var scoria_golem_scene: PackedScene
@export var magma_boss_scene: PackedScene
@export var ash_bird_scene: PackedScene
@export var fire_spout_scene: PackedScene
@export var bounce_shroom_scene: PackedScene
@export var breakable_block_scene: PackedScene
@export var air_current_scene: PackedScene
@export var crystal_switch_scene: PackedScene
@export var gate_door_scene: PackedScene
@export var vine_scene: PackedScene
@export var hint_scene: PackedScene

@onready var _tiles: AuthoredTerrainLayer = $Tiles
@onready var _secret_tiles: TileMapLayer = $SecretTiles
@onready var _authored_secret: Sprite2D = $AuthoredSecret
## Tres planos visuales separados; ninguno participa en fisica.
## Celdas `L` del mapa y la colada que las dibuja. Solo existen si el mapa las usa.
var _lava_cells: Array[Vector2i] = []
var _lava_field: LavaField

@onready var _back_decor: TileMapLayer = $BackDecorTiles
@onready var _decor: TileMapLayer = $DecorTiles
@onready var _front_decor: TileMapLayer = $FrontDecorTiles
@onready var _authored_terrain: Sprite2D = $AuthoredTerrain
@onready var _authored_foreground: Sprite2D = $AuthoredForeground
@onready var _camera: GameCamera = $Camera
@onready var _entities: Node2D = $Entities
@onready var _trail_system: TrailSystem = $TrailSystem
@onready var _fx: FxPool = $FxPool
@onready var _powerups: PowerupSystem = $PowerupSystem
@onready var _secret: SecretTracker = $SecretTracker
@onready var _tide: RisingTide = $RisingTide
@onready var _darkness: CanvasModulate = $Darkness
@onready var _kill_zone: Area2D = $KillZone
@onready var _kill_shape: CollisionShape2D = $KillZone/Shape
@onready var _touch_controls: TouchControls = $TouchControls
@onready var _options: OptionsMenu = $OptionsMenu
@onready var _pause: PauseMenu = $PauseMenu
@onready var _dev: DevScreen = $DevScreen
@onready var _hud: Hud = $Hud
@onready var _results: ResultsPanel = $ResultsPanel
@onready var _game_over: GameOverPanel = $GameOverPanel
@onready var _sky: ParallaxSky = $ParallaxSky
@onready var _ice_world: IceWorldController = $IceWorldController
## Director del Mundo 3. Se crea en caliente y solo en su bioma: el resto de mundos no
## tienen por que cargar con un nodo que no usan.
var _volcano_world: VolcanoWorldController

var _player: Player
var _spawn: Vector2 = Vector2.ZERO
var _size_px: Vector2 = Vector2.ZERO
var _pickups: Array[Pickup] = []
var _crystals: Array[Pickup] = []
var _collectibles: Array[Pickup] = []
var _checkpoint_collectibles: Dictionary = {}
var _key_cell: Vector2i = Vector2i(-1, -1)
var _chest_cell: Vector2i = Vector2i(-1, -1)
var _powerup_pickups: Array[PowerupPickup] = []
var _platforms: Array[MovingPlatform] = []
var _hints: Array[HintZone] = []
var _boundary_bodies: Array[StaticBody2D] = []
## Tamano del mapa en celdas. Fuera de estos limites se considera SOLIDO.
var _map_bounds: Vector2i = Vector2i.ZERO
var _rows_cache: PackedStringArray = PackedStringArray()
var _boss: BossTurtle
var _goal: LevelGoal

func _ready() -> void:
	add_to_group(&"level")
	# Permite que la selección de nivel elija la configuración sin duplicar escena.
	if GameManager.pending_level_config != null:
		config = GameManager.pending_level_config
		GameManager.pending_level_config = null

	if config == null:
		push_error("Level: falta LevelConfig")
		return

	var tiles: Vector2i = config.get_size_in_tiles()
	if tiles == Vector2i.ZERO:
		push_error("Level: el mapa de %s está vacío" % config.level_id)
		return
	_size_px = Vector2(tiles) * float(config.tile_size)
	if not config.tileset_path.is_empty() and ResourceLoader.exists(config.tileset_path):
		var world_tileset: TileSet = load(config.tileset_path) as TileSet
		_tiles.tile_set = world_tileset
		_back_decor.tile_set = world_tileset
		_decor.tile_set = world_tileset
		_front_decor.tile_set = world_tileset
	_sky.configure_biome(config)
	_fx.configure_biome(config.biome_id)

	_paint(config.get_rows())
	_configure_authored_art()
	_setup_bounds()
	_setup_tide()
	_spawn_player()
	_apply_modifiers()
	_ice_world.configure(config, _player)
	_configure_volcano_world()

	_secret.setup(config.level_id)
	_secret.unlocked.connect(_on_secret_unlocked)
	# El engranaje de los controles táctiles y el menú de pausa abren las MISMAS
	# opciones: una sola implementación para los dos caminos.
	_options.bind(_touch_controls)
	# Opciones abiertas DESDE la pausa vuelven a la pausa al cerrarse, no al juego.
	# Antes te devolvían directamente a la partida en marcha, así que ajustar un
	# volumen a mitad de nivel te reanudaba de golpe sin haberlo pedido.
	_pause.options_requested.connect(_on_options_requested_from_pause)
	_pause.dev_requested.connect(_on_dev_requested_from_pause)
	_options.closed.connect(_on_modal_closed)
	_dev.closed.connect(_on_modal_closed)
	_hud.bind(config)
	_results.bind(config)
	_game_over.bind(config)

	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.crystal_collected.connect(_on_crystal_collected)
	EventBus.checkpoint_reached.connect(_on_checkpoint_reached)
	EventBus.player_respawned.connect(_on_player_respawned)
	EventBus.level_completed.connect(_on_level_completed)
	GameManager.state_changed.connect(_on_game_state_changed)
	GameManager.start_level(config.level_id, _spawn)
	_capture_checkpoint_collectibles()

	# La música la elige el nivel, que es quien sabe si es una arena de jefe.
	var music: StringName = config.music_context
	if config.is_boss_arena and music == &"forest":
		music = AudioManager.MUSIC_BOSS
	AudioManager.play_music_context(music)

## Sustituye solo el dibujo del TileMap por una ilustracion horneada. La capa de
## terreno sigue habilitada y conserva todas sus celdas y poligonos de colision.
func _configure_authored_art() -> void:
	var has_terrain_path: bool = not config.terrain_art_path.is_empty()
	var has_foreground_path: bool = not config.foreground_art_path.is_empty()
	if not has_terrain_path and not has_foreground_path:
		return
	if not has_terrain_path or not has_foreground_path:
		push_warning("Level: paquete authored incompleto para %s" % config.level_id)
		return
	if not ResourceLoader.exists(config.terrain_art_path) \
			or not ResourceLoader.exists(config.foreground_art_path):
		push_warning("Level: faltan ilustraciones authored para %s" % config.level_id)
		return

	var terrain_texture: Texture2D = load(config.terrain_art_path) as Texture2D
	var foreground_texture: Texture2D = load(config.foreground_art_path) as Texture2D
	if terrain_texture == null or foreground_texture == null:
		push_warning("Level: no se pudo cargar el paquete authored de %s" % config.level_id)
		return
	var expected_size: Vector2i = Vector2i(_size_px)
	var terrain_size: Vector2i = Vector2i(
			terrain_texture.get_width(), terrain_texture.get_height())
	var foreground_size: Vector2i = Vector2i(
			foreground_texture.get_width(), foreground_texture.get_height())
	if terrain_size != expected_size or foreground_size != expected_size:
		push_warning("Level: authored de %s mide terrain=%s foreground=%s; esperado=%s"
				% [config.level_id, terrain_size, foreground_size, expected_size])
		return

	# La activacion ocurre solo despues de validar ambas capas. Si una fuente falta
	# o esta obsoleta, el TileMap y su decorador siguen visibles como fallback.
	_authored_terrain.texture = terrain_texture
	_authored_terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_authored_terrain.visible = true
	_authored_foreground.texture = foreground_texture
	_authored_foreground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_authored_foreground.visible = true
	# Transparencia visual, no `enabled = false`: la fisica del TileMap sigue activa.
	_tiles.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	if config.authored_collision_from_alpha:
		_apply_authored_collision(terrain_texture)
	_back_decor.visible = false
	_decor.visible = false
	_front_decor.visible = false
	# El mismo orden para jugador, enemigos y coleccionables: todos quedan por
	# delante de este plano decorativo.
	_entities.z_index = 5

	if not config.secret_art_path.is_empty() \
			and ResourceLoader.exists(config.secret_art_path):
		_authored_secret.texture = load(config.secret_art_path) as Texture2D
		_authored_secret.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_authored_secret.visible = true
		# La capa procedural conserva la colisión hasta abrir el secreto.
		_secret_tiles.self_modulate = Color(1.0, 1.0, 1.0, 0.0)

## Recorta la colisión de cada celda expuesta al alfa real de la ilustración.
##
## Sin esto, la ilustración y la física dicen cosas distintas: el dibujo tiene bordes
## comidos y la colisión sigue siendo un cuadrado completo, así que el jugador choca
## contra píxeles transparentes. Con esto, la cuadrícula deja de existir también para
## la física y el terreno puede tener la silueta que quiera.
##
## SOLO SE MIRAN LAS CELDAS QUE TOCAN AIRE. El tallado del horneado ocurre únicamente en
## bordes expuestos, así que el interior de una masa es opaco por construcción; recorrerlo
## serían cientos de miles de lecturas de píxel para confirmar lo que ya se sabe.
##
## La madera (`=`) NO entra: su dibujo vive en la capa de vegetación, no en la de terreno,
## así que aquí su celda está vacía y recortarla la dejaría sin la plataforma one-way. Su
## colisión sigue siendo la del TileSet, que es justo lo que las sondas comprueban.
func _apply_authored_collision(terrain_texture: Texture2D) -> void:
	if terrain_texture == null or _tiles == null:
		return
	var image: Image = terrain_texture.get_image()
	if image == null:
		return

	var rows: PackedStringArray = config.get_rows()
	var exposed: Array[Vector2i] = []
	for y: int in rows.size():
		for x: int in rows[y].length():
			var symbol: String = rows[y][x]
			if symbol != "#" and symbol != "S":
				continue
			var cell: Vector2i = Vector2i(x, y)
			for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT,
					Vector2i.UP, Vector2i.DOWN]:
				var neighbor: String = _symbol_at(rows, cell + direction)
				if neighbor != "#" and neighbor != "S" and neighbor != "X":
					exposed.append(cell)
					break

	_tiles.apply_alpha_collision(image, config.tile_size, exposed)

# ---------------------------------------------------------------------------
# Pintado del mapa
# ---------------------------------------------------------------------------

func _paint(rows: PackedStringArray) -> void:
	var solid: Dictionary[Vector2i, bool] = {}
	# `_place_entity` solo recibe símbolo y celda, y hay piezas que necesitan mirar a
	# sus vecinas —la boca de fuego decide hacia dónde escora según dónde haya pared—.
	# Guardar la rejilla evita tener que pasarla por toda la cadena de llamadas.
	_rows_cache = rows
	_prepare_key_and_chest(rows)

	# Primera pasada: saber qué celdas son sólidas, para decidir después qué
	# tierra queda expuesta al aire y se convierte en hierba.
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			var symbol: String = row[x]
			if symbol == "#" or symbol == "S" or symbol == "X":
				solid[Vector2i(x, y)] = true

	# Límites del mapa, para que la selección de tiles sepa qué es «fuera».
	#
	# FUERA DEL MAPA CUENTA COMO SÓLIDO, y esto no es un detalle: tratándolo como aire, la
	# columna del borde izquierdo veía «aire» a su izquierda en cada fila y elegía esquina
	# interior una y otra vez, así que aparecían bloques de césped DENTRO de la tierra a lo
	# largo de todo el borde. Se vio en una captura. Conceptualmente también es lo correcto:
	# el borde del nivel es el final del mundo, no un precipicio.
	_map_bounds = Vector2i(rows[0].length(), rows.size())

	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			var cell: Vector2i = Vector2i(x, y)
			match row[x]:
				"#":
					_tiles.set_cell(cell, SOURCE_ID, _pick_terrain(cell, solid))
				"S":
					_tiles.set_cell(cell, SOURCE_ID, _pick_stone(cell, solid, rows))
				"=":
					_tiles.set_cell(cell, SOURCE_ID, _pick_wood(cell, rows))
				"X":
					# Muro secreto: capa aparte para poder apagarla de golpe.
					_secret_tiles.set_cell(cell, SOURCE_ID, Vector2i.ZERO)
				"L":
					# Terreno letal. No es una entidad ni una celda del TileMap: no
					# tiene colisión y su dibujo se anima, así que lo resuelve
					# `LavaField` de una vez con todas sus celdas.
					_lava_cells.append(cell)
				_:
					_place_entity(row[x], cell)

	_build_lava_field()
	_paint_decoration(rows, solid)

## Refugio de sombra del Mundo 3. Se instancia en código porque es un nodo de script
## sin escena propia: exportar otro PackedScene obligaría a tocar `level.tscn` para
## algo que solo usa un bioma.
func _place_shade_zone(cell: Vector2i) -> void:
	var shade := ShadeZone.new()
	shade.position = _feet_position(cell)
	_entities.add_child(shade)


## Fumarola de azufre. Como la sombra, se instancia en código: es un `Node2D` con
## `_draw()` y sin escena, y exportar otro `PackedScene` obligaría a tocar `level.tscn`
## para algo que solo usa un bioma.
##
## El desfase sale de la CELDA, no de un contador ni del azar. Con un contador, mover
## una fumarola de sitio recolocaría el compás de todas las demás del nivel; con azar,
## el mismo mapa se jugaría distinto en cada intento y no se podría aprender. Derivado
## de la posición, cada fumarola tiene siempre el mismo ritmo y dos vecinas nunca caen
## en fase, que es lo que convierte una fila de tres en un camino que hay que leer.
func _place_sulfur_vent(cell: Vector2i) -> void:
	var vent := SulfurVent.new()
	vent.position = _feet_position(cell)
	vent.phase_offset = fmod(float(cell.x) * 0.73 + float(cell.y) * 1.31,
			SulfurVent.CYCLE)
	_entities.add_child(vent)


## Boca de bolas de fuego. Esta sí tiene escena, porque lleva sus tres proyectiles
## dentro: nada se instancia durante la partida (§8).
##
## La inclinación la decide el mapa: si la celda de al lado es sólida, la bomba sale
## escorada hacia el lado libre. Una boca pegada a una pared que dispare recta hacia
## arriba estrella todos sus disparos contra el techo del saliente y no es un peligro,
## es un adorno ruidoso.
func _place_fire_spout(cell: Vector2i) -> void:
	if fire_spout_scene == null:
		return
	var spout := fire_spout_scene.instantiate() as FireSpout
	if spout == null:
		return
	spout.position = _feet_position(cell)
	spout.interval = 2.0 + fmod(float(cell.x) * 0.37, 1.1)
	spout.phase_offset = fmod(float(cell.x) * 0.91 + float(cell.y) * 0.53, spout.interval)
	var left_blocked: bool = _is_solid_symbol(_symbol_at(_rows_cache, cell + Vector2i.LEFT))
	var right_blocked: bool = _is_solid_symbol(
			_symbol_at(_rows_cache, cell + Vector2i.RIGHT))
	if left_blocked and not right_blocked:
		spout.lean = 0.35
	elif right_blocked and not left_blocked:
		spout.lean = -0.35
	_entities.add_child(spout)


func _is_solid_symbol(symbol: String) -> bool:
	return symbol == "#" or symbol == "S" or symbol == "X"

## Director de las Tierras Volcánicas. Solo existe en su bioma: los demás mundos no
## cargan con un nodo que no usan.
func _configure_volcano_world() -> void:
	if config.biome_id != &"volcano":
		return
	_volcano_world = VolcanoWorldController.new()
	_volcano_world.name = "VolcanoWorldController"
	add_child(_volcano_world)
	# Los centros de las celdas de lava, en píxeles. El controlador mide contra estos
	# puntos en vez de buscar nodos: son datos del mapa y ya están calculados.
	var points: PackedVector2Array = PackedVector2Array()
	var half: float = float(config.tile_size) * 0.5
	for cell: Vector2i in _lava_cells:
		points.append(Vector2(float(cell.x) * config.tile_size + half,
				float(cell.y) * config.tile_size + half))
	_volcano_world.configure(config, _player, _trail_system, points)

## Monta la colada solo si el mapa la usa. Sin celdas `L` no se crea ni un nodo, así
## que los mapas del bosque y del hielo no pagan nada por esto.
func _build_lava_field() -> void:
	if _lava_cells.is_empty():
		return
	_lava_field = LavaField.new()
	_lava_field.name = "LavaField"
	add_child(_lava_field)
	if not _lava_field.build(_lava_cells, config.tile_size):
		_lava_field.queue_free()
		_lava_field = null

# ---------------------------------------------------------------------------
# Selección automática de tiles (Fase 4)
# ---------------------------------------------------------------------------
#
# Autotiling por REGLAS DE VECINDAD, resuelto aquí en lugar de con el sistema de terrenos
# de Godot. Motivo: la información de vecindad ya está calculada en `solid` desde H5, y
# hacerlo aquí da control exacto sobre las variantes con una semilla, mientras que los
# terrenos de Godot obligan a autorar máscaras de bits a mano en el .tres —48 entradas más
# donde equivocarse sin que nada avise—.
#
# LAS COLISIONES NO CAMBIAN. Todos los tiles sólidos llevan el mismo polígono de 16x16, así
# que elegir uno u otro es puramente visual. Es la condición que pone la Fase 4 para poder
# variar el terreno sin tocar la jugabilidad, y por eso hay una comprobación de que el mapa
# de sólidos es idéntico antes y después.

## Variante estable de una lista: la misma celda da siempre el mismo tile, pero celdas
## contiguas dan tiles distintos. Sin la estabilidad, el terreno cambiaría en cada
## recarga del nivel y ninguna captura de QA serviría para comparar.
## ¿Es sólida esta celda? Fuera del mapa: sí. Ver el comentario de `_map_bounds`.
func _is_filled(cell: Vector2i, solid: Dictionary[Vector2i, bool]) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= _map_bounds.x or cell.y >= _map_bounds.y:
		return true
	return solid.has(cell)

func _cell_hash(cell: Vector2i, salt: int = 0) -> int:
	return absi(cell.x * 73856093 + cell.y * 19349663 + salt * 83492791)

func _variant(options: Array[Vector2i], cell: Vector2i, salt: int = 0) -> Vector2i:
	if options.is_empty():
		return TILE_DIRT
	# Hash entero barato y determinista. Los primos grandes evitan que celdas alineadas
	# en x o en y caigan siempre en la misma variante, que es lo que crea bandas visibles.
	var hash: int = _cell_hash(cell, salt)
	return options[hash % options.size()]

func _roll(cell: Vector2i, salt: int, chance: float) -> bool:
	return float(_cell_hash(cell, salt) % 1000) / 1000.0 < chance

## Elige el tile de tierra/hierba mirando los cuatro vecinos.
func _pick_terrain(cell: Vector2i, solid: Dictionary[Vector2i, bool]) -> Vector2i:
	var up: bool = _is_filled(cell + Vector2i.UP, solid)
	var down: bool = _is_filled(cell + Vector2i.DOWN, solid)
	var left: bool = _is_filled(cell + Vector2i.LEFT, solid)
	var right: bool = _is_filled(cell + Vector2i.RIGHT, solid)

	# --- Superficie: hay aire encima, así que le toca césped ---
	if not up:
		if not left and not right:
			# Bloque de una sola celda de ancho: si además no tiene nada debajo es una
			# plataforma flotante, que lleva su propio remate inferior.
			return _variant(TILE_PLATFORM_SINGLE_VARIANTS if not down
					else TILE_GRASS_SINGLE_VARIANTS, cell, 11)
		if not left:
			return _variant(TILE_PLATFORM_LEFT_VARIANTS if not down
					else TILE_CORNER_OUT_LEFT_VARIANTS, cell, 12)
		if not right:
			return _variant(TILE_PLATFORM_RIGHT_VARIANTS if not down
					else TILE_CORNER_OUT_RIGHT_VARIANTS, cell, 13)
		if not down:
			return _variant(TILE_PLATFORM_MID_VARIANTS, cell, 14)
		return _variant(TILE_GRASS_VARIANTS, cell)

	# --- Esquina interior: hay tierra encima pero falta un lado, y el de arriba de ese
	# lado también falta. Es el rincón donde una pared se junta con el suelo. ---
	if not left and not _is_filled(cell + Vector2i.UP + Vector2i.LEFT, solid):
		return TILE_CORNER_IN_LEFT
	if not right and not _is_filled(cell + Vector2i.UP + Vector2i.RIGHT, solid):
		return TILE_CORNER_IN_RIGHT

	# --- Cuerpo de tierra ---
	if not left and not right:
		return TILE_DIRT_COLUMN
	if not left:
		return TILE_DIRT_LEFT
	if not right:
		return TILE_DIRT_RIGHT
	if not down:
		return TILE_DIRT_BOTTOM

	# Cuanto más honda, más oscura: sin esto el subsuelo es un bloque plano de veinte
	# celdas del mismo naranja, que es la mitad de la sensación de «tiles repetitivos».
	if _depth_below_surface(cell, solid) >= DEEP_DIRT_DEPTH:
		return _variant(TILE_DEEP_VARIANTS, cell)
	return _variant(TILE_DIRT_VARIANTS, cell)

func _pick_stone(cell: Vector2i, solid: Dictionary[Vector2i, bool],
		rows: PackedStringArray) -> Vector2i:
	var up_stone := _symbol_at(rows, cell + Vector2i.UP) == "S"
	var left_stone := _symbol_at(rows, cell + Vector2i.LEFT) == "S"
	var right_stone := _symbol_at(rows, cell + Vector2i.RIGHT) == "S"
	if not up_stone:
		if not left_stone and not right_stone:
			return _variant(TILE_STONE_TOP_SINGLE_VARIANTS, cell, 21)
		if not left_stone:
			return _variant(TILE_STONE_TOP_LEFT_VARIANTS, cell, 22)
		if not right_stone:
			return _variant(TILE_STONE_TOP_RIGHT_VARIANTS, cell, 23)
		return _variant(TILE_STONE_TOP_VARIANTS, cell, 24)
	if not left_stone and not right_stone:
		return _variant(TILE_STONE_SINGLE_VARIANTS, cell, 25)
	if not left_stone:
		return _variant(TILE_STONE_LEFT_VARIANTS, cell, 26)
	if not right_stone:
		return _variant(TILE_STONE_RIGHT_VARIANTS, cell, 27)
	return _variant(TILE_STONE_VARIANTS, cell)

## La madera son plataformas one-way horizontales: importa dónde empieza y dónde acaba.
func _pick_wood(cell: Vector2i, rows: PackedStringArray) -> Vector2i:
	var left: bool = _symbol_at(rows, cell + Vector2i.LEFT) == "="
	var right: bool = _symbol_at(rows, cell + Vector2i.RIGHT) == "="
	if not left and not right:
		return _variant(TILE_WOOD_SINGLE_VARIANTS, cell, 61)
	if not left:
		return _variant(TILE_WOOD_LEFT_VARIANTS, cell, 62)
	if not right:
		return _variant(TILE_WOOD_RIGHT_VARIANTS, cell, 63)
	return _variant(TILE_WOOD_MID_VARIANTS, cell, 64)

## Cuántas celdas sólidas hay por encima de esta, hasta el aire.
func _depth_below_surface(cell: Vector2i, solid: Dictionary[Vector2i, bool]) -> int:
	var depth: int = 0
	var probe: Vector2i = cell + Vector2i.UP
	while _is_filled(probe, solid) and depth < 32:
		depth += 1
		probe += Vector2i.UP
	return depth

func _symbol_at(rows: PackedStringArray, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size():
		return "."
	var row: String = rows[cell.y]
	if cell.x < 0 or cell.x >= row.length():
		return "."
	return row[cell.x]

## Decoración y sombras de contacto, en su PROPIA capa y sin colisión.
##
## Separarla del terreno es lo que permite añadir o quitar adornos sin riesgo: la capa
## decorativa no tiene polígonos, así que nada de lo que se pinte aquí puede afectar a
## dónde se puede pisar.
func _paint_decoration(rows: PackedStringArray, solid: Dictionary[Vector2i, bool]) -> void:
	if _back_decor == null or _decor == null or _front_decor == null:
		return
	if config != null and config.biome_id == &"ice":
		IceTerrainDecorator.paint(rows, solid, _map_bounds, _back_decor, _decor,
				_front_decor, SOURCE_ID, config.level_id)
		return
	for y: int in rows.size():
		for x: int in rows[y].length():
			var cell: Vector2i = Vector2i(x, y)
			if solid.has(cell):
				if _has_material_transition(rows, cell):
					_front_decor.set_cell(cell, SOURCE_ID,
							_variant(TILE_TRANSITIONS, cell, 31))
				elif _roll(cell, 32, SURFACE_OVERLAY_CHANCE) \
						and _is_filled(cell + Vector2i.UP, solid):
					_front_decor.set_cell(cell, SOURCE_ID,
							_variant(TILE_TRANSITIONS, cell, 32))
				continue

			if _is_cave_air(cell, solid) and not _roll(cell, 40, 0.16):
				_back_decor.set_cell(cell, SOURCE_ID,
						_variant(TILE_BACK_WALLS, cell, 40))

			# Sombra de contacto bajo un saliente: oscurece la celda de aire que queda
			# justo debajo de algo sólido. Da volumen al terreno por muy poco coste.
			if _is_filled(cell + Vector2i.UP, solid):
				_decor.set_cell(cell, SOURCE_ID, TILE_CONTACT_SHADOW)
				if _roll(cell, 41, HANGING_CHANCE) \
						and not _is_filled(cell + Vector2i.DOWN, solid):
					_front_decor.set_cell(cell, SOURCE_ID,
							_variant(TILE_HANGING, cell, 41))
				continue

			# Adorno sobre suelo firme, y solo si la celda está libre en el mapa: no se
			# pinta nada encima de una entidad ni de una recogida.
			if not _is_filled(cell + Vector2i.DOWN, solid):
				continue
			if _symbol_at(rows, cell) != ".":
				continue
			if not _roll(cell, 51, DECOR_CHANCE):
				continue
			var target: TileMapLayer = _front_decor if _roll(cell, 52, 0.28) else _decor
			target.set_cell(cell, SOURCE_ID, _variant(TILE_DECOR, cell, 51))

func _is_cave_air(cell: Vector2i, solid: Dictionary[Vector2i, bool]) -> bool:
	var ceiling := _solid_within(cell, Vector2i.UP, 3, solid)
	var floor := _solid_within(cell, Vector2i.DOWN, 3, solid)
	var left := _solid_within(cell, Vector2i.LEFT, 4, solid)
	var right := _solid_within(cell, Vector2i.RIGHT, 4, solid)
	return ceiling and (floor or (left and right))

func _solid_within(cell: Vector2i, direction: Vector2i, distance: int,
		solid: Dictionary[Vector2i, bool]) -> bool:
	for step: int in range(1, distance + 1):
		if solid.has(cell + direction * step):
			return true
	return false

func _has_material_transition(rows: PackedStringArray, cell: Vector2i) -> bool:
	var material := _symbol_at(rows, cell)
	if material != "#" and material != "S":
		return false
	for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var neighbor := _symbol_at(rows, cell + direction)
		if (material == "#" and neighbor == "S") or (material == "S" and neighbor == "#"):
			return true
	return false

## Todos los símbolos que el mapa entiende, con lo que significa cada uno.
##
## NO ES DOCUMENTACIÓN: es la lista contra la que `world3_probe` comprueba que ningún
## mapa usa una letra que el código ignora en silencio, y el sitio donde se ve de un
## vistazo si una letra ya está cogida. Se escribió después de gastar `M` dos veces
## —plataforma móvil desde el mundo 1, Gólem de Magma en la v33—: en un `match` gana
## la primera rama, así que `level_07` generaba tres jefes volcánicos donde iban tres
## plataformas, el nivel cargaba sin un solo aviso y la suite seguía en verde.
##
## Antes de usar una letra nueva, buscarla aquí. Las libres a día de hoy son
## `i j k l n t x A O Q R U Z`.
const SYMBOL_TABLE: Dictionary = {
	"#": "terreno sólido", "S": "piedra", "=": "plataforma de un sentido",
	"X": "muro secreto", "L": "lava", ".": "aire",
	"P": "aparición", "C": "punto de control", "G": "meta",
	"T": "jefe tortuga", "Y": "jefe yeti", "W": "jefe Gólem de Magma",
	"y": "saltador de escarcha", "u": "espíritu de hielo", "I": "hielo quebradizo",
	"q": "carámbano", "r": "baliza térmica",
	"a": "salamandra de magma", "e": "ascua alada", "g": "gólem de escoria",
	"z": "refugio de sombra", "^": "fumarola de azufre",
	"F": "boca de bolas de fuego", "A": "ave de ceniza",
	"o": "seta elástica", "w": "corriente de aire", "v": "liana",
	"*": "interruptor de cristal", "|": "puerta", "d": "bloque rompible",
	"s": "babosa", "m": "seta", "p": "planta", "b": "murciélago", "c": "trepador",
	"M": "plataforma móvil horizontal", "N": "plataforma móvil vertical",
	"f": "fragmento", "B": "fragmento (mapas antiguos) o cofre",
	"J": "mejora: sendero largo", "K": "mejora: sendero extra",
	"V": "mejora: velocidad", "E": "mejora: escudo",
	"h": "pista: sendero", "H": "pista: derrumbe",
	"1": "gema 1", "2": "gema 2", "3": "gema 3", "4": "gema 4",
	"5": "gema 5", "6": "gema 6", "7": "gema 7",
}

func _place_entity(symbol: String, cell: Vector2i) -> void:
	if cell == _key_cell:
		var key: Node2D = _add_centered(key_scene, cell)
		if key is Pickup:
			_register_pickup(key as Pickup)
		return
	if cell == _chest_cell:
		var chest: Node2D = _add_grounded(bonus_scene, cell)
		if chest is Pickup:
			_register_pickup(chest as Pickup)
		return

	match symbol:
		"P":
			_spawn = _feet_position(cell)
		"C":
			_add_grounded(checkpoint_scene, cell)
		"G":
			var goal: Node2D = _add_grounded(goal_scene, cell)
			if goal is LevelGoal:
				_goal = goal as LevelGoal
		"T":
			var boss: Node2D = _add_grounded(boss_scene, cell)
			if boss is BossTurtle:
				_boss = boss as BossTurtle
		"Y":
			var yeti: Node2D = _add_grounded(yeti_boss_scene, cell)
			if yeti is BossTurtle:
				_boss = yeti as BossTurtle
		"y":
			_add_grounded(frost_hopper_scene, cell)
		"u":
			_add_centered(ice_wisp_scene, cell)
		"I":
			_add_centered(fragile_ice_scene, cell)
		"a":
			_add_grounded(magma_salamander_scene, cell)
		"e":
			_add_centered(ember_wisp_scene, cell)
		"g":
			_add_grounded(scoria_golem_scene, cell)
		# EL GOLEM DE MAGMA NO PUEDE SER `M`. Lo fue en la v33 y `M` ya significaba
		# plataforma movil horizontal desde el mundo 1. En un `match` de GDScript gana
		# la PRIMERA rama que casa, y la del jefe quedo antes, asi que `level_07`
		# generaba tres jefes volcanicos donde tenia que haber tres plataformas.
		# No dio error ni bajo ninguna comprobacion: el nivel cargaba, simplemente
		# estaba roto. Por eso `_assert_unique_symbols` corre al arrancar cada nivel.
		"W":
			var golem: Node2D = _add_grounded(magma_boss_scene, cell)
			if golem is BossTurtle:
				_boss = golem as BossTurtle
		"A":
			_add_centered(ash_bird_scene, cell)
		"z":
			_place_shade_zone(cell)
		"^":
			_place_sulfur_vent(cell)
		"F":
			_place_fire_spout(cell)
		"r":
			_add_grounded(warmth_beacon_scene, cell)
		"q":
			# El mismo peligro con la piel del bioma: carámbano en el hielo, goterón
			# de basalto en el volcán. La mecánica no cambia, así que el jugador no
			# tiene que reaprender nada al cruzar de mundo.
			var hanging: Node2D = _add_centered(falling_icicle_scene, cell)
			if hanging is FallingIcicle:
				(hanging as FallingIcicle).biome_id = config.biome_id
				hanging.queue_redraw()
		"o":
			_add_grounded(bounce_shroom_scene, cell)
		"w":
			_add_grounded(air_current_scene, cell)
		"v":
			_add_grounded(vine_scene, cell)
		"*":
			_add_grounded(crystal_switch_scene, cell)
		"|":
			_add_grounded(gate_door_scene, cell)
		"d":
			# Al borde inferior de la celda, como el terreno: un bloque rompible ocupa
			# su casilla exacta y tiene que encajar con la rejilla, no flotar sobre ella.
			_add_grounded(breakable_block_scene, cell)
		"s":
			_add_grounded(slug_scene, cell)
		"m":
			_add_grounded(shroom_scene, cell)
		"p":
			_add_grounded(plant_scene, cell)
		"b":
			_add_centered(bat_scene, cell)
		"c":
			_add_centered(climber_scene, cell)
		"M":
			_add_platform(cell, PLATFORM_TRAVEL_H)
		"N":
			_add_platform(cell, PLATFORM_TRAVEL_V)
		"f":
			var fragment: Node2D = _add_centered(fragment_scene, cell)
			if fragment is Pickup:
				_register_pickup(fragment as Pickup)
		"B":
			# Los mapas antiguos podían contener varios cofres. Desde ahora solo
			# `_chest_cell` es cofre; el resto conserva su valor como fragmento.
			var legacy_bonus: Node2D = _add_centered(fragment_scene, cell)
			if legacy_bonus is Pickup:
				_register_pickup(legacy_bonus as Pickup)
		"J":
			_add_powerup(cell, PowerupSystem.Kind.TRAIL_LONGER)
		"K":
			_add_powerup(cell, PowerupSystem.Kind.TRAIL_EXTRA)
		"V":
			_add_powerup(cell, PowerupSystem.Kind.SPEED)
		"E":
			_add_powerup(cell, PowerupSystem.Kind.SHIELD)
		"h":
			_add_hint(cell, HintZone.Action.TRAIL)
		"H":
			_add_hint(cell, HintZone.Action.COLLAPSE)
		"1", "2", "3", "4", "5", "6", "7":
			_add_crystal(cell, symbol.to_int() - 1)

## Los pies en el borde inferior de la celda: es como se lee el mapa.
func _feet_position(cell: Vector2i) -> Vector2:
	var size: float = float(config.tile_size)
	return Vector2(float(cell.x) * size + size * 0.5, float(cell.y + 1) * size)

func _center_position(cell: Vector2i) -> Vector2:
	var size: float = float(config.tile_size)
	return Vector2(float(cell.x) * size + size * 0.5, float(cell.y) * size + size * 0.5)

func _add_grounded(scene: PackedScene, cell: Vector2i) -> Node2D:
	return _add(scene, _feet_position(cell))

func _add_centered(scene: PackedScene, cell: Vector2i) -> Node2D:
	return _add(scene, _center_position(cell))

func _add(scene: PackedScene, position: Vector2) -> Node2D:
	if scene == null:
		return null
	var node: Node2D = scene.instantiate() as Node2D
	node.position = position
	node.scale = Vector2.ONE * (float(config.tile_size) / 16.0)
	_entities.add_child(node)
	return node

## El color se asigna ANTES de entrar en el árbol. Hacerlo después dejaba a todos
## los cristales rojos: Pickup._ready() ya había fijado el frame del sprite con el
## color por defecto, y el secreto del orden cromático quedaba irresoluble.
func _add_crystal(cell: Vector2i, color_index: int) -> void:
	if crystal_scene == null:
		return
	var crystal: Pickup = crystal_scene.instantiate() as Pickup
	if crystal == null:
		return
	crystal.position = _center_position(cell)
	# LA MISMA ESCALA QUE `_add()`, y no la del sprite.
	#
	# Los cristales eran la única entidad que no pasaba por `_add()`, así que eran los
	# únicos que se quedaban a escala 1 mientras fragmentos, enemigos y cofres iban a 2:
	# se veían la mitad de grandes que un fragmento y costaba distinguirlos del fondo.
	#
	# El intento anterior lo corrigió escalando el Sprite dentro de la escena, y eso
	# arregla el dibujo pero NO la recogida: el CollisionShape2D es hermano del sprite,
	# no hijo, así que se quedó en 10×10 mientras el cristal se veía de 20×20. La gema
	# parecía el doble de grande de lo que se podía tocar. Escalando el NODO se mueven
	# las dos cosas a la vez, que es justo lo que pide el ticket.
	crystal.scale = Vector2.ONE * (float(config.tile_size) / 16.0)
	crystal.color_index = color_index
	_entities.add_child(crystal)
	_pickups.append(crystal)
	_crystals.append(crystal)
	_collectibles.append(crystal)

func _register_pickup(pickup: Pickup) -> void:
	_pickups.append(pickup)
	_collectibles.append(pickup)

## Normaliza cada mapa a una llave y un cofre sin obligar a reescribir sus
## layouts ASCII. Se reutilizan dos posiciones de bonus existentes: la más
## cercana al inicio para la llave y la más lejana para el cofre. Si un mapa no
## tenía ambas (la arena del jefe), se eligen celdas transitables junto al spawn.
func _prepare_key_and_chest(_rows: PackedStringArray) -> void:
	# La regla vive en LevelConfig: es una decision sobre el mapa, no sobre la escena, y
	# alli puede comprobarla una sonda sin montar el nivel entero. Ver
	# `LevelConfig.resolve_objectives`.
	var objectives: Dictionary = config.resolve_objectives()
	_key_cell = objectives["key"] as Vector2i
	_chest_cell = objectives["chest"] as Vector2i

## Zona del tutorial integrado (§6.4). La configuración va ANTES de add_child por
## el mismo motivo que los cristales: HintZone construye su forma de colisión y su
## icono en _ready, y asignar el tipo después dejaría todas las zonas enseñando la
## misma mecánica.
func _add_hint(cell: Vector2i, action: HintZone.Action) -> void:
	if hint_scene == null:
		return
	var zone: HintZone = hint_scene.instantiate() as HintZone
	if zone == null:
		return
	zone.position = _center_position(cell)
	zone.action = action
	zone.tile_size = config.tile_size
	_entities.add_child(zone)
	_hints.append(zone)

func _add_powerup(cell: Vector2i, kind: PowerupSystem.Kind) -> void:
	if powerup_scene == null:
		return
	var capsule: PowerupPickup = powerup_scene.instantiate() as PowerupPickup
	if capsule == null:
		return
	capsule.position = _center_position(cell)
	capsule.kind = kind
	_entities.add_child(capsule)
	_powerup_pickups.append(capsule)

func _add_platform(cell: Vector2i, travel: Vector2) -> void:
	if platform_scene == null:
		return
	var platform: MovingPlatform = platform_scene.instantiate() as MovingPlatform
	if platform == null:
		return
	platform.position = _center_position(cell)
	platform.travel = travel
	# Desfase derivado de la columna: dos plataformas seguidas no van a la par.
	platform.phase = fmod(float(cell.x) * 0.37, 1.0)
	_entities.add_child(platform)
	_platforms.append(platform)

# ---------------------------------------------------------------------------
# Límites, marea, modificadores y jugador
# ---------------------------------------------------------------------------

func _setup_bounds() -> void:
	# La zona mortal cubre todo el ancho y algo más: caerse por un lateral no debe
	# dejar al jugador cayendo eternamente fuera del nivel.
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(_size_px.x + 256.0, 64.0)
	_kill_shape.shape = shape
	_kill_zone.position = Vector2(_size_px.x * 0.5, _size_px.y + KILL_ZONE_MARGIN)

	_trail_system.world_bottom = _size_px.y + KILL_ZONE_MARGIN + 96.0

	# Los laterales son paredes, no precipicios. Además de evitar una muerte
	# injusta, forman parte de la máscara de mundo que consulta TrailSystem, de
	# modo que un arco tampoco puede empujar al jugador fuera del mapa.
	_add_side_boundary(-16.0)
	_add_side_boundary(_size_px.x + 16.0)

func _add_side_boundary(x: float) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "LeftBoundary" if x < 0.0 else "RightBoundary"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"level_boundary")
	body.position = Vector2(x, _size_px.y * 0.5)

	var collision: CollisionShape2D = CollisionShape2D.new()
	var rectangle: RectangleShape2D = RectangleShape2D.new()
	rectangle.size = Vector2(32.0, _size_px.y + KILL_ZONE_MARGIN * 4.0)
	collision.shape = rectangle
	body.add_child(collision)
	add_child(body)
	_boundary_bodies.append(body)

func _setup_tide() -> void:
	if not config.has_tide:
		_tide.set_active(false)
		return
	_tide.speed = config.tide_speed * clampf(DevTools.tide_speed, 0.0, 4.0)
	_tide.configure(Rect2(Vector2.ZERO, _size_px), _size_px.y, 0.0)
	_tide.set_active(true)

## §6.9: los modificadores se introducen de uno en uno, y viven en el LevelConfig.
## Se aplican como variables del jugador y de los enemigos, nunca escribiendo en
## sus Resources: un Resource es compartido y el viento de un nivel se arrastraría
## a todos los demás.
func _apply_modifiers() -> void:
	if _player != null:
		_player.wind_force = config.wind_force
		_player.gravity_multiplier = config.gravity_multiplier
		_player.friction_multiplier = config.friction_multiplier
		_player.set_light_enabled(config.darkness)

	# El multiplicador del nivel y el del modo desarrollador se MULTIPLICAN, no se
	# sustituyen: si se sustituyesen, calibrar la velocidad de los enemigos apagaría
	# sin avisar el modificador de un nivel concreto y las conclusiones no valdrían.
	var enemy_speed: float = config.enemy_speed_multiplier * DevTools.enemy_speed
	for node: Node in _entities.get_children():
		if node is Enemy:
			(node as Enemy).set_horizontal_bounds(0.0, _size_px.x)
			if not is_equal_approx(enemy_speed, 1.0):
				(node as Enemy).speed_multiplier = enemy_speed

	# Oscuridad: se apaga el mundo y el jugador lleva su propia luz. El valor no
	# llega a negro: en negro absoluto no se distingue una pared de un vacío, y
	# saltar a ciegas está prohibido por §3.2.
	_darkness.visible = config.darkness
	_darkness.color = Color(0.42, 0.44, 0.54) if config.darkness else Color.WHITE

	# El color de fondo se dibuja ANTES de los canvas items, así que CanvasModulate
	# no lo toca: sin esto, el cielo se quedaba azul intenso mientras todo lo demás
	# se apagaba, y el nivel a oscuras parecía un error de render.
	RenderingServer.set_default_clear_color(SKY_DARK if config.darkness else SKY_DAY)
	# El fondo authored vive en una CanvasLayer (-100), fuera del alcance de
	# CanvasModulate. Se gradúa aparte para que no quede luminoso mientras terreno
	# y plataformas están oscuros.
	_sky.set_darkness(config.darkness)

func _spawn_player() -> void:
	if player_scene == null:
		push_error("Level: falta player_scene")
		return
	_player = player_scene.instantiate() as Player
	_player.global_position = _spawn
	_player.scale = Vector2.ONE * (float(config.tile_size) / 16.0)
	add_child(_player)

	if config.is_boss_arena:
		# §6.8: arena de una pantalla, sin scroll. La cámara se queda quieta en el
		# centro para que el combate se lea entero de un vistazo.
		_camera.lock_at(_size_px * 0.5, _size_px)
	else:
		_camera.setup(_player, Rect2i(Vector2i.ZERO, Vector2i(_size_px)))

	# En la arena del jefe la salida no existe hasta derrotarlo.
	if config.is_boss_arena and _goal != null:
		_set_goal_active(false)

	_update_goal_lock()

# ---------------------------------------------------------------------------
# CT05: la salida pide todos los cristales
# ---------------------------------------------------------------------------

## Cuántos cristales quedan por recoger en este nivel.
func crystals_remaining() -> int:
	var left: int = 0
	for crystal: Pickup in _crystals:
		if not crystal.collected:
			left += 1
	return left

## Si la regla está activa Y este nivel tiene cristales. La segunda condición
## importa: la arena del jefe no tiene ninguno, y sin ella la salida se quedaría
## cerrada para siempre y el juego sería imposible de terminar.
func requires_all_crystals() -> bool:
	return DevTools.require_all_crystals and not _crystals.is_empty()

func _update_goal_lock() -> void:
	if _goal == null:
		return
	_goal.set_locked(requires_all_crystals() and crystals_remaining() > 0)

# ---------------------------------------------------------------------------
# Secreto, jefe y flujo
# ---------------------------------------------------------------------------

## §6.10: los 7 cristales en orden cromático abren la sala oculta. Aquí eso es,
## literalmente, apagar la capa de muros secretos.
func _on_secret_unlocked() -> void:
	_secret_tiles.enabled = false
	_secret_tiles.visible = false
	_authored_secret.visible = false

## Quién pidió el panel que está abierto: la pausa o el engranaje táctil. Determina
## adónde se vuelve al cerrarlo.
var _returns_to_pause: bool = false

func _on_options_requested_from_pause() -> void:
	_returns_to_pause = true
	_options.open()

func _on_dev_requested_from_pause() -> void:
	_returns_to_pause = true
	_dev.open()

func _on_modal_closed() -> void:
	if not _returns_to_pause:
		return
	_returns_to_pause = false
	# Diferido: el panel que se acaba de cerrar aún está emitiendo su señal, y abrir
	# otro en medio deja los dos marcados como modales a la vez.
	_pause.open.call_deferred()

func _on_crystal_collected(_color_index: int, _position: Vector2) -> void:
	# Diferido un frame: la señal se emite DENTRO de Pickup._on_body_entered, antes de
	# que el propio pickup se marque como recogido, así que contar aquí mismo daría
	# uno de más y la salida no se abriría nunca con el último cristal.
	_update_goal_lock.call_deferred()

func _on_boss_defeated() -> void:
	if _goal != null:
		_set_goal_active(true)

func _set_goal_active(active: bool) -> void:
	_goal.visible = active
	_goal.set_deferred(&"monitoring", active)

## Las recogidas no vuelven al morir, salvo los CRISTALES.
##
## Es una excepción con motivo: sin ellos, morir a mitad de la secuencia dejaría
## el secreto de §6.10 imposible hasta reiniciar el nivel, y el jugador no
## entendería por qué. Sí, permite rascar puntos muriendo, pero está acotado por
## las 3 vidas y prefiero eso a un secreto que se rompe solo.
func _on_checkpoint_reached(_position: Vector2) -> void:
	_capture_checkpoint_collectibles()

func _capture_checkpoint_collectibles() -> void:
	_checkpoint_collectibles.clear()
	for pickup: Pickup in _collectibles:
		if pickup != null and is_instance_valid(pickup):
			_checkpoint_collectibles[pickup] = pickup.collected

func _on_player_respawned(_position: Vector2) -> void:
	# El checkpoint es una fotografía, no un borrado global: lo recogido antes
	# permanece, lo recogido después vuelve a aparecer y los contadores ya han
	# sido restaurados por GameManager al mismo instante.
	for pickup: Pickup in _collectibles:
		if pickup == null or not is_instance_valid(pickup):
			continue
		pickup.set_collected_state(bool(_checkpoint_collectibles.get(pickup, false)))
	_update_goal_lock.call_deferred()
	if _hud != null and _hud.has_method(&"refresh_collectibles"):
		_hud.call_deferred(&"refresh_collectibles")

## Devuelve un punto de reaparición libre de terreno, enemigos, jefe y peligros.
## Se exploran posiciones cercanas sobre suelo firme; así un jefe que se planta
## encima del checkpoint no puede encerrar al jugador en un bucle de muertes.
func get_safe_respawn_position(preferred: Vector2) -> Vector2:
	var step: float = float(config.tile_size)
	var candidates: PackedVector2Array = PackedVector2Array([
		preferred,
		preferred + Vector2(-step, 0.0),
		preferred + Vector2(step, 0.0),
		preferred + Vector2(-step * 2.0, 0.0),
		preferred + Vector2(step * 2.0, 0.0),
		preferred + Vector2(0.0, -step),
		_spawn,
	])
	for candidate: Vector2 in candidates:
		if _is_safe_respawn(candidate):
			return candidate
	# Último recurso: el inicio delimitado. Aunque una entidad dinámica estuviese
	# justo encima, la invulnerabilidad de respawn da tiempo a salir.
	return Vector2(clampf(_spawn.x, step * 0.5, _size_px.x - step * 0.5), _spawn.y)

func _is_safe_respawn(candidate: Vector2) -> bool:
	var half_tile: float = float(config.tile_size) * 0.5
	if candidate.x < half_tile or candidate.x > _size_px.x - half_tile:
		return false
	if candidate.y < half_tile or candidate.y > _size_px.y:
		return false
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if node is Enemy and not (node as Enemy).dead \
				and (node as Node2D).global_position.distance_to(candidate) \
				< float(config.tile_size) * 1.5:
			return false

	var body_shape: RectangleShape2D = RectangleShape2D.new()
	body_shape.size = Vector2(18.0, 38.0)
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = body_shape
	query.transform = Transform2D(0.0, candidate + Vector2(0.0, -20.0))
	query.collision_mask = 1 | 4 | 16
	query.collide_with_bodies = true
	query.collide_with_areas = true
	if _player != null:
		query.exclude = [_player.get_rid()]
	if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false

	var ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			candidate + Vector2(0.0, -2.0), candidate + Vector2(0.0, 14.0), 1)
	if _player != null:
		ray.exclude = [_player.get_rid()]
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _on_level_completed(_id: StringName, _score: int, _time: float,
		_fragments: int, _chain: int) -> void:
	AudioManager.play_jingle(AudioManager.JINGLE_VICTORY)

## Al quedarse sin vidas ya NO se reinicia solo: se muestra la pantalla de fin de
## partida y decide el jugador. Reiniciar por nuestra cuenta le quitaba la única
## oportunidad de salir de un nivel que no consigue pasar.
func _on_game_state_changed(_from: int, to: int) -> void:
	if to == GameManager.GameState.GAME_OVER:
		AudioManager.play_jingle(AudioManager.JINGLE_GAME_OVER)

## Reinicio completo. Desde H8 basta con pedirle a GameManager que recargue la
## escena: se reconstruye todo y no queda estado viejo escondido. Antes se
## restauraba objeto por objeto, que es más código y más sitios donde olvidarse
## de algo nuevo.
##
## Solo se apagan aquí los sistemas que podrían hacer ruido durante el fundido.
func _restart() -> void:
	_powerups.clear_all()
	_trail_system.clear_all()
	GameManager.restart_level()

# ---------------------------------------------------------------------------
# Consulta (pruebas y depuración)
# ---------------------------------------------------------------------------

func get_player() -> Player:
	return _player

func get_trail_system() -> TrailSystem:
	return _trail_system

func get_touch_controls() -> TouchControls:
	return _touch_controls

func get_options_menu() -> OptionsMenu:
	return _options

func get_hud() -> Hud:
	return _hud

func get_results_panel() -> ResultsPanel:
	return _results

func get_pause_menu() -> PauseMenu:
	return _pause

func get_tide() -> RisingTide:
	return _tide

func get_powerup_system() -> PowerupSystem:
	return _powerups

func get_secret_tracker() -> SecretTracker:
	return _secret

func get_boss() -> BossTurtle:
	return _boss

func get_goal() -> LevelGoal:
	return _goal

func get_config() -> LevelConfig:
	return config

func get_pickups() -> Array[Pickup]:
	return _pickups

func get_crystals() -> Array[Pickup]:
	return _crystals

func get_platforms() -> Array[MovingPlatform]:
	return _platforms

func get_hints() -> Array[HintZone]:
	return _hints

func get_fx_pool() -> FxPool:
	return _fx

func get_secret_tiles() -> TileMapLayer:
	return _secret_tiles

func get_size_px() -> Vector2:
	return _size_px
