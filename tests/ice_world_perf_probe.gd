extends Node
## Sonda corta y reproducible de rendimiento para el mundo de hielo renovado.
##
## Ejecutar CON VENTANA:
##   godot --path . "res://tests/ice_world_perf_probe.tscn"
##
## Usa un perfil visual fijo (Ultra, parallax y ambiente activos) y limita el motor
## a 60 FPS. Así la lectura no depende de los ajustes guardados del jugador ni de la
## frecuencia del monitor. Los presupuestos son de escritorio y sirven para detectar
## regresiones; no certifican el rendimiento de un dispositivo móvil real.

const WORLD_PATH: String = "res://resources/levels/world_ice.tres"
const LEVEL_SCENE_PATH: String = "res://scenes/levels/level.tscn"

const TARGETS: Array[Dictionary] = [
	{"index": 0, "id": &"ice_01"},
	{"index": 7, "id": &"ice_08"},
	{"index": 9, "id": &"ice_10"},
]

const TARGET_FPS: int = 60
const WARMUP_PHYSICS_FRAMES: int = 60
const SAMPLE_RENDER_FRAMES: int = 90

const MIN_FPS: float = 55.0
const DRAW_CALL_BUDGET: int = 220
## La sonda general documenta 817 nodos en level_01 antes de este overhaul. Se usa
## un margen pequeño sobre esa línea base, no un techo arbitrario inferior al juego.
const NODE_BUDGET: int = 850
const LOAD_BUDGET_MS: float = 400.0

const SETTINGS_KEYS: Array[StringName] = [
	&"quality",
	&"parallax_enabled",
	&"particle_intensity",
	&"lighting_intensity",
	&"shadows_enabled",
	&"crt_enabled",
	&"scanlines_enabled",
	&"vsync_enabled",
	&"fps_limit",
]

## `Level._ready()` llama a `GameManager.start_level()` y modifica todo este estado.
## Se guarda explícitamente para que la sonda sea transparente incluso si se ejecuta
## desde el editor con una sesión ya preparada.
const GAME_MANAGER_KEYS: Array[StringName] = [
	&"state",
	&"lives",
	&"current_level_id",
	&"checkpoint_position",
	&"_has_checkpoint",
	&"checkpoint_score",
	&"checkpoint_fragments",
	&"level_has_key",
	&"checkpoint_has_key",
	&"level_score",
	&"level_fragments",
	&"level_time",
	&"level_best_chain",
	&"modal_open",
	&"pending_level_config",
	&"sequence",
	&"time_attack",
	&"last_unlocked_character",
]

var _checks: int = 0
var _failures: int = 0
var _records: Array[Dictionary] = []

var _settings_snapshot: Dictionary = {}
var _game_manager_snapshot: Dictionary = {}
var _engine_max_fps: int = 0
var _tree_was_paused: bool = false


func _ready() -> void:
	_snapshot_globals()

	var windowed: bool = DisplayServer.get_name() != "headless"
	_check("la sonda corre con ventana (servidor: %s)" % DisplayServer.get_name(),
			windowed)
	if not windowed:
		print("      -> headless no produce contadores de render válidos.")
		await _finish()
		return

	_configure_reproducible_profile()
	await get_tree().process_frame
	await _measure_ice_levels()
	await _finish()


func _snapshot_globals() -> void:
	_engine_max_fps = Engine.max_fps
	_tree_was_paused = get_tree().paused
	for key: StringName in SETTINGS_KEYS:
		_settings_snapshot[key] = Settings.get(key)
	for key: StringName in GAME_MANAGER_KEYS:
		_game_manager_snapshot[key] = GameManager.get(key)


