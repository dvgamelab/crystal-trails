extends Node
## Sonda automática de H6: los 8 niveles del mundo, potenciadores, secreto
## cromático, salas ocultas y el jefe.
##
## Ejecutar:
##   godot --headless --path . tests/h6_probe.tscn
##
## Va aparte de level_probe (H4/H5) porque necesita cargar varios niveles y la
## arena del jefe, y porque una suite que carga escenas distintas conviene tenerla
## acotada: si se cuelga, se sabe exactamente dónde.

var _failures: int = 0
var _checks: int = 0
var _crystals_seen: Array[int] = []
var _secret_unlocked_for: Array[StringName] = []

var _level: Node2D
var _player: Player
var _trails: TrailSystem
var _powerups: PowerupSystem
var _secret: SecretTracker

func _ready() -> void:
	_start_watchdog()
	EventBus.crystal_collected.connect(func(index: int, _p: Vector2) -> void:
		_crystals_seen.append(index))
	EventBus.secret_unlocked.connect(func(id: StringName) -> void:
		_secret_unlocked_for.append(id))

	_test_sequence()
	_test_all_level_data()

	await _load_level(&"level_01")
	if _player == null:
		_fail("no se pudo cargar el nivel 1")
		await _finish()
		return

	await _test_powerup_trail_longer()
	await _test_powerup_trail_extra()
	await _test_powerup_speed()
	await _test_powerup_shield()
	await _test_secret_wrong_order()
	await _test_secret_chromatic_order()

	await _load_level(&"level_09")
	await _test_boss()

	await _finish()

# ---------------------------------------------------------------------------
# Datos: la secuencia y los 9 mapas
# ---------------------------------------------------------------------------

func _test_sequence() -> void:
	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		_fail("GameManager no ha cargado la secuencia de niveles")
		return
	_check("la secuencia tiene 9 niveles (8 + jefe), hay %d" % sequence.size(),
			sequence.size() == 9)
	_check("el primero es level_01",
			sequence.get_level(0) != null and sequence.get_level(0).level_id == &"level_01")
	_check("el último es la arena del jefe",
			sequence.get_level(8) != null and sequence.get_level(8).is_boss_arena)

	# La cadena de "siguiente" tiene que llegar de punta a punta: si un id no
	# coincide, el jugador se quedaría encerrado en un nivel sin salida.
	var walked: int = 1
	var current: LevelConfig = sequence.get_level(0)
	while current != null:
		var next: LevelConfig = sequence.get_next(current.level_id)
		if next == null:
			break
		walked += 1
		current = next
	_check("se puede avanzar del primero al último sin cortes (%d/9)" % walked, walked == 9)

