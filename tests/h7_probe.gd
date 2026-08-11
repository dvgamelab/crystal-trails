extends Node
## Sonda automática de H7: audio, localización y flujo de interfaz.
##
## Ejecutar:
##   godot --headless --path . tests/h7_probe.tscn
##
## Lo que comprueba tiene un patrón: cosas que se rompen en silencio. Un efecto
## que falta no da error, solo deja de sonar; una clave sin traducir sale como
## "UI_LO_QUE_SEA" en pantalla; y un menú que no construye sus filas se ve vacío.
## Nada de eso lanza excepciones, así que hay que ir a buscarlo.

## Claves críticas que deben existir en TODOS los idiomas. Si una se queda sin
## traducir, el jugador ve la clave interna y parece un juego a medio hacer.
const CRITICAL_KEYS: Array[StringName] = [
	&"GAME_TITLE", &"UI_PLAY", &"UI_CONTINUE", &"UI_OPTIONS", &"UI_RECORDS",
	&"UI_CREDITS", &"UI_BACK", &"UI_PAUSED", &"UI_RESUME", &"UI_RESTART",
	&"UI_QUIT_TO_TITLE", &"UI_LEVEL_SELECT", &"UI_LEVEL_COMPLETE", &"UI_RETRY",
	&"UI_SCORE", &"UI_TIME", &"UI_FRAGMENTS", &"UI_BEST_CHAIN",
	&"OPT_AUDIO", &"OPT_CONTROLS", &"OPT_ACCESSIBILITY", &"OPT_LANGUAGE",
	&"OPT_MASTER_VOLUME", &"OPT_HANDEDNESS", &"OPT_VIBRATION", &"OPT_ON", &"OPT_OFF",
	&"CREDITS_GAME", &"CREDITS_ENGINE",
	&"LEVEL_01_NAME", &"LEVEL_09_NAME", &"WORLD_01_NAME",
]

const LOCALES: Array[String] = ["es", "en"]

var _failures: int = 0
var _checks: int = 0
var _title: Node

func _ready() -> void:
	_start_watchdog()
	_test_audio_library()
	_test_music_contexts()
	_test_localization_coverage()
	_test_csv_rows_complete()
	await _test_title_screen()
	await _test_menus_build()
	await _test_pause_and_options_in_level()
	await _finish()

# ---------------------------------------------------------------------------
# Audio
# ---------------------------------------------------------------------------

## Un efecto que falta no da error: simplemente no suena. Por eso se comprueba
## que TODOS los archivos existen y que el AudioManager los ha cargado.
func _test_audio_library() -> void:
	var missing: Array[String] = []
	for name: String in AudioManager._SFX_NAMES:
		var path: String = AudioManager.SFX_DIR + name + ".wav"
		if not ResourceLoader.exists(path):
			missing.append(name)
	_check("los %d efectos existen en disco%s" % [AudioManager._SFX_NAMES.size(),
			"" if missing.is_empty() else " (faltan: %s)" % ", ".join(missing)],
			missing.is_empty())

	# Los ids que el código pide de verdad, sacados de los sitios que los usan.
	var used: Array[StringName] = [
		&"jump", &"land", &"death", &"trail_create", &"trail_collapse",
		&"trail_chain", &"checkpoint", &"pickup_fragment", &"pickup_crystal",
		&"level_complete", &"enemy_telegraph", &"enemy_explode",
		&"plant_telegraph", &"plant_shoot", &"powerup", &"shield_break",
		&"tide_warning", &"secret_step", &"secret_fail", &"secret_unlock",
		&"boss_hit", &"boss_block", &"boss_phase", &"boss_shell", &"boss_open",
		&"boss_charge", &"boss_defeat", &"ui_move", &"ui_accept", &"ui_back",
	]
	var unloaded: Array[String] = []
	for id: StringName in used:
		if not AudioManager.has_sfx(id):
			unloaded.append(String(id))
	_check("todos los efectos que el código usa están cargados%s"
			% ("" if unloaded.is_empty() else " (faltan: %s)" % ", ".join(unloaded)),
			unloaded.is_empty())

