extends Node
## Sonda automática de H4 y H5: enemigos, checkpoints, marea, recogidas, meta y
## puntuación, sobre el nivel 1 real.
##
## Ejecutar:
##   godot --headless --path . tests/level_probe.tscn
##
## Es una sonda aparte de gamefeel_probe (que cubre H1-H3) porque carga otra
## escena y porque tener dos suites cortas y legibles es mejor que una larga en la
## que nadie sabe qué falló.

# --- Coordenadas del nivel 1, derivadas del mapa de level_01.tres ---
const SPAWN: Vector2 = Vector2(112.0, 512.0)
const GROUND_Y: float = 512.0
const FRAGMENT_1: Vector2 = Vector2(240.0, 496.0)
const CRYSTAL_1: Vector2 = Vector2(2288.0, 496.0)
const CHECKPOINT_1: Vector2 = Vector2(1456.0, 512.0)
const SLUG_GROUND: Vector2 = Vector2(1232.0, 512.0)
const SLUG_TRENCH: Vector2 = Vector2(1616.0, 544.0)
const TRENCH_ABOVE: Vector2 = Vector2(1584.0, 512.0)
const SHROOM: Vector2 = Vector2(2096.0, 512.0)
const PIT_EDGE: Vector2 = Vector2(944.0, 512.0)
const GOAL: Vector2 = Vector2(2672.0, 128.0)
## Punto de suelo despejado, lejos de enemigos, para pruebas neutras.
const SAFE_SPOT: Vector2 = Vector2(400.0, 512.0)

var _level: Node2D
var _player: Player
var _trails: TrailSystem
var _tide: RisingTide
var _config: LevelConfig

var _failures: int = 0
var _checks: int = 0
var _deaths: int = 0
var _crystals_seen: Array[int] = []

func _ready() -> void:
	_start_watchdog()
	EventBus.player_died.connect(func(_c: StringName) -> void: _deaths += 1)
	EventBus.crystal_collected.connect(func(index: int, _p: Vector2) -> void:
		_crystals_seen.append(index))

	_level = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Node2D
	add_child(_level)
	await _wait(20)

	_player = _level.call(&"get_player") as Player
	_trails = _level.call(&"get_trail_system") as TrailSystem
	_tide = _level.call(&"get_tide") as RisingTide
	_config = _level.call(&"get_config") as LevelConfig
	if _player == null or _trails == null or _config == null:
		_fail("el nivel no expone jugador, senderos o configuración")
		await _finish()
		return

	_test_level_structure()
	await _test_spawn()
	await _test_fragment()
	await _test_crystal()
	await _test_checkpoint()
	await _test_slug_patrol()
	await _test_slug_falls_off_ledge()
	await _test_trail_formation_kills()
	await _test_collapse_kills_enemy()
	await _test_bat_ignores_floor()
	await _test_shroom_telegraph_and_explosion()
	await _test_enemies_revive_after_death()
	await _test_tide()
	await _test_goal_completes_level()

	await _finish()

# ---------------------------------------------------------------------------
# Estructura del nivel
# ---------------------------------------------------------------------------

func _test_level_structure() -> void:
	var tiles: Vector2i = _config.get_size_in_tiles()
	_check("el mapa tiene tamaño (%dx%d)" % [tiles.x, tiles.y], tiles.x > 40 and tiles.y > 10)
	_check("todas las filas del mapa miden lo mismo", _rows_are_uniform())

	_check("hay 2 checkpoints",
			_count_matching(func(n: Node) -> bool: return n is Checkpoint) == 2)
	_check("hay 1 meta",
			_count_matching(func(n: Node) -> bool: return n is LevelGoal) == 1)
	_check("hay 2 babosas", _count_matching(_is_slug) == 2)
	_check("hay 1 murciélago", _count_matching(_is_bat) == 1)
	_check("hay 1 hongo explosivo", _count_matching(_is_shroom) == 1)

	var crystals: int = 0
	var fragments: int = 0
	for pickup: Pickup in (_level.call(&"get_pickups") as Array[Pickup]):
		if pickup.kind == Pickup.Kind.CRYSTAL:
			crystals += 1
		else:
			fragments += 1
	_check("hay 7 cristales de color (%d)" % crystals, crystals == 7)
	_check("hay fragmentos repartidos (%d)" % fragments, fragments >= 6)
	_check("los 7 cristales tienen los 7 índices cromáticos", _crystal_indices_are_unique())
	# Guarda contra un bug real: si el color se asigna después de añadir el nodo
	# al árbol, Pickup._ready() ya ha fijado el frame y los siete cristales salen
	# del mismo color, dejando el secreto de §6.10 imposible de resolver.
	_check("cada cristal muestra el frame de su propio color", _crystal_frames_match())

