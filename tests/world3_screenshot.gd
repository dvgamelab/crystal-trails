extends Node
## Capturas del Mundo 3 para auditar la coherencia visual del bioma.
##
## Existe por un motivo concreto: la sonda comprueba que cada capa está horneada y
## que mide lo que debe, y aun así el mundo puede estar lleno de piezas del hielo.
## Un PNG del tamaño correcto en la ruta correcta pasa todas las comprobaciones
## automáticas y sigue pudiendo ser azul. Esto hay que mirarlo con los ojos.
##
## Ejecutar:
##   godot --path . "res://tests/world3_screenshot.tscn"

const OUT_DIR: String = "res://docs/screenshots/volcano_world"

const SHOTS := [
	{"level": 0, "x": 180.0, "file": "/volcano_01_intro.png"},
	{"level": 1, "x": 900.0, "file": "/volcano_02_crust.png"},
	{"level": 3, "x": 700.0, "file": "/volcano_04_sulfur.png"},
	{"level": 5, "x": 760.0, "file": "/volcano_06_ceiling.png"},
	{"level": 6, "x": 620.0, "file": "/volcano_07_ash.png"},
	{"level": 7, "x": 900.0, "file": "/volcano_08_bombs.png"},
	{"level": 8, "x": 900.0, "file": "/volcano_09_everything.png"},
	{"level": 9, "x": 320.0, "file": "/volcano_10_boss.png"},
]

func _ready() -> void:
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(OUT_DIR))
	if directory_error != OK:
		push_error("no se pudo crear %s: %d" % [OUT_DIR, directory_error])
		get_tree().quit(1)
		return
	var video_snapshot: Dictionary = {
		"quality": Settings.quality,
		"parallax_enabled": Settings.parallax_enabled,
		"particle_intensity": Settings.particle_intensity,
		"crt_enabled": Settings.crt_enabled,
		"scanlines_enabled": Settings.scanlines_enabled,
	}
	Settings.quality = VideoSettings.Quality.ULTRA
	Settings.parallax_enabled = true
	Settings.particle_intensity = 1.0
	Settings.crt_enabled = false
	Settings.scanlines_enabled = false
	EventBus.settings_changed.emit(&"video")
	await get_tree().process_frame

	var world := load("res://resources/levels/world_volcano.tres") as LevelSequence
	var failures: int = 0
	for shot: Dictionary in SHOTS:
		GameManager.pending_level_config = world.get_level(int(shot["level"]))
		var level := (load("res://scenes/levels/level.tscn") as PackedScene).instantiate()
		add_child(level)
		for _i in 18:
			await get_tree().physics_frame
		var player := level.get_player() as Player
		player.global_position.x = float(shot["x"])
		if shot.has("y"):
			player.global_position.y = float(shot["y"])
		player.velocity = Vector2.ZERO
		for _i in 18:
			await get_tree().physics_frame
		player.global_position.x = float(shot["x"])
		if shot.has("y"):
			player.global_position.y = float(shot["y"])
		player.velocity = Vector2.ZERO
		for _i in 4:
			await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		var output_path: String = OUT_DIR + String(shot["file"])
		var save_error: Error = get_viewport().get_texture().get_image().save_png(
				output_path)
		if save_error == OK:
			print("captura guardada en " + output_path)
		else:
			failures += 1
			push_error("no se pudo guardar %s: %d" % [output_path, save_error])
		level.queue_free()
		await get_tree().process_frame
	Settings.quality = int(video_snapshot["quality"])
	Settings.parallax_enabled = bool(video_snapshot["parallax_enabled"])
	Settings.particle_intensity = float(video_snapshot["particle_intensity"])
	Settings.crt_enabled = bool(video_snapshot["crt_enabled"])
	Settings.scanlines_enabled = bool(video_snapshot["scanlines_enabled"])
	EventBus.settings_changed.emit(&"video")
	await get_tree().process_frame
	get_tree().quit(1 if failures > 0 else 0)
