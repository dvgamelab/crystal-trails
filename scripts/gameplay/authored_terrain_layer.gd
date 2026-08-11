class_name AuthoredTerrainLayer
extends TileMapLayer
## Capa de terreno cuya COLISIÓN SE DERIVA DEL DIBUJO, celda a celda.
##
## EL PROBLEMA QUE RESUELVE. Los mapas del bosque ya no enseñan el TileMap: enseñan una
## ilustración horneada y el TileMap se queda solo para la física. Esa ilustración talla
## alpha por dentro de los bordes para que el terreno no parezca una cuadrícula de
## bloques — que es justo lo que pide la dirección artística. Pero la colisión seguía
## siendo un cuadrado de 32×32 por celda, así que cada píxel tallado era un trozo de
## AIRE CONTRA EL QUE SE CHOCA. Reportado con captura: «el personaje se queda flotando
## en una plataforma invisible, la textura no encaja con la plataforma física real».
##
## Las dos reglas se contradicen y solo hay dos salidas: que el dibujo respete la
## cuadrícula (y el terreno vuelva a ser rectángulos) o que la colisión siga al dibujo.
## Esta clase es la segunda.
##
## CÓMO. `_tile_data_runtime_update` deja modificar la TileData de UNA celda concreta sin
## tocar el TileSet, que es compartido. Así cada celda expuesta recibe su propio polígono
## recortado al alfa real, y todo lo demás —capas de física, one-way de la madera, cómo
## consultan el mundo el sendero y los enemigos— sigue exactamente igual.
##
## LA INVARIANTE, y es la que importa: **la colisión nunca sale del dibujo.** Los
## rectángulos se calculan INSCRITOS en los píxeles opacos, nunca circunscritos. Si el
## cálculo se queda corto, el jugador atraviesa un poco de hoja pintada; si se pasara,
## volvería a chocar contra el aire. De los dos errores posibles solo uno es aceptable, y
## por eso el redondeo va siempre hacia dentro.

## Rejilla a la que se redondean los extremos tallados, en píxeles.
##
## El perfil erosionado cambia píxel a píxel, así que sin redondear saldría un
## rectángulo por cada columna con un fondo distinto: hasta 32 formas por celda y
## ninguna aportando nada sobre su vecina. Redondeando a 4 px el perfil se sigue leyendo
## y las columnas contiguas se funden en unos pocos rectángulos.
##
## SIEMPRE HACIA DENTRO. El extremo superior se redondea hacia abajo y el inferior hacia
## arriba, para que el rectángulo siga cabiendo dentro del dibujo. Redondear hacia fuera
## reintroduciría exactamente el fallo que esto viene a arreglar.
const QUANTIZE: int = 4
## Alpha a partir de la cual un píxel cuenta como dibujado. El mismo umbral que usan las
## sondas, para que no puedan discrepar sobre qué es «visible».
const ALPHA_THRESHOLD: float = 0.05

## Polígonos por celda, en espacio local del tile (centro en 0,0). Una celda que no
## aparece aquí conserva el polígono del TileSet.
var _cell_polygons: Dictionary[Vector2i, Array] = {}

## Recalcula la colisión de `cells` a partir del alfa de `image`.
##
## `cells` son las celdas candidatas —las que tocan aire—, no el mapa entero: el tallado
## solo ocurre en bordes expuestos, así que el interior de una masa es opaco por
## construcción y no hace falta leer un millón de píxeles para confirmarlo.
func apply_alpha_collision(image: Image, tile_size: int,
		cells: Array[Vector2i]) -> void:
	_cell_polygons.clear()
	if image == null:
		return

	for cell: Vector2i in cells:
		var bands: Array = _bands_for_cell(image, tile_size, cell)
		if bands.is_empty():
			# Sin píxeles opacos no se puede recortar nada. Antes de dejar la celda sin
			# colisión —que abriría un agujero por el que se cae— se conserva el
			# cuadrado del TileSet y se avisa: es un fallo del horneado, no del mapa.
			push_warning("AuthoredTerrainLayer: celda %s sin dibujo; conserva su cuadrado"
					% cell)
			continue
		# Una celda entera no necesita polígono propio: el del TileSet ya la describe, y
		# cuantos menos polígonos se sustituyan, menos formas crea el motor.
		if bands.size() == 1 and _covers_whole_tile(bands[0], tile_size):
			continue
		_cell_polygons[cell] = _polygons_from_bands(bands, tile_size)

	notify_runtime_tile_data_update()

