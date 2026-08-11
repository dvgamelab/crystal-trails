class_name IceTerrainDecorator
extends RefCounted
## Decoración determinista del sustrato helado.
##
## Nunca toca `Tiles`: escribe exclusivamente en las tres TileMapLayer visuales,
## todas con la colisión deshabilitada. Las vetas se construyen como caminos
## conectados en la cuadrícula y después se elige el conector por vecindad; por eso
## atraviesan los bordes del tile en lugar de parecer cristales tirados al azar.

const CAVITY_ROW: int = 14
const VEIN_ROW: int = 15
const INCLUSION_ROW: int = 16
const RUIN_ROW: int = 17
const SURFACE_ROW: int = 18
const HANGING_ROW: int = 19
const TRANSITION_ROW: int = 20
const VIOLET_ROW: int = 21
const CYAN_JUNCTION_ROW: int = 22
const VIOLET_JUNCTION_ROW: int = 23
const SOLID_WINDOW_ROW: int = 24
const CONTACT_SHADOW: Vector2i = Vector2i(7, 4)


static func paint(rows: PackedStringArray, solid: Dictionary[Vector2i, bool],
		bounds: Vector2i, back: TileMapLayer, middle: TileMapLayer,
		front: TileMapLayer, source_id: int, level_id: StringName) -> void:
	if back == null or middle == null or front == null:
		return
	var seed: int = _text_seed(String(level_id))
	var veins: Dictionary[Vector2i, int] = _build_veins(solid, bounds, seed)

	for y: int in rows.size():
		for x: int in rows[y].length():
			var cell := Vector2i(x, y)
			if solid.has(cell):
				_paint_solid(cell, rows, solid, veins, seed, front, source_id)
			else:
				_paint_air(cell, rows, solid, seed, back, middle, front, source_id)


static func _paint_solid(cell: Vector2i, rows: PackedStringArray,
		solid: Dictionary[Vector2i, bool], veins: Dictionary[Vector2i, int],
		seed: int, front: TileMapLayer, source_id: int) -> void:
	var transition: Vector2i = _material_transition_tile(rows, cell)
	if transition.x >= 0:
		front.set_cell(cell, source_id, transition)
		return

	var depth: int = _depth_below_surface(cell, solid)
	if depth >= 1 and veins.has(cell):
		front.set_cell(cell, source_id, _vein_tile(cell, veins))
		return

	# Ventanas internas: pequeñas cámaras que dan volumen sin abrir la colisión.
	# Solo aparecen a partir de dos celdas de profundidad y forman parejas, nunca
	# un damero de agujeros individuales.
	if depth >= 2 and _is_cavity_window(cell, seed):
		front.set_cell(cell, source_id,
				Vector2i(_hash(cell, seed + 14) % 8, SOLID_WINDOW_ROW))
		return

	# Objetos atrapados: aproximadamente 2,5 % de las celdas profundas.
	if depth >= 2 and _roll(cell, seed + 16, 0.026):
		front.set_cell(cell, source_id,
				Vector2i(_hash(cell, seed + 116) % 8, INCLUSION_ROW))


static func _paint_air(cell: Vector2i, rows: PackedStringArray,
		solid: Dictionary[Vector2i, bool], seed: int, back: TileMapLayer,
		middle: TileMapLayer, front: TileMapLayer, source_id: int) -> void:
	var cave: bool = _is_cave_air(cell, solid)
	if cave and not _roll(cell, seed + 140, 0.13):
		back.set_cell(cell, source_id,
				Vector2i(_hash(cell, seed + 14) % 8, CAVITY_ROW))

	var has_ceiling: bool = solid.has(cell + Vector2i.UP)
	if has_ceiling:
		middle.set_cell(cell, source_id, CONTACT_SHADOW)
		if not solid.has(cell + Vector2i.DOWN) and _roll(cell, seed + 19, 0.34):
			front.set_cell(cell, source_id,
					Vector2i(_hash(cell, seed + 119) % 8, HANGING_ROW))
		return

	if not solid.has(cell + Vector2i.DOWN) or _symbol_at(rows, cell) != ".":
		return

	# Ruinas siempre detrás de la acción; props pequeños pueden ir en el plano medio.
	if cave and _roll(cell, seed + 17, 0.075):
		back.set_cell(cell, source_id,
				Vector2i(_hash(cell, seed + 117) % 8, RUIN_ROW))
	elif _roll(cell, seed + 18, 0.075):
		middle.set_cell(cell, source_id,
				Vector2i(_hash(cell, seed + 118) % 8, SURFACE_ROW))