func _rows_are_uniform() -> bool:
	var rows: PackedStringArray = _config.get_rows()
	if rows.is_empty():
		return false
	var width: int = rows[0].length()
	for row: String in rows:
		if row.length() != width:
			return false
	return true

func _crystal_indices_are_unique() -> bool:
	var seen: Dictionary[int, bool] = {}
	for pickup: Pickup in (_level.call(&"get_pickups") as Array[Pickup]):
		if pickup.kind != Pickup.Kind.CRYSTAL:
			continue
		if seen.has(pickup.color_index):
			return false
		seen[pickup.color_index] = true
	return seen.size() == 7

func _crystal_frames_match() -> bool:
	for pickup: Pickup in (_level.call(&"get_pickups") as Array[Pickup]):
		if pickup.kind != Pickup.Kind.CRYSTAL:
			continue
		var sprite: Sprite2D = pickup.get_node_or_null("Sprite") as Sprite2D
		if sprite == null or sprite.frame != pickup.color_index:
			return false
	return true

func _test_spawn() -> void:
	await _wait(10)
	_near("el jugador aparece en la x del mapa", _player.global_position.x, SPAWN.x, 2.0)
	_near("el jugador aparece en la y del mapa", _player.global_position.y, SPAWN.y, 2.0)
	_check("el jugador aparece apoyado en el suelo", _player.is_on_floor())
	_check("empieza con 3 vidas", GameManager.lives == 3)
	_check("empieza con 0 fragmentos", GameManager.level_fragments == 0)

# ---------------------------------------------------------------------------
# Recogidas y checkpoints
# ---------------------------------------------------------------------------

func _test_fragment() -> void:
	var fragments_before: int = GameManager.level_fragments
	var score_before: int = GameManager.level_score
	await _teleport(Vector2(FRAGMENT_1.x, GROUND_Y))
	await _wait(14)
	_check("recoger un fragmento suma fragmentos",
			GameManager.level_fragments > fragments_before)
	_check("recoger un fragmento suma puntos", GameManager.level_score > score_before)

func _test_crystal() -> void:
	var score_before: int = GameManager.level_score
	_crystals_seen.clear()
	await _teleport(Vector2(CRYSTAL_1.x, GROUND_Y))
	await _wait(14)
	_check("recoger un cristal suma puntos", GameManager.level_score > score_before)
	# El índice cromático es lo que hará posible el secreto de §6.10 en H6.
	_check("el cristal informa de su índice cromático (%s)" % str(_crystals_seen),
			_crystals_seen.size() == 1 and _crystals_seen[0] == 0)

func _test_checkpoint() -> void:
	await _teleport(Vector2(CHECKPOINT_1.x, GROUND_Y))
	await _wait(14)
	_near("el checkpoint pasa a ser el punto de reaparición",
			GameManager.checkpoint_position.x, CHECKPOINT_1.x, 6.0)

# ---------------------------------------------------------------------------
# Enemigos
# ---------------------------------------------------------------------------