## Se validan los datos de los 9 niveles sin instanciar nada: es rápido y detecta
## un mapa roto antes de que reviente al cargarlo.
func _test_all_level_data() -> void:
	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		return

	var modifiers_used: Array[String] = []
	for i: int in sequence.size():
		var config: LevelConfig = sequence.get_level(i)
		if config == null:
			_fail("nivel %d nulo en la secuencia" % i)
			continue

		var rows: PackedStringArray = config.get_rows()
		var id: String = String(config.level_id)
		var width: int = 0 if rows.is_empty() else rows[0].length()
		var uniform: bool = true
		var spawns: int = 0
		var goals: int = 0
		var crystals: Dictionary[int, bool] = {}
		var secret_walls: int = 0
		var bonuses: int = 0

		for row: String in rows:
			if row.length() != width:
				uniform = false
			for index: int in row.length():
				match row[index]:
					"P":
						spawns += 1
					"G":
						goals += 1
					"X":
						secret_walls += 1
					"B":
						bonuses += 1
					"1", "2", "3", "4", "5", "6", "7":
						crystals[row[index].to_int()] = true

		_check("%s: filas uniformes y mapa no vacío" % id, uniform and width > 10)
		_check("%s: exactamente 1 aparición y 1 meta" % id, spawns == 1 and goals == 1)

		if config.is_boss_arena:
			var arena_size: Vector2 = Vector2(width, rows.size()) * config.tile_size
			var fit: float = minf(640.0 / arena_size.x, 360.0 / arena_size.y)
			_check("%s: la arena cabe completa con el zoom del jefe (%dx%d tiles)" % [
					id, width, rows.size()], fit >= 0.5)
		else:
			_check("%s: los 7 cristales de color" % id, crystals.size() == 7)
			var collectible_issues: PackedStringArray = config.validate_collectibles()
			_check("%s: todas las gemas están en aire jugable y conectado (%s)" % [
					id, "sin incidencias" if collectible_issues.is_empty()
					else "; ".join(collectible_issues)],
					collectible_issues.is_empty())
			# B son candidatos de recompensa en los datos. En ejecución Level
			# convierte uno en la llave y uno en el único cofre; los marcadores
			# sobrantes pasan a ser fragmentos.
			_check("%s: sala oculta y marcadores para llave/cofre" % id,
					secret_walls >= 2 and bonuses >= 1)

		# §6.9: un modificador nuevo por nivel y NUNCA dos a la vez.
		var active: Array[String] = []
		if not is_zero_approx(config.wind_force):
			active.append("viento")
		if not is_equal_approx(config.friction_multiplier, 1.0):
			active.append("hielo")
		if not is_equal_approx(config.gravity_multiplier, 1.0):
			active.append("gravedad")
		if config.darkness:
			active.append("oscuridad")
		if config.has_tide:
			active.append("marea")
		if not is_equal_approx(config.enemy_speed_multiplier, 1.0):
			active.append("enemigos rapidos")
		_check("%s: como máximo 1 modificador ambiental (%s)" % [id,
				"ninguno" if active.is_empty() else ", ".join(active)],
				active.size() <= 1)
		for name: String in active:
			if not modifiers_used.has(name):
				modifiers_used.append(name)

	_check("el mundo introduce al menos 5 modificadores distintos (%s)"
			% ", ".join(modifiers_used), modifiers_used.size() >= 5)

# ---------------------------------------------------------------------------
# Potenciadores (§6.11)
# ---------------------------------------------------------------------------

func _test_powerup_trail_longer() -> void:
	var base: int = _trails.get_segment_count()
	_powerups.grant(PowerupSystem.Kind.TRAIL_LONGER)
	await _wait(4)
	_check("el potenciador de sendero largo añade segmentos (%d -> %d)" % [
			base, _trails.get_segment_count()],
			_trails.get_segment_count() == base + _powerups.trail_longer_segments)

	# Y el arco creado de verdad tiene esos segmentos: el modificador no sirve de
	# nada si create_trail no lo usa.
	#
	# Se invoca en AIRE LIBRE a propósito. La primera versión lo hacía a ras de
	# suelo y el arco chocaba con la colina del nivel, rebotaba y se truncaba: el
	# test fallaba por el recorte de §6.2, que es justo lo que debe hacer, no por
	# el potenciador.
	_trails.clear_all()
	await _wait(4)
	var open_air: Vector2 = Vector2(300.0, 120.0)
	_trails.create_trail(open_air, 1)
	var trails: Array[Trail] = _trails.get_trails()
	var created: int = 0 if trails.is_empty() else trails[0].segments.size()
	_check("el arco invocado usa los segmentos extra (%d)" % created,
			created == base + _powerups.trail_longer_segments)

	_powerups.clear_all()
	await _wait(4)
	_check("al terminar, el sendero vuelve a su longitud normal",
			_trails.get_segment_count() == base)
	_trails.clear_all()

func _test_powerup_trail_extra() -> void:
	var base: int = _trails.get_max_simultaneous()
	_powerups.grant(PowerupSystem.Kind.TRAIL_EXTRA)
	await _wait(4)
	_check("el potenciador de sendero extra sube el máximo simultáneo (%d -> %d)" % [
			base, _trails.get_max_simultaneous()],
			_trails.get_max_simultaneous() == base + _powerups.trail_extra_simultaneous)
	_powerups.clear_all()
	await _wait(4)
	_check("al terminar, el máximo simultáneo vuelve a su valor",
			_trails.get_max_simultaneous() == base)

