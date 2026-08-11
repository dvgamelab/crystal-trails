extends Node
## Capturas del nivel 1 para QA visual.
##
## Ejecutar (SIN --headless):
##   godot --path . "res://tests/level_screenshot.tscn"
##
## Deja las imágenes en builds/. Las escenas se componen por API para que el
## encuadre sea idéntico en cada ejecución y las capturas sirvan para comparar
## antes y después de un cambio.

const CAMERA_SETTLE: int = 70

## Cada toma: archivo, posición del jugador y si se fuerzan los controles.
const SHOTS: Array[Dictionary] = [
	# Coordenadas DOBLADAS tras la migración a tiles de 32 px.
	#
	# Se quedaron en la escala vieja y las capturas dejaron de enseñar lo que su nombre
	# dice: `level_start` encuadraba media columna de tierra en lugar del punto de
	# aparición, y `level_wall` no llegaba al muro. Una captura de QA que miente es peor
	# que no tenerla, porque se usa para decidir.
	{"file": "res://builds/level_start.png", "at": Vector2(112.0, 512.0), "touch": false},
	{"file": "res://builds/level_wall.png", "at": Vector2(720.0, 512.0), "touch": false},
	{"file": "res://builds/level_enemies.png", "at": Vector2(1580.0, 512.0), "touch": false},
	{"file": "res://builds/level_climb.png", "at": Vector2(2360.0, 384.0), "touch": false},
	{"file": "res://builds/level_hud.png", "at": Vector2(240.0, 512.0), "touch": true},
]

var _level: Node2D
var _player: Player
var _failures: int = 0

func _ready() -> void:
	_level = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Node2D
	add_child(_level)
	await _wait(24)

	_player = _level.call(&"get_player") as Player
	if _player == null:
		print("ERROR: el nivel no expone jugador")
		get_tree().quit(1)
		return

	var touch: TouchControls = _level.call(&"get_touch_controls") as TouchControls

	for shot: Dictionary in SHOTS:
		if touch != null:
			touch.set_forced(bool(shot["touch"]))
		_player.global_position = shot["at"]
		_player.velocity = Vector2.ZERO
		await _wait(CAMERA_SETTLE)
		# Recolocar tras el asentamiento: la gravedad puede haberlo movido.
		_player.global_position = shot["at"]
		_player.velocity = Vector2.ZERO
		await _wait(4)
		await _save(String(shot["file"]))

	if touch != null:
		touch.set_forced(false)

	# Resultados: se fuerza el fin de nivel para poder ver el panel.
	GameManager.add_score(4200)
	GameManager.add_fragments(11)
	GameManager.complete_level()
	await _wait(12)
	await _save("res://builds/level_results.png")

	get_tree().quit(1 if _failures > 0 else 0)

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: int = image.save_png(path)
	if err == OK:
		print("captura guardada en %s" % path)
	else:
		print("ERROR al guardar %s: %d" % [path, err])
		_failures += 1

func _wait(frames: int) -> void:
	for _i: int in frames:
		if not is_inside_tree():
			return
		await get_tree().physics_frame
