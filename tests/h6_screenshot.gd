extends Node
## Capturas de los niveles nuevos y del jefe, para QA visual.
##
## Ejecutar (SIN --headless):
##   godot --path . "res://tests/h6_screenshot.tscn"

const CAMERA_SETTLE: int = 60

## level_id, posición del jugador, archivo y potenciadores a conceder.
const SHOTS: Array[Dictionary] = [
	{"level": &"level_02", "at": Vector2(200.0, 224.0), "file": "res://builds/h6_wind.png",
		"powerups": []},
	{"level": &"level_03", "at": Vector2(200.0, 224.0), "file": "res://builds/h6_slide.png",
		"powerups": []},
	{"level": &"level_04", "at": Vector2(200.0, 256.0), "file": "res://builds/h6_lowgrav.png",
		"powerups": [PowerupSystem.Kind.TRAIL_LONGER, PowerupSystem.Kind.SHIELD]},
	{"level": &"level_05", "at": Vector2(200.0, 300.0), "file": "res://builds/h6_tide.png",
		"powerups": []},
	{"level": &"level_06", "at": Vector2(200.0, 224.0), "file": "res://builds/h6_dark.png",
		"powerups": []},
	{"level": &"level_07", "at": Vector2(200.0, 224.0), "file": "res://builds/h6_platforms.png",
		"powerups": []},
	{"level": &"level_07", "at": Vector2(1200.0, 420.0),
		"file": "res://builds/h6_platforms_mid.png", "powerups": []},
	{"level": &"level_08", "at": Vector2(200.0, 224.0), "file": "res://builds/h6_fast.png",
		"powerups": []},
	{"level": &"level_09", "at": Vector2(60.0, 160.0), "file": "res://builds/h6_boss.png",
		"powerups": []},
]

var _level: Node2D
var _failures: int = 0

func _ready() -> void:
	for shot: Dictionary in SHOTS:
		await _capture(shot)
	get_tree().quit(1 if _failures > 0 else 0)

func _capture(shot: Dictionary) -> void:
	if _level != null and is_instance_valid(_level):
		_level.queue_free()
		await _wait(4)

	var config: LevelConfig = null
	if GameManager.sequence != null:
		config = GameManager.sequence.get_level(
				GameManager.sequence.index_of(shot["level"]))
	if config == null:
		print("ERROR: no existe %s" % shot["level"])
		_failures += 1
		return

	GameManager.pending_level_config = config
	_level = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Node2D
	add_child(_level)
	await _wait(24)

	var player: Player = _level.call(&"get_player") as Player
	var powerups: PowerupSystem = _level.call(&"get_powerup_system") as PowerupSystem
	if player == null:
		print("ERROR: %s no expone jugador" % shot["level"])
		_failures += 1
		return

	for kind: int in (shot["powerups"] as Array):
		powerups.grant(kind)

	player.global_position = shot["at"]
	player.velocity = Vector2.ZERO
	await _wait(CAMERA_SETTLE)
	player.global_position = shot["at"]
	player.velocity = Vector2.ZERO
	await _wait(6)

	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = String(shot["file"])
	if image.save_png(path) == OK:
		print("captura guardada en %s" % path)
	else:
		print("ERROR al guardar %s" % path)
		_failures += 1

func _wait(frames: int) -> void:
	for _i: int in frames:
		if not is_inside_tree():
			return
		await get_tree().physics_frame