func _test_powerup_speed() -> void:
	_powerups.grant(PowerupSystem.Kind.SPEED)
	await _wait(4)
	_check("el potenciador de velocidad multiplica la del jugador",
			is_equal_approx(_player.speed_multiplier, _powerups.speed_factor))
	_powerups.clear_all()
	await _wait(4)
	_check("al terminar, la velocidad vuelve a la normal",
			is_equal_approx(_player.speed_multiplier, 1.0))

## §6.11: escudo de un golpe. Que absorba EXACTAMENTE uno es lo que lo hace un
## potenciador y no una invulnerabilidad.
func _test_powerup_shield() -> void:
	await _teleport(Vector2(400.0, 512.0))
	_powerups.grant(PowerupSystem.Kind.SHIELD)
	await _wait(4)
	_check("el escudo queda activo", _player.shield_active)

	var deaths: int = 0
	var counter: Callable = func(_cause: StringName) -> void: deaths += 1
	EventBus.player_died.connect(counter)

	# Un impacto normal consume el escudo. El vacío sigue siendo letal por diseño:
	# protegerlo permitiría saltarse límites y rompería el sistema de respawn.
	_player.die(&"contact")
	await _wait(4)

	_check("el escudo absorbe el golpe y el jugador NO muere", deaths == 0)
	_check("el escudo se consume al absorberlo", not _player.shield_active)
	EventBus.player_died.disconnect(counter)
	await _wait_for_revive()

# ---------------------------------------------------------------------------
# Secreto del orden cromático (§6.10)
# ---------------------------------------------------------------------------

## Coger uno fuera de orden reinicia la cuenta. Si perdonase el fallo, el secreto
## se resolvería sin querer y dejaría de ser un secreto.
func _test_secret_wrong_order() -> void:
	_secret.setup(&"level_01")
	_check("el contador de secreto empieza a cero", _secret.matched == 0)

	EventBus.crystal_collected.emit(0, Vector2.ZERO)
	EventBus.crystal_collected.emit(1, Vector2.ZERO)
	await _wait(2)
	_check("dos cristales en orden cuentan 2", _secret.matched == 2)

	EventBus.crystal_collected.emit(5, Vector2.ZERO)
	await _wait(2)
	_check("uno fuera de orden reinicia la cuenta", _secret.matched == 0)
	_check("y no desbloquea nada", not _secret.is_unlocked)

func _test_secret_chromatic_order() -> void:
	_secret.setup(&"level_01")
	_secret_unlocked_for.clear()
	var walls_before: int = _count_secret_tiles()
	_check("el nivel tiene muros secretos antes de resolverlo (%d tiles)" % walls_before,
			walls_before > 0)

	for index: int in 7:
		EventBus.crystal_collected.emit(index, Vector2.ZERO)
		await _wait(2)

	_check("los 7 en orden cromático desbloquean el secreto", _secret.is_unlocked)
	_check("y se avisa por el bus de eventos", _secret_unlocked_for.has(&"level_01"))

	await _wait(4)
	var layer: TileMapLayer = _level.call(&"get_secret_tiles") as TileMapLayer
	_check("la capa de muros secretos queda desactivada",
			layer != null and not layer.enabled)
	_check("y deja de verse", layer != null and not layer.visible)

	# Queda registrado en el save: es un logro local y debe sobrevivir.
	var secrets: Dictionary = SaveSystem.get_data()["secrets"] as Dictionary
	var found: Array = secrets.get("level_01", []) as Array
	_check("el secreto queda guardado en la partida", found.has("chromatic"))

# ---------------------------------------------------------------------------
# Jefe (§6.8)
# ---------------------------------------------------------------------------

