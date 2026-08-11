extends Node
## Flujo de juego: maquina de estados explicita, vidas, checkpoints, pausa y
## freeze frames.
##
## Maquina de estados (§8). Las transiciones legales son las unicas que existen:
##   BOOT -> MENU -> PLAYING <-> PAUSED
##                   PLAYING -> DEAD -> PLAYING (quedan vidas)
##                   PLAYING -> DEAD -> GAME_OVER (sin vidas)
##                   PLAYING -> LEVEL_COMPLETE -> MENU

signal state_changed(from: GameState, to: GameState)
signal lives_changed(lives: int)
signal score_changed(score: int)
signal fragments_changed(fragments: int)

enum GameState { BOOT, MENU, PLAYING, PAUSED, DEAD, GAME_OVER, LEVEL_COMPLETE }

const STARTING_LIVES: int = 3
## Secuencia de niveles del mundo. Cuando lleguen los mundos 4-8 [POST], cada uno
## tendra la suya y el selector de nivel elegira cual cargar.
const SEQUENCE_PATH: String = "res://resources/levels/world_forest.tres"
## ESTA LISTA ES LO QUE HACE QUE UN MUNDO EXISTA. Los diez niveles volcanicos, sus
## criaturas y su jefe estaban terminados y probados, pero el mundo era inalcanzable
## desde el juego por no estar aqui: la sonda cargaba `world_volcano.tres` por ruta
## directa y por eso seguia en verde. Un mundo nuevo no esta hecho hasta que aparece
## en esta lista y en `BOSS_REWARDS`.
const WORLD_PATHS: PackedStringArray = [
	"res://resources/levels/world_forest.tres",
	"res://resources/levels/world_ice.tres",
	"res://resources/levels/world_volcano.tres",
]
## Lo que concede cada jefe final: su personaje y el mundo que abre.
##
## ES UNA TABLA Y NO UNA CADENA DE CONDICIONALES A PROPOSITO. Antes eran un ternario
## y un `if`, y los dos fallaban en cuanto habia un tercer mundo: el `else` mandaba
## cualquier bioma que no fuera hielo al Guardian del Bosque —el jefe volcanico
## regalaba el premio del mundo 1— y nadie llamaba nunca a `_unlock_world(&"volcano")`.
## Aqui un mundo nuevo es una fila; alli eran dos ramas que habia que acordarse de tocar.
const BOSS_REWARDS: Dictionary = {
	&"forest": {"character": AppearanceCatalog.CHARACTER_GUARDIAN, "next_world": &"ice"},
	&"ice": {"character": AppearanceCatalog.CHARACTER_YETI, "next_world": &"volcano"},
	## El volcan es el ultimo mundo por ahora: da personaje y no abre nada mas.
	&"volcano": {"character": AppearanceCatalog.CHARACTER_LAVA, "next_world": &""},
}
const LEVEL_SCENE_PATH: String = "res://scenes/levels/level.tscn"
const TITLE_SCENE_PATH: String = "res://scenes/ui/title_screen.tscn"
## Retardo antes de reaparecer: da tiempo a que se lea la animacion de muerte.
const RESPAWN_DELAY: float = 0.7

var state: GameState = GameState.BOOT
var lives: int = STARTING_LIVES
var current_level_id: StringName = &""
## Ultimo checkpoint alcanzado, en coordenadas de mundo.
var checkpoint_position: Vector2 = Vector2.ZERO
var _has_checkpoint: bool = false
## Si ya se gastó el indulto de la corona en este nivel. Se reinicia en `start_level`.
var _free_death_used: bool = false
## Una sola continuación bonificada por nivel evita encadenar anuncios y vidas sin fin.
var _rewarded_continue_used: bool = false
var checkpoint_score: int = 0
var checkpoint_fragments: int = 0
var level_has_key: bool = false
var checkpoint_has_key: bool = false

# --- Sesión del nivel en curso ---
## Se reinician en start_level. Los fragmentos NO se abonan al save hasta
## completar el nivel: si se abonasen al recogerlos, morir y volver a recogerlos
## sería una fábrica de moneda infinita.
var level_score: int = 0
var level_fragments: int = 0
var level_time: float = 0.0
var level_best_chain: int = 0