func _test_slug_patrol() -> void:
	var slug: Enemy = _find_enemy(_is_slug, SLUG_GROUND)
	if slug == null:
		_fail("no se encontró la babosa del suelo")
		return
	await _teleport(SAFE_SPOT)   # lejos, para no interferir

	var start_x: float = slug.global_position.x
	await _wait(40)
	_check("la babosa patrulla (se ha movido %.1f px)" % absf(slug.global_position.x - start_x),
			absf(slug.global_position.x - start_x) > 8.0)
	_check("la babosa sigue en el suelo mientras patrulla", slug.is_on_floor())

## §6.7: la babosa se despeña por los bordes a propósito. Es lo que la hace
## predecible, y lo predecible es lo que el jugador puede aprovechar.
func _test_slug_falls_off_ledge() -> void:
	var slug: Enemy = _find_enemy(_is_slug, SLUG_GROUND)
	if slug == null:
		return
	slug.global_position = PIT_EDGE
	slug.facing = 1
	slug.velocity = Vector2.ZERO
	await _wait(10)
	_check("la babosa está en el suelo antes del borde", slug.is_on_floor())

	var airborne: bool = false
	for _i: int in 90:
		await get_tree().physics_frame
		if not slug.is_on_floor():
			airborne = true
			break
	_check("la babosa camina fuera del borde y cae", airborne)
	slug.revive()
	await _wait(6)

## §6.2: el sendero daña lo que toca MIENTRAS se forma.
func _test_trail_formation_kills() -> void:
	var slug: Enemy = _find_enemy(_is_slug, SLUG_GROUND)
	if slug == null:
		return
	slug.revive()
	_trails.clear_all()
	await _teleport(SAFE_SPOT)
	await _wait(6)
	_check("la babosa está viva antes de la prueba", not slug.dead)

	# El arco arranca UN segmento antes de la babosa (8 px, el lado del segmento).
	#
	# Importa el detalle: el arco sube rápido, así que solo sus dos segmentos de
	# los extremos quedan a la altura de un enemigo que esté en el suelo. La
	# primera versión de esta prueba lo creaba 24 px antes y el arco le pasaba por
	# encima sin tocarla; parecía un bug del juego y era geometría mal elegida.
	var origin: Vector2 = Vector2(slug.global_position.x - float(_trails.stats.segment_size),
			GROUND_Y)
	_trails.create_trail(origin, 1)
	await _wait_seconds(_trails.stats.formation_time + 0.2)
	_check("el sendero mata al enemigo que toca al formarse", slug.dead)

	# Y deja el charco eléctrico de §6.7.
	if slug is ElectricSlug:
		var puddle: Node2D = slug.get_node_or_null("Puddle") as Node2D
		_check("la babosa deja un charco eléctrico al morir",
				puddle != null and puddle.visible)
		await _wait_seconds(slug.stats.puddle_time + 0.3)
		_check("el charco desaparece tras su tiempo",
				puddle != null and not puddle.visible)

func _test_collapse_kills_enemy() -> void:
	var slug: Enemy = _find_enemy(_is_slug, SLUG_TRENCH)
	if slug == null:
		_fail("no se encontró la babosa de la zanja")
		return
	slug.revive()
	_trails.clear_all()
	await _teleport(SAFE_SPOT)
	await _wait(6)

	# La zanja está un tile más abajo, así que el arco pasa por encima sin tocarla.
	_trails.create_trail(TRENCH_ABOVE, 1)
	await _wait_seconds(_trails.stats.formation_time + 0.1)
	_check("el arco NO mata a la babosa de la zanja al formarse", not slug.dead)

	var trails: Array[Trail] = _trails.get_trails()
	if trails.is_empty():
		_fail("colapso: no se creó el sendero sobre la zanja")
		return
	_trails.collapse_under(trails[0].segments[0])
	await _wait_seconds(0.6)
	_check("derrumbar el sendero mata al enemigo de debajo", slug.dead)
	_check("la muerte por colapso cuenta como eslabón de cadena",
			_trails.get_chain_links() >= 1)
	await _reset_trails()

