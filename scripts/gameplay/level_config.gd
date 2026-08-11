class_name LevelConfig
extends Resource
## Un nivel como DATO (§8: los niveles no se hardcodean).
##
## El mapa es texto. Puede parecer poco sofisticado al lado de pintar tiles en el
## editor, pero para este proyecto es mejor por tres razones concretas:
##   - un nivel entero se revisa de un vistazo y se corrige en segundos
##   - cabe en un diff de git legible, así que se puede ver qué cambió en un nivel
##   - los 8 niveles de H6 y los 7 mundos [POST] son 8 archivos de texto, no 8
##     escenas que haya que mantener
## El resultado se pinta en un TileMapLayer real, así que la colisión, el
## autotileado y el rendimiento son los del motor.
##
## LEYENDA
##   .        vacío
##   #        tierra (la superficie expuesta se convierte en hierba sola)
##   S        piedra (muros y techos)
##   =        plataforma one-way (se atraviesa desde abajo)
##   P        aparición del jugador
##   C        checkpoint
##   G        meta
##   f        fragmento de energía
##   1..7     cristal de color, en orden cromático (1 rojo ... 7 violeta)
##   o        seta elástica (impulsa hacia arriba al caerle encima)
##   d        bloque rompible (solo lo abre un sendero derrumbado)
##   w        corriente ascendente (se apilan varias para hacer una columna)
##   v        liana: se agarra en el aire, se trepa y se salta desde ella
##   *        cristal-interruptor (el sendero lo golpea y abre las puertas)
##   |        puerta de raíces (bloquea hasta que se activa un interruptor)
##   s        babosa eléctrica
##   b        murciélago mecánico
##   m        hongo explosivo
##
##   L        terreno letal (lava, ácido). No se pisa ni se atraviesa; sí se puede
##            puentear por encima con senderos encadenados. `LavaField` lo dibuja con
##            tiles animados y reparte la muerte con áreas en `lethal_zone`.
##   z        zona de sombra: baja el medidor de calor del Mundo 3. Es el refugio
##            térmico invertido —en el hielo buscas la baliza, aquí huyes del foco—.
##
## COLOCACIÓN: las entidades que se apoyan en el suelo (P C G s m) se colocan con
## los PIES en el borde inferior de su celda; las que flotan (b f 1-7) se colocan
## centradas en la celda. Así el mapa se lee igual que se juega.

@export var level_id: StringName = &"level_01"
## Clave de localización del nombre visible.
@export var name_key: StringName = &"LEVEL_01_NAME"
@export var tile_size: int = 16
@export var world_id: StringName = &"forest"
@export var biome_id: StringName = &"forest"
@export_file("*.tres") var tileset_path: String = "res://assets/tilesets/forest_tileset.tres"
@export_file("*.png") var background_path: String = ""
## Ilustraciones horneadas opcionales. Si existen, el TileMap conserva la colision
## pero deja de dibujarse; el nivel se presenta como una pieza continua.
@export_file("*.png") var terrain_art_path: String = ""
@export_file("*.png") var foreground_art_path: String = ""
@export_file("*.png") var secret_art_path: String = ""
## El bosque permite que la silueta RGBA talle los bordes fisicos. Otros biomas
## pueden conservar la colision ASCII exacta aunque su ilustracion sobresalga o
## erosione visualmente la rejilla de 32 px.
@export var authored_collision_from_alpha: bool = true
@export var music_context: StringName = &"forest"

@export_multiline var map: String = ""

@export_group("Marea ascendente")
## §6.6: solo en niveles de escalada. En los de exploración horizontal debe estar
## apagada, para que el ritmo alterne tensión y respiro.
@export var has_tide: bool = false
@export var tide_speed: float = 6.0

