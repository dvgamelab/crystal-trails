class_name CharacterScreen
extends MenuScreen
## Galería y armario: protagonista, color de túnica y accesorio.
##
## Nia está disponible desde el inicio. Los demás los conceden los jefes finales, uno
## por mundo. Los cosméticos se compran con fragmentos ganados en los niveles.

var _preview: AvatarPreview

func _ready() -> void:
	panel_top = 8.0
	panel_bottom = 172.0
	super()

func _build_content() -> void:
	_rebuild()

func open() -> void:
	_rebuild()
	super()

func _rebuild() -> void:
	clear_rows()
	set_title(&"UI_PERSONALIZATION")

	_preview = AvatarPreview.new()
	_rows.add_child(_preview)
	_preview.configure(
			AppearanceCatalog.selected_character(),
			AppearanceCatalog.selected_tunic(),
			AppearanceCatalog.selected_accessory())

	add_data_row(tr(&"UI_FRAGMENTS_BALANCE"),
			str(AppearanceCatalog.fragment_balance()), UiTheme.TEXT_ACCENT)
	add_text(tr(&"UI_CHARACTERS"), UiTheme.TEXT_ACCENT)

	for item: Dictionary in AppearanceCatalog.CHARACTERS:
		var id: StringName = StringName(item["id"])
		var unlocked: bool = AppearanceCatalog.is_character_unlocked(id)
		var selected: bool = AppearanceCatalog.selected_character() == id
		var label: String = tr(item["name_key"])
		if selected:
			label += "  ✓"
		elif not unlocked:
			# Cualquier personaje bloqueado se abre venciendo a un jefe: no se compran
			# con fragmentos. Antes esto nombraba al Guardián del Bosque, así que el
			# Yeti aparecía bloqueado y sin decir cómo conseguirlo.
			label += "  ·  " + tr(&"UI_DEFEAT_BOSS")
		add_action_text(label, func() -> void: _select_character(id), unlocked)
		# La habilidad se enseña SIEMPRE, también con el personaje bloqueado: saber qué
		# da el Guardián es la mitad del motivo para ir a por él. Escondida hasta
		# desbloquearlo, la recompensa no puede motivar nada porque no se conoce.
		var ability: Dictionary = AppearanceCatalog.ability_of(id)
		if not ability.is_empty():
			add_text("    " + tr(ability["description_key"] as StringName),
					UiTheme.TEXT_DIM)

	add_text(tr(&"UI_TUNICS"), UiTheme.TEXT_ACCENT)
	var wearer: StringName = AppearanceCatalog.selected_character()
	for item: Dictionary in AppearanceCatalog.TUNICS:
		var id: StringName = StringName(item["id"])
		var unlocked: bool = AppearanceCatalog.is_tunic_unlocked(id)
		var selected: bool = AppearanceCatalog.selected_tunic() == id
		var price: int = int(item["price"])
		var label: String = tr(item["name_key"])
		# LA RESONANCIA SE ANUNCIA ANTES DE COMPRAR, no después. Un efecto oculto que
		# solo se descubre pagando es una tragaperras; enseñado, es una decisión.
		if AppearanceCatalog.is_resonating(wearer, id):
			label = "✦ " + label
		if selected:
			label += "  ✓"
		elif not unlocked:
			label += "  ·  %d ◆" % price
		add_action_text(label, func() -> void: _choose_tunic(id),
				unlocked or AppearanceCatalog.fragment_balance() >= price)
		var effect: Dictionary = AppearanceCatalog.TUNIC_EFFECTS.get(id, {}) as Dictionary
		if not effect.is_empty():
			add_text("    " + tr(StringName("TUNIC_FX_" + String(id).to_upper())),
					UiTheme.TEXT_DIM)
		if AppearanceCatalog.is_resonating(wearer, id):
			add_text("    " + tr(&"UI_RESONANCE"), UiTheme.TEXT_ACCENT)

	add_text(tr(&"UI_ACCESSORIES"), UiTheme.TEXT_ACCENT)
	for item: Dictionary in AppearanceCatalog.ACCESSORIES:
		var id: StringName = StringName(item["id"])
		var unlocked: bool = AppearanceCatalog.is_accessory_unlocked(id)
		var selected: bool = AppearanceCatalog.selected_accessory() == id
		var price: int = int(item["price"])
		var label: String = tr(item["name_key"])
		if selected:
			label += "  ✓"
		elif not unlocked:
			label += "  ·  %d ◆" % price
		add_action_text(label, func() -> void: _choose_accessory(id),
				unlocked or AppearanceCatalog.fragment_balance() >= price)
		var fx: Dictionary = AppearanceCatalog.ACCESSORY_EFFECTS.get(id, {}) as Dictionary
		if not fx.is_empty():
			add_text("    " + tr(StringName("ACC_FX_" + String(id).to_upper())),
					UiTheme.TEXT_DIM)

	add_spacer()
	add_footer_action(&"UI_BACK", close)

func _select_character(id: StringName) -> void:
	if AppearanceCatalog.select_character(id):
		_commit_and_refresh()

func _choose_tunic(id: StringName) -> void:
	if AppearanceCatalog.buy_and_select_tunic(id):
		_commit_and_refresh()

func _choose_accessory(id: StringName) -> void:
	if AppearanceCatalog.buy_and_select_accessory(id):
		_commit_and_refresh()

func _commit_and_refresh() -> void:
	SaveSystem.save_game()
	_rebuild()
	refresh()
	if _first_button != null:
		_first_button.grab_focus()
