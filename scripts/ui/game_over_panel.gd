class_name GameOverPanel
extends MenuScreen
## Fin de la partida: se han agotado las tres vidas.
##
## Esta pantalla NO existía, y era el agujero más grande del flujo de menús: al
## quedarse sin vidas, el nivel soltaba el jingle de derrota y **se reiniciaba solo**,
## sin decir nada y sin dar ninguna opción. La clave `UI_GAME_OVER` llevaba traducida
## desde H7 sin que nadie la usara.
##
## Consecuencias prácticas de no tenerla:
##   - No había forma de SALIR de un nivel que no consigues pasar, salvo abrir la
##     pausa y buscar "salir al título". Un reinicio automático te devuelve al
##     principio del nivel una y otra vez sin preguntar.
##   - Perder no se leía como perder: entre el jingle y el fundido, parecía que el
##     juego se había reiniciado por su cuenta.
##
## Aquí se para el árbol mientras está abierta. Perder es un momento de decisión, y
## dejar corriendo al jugador muerto de fondo mientras decides no aporta nada.

var _config: LevelConfig
var _reward_button: Button
var _reward_status: Label
var _reward_status_override: StringName = &""
var _ad_busy: bool = false

func _ready() -> void:
	panel_top = 40.0
	panel_bottom = 150.0
	super()
	GameManager.state_changed.connect(_on_state_changed)
	AdService.rewarded_availability_changed.connect(_on_rewarded_availability_changed)
	AdService.rewarded_closed.connect(_on_rewarded_closed)

func bind(config: LevelConfig) -> void:
	_config = config

func _build_content() -> void:
	set_title(&"UI_GAME_OVER")

func _on_state_changed(_from: GameManager.GameState, to: GameManager.GameState) -> void:
	if to == GameManager.GameState.GAME_OVER:
		_show()

func _show() -> void:
	clear_rows()
	set_title(&"UI_GAME_OVER")
	_reward_button = null
	_reward_status = null
	_reward_status_override = &""
	_ad_busy = false

	if _config != null:
		add_text(tr(_config.name_key), UiTheme.TEXT_ACCENT, true)

	# Lo conseguido antes de caer. No es consuelo: es la información que hace que
	# reintentar tenga sentido, porque dice hasta dónde llegaste.
	add_data_row(tr(&"UI_SCORE"), "%d" % GameManager.level_score)
	add_data_row(tr(&"UI_FRAGMENTS"), "%d" % GameManager.level_fragments)
	var can_offer_reward: bool = GameManager.can_continue_from_game_over_with_reward() \
			and AdService.can_offer_rewarded_life()
	if can_offer_reward:
		_reward_status = add_text("", UiTheme.TEXT_DIM, true)

	add_spacer()
	# El bonificado es voluntario y aparece antes de las dos salidas sin anuncio.
	if can_offer_reward:
		_reward_button = add_footer_action(&"UI_AD_REWARD_LIFE", _on_rewarded_pressed)
	add_footer_action(&"UI_RETRY", func() -> void:
		_close_and_resume()
		GameManager.restart_level())
	add_footer_action(&"UI_QUIT_TO_TITLE", func() -> void:
		_close_and_resume()
		GameManager.go_to_title())

	open()
	# El árbol se para DESPUÉS de abrir: si se parase antes, el tween de aparición del
	# panel no correría y el fundido se quedaría a medias.
	get_tree().paused = true
	if can_offer_reward:
		AdService.prepare_rewarded()
		_update_reward_ui()


func _on_rewarded_pressed() -> void:
	if _ad_busy:
		return
	_reward_status_override = &""
	_ad_busy = true
	_update_reward_ui()
	if AdService.show_rewarded_life():
		return
	_ad_busy = false
	_reward_status_override = &"AD_REWARD_UNAVAILABLE"
	_update_reward_ui()


func _on_rewarded_availability_changed(_available: bool) -> void:
	if visible:
		_update_reward_ui()


func _on_rewarded_closed(granted: bool, result_key: StringName) -> void:
	if not visible or not _ad_busy:
		return
	_ad_busy = false
	if granted and GameManager.continue_from_game_over_with_reward():
		AudioManager.play_sfx(&"ui_accept", 1.15)
		close()
		return
	_reward_status_override = result_key if not granted else &"AD_REWARD_ERROR"
	_update_reward_ui()


func _update_reward_ui() -> void:
	if _reward_button == null or _reward_status == null:
		return
	var available: bool = AdService.is_rewarded_available()
	_reward_button.disabled = _ad_busy or not available
	for child: Node in _footer.get_children():
		var button: Button = child as Button
		if button != null and button != _reward_button:
			button.disabled = _ad_busy

	var status_key: StringName = _reward_status_override
	if _ad_busy:
		status_key = &"AD_REWARD_PLAYING"
	elif status_key == &"":
		if available:
			status_key = &"AD_REWARD_READY"
		elif AdService.is_rewarded_loading():
			status_key = &"AD_REWARD_LOADING"
		else:
			status_key = &"AD_REWARD_UNAVAILABLE"
	_reward_status.text = tr(status_key)

func _close_and_resume() -> void:
	get_tree().paused = false
	close()

## Escape o el botón de retroceso NO cierran esta pantalla sin elegir.
##
## Es la única del juego cuyo retroceso no hace nada, y con motivo: si se cerrase, el
## jugador se quedaría con un nivel en estado de derrota, sin vidas y sin nada que
## hacer salvo abrir la pausa. Hay que elegir una de las dos salidas, que para eso
## están las dos.
func go_back() -> void:
	pass
