extends Node
## Sonda de rendimiento (H9, §13): carga, sesión larga y presupuesto de dibujado.
##
## Ejecutar CON VENTANA, no headless:
##   godot --path . "res://tests/perf_probe.tscn"
##
## Es obligatorio que tenga ventana. En headless el renderizador nulo devuelve 0 en
## todos los monitores de dibujado, así que las comprobaciones de draw calls y
## objetos pasarían por 0 < presupuesto sin haber medido nada. Es la misma lección
## que ya costó una tarde con las fugas de memoria (docs/QA.md): con driver nulo se
## persiguen fantasmas y se aprueban ausencias.
##
## Lo que esta sonda SÍ puede decir y lo que NO:
##
##   SÍ  — que un nivel tarda diez veces más que los demás en construirse.
##   SÍ  — que la memoria o los nodos crecen sin parar mientras juegas, que es la
##         fuga que el chequeo de cierre no ve porque al salir se limpia todo.
##   SÍ  — cuántas llamadas de dibujado y cuántos cuerpos de física pide cada nivel,
##         que es lo que de verdad ahoga a un Android de gama baja.
##   NO  — si el juego va a 60 FPS en tu móvil. Un i7 con GPU dedicada no dice
##         absolutamente nada sobre un Adreno de 2019. Esa medición necesita el
##         móvil y sigue marcada como pendiente en docs/QA.md.
##
## Los presupuestos de abajo son de ESCRITORIO y están puestos para cazar
## regresiones relativas, no para certificar el móvil.

# --- Presupuestos ---

## Construir un nivel: instanciar la escena y dejar que su _ready pinte el mapa,
## coloque entidades y monte los pools. §13 pide < 1,5 s entre niveles EN EL MÓVIL;
## en escritorio eso tiene que ser holgado, así que el presupuesto se pone mucho más
## abajo para que una regresión salte aquí y no en tu mano.
const LOAD_BUDGET_MS: float = 400.0
## Y ninguno puede desviarse de la mediana más de esto: un nivel que tarda 5 veces
## lo que sus hermanos tiene algo raro aunque entre en el presupuesto absoluto.
const LOAD_SPREAD_FACTOR: float = 5.0

## Llamadas de dibujado por frame. En gama baja cada draw call cuesta, y este juego
## es 2D de tiles: si se dispara es que algo dejó de agruparse por lotes.
const DRAW_CALL_BUDGET: int = 220
## Cuerpos de física activos. La marea, los enemigos, los senderos y las plataformas
## suman; el pool de senderos son 72 segmentos que solo cuentan cuando están vivos.
const PHYSICS_BODY_BUDGET: int = 260

## Sesión larga. §13 pide 20 minutos en el móvil; aquí se hacen 90 segundos de juego
## real, que es tiempo de sobra para que una fuga de las que importan (una por frame,
## una por sendero, una por partícula) se vea crecer. Una fuga lenta de verdad hay
## que cazarla en el móvil, y sigue marcada como pendiente.
const SOAK_SECONDS: float = 90.0
const SOAK_SAMPLE_SECONDS: float = 3.0
## Cuánto puede crecer la memoria entre el final del calentamiento y el final de la
## sesión. No se exige crecimiento cero: Godot reserva de más y los pools crecen una
## vez. Lo que no puede es crecer sin parar.
const SOAK_MEMORY_GROWTH: float = 1.25
## Nodos huérfanos: nodos fuera del árbol que nadie ha liberado. Aquí el margen SÍ es
## cero de verdad, porque un huérfano es siempre un error de alguien.
const ORPHAN_BUDGET: int = 0

var _failures: int = 0
var _checks: int = 0
var _report: Array[String] = []

## Testigos de que la sesión larga ha ejercitado el juego de verdad. Sin esto, una
## memoria perfectamente plana durante 90 segundos significa exactamente lo mismo si
## el jugador estuvo creando senderos que si se quedó de pie sin hacer nada, y la
## segunda lectura es la que da un aprobado sin haber probado nada.
var _soak_trails: int = 0
var _soak_collapses: int = 0
var _soak_jumps: int = 0
var _soak_landings: int = 0
## Frames en los que el jugador estuvo de pie sobre su propio sendero. Distingue
## "nunca llegó a subirse" de "se subió pero el derrumbe no salió".
var _soak_on_trail_frames: int = 0

