extends Node
## Sonda automatica del H1: mide el controlador en lugar de suponer que funciona.
##
## Ejecutar:
##   godot --headless --path . tests/gamefeel_probe.tscn
##
## Devuelve exit code 0 si todo pasa, 1 si algo falla, para poder encadenarlo en
## un script de build. No sustituye al playtesting con las manos: comprueba que
## los numeros son los que dice PlayerStats, no que el juego sea divertido.

const SPAWN: Vector2 = Vector2(144.0, 544.0)  # tile (4,16), pies en y=544
## Borde del foso. Ojo: la escalera del gym llega hasta el foso, asi que el
## borde NO esta a la altura del suelo (y=272) sino en lo alto del ultimo
## peldano, tiles (18-19, y=14) -> superficie en y=224. Poner aqui 272 mete al
## jugador DENTRO del peldano y el motor lo expulsa lateralmente.
const PIT_EDGE: Vector2 = Vector2(620.0, 448.0)
## Muy alto y en columna libre: garantiza que sigue en el aire cuando se
## comprueba que NO puede saltar sin coyote, aunque la corrutina llegue tarde.
const HIGH_AIR: Vector2 = Vector2(144.0, 80.0)
const UNDER_ONEWAY: Vector2 = Vector2(1360.0, 544.0)
const ONEWAY_TOP_Y: float = 480.0             # tile y=15 -> borde superior

## Suelo despejado y lejos de los muñecos: sirve de banco de pruebas neutro
## para los senderos.
const TRAIL_TEST_ORIGIN: Vector2 = Vector2(800.0, 544.0)
## Justo a la izquierda del muro de 3 tiles (x 36-37 -> mundo 576-608).
const WALL_TEST_ORIGIN: Vector2 = Vector2(1136.0, 544.0)
## Suelo del pozo, a la izquierda de la fila de muñecos de la zanja.
const DUMMY_TEST_ORIGIN: Vector2 = Vector2(1880.0, 544.0)

var _gym: Node2D
var _player: Player
var _stats: PlayerStats
var _trail_system: TrailSystem
var _touch: TouchControls
var _failures: int = 0
var _checks: int = 0
var _deaths: int = 0

func _ready() -> void:
	_start_watchdog()
	EventBus.player_died.connect(_on_died)

	_gym = (load("res://scenes/levels/gym.tscn") as PackedScene).instantiate() as Node2D
	add_child(_gym)

	await _wait_physics(20)
	_player = _gym.call(&"get_player") as Player
	if _player == null:
		_fail("el gym no ha instanciado al jugador")
		await _finish()
		return
	_stats = _player.stats

	await _test_spawn()
	await _test_run_speed()
	await _test_jump_height()
	await _test_jump_cut()
	await _test_coyote_time()
	await _test_no_air_jump()
	await _test_jump_buffer()
	await _test_one_way_platform()
	await _test_pit_kills()

	# --- H2: senderos ---
	_trail_system = _gym.call(&"get_trail_system") as TrailSystem
	if _trail_system == null:
		_fail("el gym no tiene TrailSystem")
	else:
		await _test_trail_creation()
		await _test_trail_arc_climbs()
		await _test_trail_cooldown()
		await _test_trail_max_simultaneous()
		await _test_trail_lifetime()
		await _test_trail_wall_bounce()
		await _test_player_stands_on_trail()
		await _test_collapse_cascade()
		await _test_chain_and_multiplier()

	# --- H3: controles táctiles ---
	_touch = _gym.call(&"get_touch_controls") as TouchControls
	if _touch == null:
		_fail("el gym no tiene TouchControls")
	else:
		await _test_touch_activation()
		await _test_touch_joystick()
		await _test_touch_deadzone()
		await _test_touch_jump_button()
		await _test_touch_handedness()
		await _test_touch_collapse_button()
		await _test_touch_release_on_modal()
		await _test_touch_release_on_focus_loss()

	_test_localization()
	_test_save_system()

	await _finish()

# ---------------------------------------------------------------------------
# Pruebas
# ---------------------------------------------------------------------------

func _test_spawn() -> void:
	_check("aparece sobre el suelo", _player.is_on_floor())
	_near("posicion de spawn x", _player.global_position.x, SPAWN.x, 1.0)
	_near("posicion de spawn y", _player.global_position.y, SPAWN.y, 1.0)

func _test_run_speed() -> void:
	await _teleport(SPAWN)
	Input.action_press(&"move_right", 1.0)
	await _wait_physics(60)
	var speed: float = _player.velocity.x
	Input.action_release(&"move_right")
	_near("velocidad punta al correr", speed, _stats.move_speed, 2.0)

	# Friccion: al soltar debe pararse en poco tiempo, no derrapar.
	await _wait_physics(20)
	_check("se detiene al soltar el eje", absf(_player.velocity.x) < 1.0)

