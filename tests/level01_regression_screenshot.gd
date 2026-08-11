extends Node
## Captura dirigida de las regresiones visuales señaladas por el tester en mapa 1.
##
## Ejecutar SIN --headless:
##   godot --path . res://tests/level01_regression_screenshot.tscn

const CAMERA_SETTLE_FRAMES: int = 70
const TRAIL_SETTLE_FRAMES: int = 16
const OUTPUT_PATH: String = "res://builds/level01_trail_front.png"

var _failures: int = 0

func _ready() -> void:
	if GameManager.sequence != null:
		GameManager.pending_level_config = GameManager.sequence.get_level(0)

	var packed := load("res://scenes/levels/level.tscn") as PackedScene
	if packed == null:
		push_error("No se pudo cargar el mapa 1")
		get_tree().quit(1)
		return

	var level := packed.instantiate() as Node2D
	add_child(level)
	await _wait(24)

	var player := level.call(&"get_player") as Player
	var trails := level.call(&"get_trail_system") as TrailSystem
	var touch := level.call(&"get_touch_controls") as TouchControls
	if player == null or trails == null:
		push_error("El mapa 1 no expone jugador y TrailSystem")
		get_tree().quit(1)
		return
	if touch != null:
		touch.set_forced(false)

	# La torre concentra los tres defectos del informe: plataformas authored,
	# cristales y un arco que antes quedaba oculto bajo AuthoredForeground.
	var audit_position := Vector2(2360.0, 384.0)
	player.global_position = audit_position
	player.velocity = Vector2.ZERO
	await _wait(CAMERA_SETTLE_FRAMES)
	player.global_position = audit_position
	player.velocity = Vector2.ZERO

	trails.clear_all()
	if not trails.create_trail(player.global_position, 1):
		push_error("No se pudo crear el sendero de auditoría")
		_failures += 1
	await _wait(TRAIL_SETTLE_FRAMES)
	await _save(OUTPUT_PATH)

	get_tree().quit(1 if _failures > 0 else 0)

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(path)
	if error == OK:
		print("captura guardada en %s" % path)
	else:
		push_error("No se pudo guardar %s: %d" % [path, error])
		_failures += 1

func _wait(frames: int) -> void:
	for _frame: int in frames:
		await get_tree().physics_frame
