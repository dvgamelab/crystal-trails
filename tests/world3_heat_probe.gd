extends Node
## MEDICIÓN EXPLORATORIA — Fase 3 del Mundo 3 (Tierras Volcánicas).
##
## No valida nada del juego actual. Responde a una sola pregunta de diseño antes de
## construir nada:
##
##   si el calor acorta la vida del sendero, ¿a partir de qué valor deja de poder
##   cruzarse un foso y el nivel se vuelve imposible?
##
## POR QUÉ SE MIDE Y NO SE ESTIMA. Es el mismo problema que ya resolvió
## `PlayerStats.move_speed`, cuyo comentario documenta un suelo duro de 100 px/s
## medido con el foso de 3 celdas del nivel 1. Un número inventado aquí produciría
## exactamente el fallo que se quiere evitar: un mundo que se puede terminar en el
## escritorio de quien lo afina y no en el de nadie más.
##
## CÓMO. Se monta un mapa sintético con un foso, se corre hacia él, se invoca un
## sendero en el borde y se cronometra cuánto tarda el jugador en pisar el otro
## lado. Ese tiempo es el suelo: la vida del sendero nunca puede bajar de ahí.
##
## Ejecutar:
##   godot --headless --path . "res://tests/world3_heat_probe.tscn"

const LEVEL_SCENE_PATH: String = "res://scenes/levels/level.tscn"
## 16 px, que es lo que mide el tileset del bosque. La primera versión declaró 32 y
## el jugador atravesaba el suelo en las tres pruebas: `tile_size` y el TileSet
## tienen que decir lo mismo o no hay colisión que valga.
const TILE: int = 16
const READY_FRAMES: int = 10
const TIMEOUT_FRAMES: int = 600

## Anchuras de foso en celdas. El arco avanza 6 x 16 = 96 px, o sea 6 celdas: ese
## es el caso de diseño, y se mide uno por debajo y otro por encima.
const GAP_WIDTHS: Array[int] = [4, 6, 8]

var _checks: int = 0
var _failures: int = 0
var _level_scene: PackedScene
var _saved_config: LevelConfig
var _report: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_level_scene = load(LEVEL_SCENE_PATH) as PackedScene
	_check(_level_scene != null, "la escena genérica de nivel carga")
	if _level_scene == null:
		_finish()
		return
	var manager: Node = get_node_or_null("/root/GameManager")
	_check(manager != null, "GameManager disponible")
	if manager == null:
		_finish()
		return
	_saved_config = manager.get("pending_level_config") as LevelConfig

	var stats: TrailStats = load("res://resources/trail_stats_default.tres") as TrailStats
	if stats == null:
		# El recurso puede vivir con otro nombre; se busca el que use la escena.
		stats = _find_trail_stats()
	_check(stats != null, "TrailStats de producción disponible")
	if stats == null:
		await _teardown()
		return

	print("")
	print("  vida nominal del sendero: %.2f s (%d segmentos de %d px, arco +%.0f px)" % [
		stats.lifetime, stats.segment_count, stats.segment_size, stats.arc_rise])
	print("  formación: %.2f s   parpadeo final: %.2f s" % [
		stats.formation_time, stats.blink_time])
	print("")

	for gap: int in GAP_WIDTHS:
		await _measure_gap(gap, stats)
	await _measure_chain(stats)

	print("")
	for line: String in _report:
		print("  " + line)
	print("")

	await _teardown()


func _find_trail_stats() -> TrailStats:
	var directory: DirAccess = DirAccess.open("res://resources")
	if directory == null:
		return null
	for file_name: String in directory.get_files():
		if not file_name.ends_with(".tres"):
			continue
		var resource: Resource = load("res://resources/" + file_name)
		if resource is TrailStats:
			return resource as TrailStats
	return null