func _test_boss() -> void:
	var boss: BossTurtle = _level.call(&"get_boss") as BossTurtle
	if boss == null:
		_fail("la arena no tiene jefe")
		return

	_check("el jefe tiene 12 impactos", boss.max_health == 12)
	_check("empieza en la fase 1", boss.phase == 1)
	_check("la arena no hace scroll", _level.get_config().is_boss_arena)

	var goal: LevelGoal = _level.call(&"get_goal") as LevelGoal
	_check("la salida está cerrada mientras el jefe viva", goal != null and not goal.visible)

	# LA regla que queda de §6.8 es que el caparazón esté ABIERTO. Lo que cambió en la
	# v18: formar el arco encima también daña, porque es lo que funciona contra los
	# otros cinco enemigos y lo que cualquiera intenta primero. El colapso sigue siendo
	# el doble de eficaz, así que la técnica se premia sin que ignorarla bloquee.
	boss.vulnerable = true

	# El aviso aparece únicamente antes del primer acierto. Tiene que comprobarse aquí,
	# no después de dañar al jefe: entonces ya ha cumplido su función y debe ocultarse.
	boss.set_hint_visible(true)
	_check("con el caparazón abierto y sin haber acertado, se enseña cómo golpear",
			boss._hint_icon != null and boss._hint_icon.visible)
	boss.set_hint_visible(false)
	_check("y se retira al cerrarse el caparazón",
			boss._hint_icon != null and not boss._hint_icon.visible)

	var health: int = boss.health
	var still_segment: TrailSegment = _spawn_test_segment(false)
	boss.hit_by_trail(still_segment)
	_check("un sendero FORMADO encima sí daña, y quita %d" % BossTurtle.CONTACT_DAMAGE,
			boss.health == health - BossTurtle.CONTACT_DAMAGE)
	_check("y el colapso hace el doble de daño que el contacto",
			BossTurtle.COLLAPSE_DAMAGE == BossTurtle.CONTACT_DAMAGE * 2)
	health = boss.health

	# Y el rechazo tiene que AVISAR UNA VEZ, no en ráfaga.
	#
	# El daño de un sendero está activo durante toda su formación (§6.2) y el segmento
	# sondea solapes en CADA frame de física. Sin límite, un arco de seis segmentos
	# formado sobre el jefe disparaba decenas de rechazos seguidos, cada uno con su
	# sonido de bloqueo, su vibración y su sacudida. El combate parecía roto sin
	# estarlo: el jugador solo veía el juego gritándole que no.
	#
	# Se mide contando cuántos avisos salen de 30 rechazos consecutivos, que es lo que
	# produce un arco real formándose encima.
	var blocks_before: int = boss.blocks_signalled
	for i: int in 30:
		boss.hit_by_trail(still_segment)
	var blocks: int = boss.blocks_signalled - blocks_before
	_check("30 rechazos seguidos avisan una sola vez (avisos: %d)" % blocks, blocks <= 1)

	# Y ni siquiera un segmento en caída si el caparazón está cerrado.
	boss.vulnerable = false
	var falling_closed: TrailSegment = _spawn_test_segment(true)
	boss.hit_by_trail(falling_closed)
	_check("con el caparazón cerrado, tampoco", boss.health == health)

	# Con el caparazón abierto y un segmento cayendo, sí.
	boss.vulnerable = true
	var falling: TrailSegment = _spawn_test_segment(true)
	var killed: bool = boss.hit_by_trail(falling)
	_check("un colapso con el caparazón abierto quita %d"
			% BossTurtle.COLLAPSE_DAMAGE,
			boss.health == health - BossTurtle.COLLAPSE_DAMAGE)
	_check("y un golpe suelto no lo mata", not killed)

	# Y en cuanto aciertas una vez, el aviso sobra: ya sabes cómo se hace. Dejarlo los
	# once golpes restantes seria ruido, igual que una zona de tutorial ya aprendida.
	boss.set_hint_visible(true)
	_check("tras el primer acierto el aviso ya no vuelve a salir",
			boss._hint_icon != null and not boss._hint_icon.visible)
	await _wait(4)
	_check("encajar un golpe cierra el caparazón", not boss.vulnerable)

	# Fases: cada cuatro puntos de daño, independientemente de si proceden de contacto
	# o derrumbe. Un derrumbe cruza antes el umbral porque precisamente vale el doble.
	boss.vulnerable = true
	boss.hit_by_trail(_spawn_test_segment(true))
	await _wait(2)
	_check("al superar cuatro puntos de daño entra en la fase 2 (%d)" % boss.phase,
			boss.phase == 2)
	_check("el patrón cambia de ritmo por fase",
			boss.phase_value(boss.vulnerable_time, 0.0) < boss.vulnerable_time[0])

	for i: int in 2:
		boss.vulnerable = true
		boss.hit_by_trail(_spawn_test_segment(true))
		await _wait(2)
	_check("al superar ocho puntos de daño entra en la fase 3 (%d)" % boss.phase,
			boss.phase == 3)

	# Hasta agotar los doce puntos de vida.
	var guard: int = 0
	while boss.health > 0 and guard < 20:
		boss.vulnerable = true
		boss.hit_by_trail(_spawn_test_segment(true))
		await _wait(2)
		guard += 1
	_check("al agotar su vida queda derrotado", boss.dead)
	_check("llega a la fase 3", boss.phase == 3)

	await _wait(10)
	_check("al derrotarlo se abre la salida", goal != null and goal.visible)