func _test_jump_height() -> void:
	await _teleport(SPAWN)
	var start_y: float = _player.global_position.y
	Input.action_press(&"jump")
	await _wait_physics(2)
	# Se mantiene pulsado todo el salto: altura completa.
	var lowest: float = start_y
	for i: int in 90:
		await get_tree().physics_frame
		lowest = minf(lowest, _player.global_position.y)
		if _player.is_on_floor() and i > 10:
			break
	Input.action_release(&"jump")
	var height: float = start_y - lowest
	# Altura EFECTIVA, no `jump_height` nominal: el apex hang anade unos 7 px sobre
	# los 65 de diseno. Eran 88 con los valores anteriores (salto 80).
	_near("altura de salto efectiva", height, 72.0, 6.0)
	# Las dos invariantes que de verdad sujetan el diseno de niveles, y que no
	# dependen de acertar el numero de arriba: se sube un desnivel de 2 celdas y NO
	# se sube un muro de 3 (§6.1). El margen sobre las 2 celdas bajo de 24 a 8 px al
	# adoptar los valores nuevos, asi que esta comprobacion pasa a ser la critica: si
	# alguien vuelve a tocar la fisica, esto es lo que avisa de que el mundo 1 deja de
	# ser jugable.
	_check("supera un desnivel de 2 tiles (64 px)", height > 64.0)
	_check("no alcanza un muro de 3 tiles (96 px) sin senderos", height < 96.0)
	_check("vuelve a tocar suelo tras el salto", _player.is_on_floor())

func _test_jump_cut() -> void:
	await _teleport(SPAWN)
	var start_y: float = _player.global_position.y
	Input.action_press(&"jump")
	await _wait_physics(3)
	Input.action_release(&"jump")   # soltar pronto: salto corto
	var lowest: float = start_y
	for i: int in 90:
		await get_tree().physics_frame
		lowest = minf(lowest, _player.global_position.y)
		if _player.is_on_floor() and i > 10:
			break
	var height: float = start_y - lowest
	_check("el salto corto es mas bajo que el completo (%.1f px)" % height,
			height < _stats.jump_height * 0.8)

## Nota de implementacion, aprendida a base de fallar:
## la pulsacion se inyecta desde esta corrutina (que se reanuda con la senal
## physics_frame, justo ANTES de que los nodos procesen su fisica) y NO desde un
## _physics_process. Un Input.action_press hecho dentro de _physics_process no lo
## ve como "just pressed" un nodo que se procese despues en el mismo frame, asi
## que el salto nunca se disparaba y parecia un bug del coyote time.
func _test_coyote_time() -> void:
	await _teleport(PIT_EDGE)
	Input.action_press(&"move_right", 1.0)

	# Caminar hasta salir del borde del ultimo peldano.
	var left_floor: bool = false
	for _i: int in 90:
		await get_tree().physics_frame
		if not _player.is_on_floor():
			left_floor = true
			break
	Input.action_release(&"move_right")
	if not left_floor:
		_fail("coyote time: el jugador no llego a salir del borde")
		await _teleport(SPAWN)
		return

	# Pulsar en el primer frame en el aire: dentro de la ventana de 90 ms.
	var coyote_left: float = float(_player.get_debug_info()["coyote"])
	Input.action_press(&"jump")
	# Se muestrea durante 5 frames (83 ms, la ventana del coyote) en lugar de
	# leer un unico frame: la pulsacion inyectada puede procesarse un frame
	# despues de inyectarse, y leer demasiado pronto daba un falso negativo.
	var jumped: bool = false
	for _i: int in 5:
		await get_tree().physics_frame
		if _player.velocity.y < -100.0:
			jumped = true
			break
	Input.action_release(&"jump")
	_check("coyote time permite saltar tras salir del borde (quedaban %.3f s)"
			% coyote_left, jumped)

	# Volver al spawn de inmediato: si se deja caer, muere en el foso y el
	# estado DEAD arrastraria el fallo a las pruebas siguientes.
	await _teleport(SPAWN)

## Negativo imprescindible: si el coyote no caducase, el jugador tendria salto
## infinito en el aire y el juego entero se rompe. Aqui la latencia de la
## corrutina da igual: 30 frames son 500 ms, muy por encima de los 90 ms.
func _test_no_air_jump() -> void:
	await _teleport(HIGH_AIR)
	if _player.is_on_floor():
		_fail("salto aereo: el jugador ya habia aterrizado, prueba no valida")
		return
	var vy_before: float = _player.velocity.y
	Input.action_press(&"jump")
	await _wait_physics(2)
	Input.action_release(&"jump")
	_check("sin coyote vigente NO se puede saltar en el aire",
			_player.velocity.y >= vy_before)
	await _teleport(SPAWN)