var _freeze_tween_active: bool = false

## Lo activa la UI cuando hay un panel modal abierto (ajustes, opciones). Sirve
## para que el boton de pausa no reanude la partida por detras de un menu.
var modal_open: bool = false

## Configuracion que debe cargar la proxima escena de nivel. Lo usa la seleccion
## de nivel (H7) para reutilizar una sola escena Level con N configuraciones.
var pending_level_config: LevelConfig = null

## Orden de los niveles, cargado al arrancar.
var sequence: LevelSequence = null
var worlds: Array[LevelSequence] = []

## Modo contrarreloj (§9, rejugabilidad del MVP). Cambia el HUD y los resultados,
## no el nivel: es el mismo mapa jugado con el reloj a la vista.
var time_attack: bool = false
## Recompensa recién obtenida, para que Resultados la celebre una vez.
var last_unlocked_character: StringName = &""

## Poder del cofre activo EN ESTE nivel, y el elegido para el SIGUIENTE (CT-020).
##
## Van separados porque el cofre se abre casi al final del nivel: si el poder se
## aplicara al elegirlo duraría treinta segundos. `pending_boon` se guarda en el save
## para que cerrar la aplicación entre niveles no se coma el premio.
var active_boon: StringName = ChestBoon.NONE
var chest_opened_this_level: bool = false

## Fundido entre escenas. Vive aquí y no en un autoload nuevo porque tiene que
## sobrevivir al cambio de escena, y este nodo ya es un autoload justificado (§8).
const FADE_TIME: float = 0.26
const TRANSITION_SHADER_PATH: String = "res://assets/shaders/transition.gdshader"

## Los tres estilos de cortinilla. El orden coincide con el uniform `style` del shader.
enum TransitionStyle {
	FADE,      ## fundido liso: menús
	DISSOLVE,  ## disolución tramada: cambio de nivel
	IRIS,      ## círculo que se cierra: muerte
}

var _fade_rect: ColorRect
var _fade_tween: Tween
var _fade_material: ShaderMaterial
var _transition_progress: float = 0.0
var _changing_scene: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # la pausa no debe congelar al gestor
	EventBus.player_died.connect(_on_player_died)
	EventBus.chain_ended.connect(_on_chain_ended)

	for path: String in WORLD_PATHS:
		if ResourceLoader.exists(path):
			var loaded: LevelSequence = load(path) as LevelSequence
			if loaded != null:
				worlds.append(loaded)
	if not worlds.is_empty():
		sequence = worlds[0]
	else:
		push_warning("GameManager: no hay secuencias de niveles")

	_build_fade()

# ---------------------------------------------------------------------------
# Fundido entre escenas
# ---------------------------------------------------------------------------

func _build_fade() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	# Por encima de todo, incluidos los menús: si un menú tapase el fundido, el
	# corte de escena se vería.
	layer.layer = 128
	add_child(layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Sin esto, el rectángulo se comería los toques aunque sea transparente.
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade_rect)

	# El estilo lo pone el shader; el color del rectángulo pasa a ser opaco y quien decide
	# lo que se ve es el `progress`. Si el shader no cargase, se deja el rectángulo tal cual
	# y las transiciones siguen funcionando como un fundido de toda la vida: una cortinilla
	# rota no puede dejar el juego en negro para siempre.
	var shader: Shader = load(TRANSITION_SHADER_PATH) as Shader
	if shader == null:
		push_warning("GameManager: no se pudo cargar el shader de transición; se usa fundido")
		_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		return
	_fade_material = ShaderMaterial.new()
	_fade_material.shader = shader
	_fade_material.set_shader_parameter(&"progress", 0.0)
	_fade_material.set_shader_parameter(&"style", int(TransitionStyle.FADE))
	_fade_rect.material = _fade_material

