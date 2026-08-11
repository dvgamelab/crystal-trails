extends Node2D
## Escena "gym": laboratorio de game feel y de senderos.
##
## No es un nivel del juego. Los niveles reales (H5) se pintan con TileMapLayer
## en el editor. Aquí la geometría se define como rectángulos de datos porque el
## objetivo es cambiarla en dos segundos mientras se afina, y porque cada
## obstáculo está puesto para MEDIR algo concreto:
##
##   x 0-13   suelo largo          -> aceleración, fricción, giro
##   x 14-19  escalera de 1 tile   -> saltos cortos y precisión
##   x 20-22  foso                 -> distancia de salto, coyote time, muerte
##   x 28-33  escalones 1 y 2      -> alcanzables (16 y 32 px)
##   x 36-37  muro de 3 tiles      -> 48 px: NO alcanzable con salto de 44 px.
##                                   Aquí HAY que invocar un sendero.
##   x 40-44  plataformas one-way  -> atravesar desde abajo, separadas 2 tiles
##   x 42-46  techo                -> golpe de cabeza sin quedarse encajado
##   x 46-48  cornisa              -> invocar desde altura
##   x 57-70  pozo de escalada     -> encadenar senderos en el aire hasta arriba;
##                                   las paredes prueban el rebote del arco
##   x 59-64  zanja con muñecos    -> colapso y cadenas. Están un tile más abajo
##                                   a propósito: si estuvieran al nivel del
##                                   suelo, el arco los tocaría al formarse y
##                                   morirían antes de poder derrumbar nada.

const TILE_SIZE: int = 32
const MAP_SIZE: Vector2i = Vector2i(72, 20)
const SOURCE_ID: int = 0

# Coordenadas de atlas del tileset (assets/tilesets/forest_tileset.tres)
const TILE_GRASS: Vector2i = Vector2i(0, 0)
const TILE_DIRT: Vector2i = Vector2i(1, 0)
const TILE_WOOD: Vector2i = Vector2i(2, 0)
const TILE_STONE: Vector2i = Vector2i(3, 0)

## Tierra: la capa superior se convierte en hierba automáticamente.
const DIRT_RECTS: Array[Rect2i] = [
	Rect2i(0, 17, 20, 3),    # suelo izquierdo
	Rect2i(23, 17, 36, 3),   # suelo central (tras el foso)
	Rect2i(59, 18, 6, 2),    # zanja de los muñecos (un tile más abajo)
	Rect2i(65, 17, 7, 3),    # suelo derecho
	Rect2i(14, 16, 6, 1),    # escalera, peldaño 1
	Rect2i(16, 15, 4, 1),    # escalera, peldaño 2
	Rect2i(18, 14, 2, 1),    # escalera, peldaño 3
	Rect2i(28, 16, 2, 1),    # escalón de 1 tile
	Rect2i(32, 15, 2, 2),    # escalón de 2 tiles
	Rect2i(46, 13, 3, 1),    # cornisa alta, solo alcanzable con senderos
]
const STONE_RECTS: Array[Rect2i] = [
	Rect2i(0, 13, 1, 4),     # pared izquierda
	Rect2i(36, 14, 2, 3),    # muro de 3 tiles (inalcanzable de un salto)
	Rect2i(42, 8, 5, 1),     # techo
	Rect2i(57, 6, 1, 9),     # pozo, pared izquierda
	Rect2i(70, 6, 1, 9),     # pozo, pared derecha
	Rect2i(64, 5, 7, 1),     # cornisa de meta en lo alto del pozo
]
const ONEWAY_RECTS: Array[Rect2i] = [
	Rect2i(40, 15, 5, 1),
	Rect2i(40, 13, 5, 1),
	Rect2i(40, 11, 5, 1),
]
const SPAWN_TILE: Vector2i = Vector2i(4, 16)

## Muñecos de prueba, en píxeles: separados 12 px para que un solo colapso
## alcance 4 y se pueda ver la cadena llegar a x8 con slow motion.
const DUMMY_POSITIONS: Array[Vector2] = [
	Vector2(1912.0, 576.0),
	Vector2(1936.0, 576.0),
	Vector2(1960.0, 576.0),
	Vector2(1984.0, 576.0),
	Vector2(2008.0, 576.0),
]

## Decorado sobre la hierba: (tile_x, fila_de_superficie).
const BUSH_TILES: Array[Vector2i] = [
	Vector2i(2, 16), Vector2i(9, 16), Vector2i(26, 16),
	Vector2i(34, 16), Vector2i(52, 16), Vector2i(67, 16),
]
const FLOWER_TILES: Array[Vector2i] = [
	Vector2i(6, 16), Vector2i(11, 16), Vector2i(24, 16), Vector2i(30, 16),
	Vector2i(50, 16), Vector2i(55, 16), Vector2i(69, 16),
]

@export var player_scene: PackedScene
@export var dummy_scene: PackedScene
@export var bush_texture: Texture2D
@export var flower_texture: Texture2D

