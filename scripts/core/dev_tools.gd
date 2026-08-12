extends Node
## Modo desarrollador: calibrar el juego DESDE EL MÓVIL, detrás de un código.
##
## Existe por un motivo muy concreto: el tacto de un juego móvil no se puede afinar
## en un PC. La velocidad correcta, la sensibilidad del pulgar, si las partículas
## estorban o si el reloj se lee al sol son cosas que solo se saben con el teléfono
## en la mano, y el ciclo "cambiar un número, exportar un APK, instalar, probar" es
## demasiado lento para converger. Con esto se ajusta jugando.
##
## POR QUÉ ES UN AUTOLOAD (§8 pide que sean mínimos y justificados):
##   1. Los overrides tienen que sobrevivir a los cambios de escena.
##   2. Se aplican ANTES de que exista el primer nivel, sobre los recursos de
##      balance compartidos.
##   3. El estado de desbloqueo no puede vivir en una pantalla que se destruye.
##
## SOBRE EL CÓDIGO DE ACCESO, sin adornos: esto NO es seguridad. Es un pestillo
## para que nadie entre por accidente ni tocando al azar. El hash está en el
## binario y cualquiera con ganas lo saca; da igual, porque detrás no hay nada
## sensible, solo números de balance. Si algún día hubiera algo que de verdad
## hubiera que proteger, no se protegería así.
##
## DÓNDE SE GUARDA: en user://dev.cfg, un archivo APARTE de settings.cfg y de
## save.json. Tres motivos: borrar la calibración no debe borrar la partida ni la
## configuración; en Android res:// es de SOLO LECTURA, así que no se puede guardar
## sobre los .tres como hace el overlay F3 en el PC; y así el juego se puede enviar
## a alguien con una calibración concreta copiando un archivo.

signal changed
signal unlocked_changed(is_unlocked: bool)

const CONFIG_PATH: String = "user://dev.cfg"

## SHA-256 de "4321".
##
## Se guarda el hash y no el texto para que el código no aparezca al abrir el APK con
## un editor, que es el nivel de esfuerzo que esto pretende frenar y ninguno más.
##
## Para cambiarlo hay que calcular el hash del nuevo código, no escribirlo aquí en
## claro. El comando exacto está en docs/DEV_MODE.md.
const PASSWORD_HASH: String = \
		"fe2592b42a727e977f055947385b709cc82b16b9a87f88c6abf3900d65d0cdc3"

const PLAYER_STATS_PATH: String = "res://resources/player_stats_default.tres"
const TRAIL_STATS_PATH: String = "res://resources/trail_stats_default.tres"

## Recursos de balance que se editan en vivo. Son los MISMOS objetos que usan el
## jugador y el sistema de senderos, porque load() de la misma ruta devuelve la
## instancia ya cacheada: cambiar un valor aquí se nota en el frame siguiente sin
## reiniciar nada.
var player_stats: PlayerStats
var trail_stats: TrailStats

## Desbloqueo. NO se persiste a propósito: cada arranque vuelve a pedir el código.
## Si se recordase, un móvil prestado quedaría con el modo abierto para siempre.
var unlocked: bool = false

# --- Reglas de juego ---
## CT05: no se puede salir del nivel sin todos los cristales. Es un interruptor y no
## una constante porque endurece mucho la curva y hay que poder comparar jugando.
var require_all_crystals: bool = true
var starting_lives: int = 3
## Invulnerable. No evita caerse al vacío: ahí no hay nada que hacer.
var invincible: bool = false
var enemy_speed: float = 1.0
var tide_speed: float = 1.0
## Quita el límite de senderos pisables SIMULTÁNEOS (normalmente 3), para poder
## escalar un nivel entero y verlo con calma. No toca la duración: eso es un valor
## aparte en la página de senderos, y el techo real sigue siendo el tamaño del pool.
var infinite_trails: bool = false
var unlock_all_levels: bool = false
## Recordatorios en minutos en vez de en días.
##
## EXISTE PARA PODER COMPROBARLOS, y por eso es un interruptor y no un cambio de los
## valores de verdad. Los intervalos reales son 48, 144 y 336 horas: para verificar que
## una notificación llega de verdad habría que cerrar el juego y esperar dos días.
## Bajarlos a minutos en el código dejaría un juego que da la lata cada dos minutos, que
## es la forma más rápida de que alguien lo silencie o lo desinstale.
##
## Con esto encendido son 2, 5 y 10 minutos, y además se salta la espera mínima de 24 h
## entre tandas —si no, la segunda prueba del día no programaría nada y parecería roto—.
var reminder_test_mode: bool = false

