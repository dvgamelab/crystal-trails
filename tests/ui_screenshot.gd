extends Node
## Capturas de las pantallas de interfaz, para QA visual.
##
## Ejecutar (SIN --headless):
##   godot --path . "res://tests/ui_screenshot.tscn"

var _failures: int = 0

## Copia de la partida real, para devolverla tal cual estaba al terminar.
var _original_save: Dictionary = {}

func _ready() -> void:
	_seed_progress()
	await _capture_title_screens()
	await _capture_in_level_screens()
	await _capture_transitions()
	_restore_progress()
	get_tree().quit(1 if _failures > 0 else 0)


## Devuelve la partida a como estaba y la escribe, deshaciendo lo que haya guardado
## `complete_level()` durante las capturas.
func _restore_progress() -> void:
	if _original_save.is_empty():
		return
	var data: Dictionary = SaveSystem.get_data()
	data.clear()
	data.merge(_original_save)
	SaveSystem.save_game()
	print("partida restaurada")

## Progreso de mentira, solo en memoria, para que las capturas enseñen la pantalla LLENA.
##
## Sin esto la selección de nivel sale con un nivel desbloqueado y ninguna medalla, y una
## captura así no sirve para juzgar la maquetación: no se ve si el tiempo y la cadena caben
## al lado del nombre, ni si las tres medallas se distinguen entre sí.
##
## SE GUARDA COPIA Y SE RESTAURA AL FINAL, y esto no es precaución de más: la primera
## versión de esta función decía en un comentario «se escribe en memoria y no se guarda», y
## era mentira. `GameManager.complete_level()` —que esta misma herramienta llama para
## capturar el panel de resultados— escribe el save entero, con el progreso falso dentro.
##
## El resultado fue que la partida del disco quedó con 6 niveles desbloqueados y 5 récords
## inventados, y dos sondas empezaron a fallar sin que hubiera nada malo en el código que
## comprobaban. Una herramienta de QA que altera el estado del que la ejecuta convierte los
## fallos en fantasmas: se pasa el rato buscando el error en el sitio equivocado.
##
## Un comentario no impide escribir en disco. Una copia sí.
func _seed_progress() -> void:
	var data: Dictionary = SaveSystem.get_data()
	# Copia PROFUNDA: con una superficial, los diccionarios de dentro seguirían siendo los
	# mismos objetos y restaurar no desharía nada.
	_original_save = data.duplicate(true)
	var progress: Dictionary = data["progress"] as Dictionary
	progress["unlocked_levels"] = 6
	(data["currency"] as Dictionary)["fragments"] = 100
	var appearance: Dictionary = data["appearance"] as Dictionary
	appearance["selected_character"] = "nia"
	appearance["selected_tunic"] = "amethyst"
	appearance["selected_accessory"] = "scarf"
	appearance["unlocked_characters"] = ["timy", "nia", "forest_guardian"]
	appearance["unlocked_cosmetics"] = [
		"tunic:aqua", "tunic:amethyst", "accessory:none", "accessory:scarf",
	]
	var records: Dictionary = data["records"] as Dictionary
	# Tiempos elegidos para que salgan las tres medallas: por debajo del 75 % del par, justo
	# dentro del par, y pasado.
	var sequence: LevelSequence = GameManager.sequence
	var samples: Array[float] = [0.5, 0.7, 0.95, 1.4, 0.6]
	for i: int in mini(samples.size(), sequence.size()):
		var config: LevelConfig = sequence.get_level(i)
		if config == null:
			continue
		records[String(config.level_id)] = {
			"time": config.par_time * samples[i],
			"chain": 3 + i * 2,
			"score": 4200 + i * 900,
		}

func _capture_title_screens() -> void:
	var root: Node = (load("res://scenes/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(root)
	await _wait(12)

	var title: TitleScreen = root.get_node("TitleScreen") as TitleScreen
	await _save("res://builds/ui_title.png")

	var select: LevelSelect = root.get_node("LevelSelect") as LevelSelect
	title.visible = false
	select.open()
	await _wait(6)
	await _save("res://builds/ui_level_select.png")
	select.close()

	var options: OptionsMenu = root.get_node("OptionsMenu") as OptionsMenu
	options.open()
	await _wait(6)
	await _save("res://builds/ui_options.png")
	options._show_page(OptionsMenu.Page.CONTROLS)
	await _wait(6)
	await _save("res://builds/ui_options_controls.png")
	options._show_page(OptionsMenu.Page.KEYS)
	await _wait(6)
	await _save("res://builds/ui_options_keys.png")
	options.close()

	var records: RecordsScreen = root.get_node("RecordsScreen") as RecordsScreen
	records.open()
	await _wait(6)
	await _save("res://builds/ui_records.png")
	records.close()

	var characters: CharacterScreen = root.get_node("CharacterScreen") as CharacterScreen
	characters.open()
	await _wait(8)
	await _save("res://builds/ui_personalization.png")
	characters.close()

	var credits: CreditsScreen = root.get_node("CreditsScreen") as CreditsScreen
	credits.open()
	await _wait(6)
	await _save("res://builds/ui_credits.png")
	credits.close()

	root.queue_free()
	await _wait(6)

func _capture_in_level_screens() -> void:
	GameManager.pending_level_config = GameManager.sequence.get_level(0)
	var level: Node2D = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Node2D
	add_child(level)
	await _wait(24)

	var touch: TouchControls = level.call(&"get_touch_controls") as TouchControls
	if touch != null:
		touch.set_forced(true)
	await _wait(10)
	await _save("res://builds/ui_hud.png")

	var pause: PauseMenu = level.call(&"get_pause_menu") as PauseMenu
	pause.open()
	await _wait(8)
	await _save("res://builds/ui_pause.png")
	pause.close()
	await _wait(4)

	# Resultados con datos creíbles: un panel vacío no dice si la maquetación vale.
	GameManager.add_score(6480)
	GameManager.add_fragments(23)
	GameManager.complete_level()
	await _wait(12)
	await _save("res://builds/ui_results.png")

## Las tres cortinillas congeladas a mitad de camino.
##
## Una transición dura 0,26 s, así que no se puede juzgar viéndola pasar: hay que pararla.
## Se fija el avance a la mitad, que es donde se ve si la disolución trama de verdad y si
## el iris sale redondo o aovado.
func _capture_transitions() -> void:
	for style: int in [GameManager.TransitionStyle.FADE,
			GameManager.TransitionStyle.DISSOLVE, GameManager.TransitionStyle.IRIS]:
		GameManager.set_transition_style(style)
		GameManager._set_transition_progress(0.5)
		await _wait(2)
		await _save("res://builds/ui_transition_%d.png" % style)
	GameManager._set_transition_progress(0.0)
	await _wait(2)

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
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