## Construye una o dos vetas por tramo largo. Cada paso es ortogonal y se acepta
## solo si sigue dentro de terreno sólido, de modo que los conectores coinciden en
## ambos lados del borde de tile.
static func _build_veins(solid: Dictionary[Vector2i, bool], bounds: Vector2i,
		seed: int) -> Dictionary[Vector2i, int]:
	var veins: Dictionary[Vector2i, int] = {}
	if bounds.x <= 0 or bounds.y <= 0:
		return veins
	var offset: int = 10 + seed % 9
	var path_index: int = 0
	for start_x: int in range(offset, bounds.x, 27):
		var start := Vector2i(start_x, bounds.y - 1)
		while start.y >= 0 and not solid.has(start):
			start.y -= 1
		if start.y < 0:
			continue
		var violet: bool = (path_index + seed) % 5 == 0
		_trace_vein(start, solid, bounds, seed + path_index * 71,
				VIOLET_ROW if violet else VEIN_ROW, veins)
		path_index += 1
	return veins


static func _trace_vein(start: Vector2i, solid: Dictionary[Vector2i, bool],
		bounds: Vector2i, seed: int, row: int,
		veins: Dictionary[Vector2i, int]) -> void:
	var cell: Vector2i = start
	var direction: int = -1 if seed % 2 == 0 else 1
	var limit: int = mini(bounds.y * 2, 18)
	for step: int in limit:
		if not solid.has(cell):
			break
		veins[cell] = row
		var next: Vector2i
		if step % 3 == 2:
			next = cell + Vector2i(direction, 0)
			if not solid.has(next):
				direction *= -1
				next = cell + Vector2i(direction, 0)
		else:
			next = cell + Vector2i.UP
		if not solid.has(next):
			# Rodea un hueco con un único paso lateral; si tampoco cabe, termina.
			var side := cell + Vector2i(direction, 0)
			if solid.has(side):
				next = side
			else:
				break
		cell = next

		# Una rama corta cada seis pasos da una veta ramificada sin llenar la pantalla.
		if step > 1 and step % 6 == 3:
			var branch := cell + Vector2i(-direction, 0)
			if solid.has(branch):
				veins[branch] = row