## Cambia de escena con fundido a negro y vuelta.
##
## El tween ignora time_scale a propósito: si se dispara un fundido durante un
## slow motion o con el árbol pausado, quedarse a medias en negro dejaría el juego
## aparentemente colgado.
func change_scene_faded(path: String) -> void:
	# Guarda de reentrada: dos toques rápidos en "reintentar" encadenarían dos
	# cambios de escena y el segundo cargaría sobre una escena a medio construir.
	if _changing_scene:
		return
	_changing_scene = true
	await _fade_to(1.0)
	get_tree().change_scene_to_file(path)
	# Dos frames: uno para que la escena vieja salga y otro para que la nueva
	# haya corrido su _ready antes de destapar.
	await get_tree().process_frame
	await get_tree().process_frame
	await _fade_to(0.0)
	_changing_scene = false

func _fade_to(alpha: float) -> void:
	if _fade_rect == null:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.set_ignore_time_scale(true)
	if _fade_material != null:
		_fade_tween.tween_method(_set_transition_progress, _transition_progress, alpha,
				FADE_TIME)
	else:
		# Sin shader, el camino de siempre.
		_fade_tween.tween_property(_fade_rect, "color:a", alpha, FADE_TIME)
	await _fade_tween.finished


## Cuánto tapa la cortinilla ahora mismo: 0 destapado, 1 tapado del todo.
##
## Existe para que nadie tenga que preguntar por el detalle de CÓMO se tapa. Cuando el
## fundido era un ColorRect y ya está, mirar `color.a` era lo mismo que mirar la cobertura;
## al meter el shader dejaron de ser la misma cosa y tres comprobaciones se rompieron sin
## que hubiera nada mal. La cobertura es el concepto; el alfa o el uniform son el cómo.
func get_transition_coverage() -> float:
	if _fade_material != null:
		return _transition_progress
	if _fade_rect != null:
		return _fade_rect.color.a
	return 0.0


func _set_transition_progress(value: float) -> void:
	_transition_progress = value
	if _fade_material != null:
		_fade_material.set_shader_parameter(&"progress", value)


## Elige la cortinilla de la siguiente transición.
##
## No es un ajuste ni un capricho: cada estilo dice algo distinto. La disolución tramada es
## para pasar de nivel, que es un avance; el iris cerrándose es para morir, porque el
## encuadre se cierra sobre el sitio donde has fallado; y el fundido liso es para los menús,
## donde una cortinilla llamativa sería un adorno que estorba a cada paso.
func set_transition_style(style: TransitionStyle) -> void:
	if _fade_material == null:
		return
	_fade_material.set_shader_parameter(&"style", int(style))
	# El iris necesita la proporción real para salir redondo en lugar de ovalado.
	var size: Vector2 = Vector2(get_viewport().get_visible_rect().size)
	if size.y > 0.0:
		_fade_material.set_shader_parameter(&"aspect", size.x / size.y)

func _exit_tree() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()

## El cronómetro del nivel solo corre jugando: la pausa y los menús no cuentan
## para el récord de tiempo ni para el modo contrarreloj.
##
## La tecla de pausa la consulta PauseMenu, no este nodo: quien abre y cierra el
## menú debe ser quien decida cuándo, o el estado y el menú se desincronizan.
func _process(delta: float) -> void:
	if state == GameState.PLAYING:
		level_time += delta

# ---------------------------------------------------------------------------
# Puntuación y recogidas
# ---------------------------------------------------------------------------

func add_score(points: int) -> void:
	if points == 0:
		return
	level_score += points
	score_changed.emit(level_score)

func add_fragments(amount: int) -> void:
	if amount == 0:
		return
	level_fragments += amount
	fragments_changed.emit(level_fragments)

func _on_chain_ended(links: int, _multiplier: int) -> void:
	level_best_chain = maxi(level_best_chain, links)

# ---------------------------------------------------------------------------
# Estados
# ---------------------------------------------------------------------------

func set_state(next: GameState) -> void:
	if next == state:
		return
	var previous: GameState = state
	state = next

	match state:
		GameState.PAUSED:
			get_tree().paused = true
		GameState.PLAYING:
			get_tree().paused = false
		_:
			pass

	state_changed.emit(previous, state)