func _test_bat_ignores_floor() -> void:
	var bat: Enemy = _find_enemy(_is_bat, Vector2.ZERO)
	if bat == null:
		_fail("no se encontró el murciélago")
		return
	await _teleport(SAFE_SPOT)

	var base_y: float = bat.get_spawn_position().y
	var min_y: float = bat.global_position.y
	var max_y: float = bat.global_position.y
	var min_x: float = bat.global_position.x
	var max_x: float = bat.global_position.x
	for _i: int in 120:
		await get_tree().physics_frame
		min_y = minf(min_y, bat.global_position.y)
		max_y = maxf(max_y, bat.global_position.y)
		min_x = minf(min_x, bat.global_position.x)
		max_x = maxf(max_x, bat.global_position.x)

	_check("el murciélago no cae: se mantiene a su altura (±%.1f px)"
			% maxf(absf(max_y - base_y), absf(min_y - base_y)),
			absf(max_y - base_y) < bat.stats.fly_amplitude + 4.0)
	_check("el murciélago oscila en vertical (%.1f px)" % (max_y - min_y),
			max_y - min_y > 8.0)
	_check("el murciélago avanza en horizontal (%.1f px)" % (max_x - min_x),
			max_x - min_x > 20.0)

## §6.7 y §6.9: toda amenaza se telegrafía y ninguna muerte debe sentirse injusta.
func _test_shroom_telegraph_and_explosion() -> void:
	var shroom: Enemy = _find_enemy(_is_shroom, Vector2.ZERO)
	if shroom == null:
		_fail("no se encontró el hongo explosivo")
		return
	shroom.revive()
	var machine: StateMachine = shroom.get_node("StateMachine") as StateMachine
	await _teleport(SAFE_SPOT)
	await _wait(10)
	_check("el hongo espera quieto mientras no hay nadie cerca",
			machine.current_name == &"Watch")

	# Acercarse lo justo para entrar en su radio de detección.
	var approach: Vector2 = Vector2(shroom.global_position.x - shroom.stats.detect_radius + 8.0,
			GROUND_Y)
	_player.global_position = approach
	_player.velocity = Vector2.ZERO

	var telegraphed: bool = false
	for _i: int in 40:
		await get_tree().physics_frame
		if machine.current_name == &"Telegraph":
			telegraphed = true
			break
	_check("el hongo telegrafía antes de explotar", telegraphed)

	var deaths_before: int = _deaths
	var exploded: bool = false
	for _i: int in 120:
		await get_tree().physics_frame
		if shroom.dead:
			exploded = true
			break
	_check("el hongo explota tras la telegrafía", exploded)

	# Hallazgo de esta prueba: el radio de AVISO (46) es mayor que el de DAÑO
	# (34), así que quedarse justo en el borde de la detección avisa pero no mata.
	# Es exactamente lo que §6.9 pide: el jugador muere por su decisión, no por su
	# ignorancia. Yo esperaba una muerte aquí y la que estaba mal era mi
	# expectativa, no el juego.
	_check("el radio de aviso es mayor que el de daño (%.0f > %.0f)" % [
			shroom.stats.detect_radius, shroom.stats.explode_radius],
			shroom.stats.detect_radius > shroom.stats.explode_radius)
	_check("en el borde de la detección el aviso llega pero la explosión no",
			_deaths == deaths_before)

	# Y ahora dentro del radio de daño: ahí sí mata.
	shroom.revive()
	await _wait(6)
	_player.global_position = Vector2(shroom.global_position.x - 16.0, GROUND_Y)
	_player.velocity = Vector2.ZERO

	var killed: bool = false
	for _i: int in 180:
		await get_tree().physics_frame
		if _deaths > deaths_before:
			killed = true
			break
	_check("dentro del radio de daño, la explosión mata al jugador", killed)

	# Esperar el respawn para no arrastrar el estado DEAD a la prueba siguiente.
	await _wait_for_revive()

