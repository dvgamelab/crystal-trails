extends Node
## Capturas de pantalla automatizadas para QA visual.
##
## Ejecutar (SIN --headless: el modo headless usa un renderizador nulo y la
## textura saldría vacía):
##   godot --path . "res://tests/screenshot.tscn"
##   godot --path . "res://tests/screenshot.tscn" -- --overlay
##
## Deja las imágenes en builds/ (carpeta ignorada por git):
##   gym_shot.png   vista general con el jugador de pie sobre un sendero
##   gym_chain.png  un colapso en marcha sobre los muñecos, con la cadena
##
## Las escenas se componen por API en lugar de simulando pulsaciones: así el
## encuadre es idéntico en cada ejecución y las capturas sirven para comparar
## antes y después de un cambio de arte.

const SHOT_TRAIL: String = "res://builds/gym_shot.png"
const SHOT_CHAIN: String = "res://builds/gym_chain.png"
const SHOT_TOUCH: String = "res://builds/gym_touch.png"
const SHOT_SETTINGS: String = "res://builds/gym_settings.png"

## Suelo llano con decorado alrededor: buena composición para la vista general.
const TRAIL_SPOT: Vector2 = Vector2(400.0, 272.0)
## Suelo del pozo, justo a la izquierda de la fila de muñecos.
const CHAIN_SPOT: Vector2 = Vector2(940.0, 272.0)
## Frames para que la cámara acabe de converger tras un teleport.
const CAMERA_SETTLE: int = 70

var _gym: Node2D
var _player: Player
var _trails: TrailSystem
var _failures: int = 0

func _ready() -> void:
	_gym = (load("res://scenes/levels/gym.tscn") as PackedScene).instantiate() as Node2D
	add_child(_gym)

	await _wait(30)
	_player = _gym.call(&"get_player") as Player
	_trails = _gym.call(&"get_trail_system") as TrailSystem
	if _player == null or _trails == null:
		print("ERROR: el gym no expone jugador o sistema de senderos")
		get_tree().quit(1)
		return

	# Por defecto las tomas salen limpias: en 320x180 el overlay tapa medio
	# encuadre y no se puede juzgar el arte. Con `-- --overlay` se incluye.
	var overlay: CanvasLayer = _gym.get_node_or_null("DebugOverlay") as CanvasLayer
	if overlay != null:
		overlay.visible = OS.get_cmdline_user_args().has("--overlay")

	await _capture_trail_shot()
	await _capture_chain_shot()
	await _capture_touch_shot()
	await _capture_settings_shot()

	get_tree().quit(1 if _failures > 0 else 0)

## Vista general: el jugador de pie sobre un sendero de cristal.
func _capture_trail_shot() -> void:
	_trails.clear_all()
	_player.global_position = TRAIL_SPOT
	_player.velocity = Vector2.ZERO
	await _wait(CAMERA_SETTLE)

	_trails.create_trail(TRAIL_SPOT, 1)
	await _wait(20)   # dejar que el arco termine de materializarse

	# Sobre el PRIMER segmento, no sobre el vértice: así el arco queda entero a la
	# derecha del jugador y se ve la forma del sendero, que es lo que hay que
	# poder juzgar en la captura.
	var trail: Trail = _first_trail()
	if trail != null:
		var first: TrailSegment = trail.segments[0]
		_player.global_position = Vector2(first.global_position.x, first.global_position.y - 4.0)
		_player.velocity = Vector2.ZERO
	await _wait(14)

	await _save(SHOT_TRAIL)

## El colapso: segmentos cayendo sobre los muñecos y la cadena en pantalla.
func _capture_chain_shot() -> void:
	_trails.clear_all()
	_player.global_position = CHAIN_SPOT
	_player.velocity = Vector2.ZERO
	await _wait(CAMERA_SETTLE)

	_trails.create_trail(CHAIN_SPOT, 1)
	await _wait(14)

	var trail: Trail = _first_trail()
	if trail == null:
		print("ERROR: no se pudo crear el sendero sobre los muñecos")
		_failures += 1
		return

	_trails.collapse_under(trail.segments[0])
	# Momento elegido a mano: la cascada ya ha desprendido varios segmentos, los
	# primeros impactos han salido y los números flotantes están visibles.
	await _wait(22)

	await _save(SHOT_CHAIN)

## Controles táctiles tal como se verán en el móvil. El jugador se pone sobre un
## sendero para que aparezca también el botón contextual de derrumbar.
func _capture_touch_shot() -> void:
	var touch: TouchControls = _gym.call(&"get_touch_controls") as TouchControls
	if touch == null:
		print("ERROR: el gym no expone TouchControls")
		_failures += 1
		return

	touch.set_forced(true)
	_trails.clear_all()
	_player.global_position = TRAIL_SPOT
	_player.velocity = Vector2.ZERO
	await _wait(CAMERA_SETTLE)

	_trails.create_trail(TRAIL_SPOT, 1)
	await _wait(20)
	var trail: Trail = _first_trail()
	if trail != null:
		var apex: TrailSegment = _highest_segment(trail)
		_player.global_position = Vector2(apex.global_position.x, apex.global_position.y - 4.0)
		_player.velocity = Vector2.ZERO
	await _wait(16)

	await _save(SHOT_TOUCH)

## Panel de personalización de §5.3.
func _capture_settings_shot() -> void:
	var panel: OptionsMenu = _gym.call(&"get_options_menu") as OptionsMenu
	if panel == null:
		print("ERROR: el gym no expone OptionsMenu")
		_failures += 1
		return

	panel.open()
	await _wait(10)
	await _save(SHOT_SETTINGS)
	panel.close()

func _save(path: String) -> void:
	# Sin esperar al post-draw la textura del viewport puede estar sin escribir.
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: int = image.save_png(path)
	if err == OK:
		print("captura guardada en %s (%dx%d)" % [path, image.get_width(), image.get_height()])
	else:
		print("ERROR al guardar %s: %d" % [path, err])
		_failures += 1

func _first_trail() -> Trail:
	var trails: Array[Trail] = _trails.get_trails()
	return null if trails.is_empty() else trails[0]

func _highest_segment(trail: Trail) -> TrailSegment:
	var best: TrailSegment = trail.segments[0]
	for segment: TrailSegment in trail.segments:
		if segment.global_position.y < best.global_position.y:
			best = segment
	return best

func _wait(frames: int) -> void:
	for _i: int in frames:
		await get_tree().physics_frame