func _test_music_contexts() -> void:
	for context: StringName in [AudioManager.MUSIC_MENU, AudioManager.MUSIC_FOREST,
			AudioManager.MUSIC_BOSS]:
		var path: String = AudioManager.MUSIC_DIR + String(AudioManager._MUSIC_FILES[context])
		_check("existe la música de '%s'" % context, ResourceLoader.exists(path))

	# El bucle se activa en tiempo de ejecución, no en el .import. Si fallase, la
	# música sonaría una vez y el juego se quedaría en silencio.
	AudioManager.play_music_context(AudioManager.MUSIC_FOREST, 0.0)
	var stream: AudioStreamWAV = AudioManager.get_music_stream() as AudioStreamWAV
	_check("la música se marca como bucle",
			stream != null and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	_check("el bucle cubre el archivo entero",
			stream != null and stream.loop_end > 1000)

	for id: StringName in [AudioManager.JINGLE_VICTORY, AudioManager.JINGLE_GAME_OVER]:
		var path: String = AudioManager.MUSIC_DIR + String(AudioManager._JINGLE_FILES[id])
		_check("existe el jingle '%s'" % id, ResourceLoader.exists(path))

# ---------------------------------------------------------------------------
# Localización
# ---------------------------------------------------------------------------

## §7: cero cadenas literales. Si una clave no está traducida, tr() devuelve la
## clave tal cual y el jugador ve "UI_OPTIONS" en el menú.
func _test_localization_coverage() -> void:
	var previous: String = TranslationServer.get_locale()

	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		var missing: Array[String] = []
		for key: StringName in CRITICAL_KEYS:
			if tr(key) == String(key):
				missing.append(String(key))
		_check("locale '%s': las %d claves críticas están traducidas%s" % [
				locale, CRITICAL_KEYS.size(),
				"" if missing.is_empty() else " (faltan: %s)" % ", ".join(missing)],
				missing.is_empty())

	# Y que de verdad sean idiomas distintos: si el CSV tuviera la columna en
	# duplicado, la comprobación de arriba pasaría igual.
	TranslationServer.set_locale("es")
	var spanish: String = tr(&"UI_PLAY")
	TranslationServer.set_locale("en")
	var english: String = tr(&"UI_PLAY")
	_check("ES y EN son traducciones distintas ('%s' vs '%s')" % [spanish, english],
			spanish != english)

	TranslationServer.set_locale(previous)

## El CSV se lee directamente: una fila con una columna vacía se traduce a cadena
## vacía, que en pantalla es un botón sin texto y no lo detecta ningún tr().
func _test_csv_rows_complete() -> void:
	var file: FileAccess = FileAccess.open("res://localization/ui.csv", FileAccess.READ)
	if file == null:
		_fail("no se puede leer localization/ui.csv")
		return

	var header: PackedStringArray = file.get_csv_line()
	_check("el CSV declara las columnas keys,es,en",
			header.size() >= 3 and header[0] == "keys")

	var rows: int = 0
	var incomplete: Array[String] = []
	while not file.eof_reached():
		var line: PackedStringArray = file.get_csv_line()
		if line.size() < 2 or line[0].is_empty():
			continue
		rows += 1
		for column: int in range(1, header.size()):
			if column >= line.size() or line[column].strip_edges().is_empty():
				incomplete.append(line[0])
				break
	file.close()

	_check("el CSV tiene %d claves" % rows, rows >= 60)
	_check("ninguna fila del CSV tiene columnas vacías%s"
			% ("" if incomplete.is_empty() else " (%s)" % ", ".join(incomplete)),
			incomplete.is_empty())

# ---------------------------------------------------------------------------
# Interfaz
# ---------------------------------------------------------------------------

func _test_title_screen() -> void:
	_title = (load("res://scenes/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(_title)
	await _wait(8)

	var title: TitleScreen = _title.get_node_or_null("TitleScreen") as TitleScreen
	_check("la pantalla de título carga", title != null)
	if title == null:
		return
	_check("el título es visible al arrancar", title.visible)
	_check("el estado del juego es MENU en el título",
			GameManager.state == GameManager.GameState.MENU)
	_check("el título tiene botones navegables", _count_buttons(title) >= 3)
	# Foco inicial: sin él, un mando no puede moverse por el menú (§5.4).
	_check("hay un botón con el foco al abrir", _focused_button(title) != null)

func _test_menus_build() -> void:
	var options: OptionsMenu = _title.get_node_or_null("OptionsMenu") as OptionsMenu
	var records: RecordsScreen = _title.get_node_or_null("RecordsScreen") as RecordsScreen
	var credits: CreditsScreen = _title.get_node_or_null("CreditsScreen") as CreditsScreen
	var select: LevelSelect = _title.get_node_or_null("LevelSelect") as LevelSelect

	_check("existen las cuatro pantallas del título",
			options != null and records != null and credits != null and select != null)
	if options == null or records == null or credits == null or select == null:
		return

	# Opciones: cada página debe construir sus filas.
	options.open()
	await _wait(4)
	_check("opciones abre con filas", _count_buttons(options) >= 4)
	for page: int in [OptionsMenu.Page.AUDIO, OptionsMenu.Page.CONTROLS,
			OptionsMenu.Page.ACCESSIBILITY, OptionsMenu.Page.LANGUAGE]:
		options._show_page(page)
		await _wait(2)
		_check("la página de opciones %d construye filas" % page,
				_count_buttons(options) >= 1)
	options.close()
	await _wait(2)
	_check("opciones se cierra y libera el modal",
			not options.visible and not GameManager.modal_open)

	records.open()
	await _wait(4)
	_check("los récords muestran una fila por nivel",
			_count_labels(records) >= GameManager.sequence.size())
	records.close()

	# Créditos: el aviso MIT de Godot es OBLIGATORIO incluirlo.
	credits.open()
	await _wait(4)
	var license: String = _find_longest_label(credits)
	_check("los créditos incluyen el aviso de licencia de Godot",
			license.length() > 300 and license.to_lower().contains("permission"))
	_check("los créditos citan la versión del motor",
			_labels_contain(credits, Engine.get_version_info()["string"]))
	credits.close()

	select.open()
	await _wait(4)
	_check("la selección de nivel lista los 9 niveles",
			_count_buttons(select) >= GameManager.sequence.size())
	# Con una partida nueva solo el primero está disponible. Los tres botones activos
	# son: el nivel 1, el interruptor de contrarreloj (H8) y volver. Si algún día
	# aparece un cuarto sin querer, este número lo caza.
	_check("con progreso 1 solo el primer nivel es jugable",
			_enabled_buttons(select) <= 3)
	select.close()

func _test_pause_and_options_in_level() -> void:
	if _title != null:
		_title.queue_free()
		await _wait(4)

	GameManager.pending_level_config = GameManager.sequence.get_level(0)
	var level: Node2D = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Node2D
	add_child(level)
	await _wait(20)

	var pause: PauseMenu = level.call(&"get_pause_menu") as PauseMenu
	var options: OptionsMenu = level.call(&"get_options_menu") as OptionsMenu
	_check("el nivel tiene menú de pausa y opciones", pause != null and options != null)
	if pause == null or options == null:
		return

	_check("el nivel arranca jugando", GameManager.state == GameManager.GameState.PLAYING)

	pause.open()
	await _wait(4)
	_check("abrir la pausa pausa el juego",
			GameManager.state == GameManager.GameState.PAUSED)
	_check("y el árbol queda pausado de verdad", get_tree().paused)
	# El menú tiene que seguir funcionando con el árbol pausado, o no habría forma
	# de reanudar.
	_check("el menú de pausa sigue procesando en pausa",
			pause.process_mode == Node.PROCESS_MODE_ALWAYS)

	pause.close()
	await _wait(4)
	_check("cerrar la pausa reanuda", GameManager.state == GameManager.GameState.PLAYING)
	_check("y el árbol vuelve a correr", not get_tree().paused)

	# El engranaje táctil y la pausa abren las MISMAS opciones.
	options.open()
	await _wait(4)
	_check("las opciones se abren desde el nivel", options.visible)
	options.close()
	await _wait(2)

	level.queue_free()
	await _wait(4)

# ---------------------------------------------------------------------------
# Utilidades de inspección de UI
# ---------------------------------------------------------------------------

func _count_buttons(node: Node) -> int:
	var total: int = 0
	for child: Node in _descendants(node):
		if child is Button:
			total += 1
	return total

func _enabled_buttons(node: Node) -> int:
	var total: int = 0
	for child: Node in _descendants(node):
		if child is Button and not (child as Button).disabled:
			total += 1
	return total

func _count_labels(node: Node) -> int:
	var total: int = 0
	for child: Node in _descendants(node):
		if child is Label:
			total += 1
	return total

func _focused_button(node: Node) -> Button:
	for child: Node in _descendants(node):
		if child is Button and (child as Button).has_focus():
			return child as Button
	return null

func _find_longest_label(node: Node) -> String:
	var longest: String = ""
	for child: Node in _descendants(node):
		if child is Label and (child as Label).text.length() > longest.length():
			longest = (child as Label).text
	return longest

func _labels_contain(node: Node, needle: String) -> bool:
	for child: Node in _descendants(node):
		if child is Label and (child as Label).text.contains(needle):
			return true
	return false

func _descendants(node: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in node.get_children():
		found.append(child)
		found.append_array(_descendants(child))
	return found

func _wait(frames: int) -> void:
	for _i: int in frames:
		if not is_inside_tree():
			return
		await get_tree().physics_frame

func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("[ OK ] %s" % label)
	else:
		_failures += 1
		print("[FALLO] %s" % label)

func _fail(label: String) -> void:
	_checks += 1
	_failures += 1
	print("[FALLO] %s" % label)

func _finish() -> void:
	print("")
	# Apagar el audio antes de salir: ver tests/probe_teardown.gd.
	await ProbeTeardown.silence_audio(get_tree())
	print("=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	_watchdog_done = true
	if is_inside_tree():
		get_tree().quit(1 if _failures > 0 else 0)

# ---------------------------------------------------------------------------
# Perro guardian
# ---------------------------------------------------------------------------

## Corta la ejecucion si la sonda no termina en WATCHDOG_SECONDS.
##
## Motivo concreto, y ya ha pasado dos veces: una excepcion dentro de una corrutina
## la aborta EN SILENCIO. No lanza, no imprime nada util y, sobre todo, nunca llega
## al quit() final, asi que el proceso se queda vivo indefinidamente. En un script de
## CI eso no es un fallo, es un cuelgue: no da diagnostico y bloquea todo lo demas.
##
## Con esto, ese caso pasa a ser un fallo normal con mensaje y exit code 1.
const WATCHDOG_SECONDS: float = 180.0

var _watchdog_done: bool = false

func _start_watchdog() -> void:
	var timer: Timer = Timer.new()
	timer.wait_time = WATCHDOG_SECONDS
	timer.one_shot = true
	timer.autostart = true
	# Sigue contando aunque el arbol se pause o el time_scale baje: si no, un
	# time_scale mal restaurado dejaria al propio guardian dormido.
	timer.ignore_time_scale = true
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(_on_watchdog)
	add_child(timer)

func _on_watchdog() -> void:
	if _watchdog_done:
		return
	print("")
	print("[FALLO] la sonda no termino en %d s: una corrutina se ha abortado en silencio"
			% int(WATCHDOG_SECONDS))
	print("=== ABORTADA por el perro guardian ===")
	if is_inside_tree():
		get_tree().quit(1)