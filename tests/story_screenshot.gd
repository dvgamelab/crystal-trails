extends Node
## Capturas de la pantalla de historia en varias relaciones de aspecto.
##
## Existe porque el fallo que se estaba arreglando no lo veía ninguna comprobación:
## la viñeta se colocaba a 320 px de ancho fijo y el panel de texto empezaba 20 px por
## encima de donde acababa el dibujo. Nada de eso rompe nada —la pantalla abre, el
## texto se lee, los botones funcionan—, así que solo se ve mirándola. Y hay que
## mirarla en varios anchos, porque el error solo aparecía fuera de 16:9.
##
## Ejecutar:
##   godot --path . "res://tests/story_screenshot.tscn"

const OUT_DIR: String = "res://docs/screenshots/story"

const SHOTS := [
	{"w": 1280, "h": 720, "chapter": &"forest", "file": "/story_forest_16_9.png"},
	{"w": 1600, "h": 720, "chapter": &"ice", "file": "/story_ice_20_9.png"},
	{"w": 1680, "h": 720, "chapter": &"volcano", "file": "/story_volcano_21_9.png"},
	{"w": 1280, "h": 720, "chapter": &"", "file": "/story_intro_16_9.png"},
]

func _ready() -> void:
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(OUT_DIR))
	if directory_error != OK:
		push_error("no se pudo crear %s: %d" % [OUT_DIR, directory_error])
		get_tree().quit(1)
		return

	var packed: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	var failures: int = 0
	for shot: Dictionary in SHOTS:
		DisplayServer.window_set_size(Vector2i(int(shot["w"]), int(shot["h"])))
		await get_tree().process_frame
		await get_tree().process_frame

		var root: Node = packed.instantiate()
		add_child(root)
		for _i in 8:
			await get_tree().process_frame

		var story: StoryScreen = root.get_node_or_null("StoryScreen") as StoryScreen
		if story == null:
			failures += 1
			push_error("no hay StoryScreen en la escena de título")
			root.queue_free()
			continue

		var chapter: StringName = StringName(str(shot["chapter"]))
		if chapter == &"":
			story.open()
		else:
			var entry: Dictionary = ResultsPanel.EPILOGUES[chapter] as Dictionary
			var pages: Array[StringName] = []
			pages.assign(entry["pages"] as Array)
			story.play_chapter(pages, [], String(entry.get("image", "")))
		for _i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw

		var path: String = OUT_DIR + String(shot["file"])
		if get_viewport().get_texture().get_image().save_png(path) == OK:
			print("captura guardada en " + path)
		else:
			failures += 1
			push_error("no se pudo guardar " + path)
		root.queue_free()
		await get_tree().process_frame

	get_tree().quit(1 if failures > 0 else 0)