func _configure_reproducible_profile() -> void:
	get_tree().paused = false
	Settings.quality = VideoSettings.Quality.ULTRA
	Settings.parallax_enabled = true
	Settings.particle_intensity = 1.0
	Settings.lighting_intensity = 1.0
	Settings.shadows_enabled = true
	Settings.crt_enabled = false
	Settings.scanlines_enabled = false
	Settings.vsync_enabled = false
	Settings.fps_limit = TARGET_FPS
	VideoSettings.apply_vsync()
	# Se asigna también directamente: un límite temporal de DevTools no debe cambiar
	# el perfil de esta sonda ni convertir 60 FPS en una cifra dependiente del usuario.
	Engine.max_fps = TARGET_FPS
	EventBus.settings_changed.emit(&"video")
	print("Perfil: Ultra, parallax/ambiente/sombras activos, tope %d FPS." % TARGET_FPS)


func _measure_ice_levels() -> void:
	var world: LevelSequence = load(WORLD_PATH) as LevelSequence
	_check("carga la secuencia del mundo de hielo", world != null)
	if world == null:
		return
	GameManager.sequence = world

	var packed_level: PackedScene = load(LEVEL_SCENE_PATH) as PackedScene
	_check("carga la escena reutilizable de nivel", packed_level != null)
	if packed_level == null:
		return

	for target: Dictionary in TARGETS:
		var index: int = int(target["index"])
		var expected_id: StringName = target["id"] as StringName
		var config: LevelConfig = world.get_level(index)
		_check("%s encuentra su LevelConfig" % expected_id,
				config != null and config.level_id == expected_id)
		if config == null or config.level_id != expected_id:
			continue

		GameManager.pending_level_config = config
		var load_start_usec: int = Time.get_ticks_usec()
		var level: Node2D = packed_level.instantiate() as Node2D
		if level != null:
			add_child(level)
		var load_ms: float = float(Time.get_ticks_usec() - load_start_usec) / 1000.0

		_check("%s se instancia" % expected_id, level != null)
		if level == null:
			continue

		await _wait_physics_frames(WARMUP_PHYSICS_FRAMES)
		var record: Dictionary = await _sample_level(expected_id, load_ms)
		_records.append(record)

		_check("%s carga en %.1f ms (presupuesto %.0f)" % [
				expected_id, load_ms, LOAD_BUDGET_MS], load_ms <= LOAD_BUDGET_MS)
		_check("%s mantiene %.1f FPS aproximados (mínimo %.0f)" % [
				expected_id, float(record["fps"]), MIN_FPS],
				float(record["fps"]) >= MIN_FPS)
		_check("%s usa %d draw calls en el peor frame (presupuesto %d)" % [
				expected_id, int(record["draw_calls"]), DRAW_CALL_BUDGET],
				int(record["draw_calls"]) <= DRAW_CALL_BUDGET)
		_check("%s mantiene %d nodos en el peor frame (presupuesto %d)" % [
				expected_id, int(record["nodes"]), NODE_BUDGET],
				int(record["nodes"]) <= NODE_BUDGET)
		_check("%s produjo contadores de render no nulos" % expected_id,
				int(record["draw_calls"]) > 0 and int(record["render_objects"]) > 0)

		level.queue_free()
		await _wait_process_frames(8)
		GameManager.pending_level_config = null

	_check("se midieron ice_01, ice_08 e ice_10", _records.size() == TARGETS.size())