func _test_jump_buffer() -> void:
	await _teleport(Vector2(SPAWN.x, SPAWN.y - 120.0))   # cayendo
	await _wait_physics(2)
	_check("esta en el aire antes de probar el buffer", not _player.is_on_floor())
	# Pulsar salto ANTES de tocar suelo: el buffer debe recordarlo.
	Input.action_press(&"jump")
	await _wait_physics(1)
	Input.action_release(&"jump")
	var jumped: bool = false
	for _i: int in 30:
		await get_tree().physics_frame
		if _player.velocity.y < -100.0:
			jumped = true
			break
	_check("jump buffering dispara el salto al aterrizar", jumped)
	await _wait_physics(40)

func _test_one_way_platform() -> void:
	await _teleport(UNDER_ONEWAY)
	# Se mantiene pulsado el salto durante todo el ascenso. Soltarlo pronto
	# aplica el corte de salto (jump_cut_multiplier) y el jugador solo sube
	# 22 px, que no llegan a la plataforma: eso hacia fallar esta prueba antes.
	Input.action_press(&"jump")
	var landed_on_platform: bool = false
	for _i: int in 90:
		await get_tree().physics_frame
		if _player.is_on_floor() and absf(_player.global_position.y - ONEWAY_TOP_Y) < 2.0:
			landed_on_platform = true
			break
	Input.action_release(&"jump")
	_check("atraviesa la plataforma one-way desde abajo y se apoya encima (y=%.1f)"
			% _player.global_position.y, landed_on_platform)

func _test_pit_kills() -> void:
	var deaths_before: int = _deaths
	var lives_before: int = GameManager.lives
	await _teleport(Vector2(688.0, 600.0))   # centro del foso
	for _i: int in 120:
		await get_tree().physics_frame
		if _deaths > deaths_before:
			break
	_check("caer al foso mata", _deaths > deaths_before)
	_check("la muerte descuenta una vida", GameManager.lives == lives_before - 1)

# ---------------------------------------------------------------------------
# H2: senderos, colapso y cadenas
# ---------------------------------------------------------------------------

func _test_trail_creation() -> void:
	await _reset_trails()
	var stats: TrailStats = _trail_system.stats
	var created: bool = _trail_system.create_trail(TRAIL_TEST_ORIGIN, 1)
	_check("se puede invocar un sendero", created)
	_check("cuenta como 1 sendero activo", _trail_system.get_active_trail_count() == 1)

	var trails: Array[Trail] = _trail_system.get_trails()
	if trails.is_empty():
		_fail("el sendero creado no aparece en la lista de activos")
		return
	_check("tiene %d segmentos (esperados %d)" % [trails[0].segments.size(), stats.segment_count],
			trails[0].segments.size() == stats.segment_count)
	_check("los segmentos salen del pool, no se instancian",
			_trail_system.get_free_segment_count() == stats.segment_pool_size - stats.segment_count)

## El arco tiene que subir por encima de los pies del jugador: si no, encadenar
## senderos en el aire no daría altura y toda la escalada del juego se cae.
func _test_trail_arc_climbs() -> void:
	await _reset_trails()
	_trail_system.create_trail(TRAIL_TEST_ORIGIN, 1)
	var trails: Array[Trail] = _trail_system.get_trails()
	if trails.is_empty():
		_fail("arco: no se creó el sendero")
		return

	var highest: float = TRAIL_TEST_ORIGIN.y
	var rightmost: float = TRAIL_TEST_ORIGIN.x
	for segment: TrailSegment in trails[0].segments:
		highest = minf(highest, segment.global_position.y)
		rightmost = maxf(rightmost, segment.global_position.x)

	var gain: float = TRAIL_TEST_ORIGIN.y - highest
	_check("el vértice del arco sube %.1f px sobre los pies" % gain, gain >= 30.0)
	_check("el arco avanza hacia la dirección pedida (%.0f px)" % (rightmost - TRAIL_TEST_ORIGIN.x),
			rightmost > TRAIL_TEST_ORIGIN.x)
	# Alcanzable de un salto desde el suelo: si el vértice quedase por encima de
	# la altura de salto, el sendero sería inútil sin otro sendero previo.
	_check("el vértice es alcanzable de un salto (%.1f < 88 px)" % (gain + 8.0),
			gain + 8.0 < 88.0)

func _test_trail_cooldown() -> void:
	await _reset_trails()
	var stats: TrailStats = _trail_system.stats
	_trail_system.create_trail(TRAIL_TEST_ORIGIN, 1)
	_check("el cooldown se activa tras invocar", _trail_system.get_cooldown_remaining() > 0.0)
	_check("no se puede invocar dos veces en el mismo frame",
			not _trail_system.create_trail(TRAIL_TEST_ORIGIN + Vector2(80.0, 0.0), 1))

	await _wait_seconds(stats.cooldown + 0.05)
	_check("se puede invocar de nuevo al expirar el cooldown",
			_trail_system.create_trail(TRAIL_TEST_ORIGIN + Vector2(160.0, 0.0), 1))

