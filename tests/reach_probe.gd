extends Node
## CT-014 / CT-018: ¿se puede coger de verdad cada gema?
##
## Ejecutar:
##   godot --headless --path . tests/reach_probe.tscn
##
## POR QUÉ EXISTE, aunque ya hubiera una comprobación de accesibilidad.
##
## La que había (`ct_probe`, bloque de accesibilidad) hace un relleno por inundación
## sobre el mapa ASCII: comprueba que la celda de la gema esté CONECTADA con la zona
## jugable, es decir, que no esté tapiada. Eso está bien y hay que conservarlo, pero
## **no simula el movimiento**: el aire está conectado con el aire, así que una gema
## flotando diez celdas por encima del suelo y sin nada debajo la aprueba sin dudar.
##
## De ahí que diese verde mientras seguían apareciendo gemas imposibles. La
## comprobación no mentía; simplemente respondía a otra pregunta.
##
## Esto responde a la pregunta correcta: partiendo del punto de aparición y usando SOLO
## las mecánicas del juego, ¿existe una posición desde la que el jugador pueda tocar
## esta gema?
##
## CÓMO LO CALCULA. Búsqueda en anchura sobre las celdas donde el jugador puede
## SOSTENERSE (hueco con suelo debajo), expandida por tres movimientos:
##
##   andar    a celdas apoyadas contiguas, subiendo o bajando un escalón
##   caer     desde un borde hasta la siguiente celda apoyada de abajo
##   saltar   hasta JUMP_UP celdas arriba y JUMP_ACROSS a lo ancho
##   sendero  el arco crea nuevas celdas apoyadas: sube ARC_UP y avanza ARC_FORWARD,
##            y se pueden encadenar porque desde el arco se invoca otro
##
## Una gema cuenta como alcanzable si cae dentro del alcance vertical del jugador desde
## alguna posición alcanzada.
##
## LOS NÚMEROS SON CONSERVADORES a propósito. Si la simulación dice "imposible", puede
## que un jugador muy hábil lo consiga; si dice "alcanzable", lo es con holgura. Un
## validador que se pasa de optimista no sirve para nada, porque aprueba justo los
## casos límite que son los que frustran.

## La llave y el cofre de CADA nivel tienen que caer en zona alcanzable.
##
## Nace de un fallo reportado —«hay cofres a los que no se puede acceder»— que resultó
## afectar a cuatro de los ocho mapas, no a uno. Los cuatro repiten el mismo recinto con
## un marcador de bonus dentro de la sala secreta, y la regla «el cofre es el marcador más
## lejano del inicio» elegía siempre ese. El objetivo obligatorio del nivel quedaba detrás
## de un puzle opcional de siete cristales.
##
## Se comprueba el resultado de la COLOCACIÓN, no el mapa: lo que importa no es dónde hay
## una `B` escrita, sino en qué celda acaba el cofre después de aplicar la regla.
func _test_objectives_are_reachable(config: LevelConfig) -> void:
	var reachable: Dictionary[Vector2i, bool] = config.reachable_from_spawn()
	if reachable.is_empty():
		return
	var objectives: Dictionary = config.resolve_objectives()
	var sealed: PackedStringArray = PackedStringArray()
	for role: String in ["key", "chest"]:
		var cell: Vector2i = objectives[role] as Vector2i
		if cell.x < 0:
			continue
		if not reachable.has(cell):
			sealed.append("%s %s" % ["llave" if role == "key" else "cofre", cell])
	_check("%s: llave y cofre en zona alcanzable%s" % [config.level_id,
			"" if sealed.is_empty() else " (%s)" % ", ".join(sealed)],
			sealed.is_empty())

