extends Node
## Captura de la presentación del estudio en tres relaciones de aspecto.
##
## El requisito del encargo es que la imagen no se deforme, quede centrada y ocupe un
## espacio razonable en cualquier resolución. Las tres cosas son geometría, y la
## geometría se comprueba mirándola.
##
## Ejecutar:
##   godot --path . "res://tests/splash_screenshot.tscn"

const OUT_DIR: String = "res://docs/screenshots/splash"

const SHOTS := [
	{"w": 1280, "h": 720, "file": "/splash_16_9.png"},
	{"w": 1600, "h": 720, "file": "/splash_20_9.png"},
	{"w": 960, "h": 720, "file": "/splash_4_3.png"},
]

func _ready() -> void:
	if DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(OUT_DIR)) != OK:
		get_tree().quit(1)
		return

	var packed: PackedScene = load("res://scenes/ui/studio_splash.tscn") as PackedScene
	var failures: int = 0
	for shot: Dictionary in SHOTS:
		DisplayServer.window_set_size(Vector2i(int(shot["w"]), int(shot["h"])))
		await get_tree().process_frame
		await get_tree().process_frame

		var splash: Node = packed.instantiate()
		add_child(splash)
		# Se congela en el punto de sostenido: es el fotograma que hay que auditar, no
		# el fundido. Se para el proceso para que no cambie de escena a mitad de la
		# captura, que es lo que hacía fallar la primera versión.
		for _i in 4:
			await get_tree().process_frame
		splash.set_process(false)
		var logo: TextureRect = splash.get("_logo") as TextureRect
		if logo != null:
			logo.modulate.a = 1.0
		await get_tree().process_frame
		await RenderingServer.frame_post_draw

		var path: String = OUT_DIR + String(shot["file"])
		if get_viewport().get_texture().get_image().save_png(path) == OK:
			print("captura guardada en " + path)
		else:
			failures += 1
		splash.queue_free()
		await get_tree().process_frame

	get_tree().quit(1 if failures > 0 else 0)