## Rectángulos opacos de una celda, como [x0, x1, y0, y1] en píxeles locales, con x1/y1
## EXCLUSIVOS.
##
## Se trabaja POR COLUMNAS y con tramos, no por filas. El primer intento midió cada fila
## como «desde el primer píxel opaco hasta el último», y eso solo describe bien un
## recorte lateral. El recorte inferior deja una muesca CÓNCAVA en medio del borde —los
## extremos de la fila siguen dibujados y el centro no—, así que aquella medida se
## tragaba el hueco y volvía a poner colisión sobre aire. Una columna, en cambio, sí
## queda partida en tramos continuos con cualquiera de los dos recortes.
func _bands_for_cell(image: Image, tile_size: int, cell: Vector2i) -> Array:
	var origin_x: int = cell.x * tile_size
	var origin_y: int = cell.y * tile_size
	var width: int = image.get_width()
	var height: int = image.get_height()

	# Tramos verticales opacos de cada columna, ya redondeados hacia dentro.
	var columns: Array = []
	for local_x: int in tile_size:
		var runs: Array = []
		var run_start: int = -1
		for local_y: int in tile_size + 1:
			var opaque: bool = false
			if local_y < tile_size:
				var pixel_x: int = origin_x + local_x
				var pixel_y: int = origin_y + local_y
				if pixel_x >= 0 and pixel_y >= 0 and pixel_x < width and pixel_y < height:
					opaque = image.get_pixel(pixel_x, pixel_y).a > ALPHA_THRESHOLD
			if opaque and run_start < 0:
				run_start = local_y
			elif not opaque and run_start >= 0:
				var run: Array = _quantize_run(run_start, local_y, tile_size)
				if not run.is_empty():
					runs.append(run)
				run_start = -1
		columns.append(runs)

	return _merge_columns(columns, tile_size)

## Redondea un tramo [y0, y1) hacia dentro y lo descarta si se queda en nada.
##
## Los extremos que TOCAN el borde de la celda no se redondean: son borde sin tallar, y
## comerse ahí unos píxeles hundiría al jugador en el suelo por el que camina.
func _quantize_run(start: int, end: int, tile_size: int) -> Array:
	var y0: int = start
	var y1: int = end
	if y0 > 0:
		y0 = int(ceilf(float(y0) / float(QUANTIZE))) * QUANTIZE
	if y1 < tile_size:
		y1 = int(floorf(float(y1) / float(QUANTIZE))) * QUANTIZE
	if y1 - y0 < QUANTIZE:
		return []
	return [y0, y1]

## Funde columnas contiguas que comparten un tramo idéntico en un solo rectángulo.
func _merge_columns(columns: Array, tile_size: int) -> Array:
	var rectangles: Array = []
	# Tramos abiertos: clave "y0:y1" -> columna en la que empezaron.
	var open: Dictionary = {}
	for local_x: int in tile_size + 1:
		var runs: Array = [] if local_x >= tile_size else columns[local_x] as Array
		var present: Dictionary = {}
		for run: Array in runs:
			present["%d:%d" % [run[0], run[1]]] = run
		# Cierra los que no continúan en esta columna.
		for key: String in open.keys():
			if present.has(key):
				continue
			var run: Array = open[key][1] as Array
			rectangles.append([int(open[key][0]), local_x, run[0], run[1]])
			open.erase(key)
		# Abre los que empiezan aquí.
		for key: String in present:
			if not open.has(key):
				open[key] = [local_x, present[key]]
	return rectangles

func _covers_whole_tile(band: Array, tile_size: int) -> bool:
	return band[0] == 0 and band[1] == tile_size \
			and band[2] == 0 and band[3] == tile_size

## Convierte los rectángulos a espacio local del tile: el centro de la celda es el (0,0)
## y las esquinas van de -16 a +16, igual que los polígonos escritos en el `.tres`.
func _polygons_from_bands(bands: Array, tile_size: int) -> Array:
	var half: float = float(tile_size) * 0.5
	var polygons: Array = []
	for band: Array in bands:
		var x0: float = float(band[0]) - half
		var x1: float = float(band[1]) - half
		var y0: float = float(band[2]) - half
		var y1: float = float(band[3]) - half
		# Mismo sentido de giro que los polígonos del TileSet.
		polygons.append(PackedVector2Array([
			Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1),
		]))
	return polygons

func _use_tile_data_runtime_update(coords: Vector2i) -> bool:
	return _cell_polygons.has(coords)

func _tile_data_runtime_update(coords: Vector2i, tile_data: TileData) -> void:
	var polygons: Array = _cell_polygons.get(coords, [])
	if polygons.is_empty():
		return
	tile_data.set_collision_polygons_count(0, polygons.size())
	for i: int in polygons.size():
		tile_data.set_collision_polygon_points(0, i, polygons[i] as PackedVector2Array)
		# El terreno nunca es atravesable: eso es exclusivo de la madera, y la madera no
		# pasa por aquí. Se fija explícitamente por si la TileData de origen lo traía.
		tile_data.set_collision_polygon_one_way(0, i, false)

## Polígonos aplicados a una celda, para las sondas. Vacío = conserva el del TileSet.
func get_alpha_polygons(cell: Vector2i) -> Array:
	return _cell_polygons.get(cell, [])

## Cuántas celdas han recibido colisión propia.
func get_custom_cell_count() -> int:
	return _cell_polygons.size()