func toggle_pause() -> void:
	if state == GameState.PLAYING:
		set_state(GameState.PAUSED)
	elif state == GameState.PAUSED:
		set_state(GameState.PLAYING)

# ---------------------------------------------------------------------------
# Vidas, muerte y checkpoints
# ---------------------------------------------------------------------------

## Vidas con las que se empieza. Sale del modo desarrollador para poder recorrer un
## nivel entero sin que tres muertes corten la sesión de calibración.
func get_starting_lives() -> int:
	return clampi(DevTools.starting_lives, 1, 9)

func start_level(level_id: StringName, spawn: Vector2) -> void:
	current_level_id = level_id
	last_unlocked_character = &""
	lives = get_starting_lives()
	_free_death_used = false
	_rewarded_continue_used = false
	# El poder elegido en el cofre anterior se cobra AQUÍ y se consume: dura este nivel
	# y nada más. Consumirlo al empezar y no al terminar evita que reintentar un nivel
	# lo gaste sin haberlo disfrutado.
	active_boon = get_pending_boon()
	set_pending_boon(ChestBoon.NONE)
	chest_opened_this_level = false
	checkpoint_position = spawn
	_has_checkpoint = true

	level_score = 0
	level_fragments = 0
	level_time = 0.0
	level_best_chain = 0
	level_has_key = false
	checkpoint_score = 0
	checkpoint_fragments = 0
	checkpoint_has_key = false

	lives_changed.emit(lives)
	score_changed.emit(level_score)
	fragments_changed.emit(level_fragments)
	EventBus.key_state_changed.emit(level_has_key)
	set_state(GameState.PLAYING)

## Fin de nivel: se abonan los fragmentos, se actualizan los récords locales
## (§9 rejugabilidad) y se guarda de forma atómica.
func complete_level() -> void:
	if state == GameState.LEVEL_COMPLETE:
		return
	set_state(GameState.LEVEL_COMPLETE)

	var data: Dictionary = SaveSystem.get_data()
	var currency: Dictionary = data["currency"] as Dictionary
	currency["fragments"] = int(currency["fragments"]) + level_fragments

	var records: Dictionary = data["records"] as Dictionary
	var key: String = String(current_level_id)
	var previous: Dictionary = records.get(key, {}) as Dictionary
	# El tiempo mejora a la baja; la cadena y la puntuación, al alza.
	var best_time: float = float(previous.get("time", 0.0))
	records[key] = {
		"time": level_time if best_time <= 0.0 else minf(best_time, level_time),
		"chain": maxi(int(previous.get("chain", 0)), level_best_chain),
		"score": maxi(int(previous.get("score", 0)), level_score),
	}

	var progress: Dictionary = data["progress"] as Dictionary
	var completed: Array = progress["completed_levels"] as Array
	if not completed.has(key):
		completed.append(key)

	var stats: Dictionary = data["stats"] as Dictionary
	stats["best_chain"] = maxi(int(stats["best_chain"]), level_best_chain)

	var config: LevelConfig = get_current_level_config()
	if config != null and config.is_boss_arena:
		var reward: Dictionary = BOSS_REWARDS.get(config.world_id, {}) as Dictionary
		var character: StringName = reward.get("character", &"") as StringName
		if character != &"" and AppearanceCatalog.unlock_character(character):
			last_unlocked_character = character
		var next_world: StringName = reward.get("next_world", &"") as StringName
		if next_world != &"":
			_unlock_world(next_world)

	SaveSystem.save_game()
	EventBus.level_completed.emit(current_level_id, level_score, level_time,
			level_fragments, level_best_chain)

# ---------------------------------------------------------------------------
# Navegación entre escenas
# ---------------------------------------------------------------------------
#
# Vive aquí y no en un autoload nuevo porque este nodo ya es el dueño del flujo de
# juego: es el único que sabe en qué estado está la partida, y §8 pide autoloads
# mínimos y justificados.

func go_to_title() -> void:
	modal_open = false
	get_tree().paused = false
	set_state(GameState.MENU)
	AudioManager.play_music_context(AudioManager.MUSIC_MENU)
	set_transition_style(TransitionStyle.FADE)
	change_scene_faded(TITLE_SCENE_PATH)