func _test_trail_max_simultaneous() -> void:
	await _reset_trails()
	var stats: TrailStats = _trail_system.stats
	var limit: int = stats.max_simultaneous

	for i: int in limit + 2:
		_trail_system.create_trail(TRAIL_TEST_ORIGIN + Vector2(float(i) * 112.0, 0.0), 1)
		await _wait_seconds(stats.cooldown + 0.03)

	_check("nunca hay más de %d senderos a la vez (hay %d)" % [
			limit, _trail_system.get_active_trail_count()],
			_trail_system.get_active_trail_count() <= limit)

func _test_trail_lifetime() -> void:
	await _reset_trails()
	var stats: TrailStats = _trail_system.stats
	_trail_system.create_trail(TRAIL_TEST_ORIGIN, 1)
	_check("el sendero está activo justo tras crearlo",
			_trail_system.get_active_trail_count() == 1)

	await _wait_seconds(stats.lifetime * 0.5)
	_check("sigue activo a mitad de su vida", _trail_system.get_active_trail_count() == 1)

	await _wait_seconds(stats.lifetime * 0.5 + 0.25)
	_check("desaparece al agotarse la vida", _trail_system.get_active_trail_count() == 0)
	_check("los segmentos vuelven al pool",
			_trail_system.get_free_segment_count() == stats.segment_pool_size)

## §6.2 y §6.4: ningún segmento dentro de geometría sólida, y el arco rebota
## cambiando de dirección al chocar con una pared.
func _test_trail_wall_bounce() -> void:
	await _reset_trails()
	_trail_system.create_trail(WALL_TEST_ORIGIN, 1)
	var trails: Array[Trail] = _trail_system.get_trails()
	if trails.is_empty():
		_fail("rebote: no se creó el sendero")
		return

	var inside_solid: int = 0
	var leftmost: float = WALL_TEST_ORIGIN.x
	for segment: TrailSegment in trails[0].segments:
		if _trail_system.is_position_blocked(segment.global_position):
			inside_solid += 1
		leftmost = minf(leftmost, segment.global_position.x)

	_check("ningún segmento se genera dentro de la pared (%d dentro)" % inside_solid,
			inside_solid == 0)
	_check("el arco rebota y cambia de dirección al chocar (%.0f px a la izquierda)"
			% (WALL_TEST_ORIGIN.x - leftmost), leftmost < WALL_TEST_ORIGIN.x)

## La prueba de gameplay que de verdad importa: el sendero sostiene al jugador.
func _test_player_stands_on_trail() -> void:
	await _reset_trails()
	await _teleport(TRAIL_TEST_ORIGIN)
	_trail_system.create_trail(TRAIL_TEST_ORIGIN, 1)
	var trails: Array[Trail] = _trail_system.get_trails()
	if trails.is_empty():
		_fail("apoyo: no se creó el sendero")
		return

	# Colocar al jugador justo encima del segmento más alto del arco.
	var apex: TrailSegment = _highest_segment(trails[0])
	_player.global_position = Vector2(apex.global_position.x,
			apex.global_position.y - 8.0)
	_player.velocity = Vector2.ZERO
	await _wait_physics(12)

	_check("el jugador se apoya en el sendero", _player.is_on_floor())
	_check("el jugador detecta que está sobre SU sendero", _player.is_standing_on_trail())

func _test_collapse_cascade() -> void:
	await _reset_trails()
	await _teleport(SPAWN)   # lejos, para que no le caiga encima
	_trail_system.create_trail(TRAIL_TEST_ORIGIN, 1)
	var trails: Array[Trail] = _trail_system.get_trails()
	if trails.is_empty():
		_fail("colapso: no se creó el sendero")
		return
	var trail: Trail = trails[0]
	var stats: TrailStats = _trail_system.stats
	await _wait_seconds(stats.formation_time + 0.05)

	var heights_before: PackedFloat32Array = PackedFloat32Array()
	for segment: TrailSegment in trail.segments:
		heights_before.append(segment.global_position.y)

	_check("se puede derrumbar el sendero", _trail_system.collapse_under(trail.segments[0]))
	_check("deja de ser plataforma al derrumbarse", not trail.is_standable())

	# Tiempo para que la cascada lance todos los segmentos y caigan un poco.
	await _wait_seconds(stats.collapse_segment_delay * float(trail.segments.size()) + 0.05)

	# Un segmento cuenta como caído si bajó, o si ya salió del mundo y volvió al
	# pool: al reciclarse se aparca fuera de la pantalla, y comparar su posición
	# entonces daba un falso negativo.
	var fell: int = 0
	for i: int in trail.segments.size():
		var segment: TrailSegment = trail.segments[i]
		if not segment.visible:
			fell += 1
		elif segment.global_position.y > heights_before[i] + 8.0:
			fell += 1
	_check("los %d segmentos caen verticalmente (%d han caído)" % [
			trail.segments.size(), fell], fell == trail.segments.size())

	await _wait_seconds(1.2)
	_check("los segmentos caídos se reciclan al salir del mundo",
			_trail_system.get_free_segment_count() == stats.segment_pool_size)