## Estado del pulso de las acciones de flanco (saltar e invocar). Ver `_drive`.
var _edge_hold: int = 0
var _edge_gap: int = 0
var _edge_actions: Array[StringName] = []

## Bloques que tienen que llegar al final. Un error de script dentro de una corrutina
## la aborta en silencio y lo que no se ejecuta no falla: la sonda de H8 ya dio un
## verde falso por esto (docs/QA.md).
const SECTIONS: Array[String] = ["entorno", "carga", "presupuesto", "sesion_larga",
	"guardado"]
var _done: Array[String] = []

## Copia en memoria del save real del jugador. El bloque de resistencia rompe el
## guardado a propósito, y bajo ningún concepto puede llevarse por delante una
## partida de verdad: se copia antes de tocar nada y se restaura en `_finish`,
## pase lo que pase por el camino.
var _save_backup: PackedByteArray = PackedByteArray()
var _bak_backup: PackedByteArray = PackedByteArray()
var _had_save: bool = false
var _had_bak: bool = false

func _ready() -> void:
	_snapshot_real_save()
	_test_environment()
	await _test_load_times()
	await _test_frame_budget()
	await _test_soak()
	_test_save_resilience()
	await _finish()

func _section_done(name: String) -> void:
	_done.append(name)

# ---------------------------------------------------------------------------
# Entorno
# ---------------------------------------------------------------------------

## Si esto falla, todo lo demás de la sonda es papel mojado.
func _test_environment() -> void:
	var headless: bool = DisplayServer.get_name() == "headless"
	_check("la sonda corre CON ventana (servidor: %s)" % DisplayServer.get_name(),
			not headless)
	if headless:
		print("      -> en headless los monitores de dibujado devuelven 0 y las")
		print("         comprobaciones de presupuesto aprobarían sin medir nada.")
	_check("hay secuencia de niveles cargada",
			GameManager.sequence != null and GameManager.sequence.size() > 0)
	_section_done("entorno")

# ---------------------------------------------------------------------------
# Tiempo de construcción de cada nivel
# ---------------------------------------------------------------------------

func _test_load_times() -> void:
	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		_fail("sin secuencia no se puede medir la carga")
		return

	var scene: PackedScene = load("res://scenes/levels/level.tscn") as PackedScene
	if scene == null:
		_fail("no se pudo cargar la escena de nivel")
		return

	var times: Array[float] = []
	_report.append("")
	_report.append("  Construcción de nivel (instanciar + _ready), ms:")

	for i: int in sequence.size():
		var config: LevelConfig = sequence.get_level(i)
		if config == null:
			continue

		GameManager.pending_level_config = config
		var start: int = Time.get_ticks_usec()
		var level: Node2D = scene.instantiate() as Node2D
		add_child(level)
		var elapsed: float = float(Time.get_ticks_usec() - start) / 1000.0
		times.append(elapsed)

		_report.append("    %-12s %7.1f ms" % [String(config.level_id), elapsed])

		level.queue_free()
		await _wait(4)

	if times.is_empty():
		_fail("no se midió ningún nivel")
		return

	var slowest: float = times.max()
	_check("el nivel más lento se construye en %.0f ms (presupuesto %.0f)"
			% [slowest, LOAD_BUDGET_MS], slowest <= LOAD_BUDGET_MS)

	# La mediana, no la media: un solo nivel muy lento no debe subir el listón que
	# usamos para juzgarlo a él mismo.
	var sorted: Array[float] = times.duplicate()
	sorted.sort()
	var median: float = sorted[sorted.size() / 2]
	_check("ningún nivel se sale %.0f veces de la mediana (%.0f ms)"
			% [LOAD_SPREAD_FACTOR, median],
			median <= 0.0 or slowest <= median * LOAD_SPREAD_FACTOR)
	_section_done("carga")

