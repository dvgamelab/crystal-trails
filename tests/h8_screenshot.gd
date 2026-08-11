extends Node
## Capturas del pulido de H8 para QA visual.
##
## Ejecutar (SIN --headless: el renderizador nulo daría imágenes vacías):
##   godot --path . "res://tests/h8_screenshot.tscn"
##
## Deja las imágenes en builds/. La sonda h8_probe ya comprueba que los efectos
## SALEN; esto es para comprobar que se VEN bien, que es lo único que no se puede
## medir con un número. Cada toma se compone por API para que el encuadre sea
## idéntico entre ejecuciones y las imágenes sirvan para comparar antes y después.

const CAMERA_SETTLE: int = 60

var _level: Node2D
var _player: Player
var _fx: FxPool
var _failures: int = 0

func _ready() -> void:
	# Save del tutorial en blanco: si estuviese aprendido, las zonas no existirían y
	# la captura del aviso saldría vacía sin avisar de nada.
	(SaveSystem.get_data()["tutorial"] as Dictionary).clear()

	await _shot_hint()
	await _shot_fx()
	await _shot_time_attack()
	await _shot_fade()

	get_tree().quit(1 if _failures > 0 else 0)

# ---------------------------------------------------------------------------
# Tomas
# ---------------------------------------------------------------------------

## El aviso del tutorial: el icono del botón flotando sobre el muro de 3 tiles que
## el salto no alcanza. Sin texto (§6.4).
func _shot_hint() -> void:
	await _open_level(false)
	if _player == null:
		return

	var hints: Array[HintZone] = _level.call(&"get_hints") as Array[HintZone]
	if hints.is_empty():
		print("ERROR: el nivel no tiene zonas de tutorial")
		_failures += 1
		return

	for zone: HintZone in hints:
		if zone.action != HintZone.Action.TRAIL:
			continue
		# Al pie de la zona, mirando al muro.
		_player.global_position = zone.global_position + Vector2(-8.0, 24.0)
		_player.velocity = Vector2.ZERO
		await _wait(CAMERA_SETTLE)
		_player.global_position = zone.global_position + Vector2(-8.0, 24.0)
		_player.velocity = Vector2.ZERO
		# El icono late: se espera a que el desvanecido haya llegado arriba.
		await _wait(20)
		await _save("res://builds/h8_hint_trail.png")

	for zone: HintZone in hints:
		if zone.action != HintZone.Action.COLLAPSE:
			continue
		_player.global_position = zone.global_position + Vector2(-24.0, 24.0)
		_player.velocity = Vector2.ZERO
		await _wait(CAMERA_SETTLE)
		_player.global_position = zone.global_position + Vector2(-24.0, 24.0)
		_player.velocity = Vector2.ZERO
		await _wait(20)
		await _save("res://builds/h8_hint_collapse.png")

	_close_level()
	await _wait(6)