@export_group("Modificadores ambientales")
## §6.9 los introduce de UNO EN UNO y nunca dos a la vez. La regla no está en el
## código porque es de diseño, pero se respeta nivel a nivel: mirar los .tres en
## fila deja claro qué aprende el jugador en cada uno.
##
## Viento lateral en px/s². Positivo empuja a la derecha.
@export var wind_force: float = 0.0
## Ráfagas periódicas: a diferencia del viento constante, se anticipan en pantalla
## y obligan a buscar cobertura o compensar el salto.
@export var gust_force: float = 0.0
@export_range(1.0, 12.0, 0.25) var gust_period: float = 5.0
@export_range(0.25, 4.0, 0.1) var gust_duration: float = 1.5
@export var gust_alternates: bool = true
## Multiplicador de fricción del suelo. 0,25 = hielo.
@export_range(0.05, 2.0, 0.05) var friction_multiplier: float = 1.0
## Multiplicador de gravedad. 0,6 = gravedad reducida.
@export_range(0.3, 2.0, 0.05) var gravity_multiplier: float = 1.0
## Oscuridad: el nivel se apaga y el jugador lleva su propia luz.
@export var darkness: bool = false
## Multiplicador de velocidad de los enemigos. 1,5 = enemigos rápidos.
@export_range(0.5, 3.0, 0.1) var enemy_speed_multiplier: float = 1.0
## Frío por segundo. Cero desactiva la mecánica; las balizas térmicas del mapa
## reducen el medidor y lo convierten en una decisión de ruta, no en un cronómetro.
@export_range(0.0, 0.5, 0.01) var cold_rate: float = 0.0
## Calor por segundo. Es la INVERSIÓN del frío: no sube por estar a la intemperie sino
## por estar cerca de una colada, y baja en las zonas de sombra `z` del mapa. Además
## acorta la vida del sendero hasta el suelo medido en `TrailSystem`.
@export_range(0.0, 0.5, 0.01) var heat_rate: float = 0.0
@export var show_world_intro: bool = false

@export_group("Jefe")
## Arena de una sola pantalla, sin scroll (§6.8).
@export var is_boss_arena: bool = false

@export_group("Objetivos")
## Tiempo de referencia para el modo contrarreloj [MVP] de §9.
@export var par_time: float = 120.0
## Cuántos cristales de color hay en el nivel (7 = tiene el secreto de §6.10).
@export var crystal_count: int = 0

## Medalla obtenida, según el tiempo. Vive aquí y no en la pantalla de selección porque el
## dato del que depende —`par_time`— es de este recurso: si el criterio estuviera en la
## interfaz, cambiar el par de un nivel dejaría de mover su medalla y nadie lo notaría.
enum Medal {
	NONE = -1,  ## sin completar
	BRONZE,     ## completado, sin más
	SILVER,     ## dentro del tiempo objetivo
	GOLD,       ## bastante por debajo del objetivo
}

## Fracción del par para el oro. 0,75 y no 0,5: el par ya es exigente, y con la mitad el
## oro solo lo vería quien se aprendiese el nivel de memoria, que es lo contrario de lo que
## debe premiar la primera medalla que alguien ve.
const GOLD_FACTOR: float = 0.75

## Medalla que corresponde a un tiempo. Un tiempo no positivo significa «sin completar»,
## que es distinto de «completado en 0 segundos».
func medal_for_time(time: float) -> Medal:
	if time <= 0.0:
		return Medal.NONE
	if time <= par_time * GOLD_FACTOR:
		return Medal.GOLD
	if time <= par_time:
		return Medal.SILVER
	return Medal.BRONZE

## Filas del mapa, ya recortadas y rellenadas a la anchura máxima.
func get_rows() -> PackedStringArray:
	var raw: PackedStringArray = map.split("\n", false)
	var rows: PackedStringArray = PackedStringArray()
	var width: int = 0
	for line: String in raw:
		# Se permite indentar el mapa en el .tres sin que afecte al resultado.
		var trimmed: String = line.rstrip(" \t\r")
		rows.append(trimmed)
		width = maxi(width, trimmed.length())

	var padded: PackedStringArray = PackedStringArray()
	for row: String in rows:
		padded.append(row.rpad(width, "."))
	return padded

func get_size_in_tiles() -> Vector2i:
	var rows: PackedStringArray = get_rows()
	if rows.is_empty():
		return Vector2i.ZERO
	return Vector2i(rows[0].length(), rows.size())