## Alcance del salto, en celdas. Salen de los valores reales medidos por
## `gamefeel_probe`: la altura EFECTIVA es de 72 px sobre celdas de 32 = 2,25 celdas,
## y el muro de 3 celdas es infranqueable por diseño (§6.1), así que se garantizan 2.
##
## El margen se ha estrechado: con la física anterior (salto 80, efectivos 88) sobraban
## 24 px sobre las 2 celdas y ahora sobran 8. Sigue siendo cierto que se garantizan 2,
## pero cualquier ajuste a la baja del salto deja de garantizarlo — y esta constante no
## se enteraría sola, porque es un número escrito a mano.
const JUMP_UP: int = 2
## A lo ancho: ~0,5 s en el aire a 200 px/s son ~100 px = 3,1 celdas. Se usan 3.
const JUMP_ACROSS: int = 3
## El arco sube 52 px (1,6 celdas) sobre los pies y avanza 6 segmentos de 16 px = 3
## celdas. Se garantiza 1 celda de subida por arco, encadenable.
const ARC_UP: int = 1
const ARC_FORWARD: int = 3
## Cuánto puede estirarse el jugador hacia arriba para tocar una gema desde donde pisa.
## Su cuerpo mide 20 px y salta 80: se cuentan 2 celdas con holgura.
const GRAB_UP: int = 2
const GRAB_SIDE: int = 1

## Símbolos que son recogibles y DEBEN poder cogerse.
const PICKUPS: String = "123456789fBkK"
## Símbolos sólidos del mapa.
const SOLID: String = "#SX="
## Plataformas atravesables desde abajo: sostienen, pero no bloquean el paso hacia
## arriba.
const ONE_WAY: String = "="
## TERRENO LETAL: se muere al tocarlo. Ni sostiene ni se puede atravesar.
##
## Existe antes que el bioma que lo va a usar (Mundo 3, lava) porque el modelo de
## movimiento de aquí lo trataría como AIRE, y eso da un falso verde de los caros: al
## caer desde un borde se busca la primera celda apoyada de abajo, así que una colada
## sobre roca se cruzaría de lado a lado como si no estuviera, y una gema al otro lado
## se aprobaría. Peor todavía, una celda de lava apoyada en roca cumple hoy la
## definición de «apoyada» y el simulador la daría por pisable.
##
## No cambia nada en los mapas actuales: ninguno usa el símbolo. Lo que hace es que el
## día que exista el primer mapa volcánico, el validador ya diga la verdad.
const LETHAL: String = "L"

var _failures: int = 0
var _checks: int = 0
var _report: Array[String] = []

func _ready() -> void:
	_test_all_levels()
	_test_lethal_terrain_blocks_routing()
	_finish()

## El terreno letal no existe todavía en ningún mapa, así que sin esta prueba las
## tres reglas que lo implementan serían código muerto: nadie sabría si funcionan
## hasta que alguien construyera el primer nivel volcánico y se fiara del validador.
##
## QUÉ BLOQUEA Y QUÉ NO. Una colada ANCHA no es una barrera: el arco es suelo por sí
## mismo y se encadena, así que cruzar un lago por encima es una ruta legítima y el
## simulador debe seguir aceptándola. Lo que la lava impide es DESCENDER a través de
## ella, y ese es justo el caso que el modelo daba por bueno: al caer desde un borde
## se buscaba la primera celda apoyada de abajo, y la colada no contaba, de modo que
## se atravesaba para aterrizar en la roca del fondo.
##
## Se comparan dos mapas idénticos salvo por el tapón de la cámara inferior. Si la
## gema de dentro resulta inalcanzable con lava y alcanzable sin ella, la diferencia
## la ha hecho la lava y no otra restricción del modelo.
func _test_lethal_terrain_blocks_routing() -> void:
	var sealed_by_lava: PackedStringArray = PackedStringArray([
		".........",
		"..P......",
		"###LLL###",
		"###...###",
		"###.1.###",
		"#########",
	])
	var open_shaft: PackedStringArray = PackedStringArray([
		".........",
		"..P......",
		"###...###",
		"###...###",
		"###.1.###",
		"#########",
	])

	var blocked: Dictionary = _analyse(sealed_by_lava)
	var open: Dictionary = _analyse(open_shaft)

	_check("la lava sella la cámara: la gema de dentro es inalcanzable (%d de %d)" % [
			int(blocked["reachable"]), int(blocked["total"])],
			int(blocked["total"]) == 1 and int(blocked["reachable"]) == 0)
	_check("el mismo pozo sin lava sí deja bajar (%d de %d)" % [
			int(open["reachable"]), int(open["total"])],
			int(open["total"]) == 1 and int(open["reachable"]) == 1)
	_check("explorar el mapa sellado alcanza menos posiciones (%d frente a %d)" % [
			int(blocked["visited"]), int(open["visited"])],
			int(blocked["visited"]) < int(open["visited"]))