## Mapa sintético: repisa, foso de `gap` celdas y repisa de llegada.
func _build_config(gap: int) -> LevelConfig:
	var config := LevelConfig.new()
	config.level_id = &"w3_heat_probe"
	config.tile_size = TILE
	config.world_id = &"forest"
	config.biome_id = &"forest"
	config.tileset_path = "res://assets/tilesets/forest_tileset.tres"
	config.crystal_count = 0
	config.par_time = 60.0

	var left: int = 10
	var right: int = 12
	var width: int = left + gap + right
	var air: String = ".".repeat(width)
	var ground: String = "#".repeat(left) + ".".repeat(gap) + "#".repeat(right)
	var spawn_row: String = ".".repeat(2) + "P" + ".".repeat(width - 3)
	config.map = "\n".join([air, air, air, spawn_row, ground, ground])
	return config


func _measure_gap(gap: int, stats: TrailStats) -> void:
	var manager: Node = get_node_or_null("/root/GameManager")
	manager.set("pending_level_config", _build_config(gap))
	var level: Level = _level_scene.instantiate() as Level
	add_child(level)
	for _frame: int in READY_FRAMES:
		await get_tree().physics_frame

	var player: Player = level.get_player() as Player
	var trails: TrailSystem = level.get_node_or_null("TrailSystem") as TrailSystem
	var ready: bool = player != null and trails != null
	_check(ready, "foso de %d celdas: nivel, jugador y sistema de senderos listos" % gap)
	if not ready:
		level.queue_free()
		await get_tree().process_frame
		return

	# El borde de la repisa de salida y el de llegada, en píxeles del mundo.
	var edge_x: float = 10.0 * TILE
	var landing_x: float = float(10 + gap) * TILE
	var start_y: float = player.global_position.y

	# Correr hasta el borde.
	Input.action_press(&"move_right", 1.0)
	var frames: int = 0
	while player.global_position.x < edge_x - 10.0 and frames < TIMEOUT_FRAMES:
		await get_tree().physics_frame
		frames += 1

	# LA MANIOBRA REAL. El arco no es una rampa: arranca 23 px por encima de los
	# pies y culmina a 52. Nadie lo pisa andando. Se salta, se invoca el sendero en
	# el aire y se aterriza encima, que es como se juega.
	Input.action_press(&"jump")
	await get_tree().physics_frame
	Input.action_release(&"jump")
	for _rise: int in 6:
		await get_tree().physics_frame

	var created: bool = trails.create_trail(
			player.global_position + Vector2(0.0, 10.0), 1)
	var elapsed: float = 0.0
	var crossed: bool = false
	var fell: bool = false
	frames = 0
	while frames < TIMEOUT_FRAMES:
		await get_tree().physics_frame
		frames += 1
		elapsed += get_physics_process_delta_time()
		# Cruzado = pisando suelo firme al otro lado, no solo haber pasado de largo.
		if player.global_position.x >= landing_x + 8.0 and player.is_on_floor():
			crossed = true
			break
		if player.global_position.y > start_y + 96.0:
			fell = true
			break
	Input.action_release(&"move_right")

	if not created:
		_report.append("foso %d celdas: el sendero no llegó a crearse" % gap)
	elif crossed:
		# La vida útil que hace falta incluye la formación, que ocurre antes de
		# que el arco sea pisable.
		var needed: float = elapsed + stats.formation_time
		var margin: float = stats.lifetime - needed
		var floor_scale: float = needed / maxf(stats.lifetime, 0.001)
		_report.append(("foso %d celdas (%d px): cruzado en %.2f s; "
				+ "vida necesaria %.2f s de %.2f s; margen %.2f s; "
				+ "escala mínima %.2f") % [
					gap, gap * TILE, elapsed, needed, stats.lifetime,
					margin, floor_scale])
	elif fell:
		_report.append("foso %d celdas: NO cruzado, el jugador cayó" % gap)
	else:
		_report.append("foso %d celdas: NO cruzado, se agotó el tiempo" % gap)

	_check(created, "foso de %d celdas: el sendero se crea en el borde" % gap)

	level.queue_free()
	await get_tree().process_frame
	manager.set("pending_level_config", null)