## Segmento suelto para probar el contrato del jefe sin montar un sendero real.
func _spawn_test_segment(falling: bool) -> TrailSegment:
	var scene: PackedScene = load("res://scenes/trails/trail_segment.tscn") as PackedScene
	var segment: TrailSegment = scene.instantiate() as TrailSegment
	add_child(segment)
	segment.falling = falling
	return segment

func _count_secret_tiles() -> int:
	var layer: TileMapLayer = _level.call(&"get_secret_tiles") as TileMapLayer
	if layer == null:
		return 0
	return layer.get_used_cells().size()

# ---------------------------------------------------------------------------
# Carga de niveles
# ---------------------------------------------------------------------------

func _load_level(level_id: StringName) -> void:
	if _level != null and is_instance_valid(_level):
		_level.queue_free()
		await _wait(4)

	var config: LevelConfig = null
	if GameManager.sequence != null:
		var index: int = GameManager.sequence.index_of(level_id)
		config = GameManager.sequence.get_level(index)
	if config == null:
		_fail("no existe el nivel %s en la secuencia" % level_id)
		return

	GameManager.pending_level_config = config
	_level = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Node2D
	add_child(_level)
	await _wait(24)

	_player = _level.call(&"get_player") as Player
	_trails = _level.call(&"get_trail_system") as TrailSystem
	_powerups = _level.call(&"get_powerup_system") as PowerupSystem
	_secret = _level.call(&"get_secret_tracker") as SecretTracker

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _teleport(position: Vector2) -> void:
	await _wait_for_revive()
	_player.global_position = position
	_player.velocity = Vector2.ZERO
	await _wait(10)

## Repone vidas además de esperar: la sonda provoca muertes y sin reponerlas la
## tercera dispararía GAME_OVER, que recarga la escena actual (esta sonda) y
## reinicia la suite en bucle.
func _wait_for_revive() -> void:
	var guard: int = 0
	while guard < 300 and is_inside_tree() and _player != null \
			and str(_player.get_debug_info()["state"]) == "DEAD":
		await get_tree().physics_frame
		guard += 1
	if GameManager.lives < GameManager.STARTING_LIVES:
		GameManager.lives = GameManager.STARTING_LIVES
		GameManager.lives_changed.emit(GameManager.lives)

func _wait(frames: int) -> void:
	for _i: int in frames:
		if not is_inside_tree():
			return
		await get_tree().physics_frame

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
