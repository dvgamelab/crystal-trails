extends Node
## Capturas de la tanda CT: modo desarrollador, intro y lo que cambió de aspecto.
##
## Ejecutar (SIN --headless: el renderizador nulo daría imágenes vacías):
##   godot --path . "res://tests/ct_screenshot.tscn"
##
## Desde CT04 las capturas salen a la resolución de la VENTANA (1280x720) y no a
## 320x180, porque el modo de estirado pasó a canvas_items. Eso es justo lo que hace
## que estas imágenes sirvan para juzgar la tipografía: antes el texto salía
## rasterizado a 8 px y ampliado, y no había forma de distinguir un problema de
## fuente de un problema de escalado.

var _failures: int = 0

func _ready() -> void:
	await _shot_dev_mode()
	await _shot_story()
	await _shot_crystal_gate()
	await _shot_game_over()
	get_tree().quit(1 if _failures > 0 else 0)

## La pantalla que no existía: al quedarse sin vidas el nivel se reiniciaba solo.
func _shot_game_over() -> void:
	GameManager.pending_level_config = GameManager.sequence.get_level(0)
	var level: Node2D = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Node2D
	add_child(level)
	await _wait(30)

	GameManager.add_score(2350)
	GameManager.add_fragments(6)
	GameManager.set_state(GameManager.GameState.GAME_OVER)
	await _wait(12)
	await _save("res://builds/ct_game_over.png")

	var over: GameOverPanel = level.get_node_or_null("GameOverPanel") as GameOverPanel
	if over != null:
		over._close_and_resume()
	await _wait(4)
	level.queue_free()
	await _wait(6)

# ---------------------------------------------------------------------------
# Modo desarrollador
# ---------------------------------------------------------------------------

func _shot_dev_mode() -> void:
	var title: Node = await _open_title()
	var dev: DevScreen = title.get_node_or_null("DevScreen") as DevScreen
	if dev == null:
		print("ERROR: el título no contiene DevScreen")
		_failures += 1
		return

	# Bloqueado: el teclado numérico.
	DevTools.lock()
	dev.open()
	await _wait(6)
	await _save("res://builds/ct_dev_locked.png")

	# Con dos cifras metidas, para que se vea el enmascarado.
	dev._type("8")
	dev._type("4")
	await _wait(4)
	await _save("res://builds/ct_dev_typing.png")

	# Código completo -> menú principal.
	dev._type("6")
	dev._type("9")
	await _wait(6)
	await _save("res://builds/ct_dev_main.png")

	# Una página de calibración con valores y steppers.
	dev._show_page(DevScreen.Page.MOVEMENT)
	await _wait(6)
	await _save("res://builds/ct_dev_movement.png")

	# Reglas: es donde vive el interruptor de CT05.
	dev._show_page(DevScreen.Page.RULES)
	await _wait(6)
	await _save("res://builds/ct_dev_rules.png")

	# Diagnóstico en vivo.
	dev._show_page(DevScreen.Page.DIAGNOSTICS)
	await _wait(20)
	await _save("res://builds/ct_dev_diagnostics.png")

	dev.close()
	title.queue_free()
	await _wait(6)

# ---------------------------------------------------------------------------
# Intro
# ---------------------------------------------------------------------------

func _shot_story() -> void:
	var title: Node = await _open_title()
	var story: StoryScreen = title.get_node_or_null("StoryScreen") as StoryScreen
	if story == null:
		print("ERROR: el título no contiene StoryScreen")
		_failures += 1
		return

	story.open()
	await _wait(8)
	await _save("res://builds/ct_story_1.png")

	# Última página: cambia el botón principal a "Jugar".
	for i: int in StoryScreen.PAGES.size() - 1:
		story._advance()
		await _wait(4)
	await _wait(6)
	await _save("res://builds/ct_story_last.png")

	story.close()
	title.queue_free()
	await _wait(6)

# ---------------------------------------------------------------------------
# Puerta de cristales
# ---------------------------------------------------------------------------

## Lo que hay que poder juzgar aquí: que se entiende POR QUÉ no se puede salir. Un
## portal apagado y un contador 0/7 en la esquina, o la regla parece un bug.
func _shot_crystal_gate() -> void:
	DevTools.require_all_crystals = true
	GameManager.pending_level_config = GameManager.sequence.get_level(0)
	var level: Node2D = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Node2D
	add_child(level)
	await _wait(30)

	var player: Player = level.call(&"get_player") as Player
	var goal: LevelGoal = level.call(&"get_goal") as LevelGoal
	if player == null or goal == null:
		print("ERROR: el nivel no expone jugador o meta")
		_failures += 1
		level.queue_free()
		return

	# Junto a la salida cerrada, con el contador a 0/7.
	player.global_position = goal.global_position + Vector2(-40.0, 0.0)
	player.velocity = Vector2.ZERO
	await _wait(60)
	player.global_position = goal.global_position + Vector2(-40.0, 0.0)
	player.velocity = Vector2.ZERO
	await _wait(6)
	await _save("res://builds/ct_gate_locked.png")

	# Y abierta, con 7/7.
	DevTools.invincible = true
	var crystals: Array = level.call(&"get_crystals")
	for i: int in crystals.size():
		var crystal: Pickup = crystals[i] as Pickup
		if crystal == null:
			continue
		player.global_position = crystal.global_position
		player.velocity = Vector2.ZERO
		await _wait(8)
	DevTools.invincible = false

	player.global_position = goal.global_position + Vector2(-40.0, 0.0)
	player.velocity = Vector2.ZERO
	await _wait(60)
	player.global_position = goal.global_position + Vector2(-40.0, 0.0)
	player.velocity = Vector2.ZERO
	await _wait(6)
	await _save("res://builds/ct_gate_open.png")

	level.queue_free()
	await _wait(6)

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _open_title() -> Node:
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	var title: Node = scene.instantiate()
	add_child(title)
	await _wait(8)
	return title

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: int = image.save_png(path)
	if err == OK:
		print("captura guardada en %s (%dx%d)" % [path, image.get_width(), image.get_height()])
	else:
		print("ERROR al guardar %s: %d" % [path, err])
		_failures += 1

func _wait(frames: int) -> void:
	for _i: int in frames:
		if not is_inside_tree():
			return
		await get_tree().physics_frame