## Carga un nivel concreto. Lo usan la selección de nivel y "continuar".
func start_level_from_config(config: LevelConfig) -> void:
	if config == null:
		return
	var owner: LevelSequence = get_world(config.world_id)
	if owner != null:
		sequence = owner
		var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
		progress["selected_world"] = String(owner.world_id)
	pending_level_config = config
	modal_open = false
	get_tree().paused = false
	set_transition_style(TransitionStyle.DISSOLVE)
	change_scene_faded(LEVEL_SCENE_PATH)

## Continuar: el último nivel desbloqueado, o el primero si no hay progreso.
## Nunca devuelve null aunque el save esté corrupto: el nivel 1 siempre existe.
func continue_game() -> void:
	if worlds.is_empty():
		push_error("GameManager: no hay niveles que cargar")
		return
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	var selected_id: StringName = StringName(str(progress.get("selected_world", "forest")))
	var selected: LevelSequence = get_world(selected_id)
	if selected == null or not is_world_unlocked(selected_id):
		selected = worlds[0]
	sequence = selected
	var unlocked: int = clampi(get_unlocked_level_count(sequence.world_id), 1, sequence.size())
	start_level_from_config(sequence.get_level(unlocked - 1))

## Siguiente nivel de la secuencia, o null si este era el último.
func get_next_level() -> LevelConfig:
	if sequence == null:
		return null
	var next: LevelConfig = sequence.get_next(current_level_id)
	if next != null:
		return next
	var world_index: int = worlds.find(sequence)
	if world_index >= 0 and world_index + 1 < worlds.size():
		var following: LevelSequence = worlds[world_index + 1]
		if is_world_unlocked(following.world_id):
			return following.get_level(0)
	return null

## Carga el siguiente nivel reutilizando la misma escena Level. Devuelve false si
## no hay siguiente (fin del mundo).
func go_to_next_level() -> bool:
	var next: LevelConfig = get_next_level()
	if next == null:
		return false
	pending_level_config = next
	modal_open = false
	# El desbloqueo se guarda ANTES de cambiar de escena: si la app muere durante
	# la carga, el progreso ya está en disco.
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	var owner: LevelSequence = get_world(next.world_id)
	if owner != null:
		sequence = owner
	var index: int = sequence.index_of(next.level_id)
	progress["unlocked_levels"] = maxi(int(progress["unlocked_levels"]), index + 1)
	var per_world: Dictionary = progress["unlocked_levels_by_world"] as Dictionary
	per_world[String(sequence.world_id)] = maxi(
			int(per_world.get(String(sequence.world_id), 0)), index + 1)
	progress["selected_world"] = String(sequence.world_id)
	SaveSystem.save_game()

	set_state(GameState.PLAYING)
	set_transition_style(TransitionStyle.DISSOLVE)
	change_scene_faded(LEVEL_SCENE_PATH)
	return true

## Récords guardados del nivel actual, para pintarlos en los resultados.
func get_level_records(level_id: StringName) -> Dictionary:
	var records: Dictionary = SaveSystem.get_data()["records"] as Dictionary
	return records.get(String(level_id), {}) as Dictionary

func set_checkpoint(position: Vector2) -> void:
	checkpoint_position = position
	_has_checkpoint = true
	checkpoint_score = level_score
	checkpoint_fragments = level_fragments
	checkpoint_has_key = level_has_key

func collect_level_key(position: Vector2) -> void:
	if level_has_key:
		return
	level_has_key = true
	EventBus.key_collected.emit(position)
	EventBus.key_state_changed.emit(true)

func consume_level_key() -> bool:
	if not level_has_key:
		return false
	level_has_key = false
	EventBus.key_state_changed.emit(false)
	return true

func has_level_key() -> bool:
	return level_has_key

func get_respawn_position(fallback: Vector2) -> Vector2:
	return checkpoint_position if _has_checkpoint else fallback