func _test_all_levels() -> void:
	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		_fail("no hay secuencia de niveles")
		return

	var unreachable_total: int = 0
	for i: int in sequence.size():
		var config: LevelConfig = sequence.get_level(i)
		if config == null:
			continue
		var rows: PackedStringArray = config.get_rows()
		var result: Dictionary = _analyse(rows)
		var bad: Array = result["unreachable"] as Array
		unreachable_total += bad.size()

		_report.append("  %-10s  gemas %2d   alcanzables %2d   posiciones exploradas %4d"
				% [config.level_id, int(result["total"]), int(result["reachable"]),
				int(result["visited"])])
		for entry: String in bad:
			_report.append("       IMPOSIBLE: %s" % entry)

		_check("%s: todas sus recogidas son alcanzables%s" % [config.level_id,
				"" if bad.is_empty() else " (%d imposibles)" % bad.size()],
				bad.is_empty())
		_test_objectives_are_reachable(config)

	_check("ninguna recogida imposible en todo el mundo (%d)" % unreachable_total,
			unreachable_total == 0)

# ---------------------------------------------------------------------------
# La simulación
# ---------------------------------------------------------------------------

func _analyse(rows: PackedStringArray) -> Dictionary:
	var height: int = rows.size()
	var width: int = 0
	for row: String in rows:
		width = maxi(width, row.length())

	var spawn: Vector2i = Vector2i(-1, -1)
	var pickups: Array[Vector2i] = []
	for y: int in height:
		for x: int in rows[y].length():
			var s: String = rows[y][x]
			if s == "P":
				spawn = Vector2i(x, y)
			elif PICKUPS.contains(s):
				pickups.append(Vector2i(x, y))

	if spawn.x < 0:
		return {"total": pickups.size(), "reachable": 0, "visited": 0,
				"unreachable": ["sin punto de aparición"]}

	var standable: Dictionary = {}
	var frontier: Array[Vector2i] = [spawn]
	standable[spawn] = true

	# Anchura hasta agotar. Los mapas son de ~90x20, así que el coste es trivial.
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_back()
		for next: Vector2i in _moves_from(cell, rows, width, height):
			if standable.has(next):
				continue
			standable[next] = true
			frontier.append(next)

	var unreachable: Array[String] = []
	var reached: int = 0
	for p: Vector2i in pickups:
		if _can_touch(p, standable):
			reached += 1
		else:
			unreachable.append("%s en (%d,%d)" % [rows[p.y][p.x], p.x, p.y])

	return {"total": pickups.size(), "reachable": reached,
			"visited": standable.size(), "unreachable": unreachable}

