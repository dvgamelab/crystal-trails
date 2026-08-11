class_name PauseMenu
extends MenuScreen
## Menú de pausa.
##
## Pausa de verdad: el árbol se detiene. Por eso este nodo y los suyos usan
## PROCESS_MODE_ALWAYS (lo hereda de MenuScreen), o el propio menú se congelaría y
## no habría forma de reanudar.

signal options_requested
signal dev_requested

func _build_content() -> void:
	set_title(&"UI_PAUSED")
	add_action(&"UI_RESUME", close)
	add_action(&"UI_OPTIONS", func() -> void:
		close()
		options_requested.emit())
	add_action(&"UI_RESTART", func() -> void:
		close()
		GameManager.restart_level())

	# Modo desarrollador, y solo si ya se desbloqueó en el título en esta sesión.
	#
	# Tiene que estar aquí y no solo en el título porque calibrar el movimiento
	# EXIGE estar dentro de un nivel: se cambia la velocidad, se cierra el panel y se
	# nota en el mismo salto. Desde el menú principal no se notaría nada.
	if DevTools.unlocked:
		add_action(&"DEV_TITLE", func() -> void:
			close()
			dev_requested.emit())
	add_spacer()
	add_footer_action(&"UI_QUIT_TO_TITLE", func() -> void:
		close()
		GameManager.go_to_title())

## La pausa se consulta por polling y desde aquí.
##
## Input.action_press() no genera un InputEvent, así que el botón de pausa de los
## controles táctiles nunca llegaría a un _input. Y vive en este nodo, no en
## GameManager, porque quien abre y cierra el menú es quien debe decidir cuándo:
## teniéndolo en dos sitios, el estado y el menú se desincronizaban.
func _process(_delta: float) -> void:
	if not visible:
		if GameManager.state != GameManager.GameState.PLAYING or GameManager.modal_open:
			return
	if Input.is_action_just_pressed(&"pause"):
		AudioManager.play_sfx(&"ui_accept" if not visible else &"ui_back")
		toggle()

func open() -> void:
	# Se reconstruyen las filas al abrir: la del modo desarrollador aparece o
	# desaparece según si se desbloqueó desde que se construyó el menú.
	clear_rows()
	_build_content()
	super()
	if GameManager.state == GameManager.GameState.PLAYING:
		GameManager.set_state(GameManager.GameState.PAUSED)

func close() -> void:
	super()
	if GameManager.state == GameManager.GameState.PAUSED:
		GameManager.set_state(GameManager.GameState.PLAYING)