func _on_player_died(_cause: StringName) -> void:
	if state == GameState.DEAD or state == GameState.GAME_OVER:
		return  # una sola muerte por vida: evita perder 3 vidas en un frame
	set_state(GameState.DEAD)
	# LA CORONA PRISMÁTICA PERDONA LA PRIMERA MUERTE DE CADA NIVEL, y una por NIVEL y
	# no una por partida: por partida se gastaría en el primer descuido del nivel 1 y
	# el accesorio más caro del catálogo no volvería a notarse en toda la campaña.
	#
	# Perdona la vida, no la muerte: sigues muriendo, sigues volviendo al punto de
	# control y sigues perdiendo el progreso del tramo. Solo no baja el contador.
	if not _free_death_used and bool(AppearanceCatalog.selected_loadout()
			.get("free_first_death", false)):
		_free_death_used = true
	else:
		lives -= 1
	lives_changed.emit(lives)
	SaveSystem.get_data()["stats"]["deaths"] = int(SaveSystem.get_data()["stats"]["deaths"]) + 1
	SaveSystem.mark_dirty()

	await get_tree().create_timer(RESPAWN_DELAY, true, false, true).timeout

	if lives <= 0:
		set_state(GameState.GAME_OVER)
	else:
		_restore_checkpoint_and_respawn()


## Ofrece una única vida cuando AdMob confirma el vídeo bonificado completo.
##
## No reinicia la escena: restaura exactamente la misma fotografía de checkpoint que
## una muerte normal, incluida puntuación, fragmentos, llave, enemigos y coleccionables.
func continue_from_game_over_with_reward() -> bool:
	if not can_continue_from_game_over_with_reward():
		return false
	_rewarded_continue_used = true
	lives = 1
	lives_changed.emit(lives)
	_restore_checkpoint_and_respawn()
	return true


func can_continue_from_game_over_with_reward() -> bool:
	return state == GameState.GAME_OVER and lives <= 0 and not _rewarded_continue_used


func _restore_checkpoint_and_respawn() -> void:
	level_score = checkpoint_score
	level_fragments = checkpoint_fragments
	level_has_key = checkpoint_has_key
	score_changed.emit(level_score)
	fragments_changed.emit(level_fragments)
	EventBus.key_state_changed.emit(level_has_key)
	var respawn: Vector2 = checkpoint_position
	var level: Node = get_tree().get_first_node_in_group(&"level")
	if level != null and level.has_method(&"get_safe_respawn_position"):
		respawn = level.call(&"get_safe_respawn_position", checkpoint_position) as Vector2
	set_state(GameState.PLAYING)
	EventBus.player_respawned.emit(respawn)

## Reinicia el nivel en curso desde cero.
##
## Recarga la escena en lugar de restaurar a mano cada objeto: es más corto, más
## fiable y no deja estado viejo escondido en ningún sitio. Pero hay que recordar
## QUÉ nivel era, porque la escena Level carga su configuración por defecto si
## nadie le dice otra cosa, y reiniciar el nivel 5 te habría llevado al 1.
##
## El gym no está en la secuencia, así que ahí se recarga la escena actual: sirve
## para el atajo R del laboratorio de pruebas.
func restart_level() -> void:
	lives = get_starting_lives()
	lives_changed.emit(lives)
	modal_open = false
	set_state(GameState.PLAYING)

	var config: LevelConfig = get_current_level_config()
	if config == null:
		get_tree().paused = false
		get_tree().reload_current_scene()
		return

	pending_level_config = config
	set_transition_style(TransitionStyle.IRIS)
	change_scene_faded(LEVEL_SCENE_PATH)

## Configuración del nivel en curso, o null si no pertenece a la secuencia (el
## gym). Es una función aparte y no código dentro de restart_level para poder
## comprobarla sin provocar un cambio de escena.
func get_current_level_config() -> LevelConfig:
	for world: LevelSequence in worlds:
		var index: int = world.index_of(current_level_id)
		if index >= 0:
			sequence = world
			return world.get_level(index)
	return null

func get_world(world_id: StringName) -> LevelSequence:
	for world: LevelSequence in worlds:
		if world.world_id == world_id:
			return world
	return null