## La razón de existir del juego (§6.3): derrumbar mata, y cada muerte encadena.
func _test_chain_and_multiplier() -> void:
	await _reset_trails()
	await _teleport(SPAWN)   # el jugador lejos: los muñecos matan al tocarlos

	var dummies: Array[Node] = _find_dummies()
	_check("el gym tiene muñecos de prueba (%d)" % dummies.size(), dummies.size() >= 4)
	if dummies.is_empty():
		return

	_check("los muñecos empiezan vivos", _count_dead_dummies() == 0)

	_trail_system.create_trail(DUMMY_TEST_ORIGIN, 1)
	var trails: Array[Trail] = _trail_system.get_trails()
	if trails.is_empty():
		_fail("cadena: no se creó el sendero sobre los muñecos")
		return
	var trail: Trail = trails[0]
	var stats: TrailStats = _trail_system.stats

	await _wait_seconds(stats.formation_time + 0.05)
	_check("el arco NO mata a los muñecos al formarse por encima de ellos",
			_count_dead_dummies() == 0)

	_trail_system.collapse_under(trail.segments[0])
	await _wait_seconds(stats.collapse_segment_delay * 8.0 + 0.4)

	var killed: int = _count_dead_dummies()
	var links: int = _trail_system.get_chain_links()
	var multiplier: int = _trail_system.get_chain_multiplier()

	_check("el colapso destruye lo que hay debajo (%d muñecos)" % killed, killed >= 3)
	_check("cada muerte suma un eslabón de cadena (%d eslabones)" % links, links == killed)
	var expected: int = mini(1 << maxi(links - 1, 0), stats.max_multiplier)
	_check("el multiplicador es x%d (esperado x%d)" % [multiplier, expected],
			multiplier == expected)
	_check("la cadena llega al umbral de slow motion (%d >= %d)" % [
			links, stats.slow_motion_links], links >= stats.slow_motion_links)

	# La cadena debe cerrarse sola al agotarse su ventana.
	await _wait_seconds(stats.chain_window + 0.3)
	_check("la cadena se cierra al expirar su ventana",
			_trail_system.get_chain_links() == 0)
	# Y quedar registrada como récord.
	_check("la mejor cadena se guarda en las estadísticas",
			int(SaveSystem.get_data()["stats"]["best_chain"]) >= links)

	await _reset_trails()

# ---------------------------------------------------------------------------
# H3: controles táctiles
# ---------------------------------------------------------------------------
#
# Se inyectan eventos de toque REALES con Input.parse_input_event, no se llaman
# los métodos internos. Así se prueba el camino completo: dedo -> TouchControls
# -> acción del InputMap -> jugador. Si se llamase a los métodos directamente, el
# test pasaría aunque el enrutado de eventos estuviese roto.

func _test_touch_activation() -> void:
	_touch.set_forced(true)
	await _wait_physics(4)
	_check("los controles táctiles se pueden activar", _touch.is_active())
	_check("por defecto la disposición es diestra (movimiento a la izquierda)",
			not Settings.left_handed)
	# El esquema por defecto es el de BOTONES. Se probó dejar los gestos por defecto
	# en CT06 y fue un error: la pantalla se quedaba sin nada visible que pulsar.
	#
	# Los bloques de abajo prueban los botones y fijan el esquema explícitamente en
	# lugar de dar por hecho el valor por defecto: darlo por hecho es lo que rompió
	# cuatro comprobaciones cuando el valor cambió.
	_check("por defecto el esquema es de dos pulgares, con botones visibles",
			Settings.control_scheme == Settings.ControlScheme.TWO_THUMBS)
	_check("y los botones de salto y sendero se ven",
			_touch.get_debug_info()["jump_visible"] and _touch.get_debug_info()["trail_visible"])

## Fija el esquema de dos pulgares para los bloques que prueban los BOTONES.
## Se restaura al terminar la sonda, en _finish.
func _use_two_thumbs() -> void:
	if Settings.control_scheme == Settings.ControlScheme.TWO_THUMBS:
		return
	Settings.control_scheme = Settings.ControlScheme.TWO_THUMBS
	Settings.commit(&"controls")
	await _wait_physics(4)

