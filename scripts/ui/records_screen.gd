class_name RecordsScreen
extends MenuScreen
## Récords locales por nivel (§9, rejugabilidad del MVP).
##
## Sin servidor y sin ranking mundial: eso es [POST]. Aquí solo hay lo que el
## jugador ha hecho en su propio móvil, que es lo que se puede sostener sin
## backend y lo único que se guarda en el save.

func _build_content() -> void:
	set_title(&"UI_RECORDS")
	_rebuild()

func open() -> void:
	_rebuild()
	super()

func _rebuild() -> void:
	clear_rows()
	set_title(&"UI_RECORDS")

	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		add_text(tr(&"UI_NO_RECORDS"), UiTheme.TEXT_DIM, true)
		add_footer_action(&"UI_BACK", close)
		return

	var data: Dictionary = SaveSystem.get_data()
	var records: Dictionary = data["records"] as Dictionary
	var secrets: Dictionary = data["secrets"] as Dictionary
	var any: bool = false

	for i: int in sequence.size():
		var config: LevelConfig = sequence.get_level(i)
		if config == null:
			continue
		var key: String = String(config.level_id)
		var entry: Dictionary = records.get(key, {}) as Dictionary
		var name: String = tr(config.name_key)

		if entry.is_empty():
			add_data_row("%d. %s" % [i + 1, name], "-", UiTheme.TEXT_DIM)
			continue

		any = true
		# El secreto encontrado se marca con un asterisco: es la recompensa de
		# haberlo descubierto, y verlo en la lista invita a buscar los que faltan.
		var found: Array = secrets.get(key, []) as Array
		var mark: String = " *" if found.has("chromatic") else ""
		add_data_row("%d. %s%s" % [i + 1, name, mark],
				"%s  x%d  %d" % [
					UiTheme.format_time_short(float(entry.get("time", 0.0))),
					int(entry.get("chain", 0)),
					int(entry.get("score", 0))])

	add_text(tr(&"UI_RECORDS_LEGEND"), UiTheme.TEXT_DIM)
	if not any:
		add_text(tr(&"UI_NO_RECORDS"), UiTheme.TEXT_DIM, true)

	add_data_row(tr(&"UI_FRAGMENTS"), "%d" % int((data["currency"] as Dictionary)["fragments"]),
			UiTheme.TEXT_ACCENT)
	add_data_row(tr(&"UI_BEST_CHAIN"), "x%d" % int((data["stats"] as Dictionary)["best_chain"]),
			UiTheme.TEXT_ACCENT)

	add_spacer()
	add_footer_action(&"UI_BACK", close)