func set_active_world(world_id: StringName) -> bool:
	var world: LevelSequence = get_world(world_id)
	if world == null or not is_world_unlocked(world_id):
		return false
	sequence = world
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	progress["selected_world"] = String(world_id)
	SaveSystem.mark_dirty()
	return true

func is_world_unlocked(world_id: StringName) -> bool:
	if DevTools.unlock_all_levels:
		return true
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	var unlocked: Array = progress.get("unlocked_worlds", ["forest"]) as Array
	return unlocked.has(String(world_id))

func get_unlocked_level_count(world_id: StringName) -> int:
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	var per_world: Dictionary = progress.get("unlocked_levels_by_world", {}) as Dictionary
	if world_id == &"forest":
		return maxi(int(per_world.get("forest", progress.get("unlocked_levels", 1))), 1)
	return int(per_world.get(String(world_id), 0))

## Poder elegido en el último cofre, esperando al nivel siguiente.
func get_pending_boon() -> StringName:
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	var boon: StringName = StringName(str(progress.get("pending_boon", "")))
	return boon if ChestBoon.is_valid(boon) else ChestBoon.NONE

func set_pending_boon(boon: StringName) -> void:
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	progress["pending_boon"] = String(boon)
	SaveSystem.save_game()

## Lo llama el cofre al abrirse. No concede nada todavía: solo deja constancia de que
## al terminar el nivel hay una elección que ofrecer.
func open_chest() -> void:
	chest_opened_this_level = true


## Deja la campaña como una instalación nueva, SIN tocar la configuración.
##
## La separación ya estaba hecha y por eso esto son diez líneas: el progreso vive
## entero en `user://save.json`, los ajustes en `user://settings.cfg` y la calibración
## de desarrollador en `user://dev.cfg`. Borrar el primero no roza a los otros dos, así
## que idioma, volumen, vídeo, controles y preferencia de notificaciones sobreviven.
##
## Lo que no basta con borrar es el disco: este autoload guarda en MEMORIA el mundo
## activo, el nivel en curso y la última recompensa. Sin refrescarlos, el selector
## seguiría enseñando el volcán abierto hasta reiniciar la aplicación, y quien lo viese
## concluiría que el reinicio no funciona.
func reset_progress() -> void:
	SaveSystem.reset_save()
	current_level_id = &""
	last_unlocked_character = &""
	active_boon = ChestBoon.NONE
	chest_opened_this_level = false
	pending_level_config = null
	time_attack = false
	lives = STARTING_LIVES
	_has_checkpoint = false
	checkpoint_position = Vector2.ZERO
	checkpoint_score = 0
	checkpoint_fragments = 0
	checkpoint_has_key = false
	level_has_key = false
	sequence = worlds[0] if not worlds.is_empty() else null

func _unlock_world(world_id: StringName) -> void:
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	var unlocked: Array = progress["unlocked_worlds"] as Array
	if not unlocked.has(String(world_id)):
		unlocked.append(String(world_id))
	var per_world: Dictionary = progress["unlocked_levels_by_world"] as Dictionary
	per_world[String(world_id)] = maxi(int(per_world.get(String(world_id), 0)), 1)

# ---------------------------------------------------------------------------
# Freeze frame (§6.1: 60-90 ms al impactar)
# ---------------------------------------------------------------------------

## Congela el tiempo de juego durante `duration` segundos REALES. El timer se
## crea con ignore_time_scale para poder descongelar aunque time_scale sea 0.
func freeze_frame(duration: float = 0.07) -> void:
	if _freeze_tween_active:
		return  # no acumular congelaciones: se sentiria como un tiron
	_freeze_tween_active = true
	Engine.time_scale = 0.0
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_freeze_tween_active = false

## Slow motion para cadenas de 4+ (§6.3). Tambien en tiempo real.
func slow_motion(scale: float, duration: float) -> void:
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	if not _freeze_tween_active:
		Engine.time_scale = 1.0

## Vibracion haptica corta. Respeta el ajuste del jugador (§5.5).
func haptic(duration_ms: int = 30, amplitude: float = 0.6) -> void:
	if not Settings.vibration_enabled:
		return
	Input.vibrate_handheld(duration_ms, amplitude)