# --- Gráficos y rendimiento ---
var particles_enabled: bool = true
var show_fps: bool = false
var show_hitboxes: bool = false
## 0 = sin override: se usa el límite elegido en Opciones. Subirlo a 30/45/etc. sirve
## para fijar un perfil de medición sin cambiar las preferencias del jugador.
var fps_limit: int = 0
var time_scale: float = 1.0
var vsync_enabled: bool = true

## Claves persistidas de cada recurso de balance, con su rango para los steppers.
## Vive aquí y no en la pantalla porque la pantalla se destruye y esto no.
const PLAYER_FIELDS: Array = [
	["move_speed", 40.0, 220.0, 4.0],
	["acceleration", 200.0, 2000.0, 50.0],
	["ground_friction", 200.0, 2400.0, 50.0],
	["air_acceleration", 100.0, 1600.0, 50.0],
	["turn_multiplier", 1.0, 4.0, 0.1],
	["jump_height", 20.0, 72.0, 1.0],
	["gravity", 600.0, 2600.0, 50.0],
	["fall_gravity", 600.0, 3000.0, 50.0],
	["max_fall_speed", 200.0, 900.0, 20.0],
	["jump_cut_multiplier", 0.0, 1.0, 0.05],
	["coyote_time", 0.0, 0.25, 0.01],
	["jump_buffer_time", 0.0, 0.30, 0.01],
	["apex_hang_time", 0.0, 0.20, 0.01],
	["land_squash", 1.0, 1.6, 0.05],
]

const TRAIL_FIELDS: Array = [
	["segment_count", 2.0, 14.0, 1.0],
	["arc_rise", 10.0, 60.0, 2.0],
	["lifetime", 0.5, 8.0, 0.25],
	["max_simultaneous", 1.0, 8.0, 1.0],
	["cooldown", 0.0, 1.0, 0.02],
	["formation_time", 0.0, 0.5, 0.02],
	["collapse_fall_speed", 150.0, 900.0, 20.0],
	["chain_window", 0.3, 3.0, 0.1],
]

## Valores de los .tres tal como venían en disco, capturados antes de aplicar nada.
## Sin esto, "restaurar valores por defecto" no tendría a qué volver: una vez
## sobrescrito el recurso en memoria, el original solo está aquí.
var _player_defaults: Dictionary = {}
var _trail_defaults: Dictionary = {}
var _fps_label: Label

func _ready() -> void:
	# Este nodo tiene que seguir contando FPS con el juego en pausa: parte de lo que
	# se mide aquí es cuánto cuesta tener un menú abierto encima del nivel.
	process_mode = Node.PROCESS_MODE_ALWAYS
	player_stats = load(PLAYER_STATS_PATH) as PlayerStats
	trail_stats = load(TRAIL_STATS_PATH) as TrailStats

	_capture_defaults()
	load_config()
	apply_all()

func _capture_defaults() -> void:
	if player_stats != null:
		for field: Array in PLAYER_FIELDS:
			_player_defaults[field[0]] = player_stats.get(field[0])
	if trail_stats != null:
		for field: Array in TRAIL_FIELDS:
			_trail_defaults[field[0]] = trail_stats.get(field[0])

# ---------------------------------------------------------------------------
# Acceso
# ---------------------------------------------------------------------------