static func _vein_tile(cell: Vector2i,
		veins: Dictionary[Vector2i, int]) -> Vector2i:
	var base_row: int = int(veins[cell])
	var junction_row: int = VIOLET_JUNCTION_ROW \
			if base_row == VIOLET_ROW else CYAN_JUNCTION_ROW
	# Dos vetas de distinto color pueden cruzarse en celdas vecinas. Solo forman
	# un conector si comparten material; de lo contrario aparecería una costura
	# cian-violeta que no existe en ninguno de los dos tiles.
	var left: bool = int(veins.get(cell + Vector2i.LEFT, -1)) == base_row
	var right: bool = int(veins.get(cell + Vector2i.RIGHT, -1)) == base_row
	var up: bool = int(veins.get(cell + Vector2i.UP, -1)) == base_row
	var down: bool = int(veins.get(cell + Vector2i.DOWN, -1)) == base_row
	var count: int = int(left) + int(right) + int(up) + int(down)
	if count == 4:
		return Vector2i(6, base_row)
	if count == 3:
		# Columnas 4..7: unión T sin brazo izquierdo/derecho/arriba/abajo.
		if not left:
			return Vector2i(4, junction_row)
		if not right:
			return Vector2i(5, junction_row)
		if not up:
			return Vector2i(6, junction_row)
		return Vector2i(7, junction_row)
	if left and right:
		return Vector2i(0, base_row)
	if up and down:
		return Vector2i(1, base_row)
	if right and up:
		return Vector2i(2, base_row)
	if left and up:
		return Vector2i(3, base_row)
	if right and down:
		return Vector2i(4, base_row)
	if left and down:
		return Vector2i(5, base_row)
	# Columnas 0..3: terminal orientado a izquierda/derecha/arriba/abajo.
	if left:
		return Vector2i(0, junction_row)
	if right:
		return Vector2i(1, junction_row)
	if up:
		return Vector2i(2, junction_row)
	if down:
		return Vector2i(3, junction_row)
	# Un cruce sobrescrito por otra veta puede dejar una celda aislada. Se convierte
	# en depósito contenido, sin abrir una línea falsa hacia ningún borde.
	return Vector2i(5, SURFACE_ROW)


static func _is_cavity_window(cell: Vector2i, seed: int) -> bool:
	var group_x: int = floori(float(cell.x) / 9.0)
	var local_x: int = posmod(cell.x, 9)
	var group_y: int = floori(float(cell.y) / 4.0)
	var active: bool = posmod(group_x * 13 + group_y * 7 + seed, 11) == 0
	return active and local_x in [4, 5]


static func _is_cave_air(cell: Vector2i,
		solid: Dictionary[Vector2i, bool]) -> bool:
	var ceiling: bool = _solid_within(cell, Vector2i.UP, 4, solid)
	var floor: bool = _solid_within(cell, Vector2i.DOWN, 4, solid)
	var left: bool = _solid_within(cell, Vector2i.LEFT, 6, solid)
	var right: bool = _solid_within(cell, Vector2i.RIGHT, 6, solid)
	return ceiling and (floor or (left and right))


static func _solid_within(cell: Vector2i, direction: Vector2i, distance: int,
		solid: Dictionary[Vector2i, bool]) -> bool:
	for step: int in range(1, distance + 1):
		if solid.has(cell + direction * step):
			return true
	return false


static func _depth_below_surface(cell: Vector2i,
		solid: Dictionary[Vector2i, bool]) -> int:
	var depth: int = 0
	var probe: Vector2i = cell + Vector2i.UP
	while solid.has(probe) and depth < 32:
		depth += 1
		probe += Vector2i.UP
	return depth


static func _material_transition_tile(rows: PackedStringArray,
		cell: Vector2i) -> Vector2i:
	var material: String = _symbol_at(rows, cell)
	if material != "#" and material != "S":
		return Vector2i(-1, -1)
	var directions: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT,
			Vector2i.UP, Vector2i.DOWN]
	for index: int in directions.size():
		var direction: Vector2i = directions[index]
		var neighbor: String = _symbol_at(rows, cell + direction)
		if (material == "#" and neighbor == "S") \
				or (material == "S" and neighbor == "#"):
			return Vector2i(index, TRANSITION_ROW)
	return Vector2i(-1, -1)


static func _symbol_at(rows: PackedStringArray, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size():
		return "."
	var row: String = rows[cell.y]
	if cell.x < 0 or cell.x >= row.length():
		return "."
	return row[cell.x]


static func _roll(cell: Vector2i, salt: int, chance: float) -> bool:
	return float(_hash(cell, salt) % 1000) / 1000.0 < chance


static func _hash(cell: Vector2i, salt: int) -> int:
	return absi(cell.x * 73856093 + cell.y * 19349663 + salt * 83492791)


static func _text_seed(value: String) -> int:
	var seed: int = 17
	for index: int in value.length():
		seed = posmod(seed * 31 + value.unicode_at(index), 2147483629)
	return seed