## Convención de arcade clásico: al reaparecer el jugador, los enemigos vuelven.
## Si no volviesen, morir dejaría el nivel vacío y trivial.
func _test_enemies_revive_after_death() -> void:
	var slug: Enemy = _find_enemy(_is_slug, SLUG_GROUND)
	if slug == null:
		return
	slug.revive()
	await _wait(6)
	slug.kill()
	_check("el enemigo queda muerto al matarlo", slug.dead)

	# Matar al jugador tirándolo al foso.
	_player.global_position = Vector2(1008.0, 544.0)
	_player.velocity = Vector2.ZERO

	var revived: bool = false
	for _i: int in 400:
		await get_tree().physics_frame
		if not slug.dead:
			revived = true
			break
	_check("al reaparecer el jugador los enemigos vuelven a estar vivos", revived)
	# Se comprueba en el instante de revivir: un frame después ya ha empezado a
	# patrullar y la posición dejaría de coincidir.
	_near("y vuelven a su posición inicial", slug.global_position.x,
			slug.get_spawn_position().x, 6.0)
	await _wait_for_revive()

# ---------------------------------------------------------------------------
# Marea ascendente (§6.6)
# ---------------------------------------------------------------------------

func _test_tide() -> void:
	_check("el nivel 1 NO lleva marea (es de exploración horizontal)",
			not _config.has_tide)

	# El componente se prueba aparte: en el nivel 1 está apagado a propósito.
	var size: Vector2 = _level.call(&"get_size_px") as Vector2
	var hurtbox: Area2D = _player.get_node("Hurtbox") as Area2D
	_tide.speed = 6.0

	# --- Letalidad: la marea mata al contacto ---
	#
	# La marea se coloca respecto a la posición REAL del jugador, no respecto a
	# GROUND_Y. Suponer la altura hacía que la prueba dependiese de si el jugador
	# había quedado sobre el suelo o sobre una colina, y bastaba un tile de
	# diferencia para que la marea no llegase dentro del margen de espera.
	await _teleport(SAFE_SPOT)
	_tide.configure(Rect2(Vector2.ZERO, size), _player.global_position.y + 12.0, 0.0)
	_tide.set_active(true)
	_tide.reset()
	var deaths_before: int = _deaths
	var killed: bool = false
	for _i: int in 420:
		await get_tree().physics_frame
		if _deaths > deaths_before:
			killed = true
			break
	_check("la marea mata al contacto", killed)
	_tide.set_active(false)
	await _wait_for_revive()

	# --- Velocidad: se mide con la hurtbox apagada ---
	#
	# Sin apagarla, la marea alcanza al jugador y lo mata, GameManager sale de
	# PLAYING y la marea deja de subir. Eso hizo fallar la primera versión de esta
	# prueba: medía 0,1 px/s porque el jugador había muerto en el primer frame.
	hurtbox.monitoring = false
	_tide.configure(Rect2(Vector2.ZERO, size), 200.0, 100.0)
	_tide.set_active(true)
	_tide.reset()
	await _wait(4)

	var start: float = _tide.get_surface_y()
	await _wait_seconds(1.0)
	var risen: float = start - _tide.get_surface_y()
	_near("la marea sube a 6 px/s", risen, 6.0, 1.0)

	# --- Aceleración del último tercio (+25 %) ---
	_tide.configure(Rect2(Vector2.ZERO, size), 80.0, 60.0)
	_tide.reset()
	var guard: int = 0
	while _tide.get_progress() < 0.72 and guard < 400:
		await get_tree().physics_frame
		guard += 1
	_check("la marea llega al último tercio (progreso %.2f)" % _tide.get_progress(),
			_tide.get_progress() >= 0.6667)

	var late_start: float = _tide.get_surface_y()
	await _wait_seconds(0.6)
	var late_risen: float = late_start - _tide.get_surface_y()
	_near("en el último tercio sube un 25 % más rápido", late_risen, 4.5, 0.9)

	_tide.set_active(false)
	hurtbox.monitoring = true
	await _wait(4)

# ---------------------------------------------------------------------------
# Meta y puntuación
# ---------------------------------------------------------------------------