@onready var _tiles: TileMapLayer = $Tiles
@onready var _camera: GameCamera = $Camera
@onready var _decor: Node2D = $Decor
@onready var _trail_system: TrailSystem = $TrailSystem
@onready var _touch_controls: TouchControls = $TouchControls
@onready var _options: OptionsMenu = $OptionsMenu

var _player: Player

func _ready() -> void:
	_paint_map()
	_place_decor()
	_place_dummies()
	_spawn_player()
	# Los segmentos que caen se reciclan al salir del mundo por abajo.
	_trail_system.world_bottom = float(MAP_SIZE.y * TILE_SIZE) + 192.0
	_options.bind(_touch_controls)
	GameManager.state_changed.connect(_on_game_state_changed)
	GameManager.start_level(&"gym", _tile_to_world(SPAWN_TILE))

# ---------------------------------------------------------------------------
# Construcción del mapa
# ---------------------------------------------------------------------------

func _paint_map() -> void:
	var solid: Dictionary[Vector2i, bool] = {}

	for rect: Rect2i in DIRT_RECTS:
		for cell: Vector2i in _cells_of(rect):
			solid[cell] = true
	for rect: Rect2i in STONE_RECTS:
		for cell: Vector2i in _cells_of(rect):
			solid[cell] = true

	# Piedra primero, para que la tierra no la sobreescriba.
	for rect: Rect2i in STONE_RECTS:
		for cell: Vector2i in _cells_of(rect):
			_tiles.set_cell(cell, SOURCE_ID, TILE_STONE)

	for rect: Rect2i in DIRT_RECTS:
		for cell: Vector2i in _cells_of(rect):
			# Hierba si está expuesta al aire por arriba, tierra si no.
			var above: Vector2i = cell + Vector2i(0, -1)
			var tile: Vector2i = TILE_DIRT if solid.has(above) else TILE_GRASS
			_tiles.set_cell(cell, SOURCE_ID, tile)

	for rect: Rect2i in ONEWAY_RECTS:
		for cell: Vector2i in _cells_of(rect):
			_tiles.set_cell(cell, SOURCE_ID, TILE_WOOD)

func _cells_of(rect: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			cells.append(Vector2i(x, y))
	return cells

## Centro horizontal del tile, borde superior: es donde se apoyan los pies.
func _tile_to_world(tile: Vector2i) -> Vector2:
	return Vector2(tile.x * TILE_SIZE + TILE_SIZE * 0.5, (tile.y + 1) * TILE_SIZE)

# ---------------------------------------------------------------------------
# Decorado y muñecos
# ---------------------------------------------------------------------------

func _place_decor() -> void:
	for i: int in BUSH_TILES.size():
		_add_decor_sprite(bush_texture, BUSH_TILES[i], 12, 1, 0)
	for i: int in FLOWER_TILES.size():
		# El strip de flores tiene 2 variantes: se alternan para que la línea de
		# decorado no se lea como un patrón repetido.
		_add_decor_sprite(flower_texture, FLOWER_TILES[i], 10, 2, i % 2)

func _add_decor_sprite(texture: Texture2D, tile: Vector2i, height: int,
		hframes: int, frame: int) -> void:
	if texture == null:
		return
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.hframes = hframes
	sprite.frame = frame
	var ground: Vector2 = _tile_to_world(tile)
	sprite.position = Vector2(ground.x, ground.y - float(height) * 0.5)
	_decor.add_child(sprite)

func _place_dummies() -> void:
	if dummy_scene == null:
		return
	for position: Vector2 in DUMMY_POSITIONS:
		var dummy: Node2D = dummy_scene.instantiate() as Node2D
		dummy.position = position
		dummy.scale = Vector2(2.0, 2.0)
		add_child(dummy)

# ---------------------------------------------------------------------------
# Jugador y cámara
# ---------------------------------------------------------------------------

func _spawn_player() -> void:
	if player_scene == null:
		push_error("Gym: falta asignar player_scene")
		return
	_player = player_scene.instantiate() as Player
	_player.global_position = _tile_to_world(SPAWN_TILE)
	_player.scale = Vector2(2.0, 2.0)
	add_child(_player)

	var world_rect: Rect2i = Rect2i(Vector2i.ZERO, MAP_SIZE * TILE_SIZE)
	_camera.setup(_player, world_rect)

## Los parametros van como int a proposito: GameManager es un autoload y su enum
## no se puede usar como anotacion de tipo, solo leer su valor en tiempo de
## ejecucion.
func _on_game_state_changed(_from: int, to: int) -> void:
	if to == GameManager.GameState.GAME_OVER:
		# En el gym no hay pantalla de game over todavía (H7): se reinicia.
		GameManager.restart_level()

# ---------------------------------------------------------------------------
# Consulta
# ---------------------------------------------------------------------------
#
# La pausa la gestiona GameManager por polling y el reinicio el overlay de
# depuración. Aquí no hay _unhandled_input a propósito: Input.action_press() no
# genera eventos, así que los botones táctiles nunca llegarían a un
# _unhandled_input de este nodo.

func get_player() -> Player:
	return _player

func get_trail_system() -> TrailSystem:
	return _trail_system

func get_touch_controls() -> TouchControls:
	return _touch_controls

func get_options_menu() -> OptionsMenu:
	return _options