func _test_touch_joystick() -> void:
	await _reset_trails()
	await _teleport(TRAIL_TEST_ORIGIN)

	var origin: Vector2 = _touch.get_movement_zone_point()
	_touch_press(0, origin)
	await _wait_physics(2)

	# Arrastre completo a la derecha.
	_touch_drag(0, origin + Vector2(30.0, 0.0))
	await _wait_physics(10)

	var strength: float = Input.get_action_strength(&"move_right")
	_check("el joystick táctil pulsa move_right (fuerza %.2f)" % strength, strength > 0.9)
	_check("el jugador se mueve a la derecha con el dedo (%.1f px/s)" % _player.velocity.x,
			_player.velocity.x > 50.0)

	# Y hacia la izquierda desde el mismo origen: es un joystick, no un botón.
	_touch_drag(0, origin - Vector2(30.0, 0.0))
	await _wait_physics(10)
	_check("arrastrando al otro lado pulsa move_left",
			Input.get_action_strength(&"move_left") > 0.9)
	_check("move_right queda liberado", Input.get_action_strength(&"move_right") == 0.0)

	_touch_release(0, origin)
	await _wait_physics(4)
	_check("al levantar el dedo se sueltan los dos ejes",
			Input.get_action_strength(&"move_left") == 0.0
			and Input.get_action_strength(&"move_right") == 0.0)

## §5.1: deadzone del 8%. Sin ella el personaje tiembla con el pulgar apoyado.
func _test_touch_deadzone() -> void:
	var origin: Vector2 = _touch.get_movement_zone_point()
	_touch_press(0, origin)
	await _wait_physics(2)
	# Movimiento minúsculo, dentro de la deadzone.
	_touch_drag(0, origin + Vector2(1.0, 0.0))
	await _wait_physics(4)
	_check("un desplazamiento dentro de la deadzone no mueve al jugador",
			Input.get_action_strength(&"move_right") == 0.0)
	_touch_release(0, origin)
	await _wait_physics(4)

func _test_touch_jump_button() -> void:
	await _use_two_thumbs()
	await _teleport(TRAIL_TEST_ORIGIN)
	var jump_pos: Vector2 = _touch.get_control_position(&"jump")

	_touch_press(1, jump_pos)
	var jumped: bool = false
	for _i: int in 8:
		await get_tree().physics_frame
		if _player.velocity.y < -100.0:
			jumped = true
			break
	_touch_release(1, jump_pos)
	_check("el botón de salto táctil hace saltar al jugador", jumped)
	await _wait_physics(50)

## §5.2: el conmutador intercambia los dos lados completos.
func _test_touch_handedness() -> void:
	var right_handed_zone: Vector2 = _touch.get_movement_zone_point()
	var right_handed_jump: Vector2 = _touch.get_control_position(&"jump")

	Settings.left_handed = true
	Settings.commit(&"controls")
	await _wait_physics(4)

	var left_handed_zone: Vector2 = _touch.get_movement_zone_point()
	var left_handed_jump: Vector2 = _touch.get_control_position(&"jump")

	_check("en zurdo la zona de movimiento cambia de lado",
			(right_handed_zone.x < 160.0) != (left_handed_zone.x < 160.0))
	_check("en zurdo los botones cambian de lado",
			(right_handed_jump.x > 160.0) != (left_handed_jump.x > 160.0))

	# El joystick sigue funcionando en el lado nuevo.
	_touch_press(0, left_handed_zone)
	await _wait_physics(2)
	_touch_drag(0, left_handed_zone + Vector2(30.0, 0.0))
	await _wait_physics(6)
	_check("el joystick funciona en la disposición zurda",
			Input.get_action_strength(&"move_right") > 0.9)
	_touch_release(0, left_handed_zone)
	await _wait_physics(4)

	Settings.left_handed = false
	Settings.commit(&"controls")
	await _wait_physics(4)

## El botón de derrumbar es contextual: solo existe estando sobre tu sendero, y solo
## en el esquema de dos pulgares (en los de gestos se derrumba con swipe abajo).
func _test_touch_collapse_button() -> void:
	await _use_two_thumbs()
	await _reset_trails()
	await _teleport(TRAIL_TEST_ORIGIN)
	await _wait_physics(4)
	_check("sin sendero bajo los pies NO hay botón de derrumbar",
			not _touch.get_debug_info()["collapse_visible"])

	_trail_system.create_trail(TRAIL_TEST_ORIGIN, 1)
	var trails: Array[Trail] = _trail_system.get_trails()
	if trails.is_empty():
		_fail("botón de derrumbar: no se creó el sendero")
		return

	var apex: TrailSegment = _highest_segment(trails[0])
	_player.global_position = Vector2(apex.global_position.x, apex.global_position.y - 8.0)
	_player.velocity = Vector2.ZERO
	await _wait_physics(12)
	_check("de pie sobre el sendero aparece el botón de derrumbar",
			_touch.get_debug_info()["collapse_visible"])

	# Y pulsarlo derrumba de verdad, sin necesitar un eje vertical.
	var collapse_pos: Vector2 = _touch.get_control_position(&"collapse")
	_touch_press(2, collapse_pos)
	await _wait_physics(4)
	_touch_release(2, collapse_pos)
	await _wait_physics(6)
	_check("el botón contextual derrumba el sendero", not trails[0].is_standable())
	await _reset_trails()