func _test_goal_completes_level() -> void:
	await _teleport(SAFE_SPOT)
	var score: int = GameManager.level_score
	_check("se ha acumulado puntuación durante la partida (%d)" % score, score > 0)

	# CT05: la salida está CERRADA hasta tener los 7 cristales. Se comprueban las dos
	# mitades de la regla, porque una sola no dice nada: una salida que nunca se abre
	# pasaría igual de bien el test de "no se abre sin cristales".
	var goal: LevelGoal = _level.call(&"get_goal") as LevelGoal
	_check("la salida arranca cerrada sin los cristales",
			goal != null and goal.is_locked())

	await _teleport(GOAL)
	var refused: bool = true
	for _i: int in 30:
		await get_tree().physics_frame
		if GameManager.state == GameManager.GameState.LEVEL_COMPLETE:
			refused = false
			break
	_check("tocar la salida cerrada NO completa el nivel", refused)

	# Se recogen todos los cristales tocándolos de verdad, no marcando la bandera:
	# así se prueba el camino completo pickup -> señal -> nivel -> salida.
	#
	# Sin `as Array[Pickup]`: ese cast sobre el valor de un `call()` lanza en tiempo
	# de ejecución, y una excepción dentro de una corrutina la aborta en silencio, así
	# que _finish() no llegaba a llamar a quit() y el proceso se quedaba colgado para
	# siempre. Es el mismo modo de fallo que el perro guardián de abajo vigila.
	var crystals: Array = _level.call(&"get_crystals")
	for i: int in crystals.size():
		var crystal: Pickup = crystals[i] as Pickup
		if crystal == null or crystal.collected:
			continue
		await _teleport(crystal.global_position)
	await _wait(4)
	_check("recoger los 7 cristales abre la salida",
			goal != null and not goal.is_locked())

	await _teleport(GOAL)
	var completed: bool = false
	for _i: int in 60:
		await get_tree().physics_frame
		if GameManager.state == GameManager.GameState.LEVEL_COMPLETE:
			completed = true
			break
	_check("tocar la meta abierta completa el nivel", completed)

	var records: Dictionary = GameManager.get_level_records(_config.level_id)
	_check("se guarda el récord de tiempo", records.has("time") and float(records["time"]) > 0.0)
	# El récord es el MÁXIMO entre partidas y el save persiste entre ejecuciones,
	# así que la propiedad que hay que comprobar es que nunca empeora, no que
	# coincida con esta partida. Comparar por igualdad fallaba en cuanto otra
	# ejecución había dejado una puntuación mejor.
	_check("el récord de puntuación no empeora (%d >= %d)" % [
			int(records.get("score", 0)), score],
			int(records.get("score", 0)) >= score)
	var completed_levels: Array = SaveSystem.get_data()["progress"]["completed_levels"] as Array
	_check("el nivel queda marcado como completado",
			completed_levels.has(String(_config.level_id)))

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

## Se cuenta e identifica por CLASE, no por nombre de nodo: al instanciar dos
## escenas iguales Godot renombra la segunda a "@ElectricSlug@2", y comparar
## nombres deja de encontrarla sin avisar de nada. Esto costó cuatro falsos
## fallos en la primera pasada de esta sonda.
func _count_matching(predicate: Callable) -> int:
	var total: int = 0
	for child: Node in _level.get_node("Entities").get_children():
		if predicate.call(child):
			total += 1
	return total

