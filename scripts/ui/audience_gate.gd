class_name AudienceGate
extends MenuScreen
## Pantalla neutral de edad para la audiencia mixta de Google Play Families.
##
## Todas las opciones tienen el mismo peso visual y el texto no cuenta que una de
## ellas habilita anuncios. Se ejecuta antes del splash y, por tanto, antes de que
## sea posible iniciar una partida. AudienceProfile impide repetir la seleccion.

const NEXT_SCENE_PATH: String = "res://scenes/ui/studio_splash.tscn"


func _ready() -> void:
	dim_background = false
	panel_top = 12.0
	panel_bottom = 168.0
	panel_width = 260.0
	scroll_rows = true
	super()
	if AudienceProfile.has_choice():
		_continue.call_deferred()
		return
	visible = true
	GameManager.modal_open = true
	if _first_button != null:
		_first_button.grab_focus()


func _build_background() -> void:
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("0d0920")
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)


func _build_content() -> void:
	set_title(&"AGE_GATE_TITLE")
	add_text(tr(&"AGE_GATE_BODY"), UiTheme.TEXT, true)
	add_text(tr(&"AGE_GATE_LOCAL_NOTE"), UiTheme.TEXT_DIM, true)
	add_spacer()
	add_action(&"AGE_GATE_UNDER_13",
			func() -> void: _select(AudienceProfile.AgeBand.UNDER_13))
	add_action(&"AGE_GATE_13_15",
			func() -> void: _select(AudienceProfile.AgeBand.AGE_13_TO_15))
	add_action(&"AGE_GATE_16_17",
			func() -> void: _select(AudienceProfile.AgeBand.AGE_16_TO_17))
	add_action(&"AGE_GATE_ADULT",
			func() -> void: _select(AudienceProfile.AgeBand.ADULT))


func _select(value: AudienceProfile.AgeBand) -> void:
	if AudienceProfile.choose(value):
		_continue()


func _continue() -> void:
	GameManager.modal_open = false
	get_tree().change_scene_to_file(NEXT_SCENE_PATH)


func go_back() -> void:
	# No existe una opcion preseleccionada ni una via para saltarse la pregunta.
	pass