## Polvo, destellos y fogonazo. Se disparan por señal, igual que en juego: si la
## captura sale limpia es que el bus está conectado de verdad.
func _shot_fx() -> void:
	await _open_level(false)
	if _player == null:
		return
	_fx = _level.call(&"get_fx_pool") as FxPool
	if _fx == null:
		print("ERROR: el nivel no tiene FxPool")
		_failures += 1
		return

	# Lejos de la zona del tutorial: su icono es grande y se comería la toma.
	var ground: Vector2 = Vector2(328.0, 256.0)
	_player.global_position = ground
	_player.velocity = Vector2.ZERO
	await _wait(CAMERA_SETTLE)
	_player.global_position = ground
	_player.velocity = Vector2.ZERO
	await _wait(2)

	# Polvo de aterrizaje: dos nubes abriéndose a los pies. Se captura en el segundo
	# fotograma de los cuatro, que es donde la nube es más grande y más opaca; en el
	# primero mide 3 px y en el último está al 27% de alfa y no se ve nada.
	#
	# Es un efecto deliberadamente discreto: aterrizas muchas veces por minuto y una
	# polvareda llamativa en cada salto acabaría siendo ruido.
	EventBus.player_landed.emit(FxPool.LAND_DUST_MAX_SPEED)
	await _wait(5)
	await _save("res://builds/h8_fx_dust.png")
	await _wait(24)

	# Destellos de recogida, con el tinte cromático de cada cristal. Escalonados por
	# el mismo motivo que el polvo.
	for i: int in 7:
		EventBus.crystal_collected.emit(i,
				ground + Vector2(-30.0 + float(i) * 10.0, -34.0 + float(i % 3) * 9.0))
		await _wait(2)
	await _save("res://builds/h8_fx_sparks.png")
	await _wait(24)

	# Fogonazo del secreto resuelto: el momento más ruidoso del juego.
	#
	# Se para el tween del apagado para capturar el pico. El fogonazo dura 0,20 s y
	# el camino hasta guardar la imagen consume una parte imprevisible de ese tiempo,
	# así que sin esto cada ejecución sale con una opacidad distinta y las capturas no
	# se pueden comparar entre sí. No se falsea nada: el alfa es el que pone el juego,
	# lo único que se congela es el tiempo.
	EventBus.secret_unlocked.emit(&"level_01")
	if _fx._flash_tween != null and _fx._flash_tween.is_valid():
		_fx._flash_tween.pause()
	await _save("res://builds/h8_fx_flash.png")
	if _fx._flash_tween != null and _fx._flash_tween.is_valid():
		_fx._flash_tween.play()

	_close_level()
	await _wait(6)

## El reloj del contrarreloj, arriba a la derecha, y los resultados con el objetivo.
func _shot_time_attack() -> void:
	await _open_level(true)
	if _player == null:
		return

	_player.global_position = Vector2(200.0, 256.0)
	_player.velocity = Vector2.ZERO
	await _wait(CAMERA_SETTLE)
	GameManager.level_time = 83.6
	await _wait(2)
	await _save("res://builds/h8_time_attack_hud.png")

	# Y pasado el objetivo, teñido: el aviso de que el récord ya no cae.
	var config: LevelConfig = _level.call(&"get_config") as LevelConfig
	GameManager.level_time = config.par_time + 12.0
	await _wait(2)
	await _save("res://builds/h8_time_attack_over.png")

	# Resultados batiendo el objetivo.
	GameManager.level_time = config.par_time - 18.0
	GameManager.add_score(5300)
	GameManager.add_fragments(14)
	GameManager.complete_level()
	await _wait(14)
	await _save("res://builds/h8_time_attack_results.png")

	GameManager.time_attack = false
	_close_level()
	await _wait(6)

## El fundido a media transición. Se captura a mitad del recorrido a propósito: lo
## que hay que ver es que cubre TODA la pantalla, incluidos los menús y el HUD.
func _shot_fade() -> void:
	await _open_level(false)
	if _player == null:
		return
	_player.global_position = Vector2(200.0, 256.0)
	await _wait(CAMERA_SETTLE)

	GameManager._fade_to(1.0)
	# A media duración del fundido, con el HUD debajo todavía visible.
	await _wait(int(GameManager.FADE_TIME * 60.0 * 0.5))
	await _save("res://builds/h8_fade.png")
	await GameManager._fade_to(0.0)

	_close_level()
	await _wait(6)

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _open_level(time_attack: bool) -> void:
	GameManager.time_attack = time_attack
	GameManager.pending_level_config = GameManager.sequence.get_level(0)
	_level = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Node2D
	add_child(_level)
	await _wait(24)
	_player = _level.call(&"get_player") as Player
	if _player == null:
		print("ERROR: el nivel no expone jugador")
		_failures += 1

func _close_level() -> void:
	if _level != null and is_instance_valid(_level):
		_level.queue_free()
	_level = null
	_player = null
	_fx = null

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