## Comprueba el código. Devuelve true y desbloquea si acierta.
##
## Se compara el hash y no el texto para no tener el código en claro en el binario.
## Repito lo del encabezado: es un pestillo, no una cerradura.
func try_unlock(code: String) -> bool:
	if code.sha256_text() != PASSWORD_HASH:
		return false
	unlocked = true
	unlocked_changed.emit(true)
	return true

func lock() -> void:
	unlocked = false
	unlocked_changed.emit(false)

# ---------------------------------------------------------------------------
# Aplicación
# ---------------------------------------------------------------------------

## Vuelca los valores a donde tienen efecto. Se llama al arrancar y cada vez que se
## toca algo en la pantalla de desarrollador.
func apply_all() -> void:
	# Cero significa «sin override de desarrollo», no «borra la preferencia del
	# jugador». DevTools arranca después de Settings: asignar cero directamente aquí
	# anulaba los 30 FPS del perfil móvil justo después de aplicarlos.
	VideoSettings.apply_fps_limit()
	Engine.time_scale = clampf(time_scale, 0.1, 3.0)
	DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)
	_apply_hitboxes()
	_apply_fps_label()
	changed.emit()

## Las formas de colisión se dibujan cuando el árbol tiene `debug_collisions_hint`.
## Cambiarlo en caliente no redibuja lo que ya está en pantalla, así que además hay
## que pedir un redibujado a cada forma; sin eso, el interruptor solo parecía
## funcionar en los enemigos que aparecían después de activarlo.
func _apply_hitboxes() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	tree.debug_collisions_hint = show_hitboxes
	_redraw_shapes(tree.root)

func _redraw_shapes(node: Node) -> void:
	if node is CollisionShape2D or node is CollisionPolygon2D:
		(node as CanvasItem).queue_redraw()
	for child: Node in node.get_children():
		_redraw_shapes(child)

## Contador de FPS propio y no el overlay F3: este tiene que verse en el móvil, con
## el juego en marcha, y sobrevivir a los cambios de escena.
func _apply_fps_label() -> void:
	if not show_fps:
		if _fps_label != null:
			_fps_label.visible = false
		set_process(false)
		return

	if _fps_label == null:
		var layer: CanvasLayer = CanvasLayer.new()
		# Por encima del HUD y de los menús, por debajo del fundido: si un menú lo
		# tapase no serviría para medir el coste de abrir ese menú.
		layer.layer = 120
		add_child(layer)
		_fps_label = Label.new()
		_fps_label.label_settings = UiTheme.label_settings(8, Color(0.6, 1.0, 0.7))
		_fps_label.position = Vector2(2.0, 168.0)
		_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_fps_label)

	_fps_label.visible = true
	set_process(true)

func _process(_delta: float) -> void:
	if _fps_label == null or not show_fps:
		return
	_fps_label.text = "%d fps  %.1f ms" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0]

func set_value(section: StringName, key: String, value: Variant) -> void:
	match section:
		&"player":
			if player_stats != null:
				player_stats.set(key, value)
		&"trail":
			if trail_stats != null:
				trail_stats.set(key, value)
		_:
			set(key, value)
	apply_all()
	save_config()

## Restaura TODO a los valores de disco y borra la calibración guardada.
func reset_all() -> void:
	for key: String in _player_defaults:
		player_stats.set(key, _player_defaults[key])
	for key: String in _trail_defaults:
		trail_stats.set(key, _trail_defaults[key])

	require_all_crystals = true
	starting_lives = 3
	invincible = false
	enemy_speed = 1.0
	tide_speed = 1.0
	infinite_trails = false
	unlock_all_levels = false
	reminder_test_mode = false
	particles_enabled = true
	show_fps = false
	show_hitboxes = false
	fps_limit = 0
	time_scale = 1.0
	vsync_enabled = true

	if FileAccess.file_exists(CONFIG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG_PATH))
	apply_all()

# ---------------------------------------------------------------------------
# Persistencia
# ---------------------------------------------------------------------------