## Auditoría estática de coleccionables.
##
## Con senderos encadenables, cualquier celda de aire conectada con la aparición
## es alcanzable en principio. El relleno por inundación detecta lo que sí rompe
## esa promesa: gemas dentro de recintos sellados, detrás de bloques que nunca se
## abren, fuera del mapa o en huecos donde no cabe el cuerpo del personaje.
func validate_collectibles() -> PackedStringArray:
	var issues: PackedStringArray = PackedStringArray()
	var rows: PackedStringArray = get_rows()
	if rows.is_empty():
		issues.append("mapa vacío")
		return issues

	var spawn: Vector2i = Vector2i(-1, -1)
	var spawn_count: int = 0
	var crystals: Array[Vector2i] = []
	for y: int in rows.size():
		for x: int in rows[y].length():
			var symbol: String = rows[y][x]
			if symbol == "P":
				spawn = Vector2i(x, y)
				spawn_count += 1
			elif symbol in ["1", "2", "3", "4", "5", "6", "7"]:
				crystals.append(Vector2i(x, y))

	if spawn_count != 1:
		issues.append("se esperaba 1 aparición y hay %d" % spawn_count)
	if crystals.size() != crystal_count:
		issues.append("crystal_count declara %d pero el mapa contiene %d"
				% [crystal_count, crystals.size()])
	if spawn_count != 1:
		return issues

	var reachable: Dictionary[Vector2i, bool] = _flood_air(rows, spawn)
	for cell: Vector2i in crystals:
		if not reachable.has(cell):
			issues.append("gema en %s aislada de la zona jugable" % cell)
		if not _has_player_clearance(rows, cell):
			issues.append("gema en %s sin espacio para el personaje" % cell)
	return issues

func _flood_air(rows: PackedStringArray, start: Vector2i) -> Dictionary[Vector2i, bool]:
	var visited: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = [start]
	var cursor: int = 0
	visited[start] = true
	while cursor < queue.size():
		var cell: Vector2i = queue[cursor]
		cursor += 1
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + direction
			if visited.has(next) or not _is_open_cell(rows, next):
				continue
			visited[next] = true
			queue.append(next)
	return visited

func _has_player_clearance(rows: PackedStringArray, cell: Vector2i) -> bool:
	# El cuerpo mide 20 px y una celda 16: la gema necesita aire en al menos
	# una de las dos celdas verticales contiguas para poder solaparse con él.
	return _is_open_cell(rows, cell + Vector2i.UP) \
			or _is_open_cell(rows, cell + Vector2i.DOWN)

## Dónde acaban la llave y el cofre de este nivel.
##
## Vive AQUÍ y no en la escena porque es una decisión sobre el mapa: qué marcador de
## bonus hace de qué. Estaba dentro de `Level`, en un método privado, y por eso la única
## forma de comprobarla era montar el nivel entero — así que no se comprobaba, y cuatro de
## los ocho mapas llevaban el cofre sellado sin que nada avisara. Desde aquí una sonda
## puede recorrer los nueve mapas sin instanciar nada.
##
## Devuelve `{key = Vector2i, chest = Vector2i}`; `(-1,-1)` si no se pudo colocar.
func resolve_objectives() -> Dictionary:
	var rows: PackedStringArray = get_rows()
	var spawn: Vector2i = Vector2i.ZERO
	var bonus_cells: Array[Vector2i] = []
	for y: int in rows.size():
		for x: int in rows[y].length():
			match rows[y][x]:
				"P":
					spawn = Vector2i(x, y)
				"B":
					bonus_cells.append(Vector2i(x, y))

	# SOLO LOS MARCADORES ALCANZABLES optan a llave o cofre.
	#
	# Cuatro mapas repiten el mismo recinto —muro secreto `X` a la izquierda, techo de
	# roca y pared a la derecha— con una `B` DENTRO. Como el cofre era «el marcador más
	# lejano del inicio» y el de dentro siempre lo es, el cofre quedaba sellado: solo se
	# abría resolviendo el secreto de los siete cristales, y encima seguía pidiendo la
	# llave. El objetivo obligatorio del nivel colgaba de un puzle opcional.
	#
	# El marcador de dentro deja de optar y `Level` lo convierte en fragmento: sigue
	# premiando entrar a la sala secreta, pero ya no secuestra el objetivo.
	var reachable: Dictionary[Vector2i, bool] = reachable_from_spawn()
	if not reachable.is_empty():
		var open_cells: Array[Vector2i] = []
		for cell: Vector2i in bonus_cells:
			if reachable.has(cell):
				open_cells.append(cell)
		bonus_cells = open_cells

	var key: Vector2i = Vector2i(-1, -1)
	var chest: Vector2i = Vector2i(-1, -1)

	if bonus_cells.size() >= 2:
		var nearest_distance: int = 1 << 30
		var farthest_distance: int = -1
		for cell: Vector2i in bonus_cells:
			var distance: int = absi(cell.x - spawn.x) + absi(cell.y - spawn.y)
			if distance < nearest_distance:
				nearest_distance = distance
				key = cell
			if distance > farthest_distance:
				farthest_distance = distance
				chest = cell
		return {"key": key, "chest": chest}

	if bonus_cells.size() == 1:
		# CON UN SOLO MARCADOR USABLE, lo decide su distancia al inicio.
		#
		# Es el caso de los cuatro mapas del recinto secreto: al descartar el marcador
		# sellado queda uno, y está pegado a la aparición porque se puso ahí justamente
		# para que la llave fuese accesible. Asignarlo al cofre por costumbre dejaba el
		# cofre a una celda del inicio —se abre antes de haber jugado— y mandaba la llave
		# a una celda inventada detrás del jugador.
		var only: Vector2i = bonus_cells[0]
		var distance: int = absi(only.x - spawn.x) + absi(only.y - spawn.y)
		if distance <= 8:
			key = only
			chest = _find_safe_objective_cell(rows, spawn, [key], 12, reachable)
		else:
			chest = only
			key = _find_safe_objective_cell(rows, spawn, [chest], 2, reachable)
		return {"key": key, "chest": chest}

	key = _find_safe_objective_cell(rows, spawn, [chest], 2, reachable)
	chest = _find_safe_objective_cell(rows, spawn, [key], 12, reachable)
	return {"key": key, "chest": chest}