func _find_enemy(predicate: Callable, near_position: Vector2) -> Enemy:
	var best: Enemy = null
	var best_distance: float = INF
	for child: Node in _level.get_node("Entities").get_children():
		if not predicate.call(child):
			continue
		var enemy: Enemy = child as Enemy
		var distance: float = enemy.get_spawn_position().distance_to(near_position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best

func _is_slug(node: Node) -> bool:
	return node is ElectricSlug

func _is_bat(node: Node) -> bool:
	return node is MechaBat

func _is_shroom(node: Node) -> bool:
	return node is BoomShroom

func _teleport(position: Vector2) -> void:
	await _wait_for_revive()
	_player.global_position = position
	_player.velocity = Vector2.ZERO
	await _wait(10)

## Espera a que el jugador deje de estar muerto: si no, la prueba siguiente
## fallaría por arrastre en lugar de por un fallo propio.
##
## Y repone las vidas. Esto NO es cosmético: la sonda provoca muertes a propósito
## (explosión, foso, marea), y la tercera dispararía GAME_OVER. El nivel responde
## a GAME_OVER recargando la escena actual, que es esta misma sonda, así que la
## suite entera volvía a empezar en bucle infinito. Costó un timeout de 400 s
## descubrirlo.
func _wait_for_revive() -> void:
	var guard: int = 0
	while guard < 300 and is_inside_tree() \
			and str(_player.get_debug_info()["state"]) == "DEAD":
		await get_tree().physics_frame
		guard += 1
	if GameManager.lives < GameManager.STARTING_LIVES:
		GameManager.lives = GameManager.STARTING_LIVES
		GameManager.lives_changed.emit(GameManager.lives)

func _reset_trails() -> void:
	_trails.clear_all()
	await _wait(3)

func _wait(frames: int) -> void:
	for _i: int in frames:
		# Si la sonda ha salido del árbol (por una recarga de escena) hay que
		# abandonar: seguir esperando sobre un nodo huérfano llena la consola de
		# errores y no termina nunca.
		if not is_inside_tree():
			return
		await get_tree().physics_frame

func _wait_seconds(seconds: float) -> void:
	await _wait(int(ceilf(seconds * 60.0)) + 1)

func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("[ OK ] %s" % label)
	else:
		_failures += 1
		print("[FALLO] %s" % label)

func _near(label: String, value: float, expected: float, tolerance: float) -> void:
	_checks += 1
	if absf(value - expected) <= tolerance:
		print("[ OK ] %s = %.2f (esperado %.2f +-%.2f)" % [label, value, expected, tolerance])
	else:
		_failures += 1
		print("[FALLO] %s = %.2f (esperado %.2f +-%.2f)" % [label, value, expected, tolerance])

func _fail(label: String) -> void:
	_checks += 1
	_failures += 1
	print("[FALLO] %s" % label)

func _finish() -> void:
	print("")
	# Apagar el audio antes de salir: ver tests/probe_teardown.gd.
	await ProbeTeardown.silence_audio(get_tree())
	print("=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	_watchdog_done = true
	if is_inside_tree():
		get_tree().quit(1 if _failures > 0 else 0)

# ---------------------------------------------------------------------------
# Perro guardian
# ---------------------------------------------------------------------------

## Corta la ejecucion si la sonda no termina en WATCHDOG_SECONDS.
##
## Motivo concreto, y ya ha pasado dos veces: una excepcion dentro de una corrutina
## la aborta EN SILENCIO. No lanza, no imprime nada util y, sobre todo, nunca llega
## al quit() final, asi que el proceso se queda vivo indefinidamente. En un script de
## CI eso no es un fallo, es un cuelgue: no da diagnostico y bloquea todo lo demas.
##
## Con esto, ese caso pasa a ser un fallo normal con mensaje y exit code 1.
const WATCHDOG_SECONDS: float = 180.0

var _watchdog_done: bool = false

func _start_watchdog() -> void:
	var timer: Timer = Timer.new()
	timer.wait_time = WATCHDOG_SECONDS
	timer.one_shot = true
	timer.autostart = true
	# Sigue contando aunque el arbol se pause o el time_scale baje: si no, un
	# time_scale mal restaurado dejaria al propio guardian dormido.
	timer.ignore_time_scale = true
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(_on_watchdog)
	add_child(timer)

func _on_watchdog() -> void:
	if _watchdog_done:
		return
	print("")
	print("[FALLO] la sonda no termino en %d s: una corrutina se ha abortado en silencio"
			% int(WATCHDOG_SECONDS))
	print("=== ABORTADA por el perro guardian ===")
	if is_inside_tree():
		get_tree().quit(1)