# ---------------------------------------------------------------------------
# Presupuesto de dibujado y física
# ---------------------------------------------------------------------------

## Se mide el nivel del jefe y el nivel 1: el del jefe es el más cargado de lógica y
## el 1 es el más largo y el que más entidades coloca. Si alguno de los dos entra en
## presupuesto, los intermedios entran.
func _test_frame_budget() -> void:
	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		return

	var indices: Array[int] = [0, sequence.size() - 1]
	_report.append("")
	_report.append("  Presupuesto por frame:")

	for index: int in indices:
		var config: LevelConfig = sequence.get_level(index)
		if config == null:
			continue

		var level: Node2D = await _open_level(index)
		if level == null:
			continue

		# Unos frames para que la cámara se asiente y el parallax se despliegue: medir
		# el primer frame mide la construcción, no el régimen de crucero.
		await _wait(40)

		var draws: int = 0
		var objects: int = 0
		var bodies: int = 0
		var nodes: int = 0
		# Se toma el PEOR de varios frames, no la media. Lo que tira los FPS en un
		# móvil es el pico, y una media lo esconde.
		for i: int in 30:
			await get_tree().process_frame
			draws = maxi(draws, int(Performance.get_monitor(
					Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			objects = maxi(objects, int(Performance.get_monitor(
					Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
			bodies = maxi(bodies, int(Performance.get_monitor(
					Performance.PHYSICS_2D_ACTIVE_OBJECTS)))
			nodes = maxi(nodes, int(Performance.get_monitor(
					Performance.OBJECT_NODE_COUNT)))

		_report.append("    %-12s  draws %4d   objetos %4d   cuerpos %4d   nodos %5d"
				% [String(config.level_id), draws, objects, bodies, nodes])

		_check("%s: %d llamadas de dibujado (presupuesto %d)"
				% [config.level_id, draws, DRAW_CALL_BUDGET],
				draws <= DRAW_CALL_BUDGET)
		_check("%s: %d cuerpos de física activos (presupuesto %d)"
				% [config.level_id, bodies, PHYSICS_BODY_BUDGET],
				bodies <= PHYSICS_BODY_BUDGET)

		level.queue_free()
		await _wait(6)

	_section_done("presupuesto")

# ---------------------------------------------------------------------------
# Sesión larga
# ---------------------------------------------------------------------------

## La fuga que de verdad hace daño no es la que aparece al salir —esa la caza el
## chequeo de cierre— sino la que crece MIENTRAS juegas y te tira la app a los veinte
## minutos. Para verla hay que jugar y mirar el contador.
##
## El jugador se mueve solo: se inyectan acciones del InputMap, no se llama a métodos
## internos, así que se recorre el mismo camino que un dedo real y se crean senderos,
## partículas, números flotantes y sonidos de verdad.
func _test_soak() -> void:
	var level: Node2D = await _open_level(0)
	if level == null:
		_fail("no se pudo abrir el nivel para la sesión larga")
		return

	var player: Player = level.call(&"get_player") as Player
	_check("la sesión larga tiene jugador", player != null)
	if player == null:
		level.queue_free()
		await _wait(4)
		return

	EventBus.trail_created.connect(_on_soak_trail)
	EventBus.trail_collapsed.connect(_on_soak_collapse)
	EventBus.player_jumped.connect(_on_soak_jump)
	EventBus.player_landed.connect(_on_soak_land)

	# Calentamiento: los pools se llenan, las texturas suben a GPU y Godot reserva su
	# memoria inicial. Medir antes de esto daría un crecimiento enorme que no es fuga.
	# Incluye un salto completo y determinista: el conductor de estrés prioriza el
	# derrumbe cuando hay un sendero bajo los pies y puede pasar toda la sesión
	# alternando invocación/derrumbe sin alcanzar su fase de salto.
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(118)
	var start_position: Vector2 = player.global_position
	var travelled: float = 0.0
	var previous: Vector2 = start_position
	var base_memory: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	var base_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))

	_report.append("")
	_report.append("  Sesión larga (%.0f s), memoria en MB y nodos:" % SOAK_SECONDS)
	_report.append("    %6s  %9s  %7s  %8s" % ["s", "memoria", "nodos", "huérfanos"])
	_report.append("    %6.0f  %9.2f  %7d  %8d"
			% [0.0, base_memory / 1048576.0, base_nodes,
			int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])

	var elapsed: float = 0.0
	var next_sample: float = SOAK_SAMPLE_SECONDS
	var peak_orphans: int = 0
	var peak_memory: float = base_memory
	var peak_nodes: int = base_nodes
	var phase: int = 0

	while elapsed < SOAK_SECONDS:
		if not is_inside_tree() or not is_instance_valid(level):
			break

		_drive(phase, player, level)
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		phase = (phase + 1) % 96

		if is_instance_valid(player) and player.is_standing_on_trail():
			_soak_on_trail_frames += 1

		if is_instance_valid(player):
			# Se descartan los saltos grandes: son las colocaciones sobre el vértice
			# del sendero, no desplazamiento jugado. A 110 px/s como mucho se recorren
			# ~2 px por frame, así que 20 separa lo uno de lo otro con holgura.
			var step: float = previous.distance_to(player.global_position)
			if step < 20.0:
				travelled += step
			previous = player.global_position

		var orphans: int = int(Performance.get_monitor(
				Performance.OBJECT_ORPHAN_NODE_COUNT))
		peak_orphans = maxi(peak_orphans, orphans)
		peak_memory = maxf(peak_memory, Performance.get_monitor(Performance.MEMORY_STATIC))
		peak_nodes = maxi(peak_nodes, int(Performance.get_monitor(
				Performance.OBJECT_NODE_COUNT)))

		if elapsed >= next_sample:
			next_sample += SOAK_SAMPLE_SECONDS
			_report.append("    %6.0f  %9.2f  %7d  %8d" % [
				elapsed,
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				orphans])

	_release_all()

	# ANTES de mirar la memoria: comprobar que la sesión ha ejercitado el juego. Una
	# memoria plana solo significa algo si durante esos 90 segundos pasaron cosas.
	_report.append("")
	_report.append("  Actividad durante la sesión: %d senderos, %d derrumbes, %d saltos,"
			% [_soak_trails, _soak_collapses, _soak_jumps])
	_report.append("  %d aterrizajes, %.0f px recorridos y %d frames de pie sobre sendero."
			% [_soak_landings, travelled, _soak_on_trail_frames])

	_check("la sesión creó senderos de verdad (%d)" % _soak_trails, _soak_trails > 0)
	_check("y los derrumbó (%d)" % _soak_collapses, _soak_collapses > 0)
	_check("y el jugador saltó (%d) y aterrizó (%d)" % [_soak_jumps, _soak_landings],
			_soak_jumps > 0 and _soak_landings > 0)
	# Un umbral generoso: lo que se descarta es el caso de "no se movió del sitio",
	# no una ruta concreta. El jugador va y viene, así que el recorrido acumulado es
	# mucho mayor que el desplazamiento neto, y eso es justo lo que se quiere medir.
	_check("y recorrió %.0f px, no se quedó parado" % travelled, travelled > 500.0)

	var end_memory: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	var end_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))

	_check("la memoria no se dispara en %.0f s (%.2f MB -> %.2f MB, tope x%.2f)"
			% [SOAK_SECONDS, base_memory / 1048576.0, end_memory / 1048576.0,
			SOAK_MEMORY_GROWTH],
			base_memory <= 0.0 or end_memory <= base_memory * SOAK_MEMORY_GROWTH)

	# El conteo de nodos es la señal más limpia de que algo se instancia y no se
	# recicla: los pools deberían mantenerlo plano jugando lo que se juegue.
	_check("los nodos no crecen sin parar (%d -> %d, pico %d)"
			% [base_nodes, end_nodes, peak_nodes],
			end_nodes <= base_nodes + 32)

	_check("cero nodos huérfanos durante toda la sesión (pico %d)" % peak_orphans,
			peak_orphans <= ORPHAN_BUDGET)

	if is_instance_valid(level):
		level.queue_free()
	await _wait(8)
	_section_done("sesion_larga")

func _on_soak_trail(_origin: Vector2, _direction: int, _count: int) -> void:
	_soak_trails += 1

func _on_soak_collapse(_position: Vector2, _count: int) -> void:
	_soak_collapses += 1

func _on_soak_jump(_from_coyote: bool) -> void:
	_soak_jumps += 1

func _on_soak_land(_fall_speed: float) -> void:
	_soak_landings += 1

## Conductor del jugador durante la sesión larga.
##
## La primera versión era un ciclo fijo de fases a ciegas y produjo 112 senderos y
## CERO derrumbes: pulsaba abajo+acción en momentos en los que el jugador no estaba
## encima de ningún sendero, así que el camino más caro del juego —cadenas,
## partículas, números flotantes, sacudida— no se ejercitó ni una vez. La sesión
## daba verde sin haber probado lo que más importa.
##
## Ahora mira el estado: si está de pie sobre su propio sendero, lo derrumba; si no,
## corre, salta e invoca. Es la diferencia entre reproducir pulsaciones y jugar.
##
## Y aun así hacía falta un empujón. Con el conductor consciente del estado seguían
## saliendo 0 derrumbes: corriendo, el jugador pasa por DEBAJO del arco que acaba de
## invocar y casi nunca cae encima. Así que cuando hay un sendero vivo y no está
## subido a ninguno, se le coloca sobre el vértice del arco, igual que hace la sonda
## de H2 para comprobar el apoyo.
##
## Eso es legítimo aquí y conviene tener claro por qué: esta sonda mide el COSTE del
## camino de derrumbe, no si el nivel se puede superar jugando. Lo segundo lo miden
## las otras sondas. Lo que no sería legítimo es dar por probado el derrumbe sin
## haberlo ejecutado ni una vez, que es exactamente lo que pasaba.
## SOBRE EL PULSO DE LAS ACCIONES DE FLANCO, que es donde estaba el fallo de verdad.
##
## Saltar e invocar se leen con `is_action_just_pressed`. Y una acción inyectada con
## `Input.action_release()` seguido de `Input.action_press()` en el MISMO frame NO
## llega nunca como recién pulsada: para el motor no hubo transición. Medido con un
## diagnóstico que comparó los dos patrones sobre el mismo sendero:
##
##   soltar y pulsar cada frame ............ 0 derrumbes
##   pulsar, mantener, soltar, hueco ....... sí derrumba
##
## Por eso el conductor separa dos clases de acción:
##   - Direcciones: se leen con `is_action_pressed`, así que se mantienen pulsadas
##     tal cual, que además es lo que hace un dedo real.
##   - Flanco (saltar, invocar): pulso explícito de 2 frames y hueco de 2 antes del
##     siguiente. Es lo único que el motor reconoce como pulsación nueva.
func _drive(phase: int, player: Player, level: Node2D) -> void:
	if not is_instance_valid(player):
		_release_all()
		return

	# --- Pulso de flanco en curso: mantener o soltar, pero no repulsar ---
	if _edge_hold > 0:
		_edge_hold -= 1
		if _edge_hold == 0:
			for action: StringName in _edge_actions:
				if Input.is_action_pressed(action):
					Input.action_release(action)
			_edge_actions.clear()
			_edge_gap = 2
		return
	if _edge_gap > 0:
		_edge_gap -= 1
		return

	_release_directions()

	# Prioridad absoluta: si hay sendero bajo los pies, se derrumba. Es la acción que
	# hay que estresar y la oportunidad dura pocos frames.
	if player.is_standing_on_trail():
		_press_edge([&"move_down", &"trail"])
		return

	var step: int = phase % 48
	var forward: StringName = &"move_right" if (phase / 48) % 2 == 0 else &"move_left"

	if step < 20:
		# Correr, cambiando de sentido cada ciclo para no salirse del nivel.
		Input.action_press(forward, 1.0)
	elif step < 24:
		# Invocar el sendero desde el suelo: el arco sube por delante.
		_press_edge([&"trail"])
	elif step < 30:
		Input.action_press(forward, 1.0)
		_press_edge([&"jump"])
	elif step == 30:
		_mount_newest_trail(player, level)
	elif step < 44:
		# QUIETO. Sin este hueco, el frame siguiente al montaje ya pulsaba movimiento
		# y el jugador se bajaba del segmento —8 px de ancho— antes de que
		# `_cache_support_segment` registrase el apoyo.
		pass
	else:
		Input.action_press(forward, 1.0)

## Arranca un pulso de flanco: pulsa ahora y lo mantiene 2 frames.
func _press_edge(actions: Array[StringName]) -> void:
	_edge_actions = actions.duplicate()
	for action: StringName in _edge_actions:
		Input.action_press(action)
	_edge_hold = 2

func _release_directions() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		if Input.is_action_pressed(action):
			Input.action_release(action)

# ---------------------------------------------------------------------------
# Resistencia del guardado (§13: "el guardado sobrevive a un cierre forzado")
# ---------------------------------------------------------------------------

## Un cierre forzado en Android no avisa: el sistema mata el proceso y punto. Lo que
## hay que garantizar es que la partida siga ahí al volver a abrir.
##
## No se prueba matando el proceso al azar y cruzando los dedos, porque eso solo
## reproduce el fallo si el hachazo cae dentro de la ventana de escritura, que dura
## microsegundos. Se prueba dejando el disco EXACTAMENTE como lo dejaría cada corte
## posible, que es determinista y cubre los tres casos reales:
##
##   1. Muerto mientras se escribe el temporal -> save.json intacto.
##   2. Muerto entre renombrar save->bak y bak->save -> NO HAY save.json, solo .bak.
##      Este es el peligroso: es la única ventana en la que el archivo bueno no
##      existe, y sin recuperación desde .bak el jugador perdería la partida.
##   3. save.json presente pero truncado.
##
## En los tres, la partida tiene que volver. Y si no vuelve nada, tiene que arrancar
## con valores por defecto en lugar de reventar.
func _test_save_resilience() -> void:
	const MARKER: int = 4321

	# Partida conocida: se guarda dos veces para que exista también el .bak.
	var data: Dictionary = SaveSystem.get_data()
	(data["currency"] as Dictionary)["fragments"] = MARKER
	SaveSystem.save_game()
	SaveSystem.save_game()
	_check("hay save y copia de seguridad tras dos guardados",
			FileAccess.file_exists(SaveSystem.SAVE_PATH)
			and FileAccess.file_exists(SaveSystem.BAK_PATH))

	# --- Caso 2: el corte justo entre los dos renombrados ---
	DirAccess.remove_absolute(SaveSystem.SAVE_PATH)
	var recovered: Dictionary = SaveSystem.load_game()
	_check("sin save.json, la partida se recupera del .bak",
			int((recovered["currency"] as Dictionary)["fragments"]) == MARKER)

	# --- Caso 3: save.json presente pero a medio escribir ---
	SaveSystem.get_data()["currency"]["fragments"] = MARKER
	SaveSystem.save_game()
	SaveSystem.save_game()
	var truncated: FileAccess = FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.WRITE)
	if truncated != null:
		# JSON cortado por la mitad: es lo que deja un corte de corriente en un
		# sistema de archivos que no garantice el renombrado atómico.
		truncated.store_string("{\"schema_version\": 1, \"currency\": {\"fra")
		truncated.close()
	recovered = SaveSystem.load_game()
	_check("con save.json truncado, la partida se recupera del .bak",
			int((recovered["currency"] as Dictionary)["fragments"]) == MARKER)

	# --- Sin nada que recuperar: valores por defecto, y sobre todo sin reventar ---
	DirAccess.remove_absolute(SaveSystem.SAVE_PATH)
	DirAccess.remove_absolute(SaveSystem.BAK_PATH)
	var fresh: Dictionary = SaveSystem.load_game()
	_check("sin ningún archivo, se arranca con valores por defecto",
			fresh.has("progress") and fresh.has("currency")
			and int((fresh["currency"] as Dictionary)["fragments"]) == 0)
	_check("y el esquema por defecto trae la versión correcta",
			int(fresh.get("schema_version", -1)) == SaveSystem.SCHEMA_VERSION)

	# --- Los dos archivos ilegibles: sigue sin poder reventar ---
	for path: String in [SaveSystem.SAVE_PATH, SaveSystem.BAK_PATH]:
		var garbage: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if garbage != null:
			garbage.store_string("no soy json ni lo pretendo")
			garbage.close()
	fresh = SaveSystem.load_game()
	_check("con save y copia ilegibles, tampoco se cae",
			fresh.has("progress") and fresh.has("currency"))

	_section_done("guardado")

## Copia los bytes del save real antes de que el bloque de resistencia lo destroce.
func _snapshot_real_save() -> void:
	_had_save = FileAccess.file_exists(SaveSystem.SAVE_PATH)
	if _had_save:
		_save_backup = FileAccess.get_file_as_bytes(SaveSystem.SAVE_PATH)
	_had_bak = FileAccess.file_exists(SaveSystem.BAK_PATH)
	if _had_bak:
		_bak_backup = FileAccess.get_file_as_bytes(SaveSystem.BAK_PATH)

## Devuelve el save del jugador tal y como estaba. Se llama SIEMPRE, incluso si el
## bloque de resistencia se abortó a mitad: perder la partida de alguien por una
## sonda de rendimiento sería imperdonable.
func _restore_real_save() -> void:
	for entry: Array in [[SaveSystem.SAVE_PATH, _had_save, _save_backup],
			[SaveSystem.BAK_PATH, _had_bak, _bak_backup]]:
		var path: String = entry[0]
		var existed: bool = entry[1]
		var bytes: PackedByteArray = entry[2]
		if existed:
			var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			if f != null:
				f.store_buffer(bytes)
				f.close()
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

## Coloca al jugador sobre el vértice del sendero vivo más reciente, si lo hay.
func _mount_newest_trail(player: Player, level: Node2D) -> void:
	var system: TrailSystem = level.call(&"get_trail_system") as TrailSystem
	if system == null:
		return
	var trails: Array[Trail] = system.get_trails()
	if trails.is_empty():
		return

	var trail: Trail = trails[trails.size() - 1]
	if not trail.is_standable() or trail.segments.is_empty():
		return

	var apex: TrailSegment = trail.segments[0]
	for segment: TrailSegment in trail.segments:
		if segment.global_position.y < apex.global_position.y:
			apex = segment

	player.global_position = Vector2(apex.global_position.x,
			apex.global_position.y - 8.0)
	player.velocity = Vector2.ZERO

func _release_all() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up",
			&"move_down", &"jump", &"trail"]:
		if Input.is_action_pressed(action):
			Input.action_release(action)

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _open_level(index: int) -> Node2D:
	if GameManager.sequence == null:
		return null
	GameManager.pending_level_config = GameManager.sequence.get_level(index)
	var scene: PackedScene = load("res://scenes/levels/level.tscn") as PackedScene
	if scene == null:
		_fail("no se pudo cargar la escena de nivel")
		return null
	var level: Node2D = scene.instantiate() as Node2D
	add_child(level)
	await _wait(24)
	return level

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
	var missing: Array[String] = []
	for section: String in SECTIONS:
		if not _done.has(section):
			missing.append(section)
	_check("los %d bloques de la sonda llegan al final%s" % [SECTIONS.size(),
			"" if missing.is_empty() else " (abortados: %s)" % ", ".join(missing)],
			missing.is_empty())

	# Las tablas van al final y no intercaladas: son para leerlas y comparar entre
	# entregas, no para seguirlas mientras corre.
	print("")
	print("  --- MEDICIONES ---")
	for line: String in _report:
		print(line)

	_restore_real_save()

	_release_all()
	for child: Node in get_children():
		child.queue_free()
	await _wait(6)

	print("")
	print("=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	if is_inside_tree():
		get_tree().quit(1 if _failures > 0 else 0)