func _find_safe_objective_cell(rows: PackedStringArray, origin: Vector2i,
		excluded: Array[Vector2i], preferred_offset: int,
		reachable: Dictionary[Vector2i, bool]) -> Vector2i:
	for radius: int in range(preferred_offset, preferred_offset + 18):
		for sign_value: int in [1, -1]:
			var cell: Vector2i = Vector2i(origin.x + radius * sign_value, origin.y)
			if excluded.has(cell) or cell.y < 0 or cell.y + 1 >= rows.size():
				continue
			if cell.x < 0 or cell.x >= rows[cell.y].length():
				continue
			# Barrer en horizontal desde el inicio no garantiza llegar: al otro lado de
			# una pared hay celdas que parecen buenas y están selladas.
			if not reachable.is_empty() and not reachable.has(cell):
				continue
			var here: String = rows[cell.y][cell.x]
			var below: String = rows[cell.y + 1][cell.x]
			if (here == "." or here == "P") and below in ["#", "S", "X", "="]:
				return cell
	return origin

## Celdas alcanzables desde la aparición SIN resolver nada.
##
## Se usa para decidir dónde van los objetivos del nivel. El muro secreto, los bloques
## rompibles y las puertas cuentan como sólidos a propósito: aquí la pregunta no es «¿se
## puede llegar alguna vez?» sino «¿se puede llegar sin depender de otro puzle?». Un
## objetivo obligatorio detrás de un secreto opcional deja de ser obligatorio y pasa a ser
## imposible para quien no resuelva el secreto.
func reachable_from_spawn() -> Dictionary[Vector2i, bool]:
	var rows: PackedStringArray = get_rows()
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] == "P":
				return _flood_air(rows, Vector2i(x, y))
	return {}

func _is_open_cell(rows: PackedStringArray, cell: Vector2i) -> bool:
	if cell.y < 0 or cell.y >= rows.size():
		return false
	if cell.x < 0 or cell.x >= rows[cell.y].length():
		return false
	var symbol: String = rows[cell.y][cell.x]
	# `X` muro secreto, `d` bloque rompible y `|` puerta: cerrados mientras no se resuelva
	# lo que los abre, así que para colocar objetivos cuentan como pared.
	return symbol != "#" and symbol != "S" and symbol != "X" \
			and symbol != "d" and symbol != "|"