## Abrir un modal ocurre mientras el dedo todavía está apoyado: el botón emite
## la petición al PRESIONAR, no al soltar. Ese cambio de estado no puede tragarse
## los releases ni dejar una acción sintética pulsada para siempre.
func _test_touch_release_on_modal() -> void:
	await _use_two_thumbs()
	var options := _gym.call(&"get_options_menu") as OptionsMenu
	if options == null:
		_fail("limpieza táctil al abrir modal: el gym no tiene OptionsMenu")
		return
	if options.visible:
		options.close()
	await _wait_physics(2)

	# Caso multitoque real: un pulgar mueve y el otro abre opciones con el engranaje.
	var origin: Vector2 = _touch.get_movement_zone_point()
	_touch_press(0, origin)
	_touch_drag(0, origin + Vector2(30.0, 0.0))
	await _wait_physics(3)
	_check("el joystick está pulsado antes de abrir el modal",
			Input.get_action_strength(&"move_right") > 0.9)

	var gear_pos: Vector2 = _touch.get_control_position(&"settings")
	_touch_press(1, gear_pos)
	await _wait_physics(3)
	_check("el engranaje abre opciones como modal",
			options.visible and GameManager.modal_open)
	_touch_release(0, origin)
	_touch_release(1, gear_pos)
	await _wait_physics(3)
	_check("abrir el modal libera el joystick aunque el dedo se levante después",
			Input.get_action_strength(&"move_left") == 0.0
			and Input.get_action_strength(&"move_right") == 0.0
			and int(_touch.get_debug_info()["joy_touch"]) == -1)

	# La acción de pausa usa el mismo InputMap y, si queda pressed, nunca vuelve a
	# producir just_pressed. Se abre un modal entre press y release, como hace el
	# PauseMenu real.
	options.close()
	await _wait_physics(2)
	var pause_pos: Vector2 = _touch.get_control_position(&"pause")
	_touch_press(2, pause_pos)
	await _wait_physics(1)
	_check("la pausa táctil queda pulsada mientras el dedo sigue apoyado",
			Input.is_action_pressed(&"pause"))
	options.open()
	await _wait_physics(2)
	_touch_release(2, pause_pos)
	await _wait_physics(3)
	_check("el modal no deja la acción pausa enganchada",
			not Input.is_action_pressed(&"pause"))

	options.close()
	await _wait_physics(2)
	_check("cerrar el modal conserva limpias las acciones táctiles",
			not GameManager.modal_open
			and Input.get_action_strength(&"move_left") == 0.0
			and Input.get_action_strength(&"move_right") == 0.0
			and not Input.is_action_pressed(&"pause"))
	# Limpieza defensiva para que una regresión aquí no contamine el siguiente test.
	_touch.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait_physics(2)

## §13: perder el foco no puede dejar una acción enganchada, o el jugador vuelve
## de una llamada entrante corriendo solo contra una pared.
func _test_touch_release_on_focus_loss() -> void:
	var origin: Vector2 = _touch.get_movement_zone_point()
	_touch_press(0, origin)
	await _wait_physics(2)
	_touch_drag(0, origin + Vector2(30.0, 0.0))
	await _wait_physics(4)
	_check("hay movimiento antes de perder el foco",
			Input.get_action_strength(&"move_right") > 0.9)

	_touch.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _wait_physics(4)
	_check("al perder el foco se sueltan todas las acciones",
			Input.get_action_strength(&"move_right") == 0.0)

	_touch.set_forced(false)
	await _wait_physics(2)

# --- Inyección de toques ---------------------------------------------------