func save_config() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	for field: Array in PLAYER_FIELDS:
		cfg.set_value("player", field[0], player_stats.get(field[0]))
	for field: Array in TRAIL_FIELDS:
		cfg.set_value("trail", field[0], trail_stats.get(field[0]))

	cfg.set_value("rules", "require_all_crystals", require_all_crystals)
	cfg.set_value("rules", "starting_lives", starting_lives)
	cfg.set_value("rules", "invincible", invincible)
	cfg.set_value("rules", "enemy_speed", enemy_speed)
	cfg.set_value("rules", "tide_speed", tide_speed)
	cfg.set_value("rules", "infinite_trails", infinite_trails)
	cfg.set_value("rules", "unlock_all_levels", unlock_all_levels)
	cfg.set_value("rules", "reminder_test_mode", reminder_test_mode)

	cfg.set_value("video", "particles", particles_enabled)
	cfg.set_value("video", "show_fps", show_fps)
	cfg.set_value("video", "show_hitboxes", show_hitboxes)
	cfg.set_value("video", "fps_limit", fps_limit)
	cfg.set_value("video", "time_scale", time_scale)
	cfg.set_value("video", "vsync", vsync_enabled)

	var err: int = cfg.save(CONFIG_PATH)
	if err != OK:
		push_warning("DevTools: no se pudo guardar la calibracion (error %d)" % err)

func load_config() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return  # sin calibracion guardada: valen los .tres

	for field: Array in PLAYER_FIELDS:
		if cfg.has_section_key("player", field[0]):
			player_stats.set(field[0], cfg.get_value("player", field[0]))
	for field: Array in TRAIL_FIELDS:
		if cfg.has_section_key("trail", field[0]):
			trail_stats.set(field[0], cfg.get_value("trail", field[0]))

	require_all_crystals = cfg.get_value("rules", "require_all_crystals", require_all_crystals)
	starting_lives = int(cfg.get_value("rules", "starting_lives", starting_lives))
	invincible = cfg.get_value("rules", "invincible", invincible)
	enemy_speed = cfg.get_value("rules", "enemy_speed", enemy_speed)
	tide_speed = cfg.get_value("rules", "tide_speed", tide_speed)
	infinite_trails = cfg.get_value("rules", "infinite_trails", infinite_trails)
	unlock_all_levels = cfg.get_value("rules", "unlock_all_levels", unlock_all_levels)
	reminder_test_mode = cfg.get_value("rules", "reminder_test_mode", reminder_test_mode)

	particles_enabled = cfg.get_value("video", "particles", particles_enabled)
	show_fps = cfg.get_value("video", "show_fps", show_fps)
	show_hitboxes = cfg.get_value("video", "show_hitboxes", show_hitboxes)
	fps_limit = int(cfg.get_value("video", "fps_limit", fps_limit))
	time_scale = cfg.get_value("video", "time_scale", time_scale)
	vsync_enabled = cfg.get_value("video", "vsync", vsync_enabled)

# ---------------------------------------------------------------------------
# Consultas
# ---------------------------------------------------------------------------

## True si algún valor está fuera de su valor de disco. Lo usa la pantalla de
## desarrollador para avisar de que lo que se está jugando NO es el juego tal como
## se va a publicar, que es la forma más fácil de sacar conclusiones equivocadas.
func has_overrides() -> bool:
	for key: String in _player_defaults:
		if not _same(player_stats.get(key), _player_defaults[key]):
			return true
	for key: String in _trail_defaults:
		if not _same(trail_stats.get(key), _trail_defaults[key]):
			return true
	return (not require_all_crystals or starting_lives != 3 or invincible
			or not is_equal_approx(enemy_speed, 1.0)
			or not is_equal_approx(tide_speed, 1.0)
			or infinite_trails or unlock_all_levels or not particles_enabled
			or show_hitboxes or fps_limit != 0
			or not is_equal_approx(time_scale, 1.0))

func _same(a: Variant, b: Variant) -> bool:
	if a is float and b is float:
		return is_equal_approx(a as float, b as float)
	return a == b

func default_of(section: StringName, key: String) -> Variant:
	return _trail_defaults.get(key) if section == &"trail" else _player_defaults.get(key)