## Todas las posiciones apoyadas alcanzables desde `cell` con un solo movimiento.
func _moves_from(cell: Vector2i, rows: PackedStringArray, width: int,
		height: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []

	# --- Andar y caer ---
	for dx: int in [-1, 1]:
		var x: int = cell.x + dx
		if x < 0 or x >= width:
			continue
		# Subir un escalón, seguir al mismo nivel, o caer hasta topar suelo.
		for dy: int in range(-1, height - cell.y):
			var probe: Vector2i = Vector2i(x, cell.y + dy)
			# El terreno letal corta la caida igual que la roca: no se atraviesa
			# una colada para aterrizar en el suelo que hay debajo.
			if _is_solid(rows, probe) or _is_lethal(rows, probe):
				break
			if _is_supported(rows, probe):
				out.append(probe)
				break

	# --- Saltar ---
	for dy: int in range(-JUMP_UP, 1):
		for dx: int in range(-JUMP_ACROSS, JUMP_ACROSS + 1):
			var target: Vector2i = cell + Vector2i(dx, dy)
			if _is_solid(rows, target) or not _is_supported(rows, target):
				continue
			# Techo: no se puede saltar a través de roca maciza.
			if _blocked_above(rows, cell, absi(dy)):
				continue
			out.append(target)

	# --- Sendero: el arco crea suelo nuevo donde no lo había ---
	#
	# Se modela como "puedo apoyarme ARC_UP más arriba y hasta ARC_FORWARD a los
	# lados", que es lo que hace el arco. Encadenar sale gratis: la celda nueva entra
	# en la frontera y desde ella se vuelve a invocar.
	for dx: int in range(-ARC_FORWARD, ARC_FORWARD + 1):
		for dy: int in range(-ARC_UP - 1, 1):
			var target: Vector2i = cell + Vector2i(dx, dy)
			if target.y < 0 or target.x < 0 or target.x >= width:
				continue
			if _is_solid(rows, target) or _is_lethal(rows, target):
				continue
			if _blocked_above(rows, cell, absi(dy)):
				continue
			# El arco es suelo por sí mismo: no hace falta que haya nada debajo.
			out.append(target)

	return out

## ¿Hay roca maciza entre la cabeza del jugador y la altura a la que quiere subir?
func _blocked_above(rows: PackedStringArray, from: Vector2i, up: int) -> bool:
	for k: int in range(1, up + 1):
		var probe: Vector2i = Vector2i(from.x, from.y - k)
		# Las plataformas de una dirección se atraviesan desde abajo (§6.2).
		if _is_solid(rows, probe) and not ONE_WAY.contains(_at(rows, probe)):
			return true
	return false

func _can_touch(pickup: Vector2i, standable: Dictionary) -> bool:
	for dy: int in range(0, GRAB_UP + 1):
		for dx: int in range(-GRAB_SIDE, GRAB_SIDE + 1):
			if standable.has(pickup + Vector2i(dx, dy)):
				return true
	# Y también si el jugador puede ocupar la propia celda.
	return standable.has(pickup)

func _at(rows: PackedStringArray, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size():
		return "."
	var row: String = rows[cell.y]
	if cell.x < 0 or cell.x >= row.length():
		return "."
	return row[cell.x]

func _is_solid(rows: PackedStringArray, cell: Vector2i) -> bool:
	return SOLID.contains(_at(rows, cell))

func _is_lethal(rows: PackedStringArray, cell: Vector2i) -> bool:
	return LETHAL.contains(_at(rows, cell))

## Una celda sostiene si está vacía y lo de debajo es sólido. Fuera del mapa por abajo
## NO sostiene: eso es el vacío.
func _is_supported(rows: PackedStringArray, cell: Vector2i) -> bool:
	if _is_solid(rows, cell):
		return false
	# Una colada apoyada en roca cumpliria la definicion de <apoyada> y el
	# simulador la daria por pisable. No lo es: se muere al tocarla.
	if _is_lethal(rows, cell):
		return false
	if cell.y + 1 >= rows.size():
		return false
	return _is_solid(rows, Vector2i(cell.x, cell.y + 1))

# ---------------------------------------------------------------------------

func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("[ OK ] %s" % label)
	else:
		_failures += 1
		print("[FALLO] %s" % label)

func _fail(label: String) -> void:
	_checks += 1
	_failures += 1
	print("[FALLO] %s" % label)

func _finish() -> void:
	print("")
	print("  --- ALCANZABILIDAD POR NIVEL ---")
	for line: String in _report:
		print(line)
	print("")
	print("=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	if is_inside_tree():
		get_tree().quit(1 if _failures > 0 else 0)
