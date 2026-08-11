class_name LavaField
extends Node2D
## Las celdas `L` del mapa: dibujo animado y muerte al tocarlas.
##
## POR QUE UNA CAPA DE TILES Y NO UN TERCER SPRITE. El nivel se dibuja con dos
## `Sprite2D` de textura fija, y una colada quieta se ve muerta. Un `TileSet` de Godot
## admite tiles animados de forma nativa, así que la lava vive en su propia
## `TileMapLayer`: medido en `tests/world3_lava_probe.tscn`, una capa de 64×15 celdas
## con ocho fotogramas cuesta **+1 draw call y cero FPS**. Un shader habría hecho lo
## mismo por más dinero, y una tercera textura horneada no se movería.
##
## POR QUE EL DIBUJO NO LLEVA COLISION. La rejilla ASCII sigue siendo la única
## autoridad: la lava no es suelo, es aire que mata. La muerte la reparten `Area2D` en
## el grupo `lethal_zone`, que es el mismo contrato que ya usan el vacío y la marea
## (§CT02). No se inventa un peligro nuevo: se reutiliza el que el jugador ya entiende
## y que respawn, checkpoints e invulnerabilidad ya tratan bien.
##
## Las celdas de lava quedan TRANSPARENTES en las dos capas horneadas, así que esta
## capa asoma exactamente por su hueco.

const LAVA_TEXTURE_PATH: String = "res://assets/environments/volcano/lava_flow.png"
const FRAMES: int = 8
const FRAME_SECONDS: float = 0.12
## Se hunde un poco respecto al borde de la celda para que la orilla de basalto monte
## sobre la colada en vez de encontrarse a tope con ella.
const SURFACE_INSET: float = 3.0

var _layer: TileMapLayer
var _cells: Array[Vector2i] = []


## Construye la capa y sus áreas letales. `cells` son las celdas `L` del mapa.
## Devuelve `false` si no había ninguna, para que el nivel no pague nada.
func build(cells: Array[Vector2i], tile_size: int) -> bool:
	_cells = cells
	if cells.is_empty():
		return false
	var texture: Texture2D = load(LAVA_TEXTURE_PATH) as Texture2D
	if texture == null:
		push_warning("LavaField: falta %s" % LAVA_TEXTURE_PATH)
		return false

	_layer = TileMapLayer.new()
	_layer.name = "LavaTiles"
	_layer.tile_set = _build_tile_set(texture, tile_size)
	# Por detrás del terreno horneado y muy por delante del parallax.
	_layer.z_index = -1
	_layer.collision_enabled = false
	add_child(_layer)
	for cell: Vector2i in cells:
		_layer.set_cell(cell, 0, Vector2i.ZERO)

	_build_lethal_areas(tile_size)
	return true


func _build_tile_set(texture: Texture2D, tile_size: int) -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(tile_size, tile_size)
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(tile_size, tile_size)
	source.create_tile(Vector2i.ZERO)
	# Los fotogramas de un tile animado son consecutivos HACIA LA DERECHA en el atlas
	# a partir de la propia celda; por eso la tira es horizontal.
	source.set_tile_animation_frames_count(Vector2i.ZERO, FRAMES)
	for frame: int in FRAMES:
		source.set_tile_animation_frame_duration(Vector2i.ZERO, frame, FRAME_SECONDS)
	tile_set.add_source(source, 0)
	return tile_set


## Un `Area2D` por FRANJA HORIZONTAL contigua, no uno por celda.
##
## Una colada de treinta celdas serían treinta áreas, treinta formas y treinta
## comprobaciones por frame para describir un rectángulo. Agrupar por tramos deja
## normalmente una por charco.
func _build_lethal_areas(tile_size: int) -> void:
	var occupied: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in _cells:
		occupied[cell] = true

	var visited: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in _cells:
		if visited.has(cell):
			continue
		var run_end: int = cell.x
		while occupied.has(Vector2i(run_end + 1, cell.y)):
			run_end += 1
		for x: int in range(cell.x, run_end + 1):
			visited[Vector2i(x, cell.y)] = true

		var width: float = float(run_end - cell.x + 1) * float(tile_size)
		var area := Area2D.new()
		area.name = "LavaHazard_%d_%d" % [cell.x, cell.y]
		area.monitoring = false
		area.monitorable = true
		# LA MISMA CAPA QUE EL VACÍO Y LA MAREA, Y ESTO ES 16, NO 8.
		#
		# Estuvo en 8 desde la v33 y la lava NO MATABA: se podía caer dentro y seguir
		# andando. `collision_layer` es una MÁSCARA DE BITS, no el número de la capa,
		# así que 8 es el bit 4 —`trail`— y no la cuarta... la quinta, `hazard`, que
		# vale 16. La máscara de la hurtbox del jugador es 148 = 128+16+4, o sea
		# proyectil, peligro y enemigo: el 8 no está, y el área era invisible.
		#
		# El comentario decía «la misma capa física que el vacío y la marea» y era
		# mentira, lo cual es peor que no decir nada. La sonda tampoco lo cazó porque
		# comprobaba el GRUPO —media mitad del contrato— y no la capa. Ahora comprueba
		# que el bit esté dentro de la máscara real del jugador.
		area.collision_layer = 16
		area.collision_mask = 0
		area.add_to_group(&"lethal_zone")
		# Grupo propio para que el motivo de muerte diga «lava» y no «marea». No sirve
		# para detectar nada: `lethal_zone` ya hace ese trabajo.
		area.add_to_group(&"lava_zone")
		var shape := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(width, float(tile_size) - SURFACE_INSET)
		shape.shape = rectangle
		area.add_child(shape)
		area.position = Vector2(
			float(cell.x) * float(tile_size) + width * 0.5,
			float(cell.y) * float(tile_size) + float(tile_size) * 0.5
					+ SURFACE_INSET * 0.5)
		add_child(area)


func get_cell_count() -> int:
	return _cells.size()


func get_hazard_count() -> int:
	var total: int = 0
	for child: Node in get_children():
		if child is Area2D:
			total += 1
	return total


func get_layer() -> TileMapLayer:
	return _layer