## EL CASO QUE DE VERDAD PUEDE ROMPERSE.
##
## Cruzar un foso gasta un arco; TREPAR gasta dos o más, y el primero tiene que
## seguir vivo mientras el jugador construye el segundo. Si el calor recorta la vida
## por debajo de esa ventana, las zonas de escalada dejan de existir aunque los fosos
## sigan cruzándose — y eso no se ve midiendo fosos.
func _measure_chain(stats: TrailStats) -> void:
	var manager: Node = get_node_or_null("/root/GameManager")
	manager.set("pending_level_config", _build_config(0))
	var level: Level = _level_scene.instantiate() as Level
	add_child(level)
	for _frame: int in READY_FRAMES:
		await get_tree().physics_frame

	var player: Player = level.get_player() as Player
	var trails: TrailSystem = level.get_node_or_null("TrailSystem") as TrailSystem
	var ready: bool = player != null and trails != null
	_check(ready, "cadena: nivel, jugador y sistema de senderos listos")
	if not ready:
		level.queue_free()
		await get_tree().process_frame
		return

	var ground_y: float = player.global_position.y
	Input.action_press(&"move_right", 1.0)
	for _run: int in 20:
		await get_tree().physics_frame

	# Primer arco, invocado DESDE EL SUELO. El arco nace 23 px por encima de los
	# pies: invocarlo en el aire lo deja por encima de la cabeza y no hay forma de
	# subirse. Se invoca pisando y se salta encima, que es la maniobra del juego.
	var first: bool = trails.create_trail(
			player.global_position + Vector2(0.0, 10.0), 1)
	await get_tree().physics_frame
	Input.action_press(&"jump")
	await get_tree().physics_frame
	Input.action_release(&"jump")

	# Esperar a estar apoyado en él, por encima del suelo.
	var elapsed: float = 0.0
	var landing_time: float = 0.0
	var landed: bool = false
	var frames: int = 0
	while frames < TIMEOUT_FRAMES:
		await get_tree().physics_frame
		frames += 1
		elapsed += get_physics_process_delta_time()
		if player.is_on_floor() and player.global_position.y < ground_y - 12.0:
			landed = true
			landing_time = elapsed
			break

	# Segundo arco: se salta desde el primero y se invoca otro. El cooldown de
	# `TrailStats` impone un mínimo entre los dos.
	var chained: bool = false
	var release: float = elapsed
	if landed:
		var wait: int = int(ceil(stats.cooldown / get_physics_process_delta_time())) + 1
		for _cool: int in wait:
			await get_tree().physics_frame
			elapsed += get_physics_process_delta_time()
		# El segundo arco se invoca PISANDO el primero, igual que el primero se
		# invocó pisando el suelo.
		chained = trails.create_trail(
				player.global_position + Vector2(0.0, 10.0), 1)
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		Input.action_press(&"jump")
		await get_tree().physics_frame
		Input.action_release(&"jump")
		elapsed += get_physics_process_delta_time()
		# El primer arco deja de importar EN ESTE INSTANTE: el jugador ya no lo pisa.
		release = elapsed
	Input.action_release(&"move_right")

	if not first:
		_report.append("cadena: el primer arco no llegó a crearse")
	elif not landed:
		_report.append("cadena: el jugador no llegó a apoyarse en el primer arco")
	else:
		var needed: float = release + stats.formation_time
		var floor_scale: float = needed / maxf(stats.lifetime, 0.001)
		_report.append(("cadena de 2 arcos: el primero debe vivir %.2f s "
				+ "(apoyo a los %.2f s + cooldown %.2f s); escala mínima %.2f%s") % [
					needed, landing_time, stats.cooldown, floor_scale,
					"" if chained else "  [el segundo arco NO se creó]"])

	_check(first, "cadena: el primer arco se crea")
	level.queue_free()
	await get_tree().process_frame
	manager.set("pending_level_config", null)


func _teardown() -> void:
	var manager: Node = get_node_or_null("/root/GameManager")
	if manager != null:
		manager.set("pending_level_config", _saved_config)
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