## Los controles exponen unidades lógicas (320x180), mientras Input recibe
## coordenadas físicas del viewport 640x360. Se aplica primero la escala de UI y
## después la transformación final de ventana.
func _to_screen(logical_position: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * (
			logical_position * UiTheme.UI_SCALE)

func _touch_press(index: int, viewport_position: Vector2) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = _to_screen(viewport_position)
	event.pressed = true
	Input.parse_input_event(event)

func _touch_release(index: int, viewport_position: Vector2) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = _to_screen(viewport_position)
	event.pressed = false
	Input.parse_input_event(event)

func _touch_drag(index: int, viewport_position: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = _to_screen(viewport_position)
	Input.parse_input_event(event)

# ---------------------------------------------------------------------------
# Sistemas de soporte
# ---------------------------------------------------------------------------

## Se comprueba el pipeline de localizacion ya en H1, cuando todavia no hay UI:
## es el mismo criterio que con Android, validar la tuberia antes de que haya
## contenido que dependa de ella.
func _test_localization() -> void:
	var previous: String = TranslationServer.get_locale()

	TranslationServer.set_locale("es")
	_check("traduccion ES resuelve (UI_PLAY -> '%s')" % tr(&"UI_PLAY"),
			tr(&"UI_PLAY") == "Jugar")

	TranslationServer.set_locale("en")
	_check("traduccion EN resuelve (UI_PLAY -> '%s')" % tr(&"UI_PLAY"),
			tr(&"UI_PLAY") == "Play")

	# Una clave inexistente debe devolverse tal cual, no romper.
	_check("clave inexistente se devuelve sin traducir",
			tr(&"CLAVE_QUE_NO_EXISTE") == "CLAVE_QUE_NO_EXISTE")

	TranslationServer.set_locale(previous)

## El guardado atomico es zona de resenas de una estrella (§9): se prueba que
## sobrevive un ciclo completo de escritura y lectura. Se restaura el save real
## al terminar para no destruir la partida de desarrollo.
func _test_save_system() -> void:
	var backup: Dictionary = SaveSystem.get_data().duplicate(true)

	var data: Dictionary = SaveSystem.get_data()
	(data["currency"] as Dictionary)["fragments"] = 4242
	(data["records"] as Dictionary)["gym"] = {"time": 12.5, "chain": 8}
	_check("el guardado se escribe sin errores", SaveSystem.save_game())
	_check("el archivo de guardado existe", FileAccess.file_exists(SaveSystem.SAVE_PATH))

	var reloaded: Dictionary = SaveSystem.load_game()
	_check("los fragmentos sobreviven al ciclo guardar/cargar",
			int((reloaded["currency"] as Dictionary)["fragments"]) == 4242)
	_check("los records sobreviven al ciclo guardar/cargar",
			(reloaded["records"] as Dictionary).has("gym"))
	_check("la apariencia existe y trae Timy y Nia desbloqueados",
			(reloaded["appearance"] as Dictionary).has("selected_character")
			and ((reloaded["appearance"] as Dictionary)["unlocked_characters"] as Array).has("timy")
			and ((reloaded["appearance"] as Dictionary)["unlocked_characters"] as Array).has("nia"))
	_check("la version de esquema se escribe",
			int(reloaded["schema_version"]) == SaveSystem.SCHEMA_VERSION)

	# Restaurar el estado previo.
	var current: Dictionary = SaveSystem.get_data()
	current.clear()
	current.merge(backup, true)
	SaveSystem.save_game()

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

## Coloca al jugador listo para la siguiente prueba.
##
## El bucle de espera no es paranoia: si una prueba anterior lo ha matado, el
## jugador queda en estado DEAD y deja de responder al input. Sin esto, un solo
## fallo se propaga y las tres pruebas siguientes fallan por arrastre en lugar
## de por un bug propio, que es exactamente lo que paso en la primera pasada.
func _teleport(position: Vector2) -> void:
	var guard: int = 0
	while _player_state() == "DEAD" and guard < 240:
		await get_tree().physics_frame
		guard += 1
	_player.global_position = position
	_player.velocity = Vector2.ZERO
	await _wait_physics(12)   # dejar que asiente y recupere el estado

func _player_state() -> String:
	return str(_player.get_debug_info()["state"])

func _wait_physics(frames: int) -> void:
	for _i: int in frames:
		await get_tree().physics_frame

## Espera en frames de física (60 por segundo). Si hay slow motion activo el
## tiempo simulado avanza más despacio, así que las pruebas que dependen de esto
## llevan margen de sobra.
func _wait_seconds(seconds: float) -> void:
	await _wait_physics(int(ceilf(seconds * 60.0)) + 1)

## Deja el sistema de senderos limpio y sin cooldown antes de cada prueba.
func _reset_trails() -> void:
	if _trail_system != null:
		_trail_system.clear_all()
	await _wait_physics(3)

func _highest_segment(trail: Trail) -> TrailSegment:
	var best: TrailSegment = trail.segments[0]
	for segment: TrailSegment in trail.segments:
		if segment.global_position.y < best.global_position.y:
			best = segment
	return best

func _find_dummies() -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in _gym.get_children():
		if child is TrainingDummy:
			found.append(child)
	return found

func _count_dead_dummies() -> int:
	var total: int = 0
	for dummy: Node in _find_dummies():
		if (dummy as TrainingDummy).dead:
			total += 1
	return total

func _on_died(_cause: StringName) -> void:
	_deaths += 1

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
	# Se devuelve el esquema por defecto: los bloques de botones lo cambian, y
	# dejarlo tocado contaminaría la siguiente sonda que lea settings.cfg.
	Settings.control_scheme = Settings.ControlScheme.TWO_THUMBS
	Settings.commit(&"controls")
	_watchdog_done = true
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