func _sample_level(level_id: StringName, load_ms: float) -> Dictionary:
	var peak_draw_calls: int = 0
	var peak_render_objects: int = 0
	var peak_nodes: int = 0
	var peak_physics_bodies: int = 0
	var peak_memory_bytes: float = 0.0
	var peak_frame_ms: float = 0.0

	var sample_start_usec: int = Time.get_ticks_usec()
	var previous_frame_usec: int = sample_start_usec
	for _frame: int in SAMPLE_RENDER_FRAMES:
		await get_tree().process_frame
		var now_usec: int = Time.get_ticks_usec()
		peak_frame_ms = maxf(peak_frame_ms,
				float(now_usec - previous_frame_usec) / 1000.0)
		previous_frame_usec = now_usec

		peak_draw_calls = maxi(peak_draw_calls, int(Performance.get_monitor(
				Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		peak_render_objects = maxi(peak_render_objects, int(Performance.get_monitor(
				Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		peak_nodes = maxi(peak_nodes, int(Performance.get_monitor(
				Performance.OBJECT_NODE_COUNT)))
		peak_physics_bodies = maxi(peak_physics_bodies, int(Performance.get_monitor(
				Performance.PHYSICS_2D_ACTIVE_OBJECTS)))
		peak_memory_bytes = maxf(peak_memory_bytes, Performance.get_monitor(
				Performance.MEMORY_STATIC))

	var elapsed_usec: int = maxi(Time.get_ticks_usec() - sample_start_usec, 1)
	var average_frame_ms: float = float(elapsed_usec) \
			/ float(SAMPLE_RENDER_FRAMES) / 1000.0
	var approximate_fps: float = 1000.0 / maxf(average_frame_ms, 0.001)

	return {
		"id": level_id,
		"load_ms": load_ms,
		"fps": approximate_fps,
		"frame_ms": average_frame_ms,
		"peak_frame_ms": peak_frame_ms,
		"draw_calls": peak_draw_calls,
		"render_objects": peak_render_objects,
		"nodes": peak_nodes,
		"physics_bodies": peak_physics_bodies,
		"memory_mb": peak_memory_bytes / 1048576.0,
	}


func _print_measurements() -> void:
	print("")
	print("  --- RENDIMIENTO DEL MUNDO DE HIELO ---")
	print("  nivel       carga     FPS    ms/frame (pico)  draws  objetos  nodos  cuerpos  memoria")
	for record: Dictionary in _records:
		print("  %-8s  %7.1f  %6.1f  %8.2f (%5.2f)  %5d  %7d  %5d  %7d  %7.2f MB" % [
				String(record["id"]),
				float(record["load_ms"]),
				float(record["fps"]),
				float(record["frame_ms"]),
				float(record["peak_frame_ms"]),
				int(record["draw_calls"]),
				int(record["render_objects"]),
				int(record["nodes"]),
				int(record["physics_bodies"]),
				float(record["memory_mb"]),
		])

	if _records.is_empty():
		return
	var worst_load: float = 0.0
	var lowest_fps: float = INF
	var worst_frame_ms: float = 0.0
	var worst_draw_calls: int = 0
	var worst_render_objects: int = 0
	var worst_nodes: int = 0
	var worst_physics_bodies: int = 0
	var peak_memory_mb: float = 0.0
	for record: Dictionary in _records:
		worst_load = maxf(worst_load, float(record["load_ms"]))
		lowest_fps = minf(lowest_fps, float(record["fps"]))
		worst_frame_ms = maxf(worst_frame_ms, float(record["peak_frame_ms"]))
		worst_draw_calls = maxi(worst_draw_calls, int(record["draw_calls"]))
		worst_render_objects = maxi(worst_render_objects, int(record["render_objects"]))
		worst_nodes = maxi(worst_nodes, int(record["nodes"]))
		worst_physics_bodies = maxi(worst_physics_bodies,
				int(record["physics_bodies"]))
		peak_memory_mb = maxf(peak_memory_mb, float(record["memory_mb"]))
	print("")
	print("  Peor caso: carga %.1f ms; mínimo %.1f FPS; pico de frame %.2f ms;" % [
			worst_load, lowest_fps, worst_frame_ms])
	print("             %d draws; %d objetos; %d nodos; %d cuerpos; %.2f MB estáticos." % [
			worst_draw_calls, worst_render_objects, worst_nodes,
			worst_physics_bodies, peak_memory_mb])


func _restore_globals() -> void:
	for key: StringName in SETTINGS_KEYS:
		Settings.set(key, _settings_snapshot[key])
	for key: StringName in GAME_MANAGER_KEYS:
		GameManager.set(key, _game_manager_snapshot[key])
	get_tree().paused = _tree_was_paused
	VideoSettings.apply_vsync()
	Engine.max_fps = _engine_max_fps
	EventBus.settings_changed.emit(&"video")


func _wait_physics_frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().physics_frame


func _wait_process_frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("[ OK ] %s" % label)
	else:
		_failures += 1
		print("[FALLO] %s" % label)


func _finish() -> void:
	_print_measurements()
	_restore_globals()
	await get_tree().process_frame
	print("")
	print("=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
