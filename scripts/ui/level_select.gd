class_name LevelSelect
extends MenuScreen
## Selección de nivel.
##
## Los niveles se desbloquean en orden y el desbloqueo vive en el save, no en la
## escena: así reinstalar no borra el progreso mientras el save siga ahí, y el
## nivel 1 siempre está disponible aunque el archivo se corrompa.
##
## Aquí se elige también el contrarreloj (§9). Es un interruptor de esta pantalla y
## no un ajuste persistente a propósito: si se guardase, alguien lo activaría una
## vez y meses después no entendería por qué le sale un reloj en la esquina.

func _build_content() -> void:
	set_title(&"UI_LEVEL_SELECT")
	_rebuild()

func open() -> void:
	_rebuild()
	super()

func _rebuild() -> void:
	clear_rows()
	set_title(&"UI_LEVEL_SELECT")

	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		add_text(tr(&"UI_NO_LEVELS"), UiTheme.TEXT_DIM, true)
		add_footer_action(&"UI_BACK", close)
		return

	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	add_text(tr(&"UI_CHOOSE_WORLD"), UiTheme.TEXT_ACCENT, true)
	for world: LevelSequence in GameManager.worlds:
		var world_open: bool = GameManager.is_world_unlocked(world.world_id)
		var can_switch: bool = world_open and world != sequence
		var marker: String = "◆ " if world == sequence else "◇ "
		var label: String = marker + tr(world.name_key)
		if not world_open:
			label += "  🔒"
		add_action_text(label, func() -> void:
			if GameManager.set_active_world(world.world_id):
				_rebuild(), can_switch)
	add_spacer()
	# El selector de región es navegación secundaria. Al abrir, A/Enter debe
	# arrancar el primer nivel disponible, no volver a seleccionar la región.
	_first_button = null

	var unlocked: int = GameManager.get_unlocked_level_count(sequence.world_id)
	# El modo desarrollador puede abrirlos todos SIN escribir en el save: así se
	# prueba el jefe sin falsear el progreso real, y al apagarlo vuelve a estar como
	# estaba. El atajo que sí escribe en el save está aparte y avisa de que lo hace.
	if DevTools.unlock_all_levels:
		unlocked = sequence.size()
	var records: Dictionary = SaveSystem.get_data()["records"] as Dictionary

	for i: int in sequence.size():
		var config: LevelConfig = sequence.get_level(i)
		if config == null:
			continue
		var available: bool = i < unlocked

		# Los récords se guardan desde H5 y hasta ahora no los miraba nadie: la lista solo
		# decía si un nivel estaba hecho, no cómo. Aquí salen el mejor tiempo, la mejor
		# cadena y la medalla que corresponde a ese tiempo.
		var best_time: float = 0.0
		var best_chain: int = 0
		var record: Dictionary = records.get(String(config.level_id), {}) as Dictionary
		if not record.is_empty():
			best_time = float(record.get("time", 0.0))
			best_chain = int(record.get("chain", 0))

		add_level_card(i + 1, tr(config.name_key), available, best_time, best_chain,
				config.medal_for_time(best_time),
				func() -> void: GameManager.start_level_from_config(config), config)

	# Se crea al final pero se mueve arriba: hay que verlo ANTES de elegir el nivel
	# (o se entra en el modo equivocado), pero el foco inicial tiene que quedarse en
	# el primer nivel, que es lo que el jugador viene a pulsar.
	var toggle: HBoxContainer = add_toggle(&"UI_TIME_ATTACK",
		func() -> String: return tr(&"OPT_ON") if GameManager.time_attack else tr(&"OPT_OFF"),
		func() -> void:
			GameManager.time_attack = not GameManager.time_attack)
	_rows.move_child(toggle, 0)

	add_spacer()
	add_footer_action(&"UI_BACK", close)
