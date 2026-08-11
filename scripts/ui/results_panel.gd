class_name ResultsPanel
extends MenuScreen
## Resultados al completar un nivel.
##
## Aquí van la puntuación y el tiempo, que §7 saca del HUD: es el momento en que
## el jugador de verdad los mira. Y los récords guardados al lado, porque son la
## rejugabilidad [MVP] de §9 y sin verlos no motivan nada.
##
## Desde H7 usa el mismo marco y tema que el resto de los menús: antes se
## construía el suyo, y tener dos aspectos distintos en el mismo juego se nota.

## Cuánto tarda el recuento en llegar a su cifra. Corto a propósito: el jugador quiere
## seguir jugando, y una celebración que se hace esperar deja de celebrar nada.
const COUNT_TIME: float = 0.65
## Cada cuánto suena el tic del recuento. Independiente de la cifra: si sonase por unidad,
## una puntuación de 6000 sería una ametralladora.
const TICK_INTERVAL: float = 0.055

## Un número que sube. La etiqueta, el destino y cómo se formatea.
class _Counter:
	var label: Label
	var target: int
	var format: String
	func _init(target_label: Label, value: int, text_format: String) -> void:
		label = target_label
		target = value
		format = text_format

var _config: LevelConfig
var _counters: Array[_Counter] = []
var _count_time: float = 0.0
var _tick_time: float = 0.0
var _counting: bool = false

func _ready() -> void:
	panel_top = 16.0
	panel_bottom = 164.0
	super()
	EventBus.level_completed.connect(_on_level_completed)

func bind(config: LevelConfig) -> void:
	_config = config

func _build_content() -> void:
	set_title(&"UI_LEVEL_COMPLETE")

func _on_level_completed(_level_id: StringName, score: int, time: float,
		fragments: int, best_chain: int) -> void:
	clear_rows()
	set_title(&"UI_LEVEL_COMPLETE")

	if _config != null:
		add_text(tr(_config.name_key), UiTheme.TEXT_ACCENT, true)

	var records: Dictionary = GameManager.get_level_records(GameManager.current_level_id)
	# Tercera columna con el récord guardado, para que se vea si se ha batido.
	#
	# Los números NO se ponen ya puestos: suben. Es la diferencia entre «aquí tienes tu
	# resultado» y «mira lo que has conseguido», y no cuesta nada. El tiempo y la cadena sí
	# aparecen enteros: contar hacia arriba un tiempo se lee como que el nivel sigue
	# corriendo, y una cadena de x8 con ocho pasos es más ruido que celebración.
	_counters.clear()
	_counters.append(_Counter.new(
			add_data_row(tr(&"UI_SCORE"), "0      %s" % _record(records, "score")),
			score, "%d      " + _record(records, "score")))
	add_data_row(tr(&"UI_TIME"), "%s   %s" % [UiTheme.format_time(time), _record_time(records)])
	_counters.append(_Counter.new(
			add_data_row(tr(&"UI_FRAGMENTS"), "0"), fragments, "%d"))
	add_data_row(tr(&"UI_BEST_CHAIN"), "x%d      %s" % [best_chain, _record(records, "chain", "x")])

	# Contrarreloj: el objetivo del nivel solo se muestra en el modo que va contra
	# él. En una partida normal sería una nota al pie que nadie pidió, y peor: haría
	# sentir mal a quien solo estaba explorando.
	if GameManager.time_attack and _config != null and _config.par_time > 0.0:
		var beaten: bool = time <= _config.par_time
		add_data_row(tr(&"UI_PAR_TIME"), UiTheme.format_time(_config.par_time),
				UiTheme.TEXT_DIM)
		if beaten:
			add_data_row(tr(&"UI_PAR_BEATEN"), "+", UiTheme.TEXT_ACCENT)

	# El secreto de §6.10 se anuncia aquí y en ningún otro sitio: quien no lo haya
	# resuelto ve el hueco y se pregunta qué se le ha escapado.
	var secrets: Dictionary = SaveSystem.get_data()["secrets"] as Dictionary
	var found: Array = secrets.get(String(GameManager.current_level_id), []) as Array
	if found.has("chromatic"):
		add_data_row(tr(&"UI_SECRETS_FOUND"), tr(&"UI_SECRET_FOUND"), UiTheme.TEXT_ACCENT)

	if GameManager.last_unlocked_character != &"":
		var character: Dictionary = AppearanceCatalog.get_character(
				GameManager.last_unlocked_character)
		add_data_row(tr(&"UI_NEW_CHARACTER"), tr(character["name_key"]),
				UiTheme.TEXT_ACCENT)

	_build_chest_offer()

	# Los dos botones van al pie FIJO, fuera del scroll. Es el panel donde más importa:
	# con las filas del contrarreloj llega a once filas, y en un panel donde caben diez
	# "Siguiente" se quedaba debajo del marco. O sea: terminar un nivel y no poder
	# pasar al siguiente.
	add_spacer()
	add_footer_action(&"UI_RETRY", func() -> void:
		_close_and_continue_after_interstitial(func() -> void:
			GameManager.restart_level()))

	# El botón principal cambia según haya siguiente nivel: si este era el último
	# del mundo, solo queda cerrar. El texto lo dice, sin menús que adivinar.
	var next: LevelConfig = GameManager.get_next_level()
	# Salir al título desde aquí. Faltaba, y era una vía sin salida: al terminar un
	# nivel solo se podía reintentar o seguir, así que para dejar de jugar había que
	# entrar al nivel siguiente, abrir la pausa y salir desde allí.
	add_footer_action(&"UI_QUIT_TO_TITLE", func() -> void:
		_close_and_continue_after_interstitial(func() -> void:
			GameManager.go_to_title()))

	var advance: Button = add_footer_action(
			&"UI_CONTINUE_NEXT" if next != null else &"UI_CLOSE",
			func() -> void:
				close()
				# El epílogo del mundo se interpone AQUÍ y no al derrotar al jefe: en
				# ese momento el jugador todavía está celebrando y leyendo el resultado,
				# y una pantalla de texto encima se lee como una interrupción. Al pulsar
				# "Siguiente" ya ha cerrado el nivel y está esperando el cambio.
				if _play_epilogue():
					return
				_continue_to_next_level())
	advance.grab_focus()

	open()
	_start_count()


## La elección del cofre (CT-020).
##
## VA AQUÍ Y NO EN UN PANEL NUEVO porque este ya se muestra entre niveles y porque el
## poder es «para lo que viene»: se elige mirando el resultado del nivel que acaba de
## terminar, justo antes de entrar en el siguiente. Un diálogo aparte al abrir el cofre
## habría interrumpido la partida a doce celdas de la meta.
##
## Elegir es lo que distingue un cofre de una cápsula. Por eso se ofrecen dos y no se
## concede una: una cápsula te da lo que le toca.
func _build_chest_offer() -> void:
	if not GameManager.chest_opened_this_level:
		return
	var offer: Array[StringName] = ChestBoon.offer_for(GameManager.current_level_id)
	if offer.is_empty():
		return

	add_spacer()
	add_text(tr(&"UI_CHEST_OFFER"), UiTheme.TEXT_ACCENT, true)
	for boon: StringName in offer:
		var chosen: bool = GameManager.get_pending_boon() == boon
		var label: String = tr(ChestBoon.name_key(boon))
		if chosen:
			label += "  ✓"
		add_action_text(label, func() -> void:
			AudioManager.play_sfx(&"ui_accept")
			GameManager.set_pending_boon(boon)
			# Se reconstruye para que la marca ✓ se mueva: sin eso el jugador no sabe
			# si su toque ha hecho algo, y volvería a pulsar.
			_rebuild_after_choice())
		add_text("    " + tr(ChestBoon.description_key(boon)), UiTheme.TEXT_DIM)


func _rebuild_after_choice() -> void:
	clear_rows()
	_build_content()
	refresh()


## Epílogos por mundo: qué se cuenta al liberar a su guardián.
##
## Va en una tabla y no en un `if` por mundo porque la campaña crece hasta diez: añadir
## el volcán tiene que ser una fila aquí más sus textos, no otra rama de código.
## `pages_nia` es OPCIONAL: solo el bosque cambia según quién rescata a quién, porque
## es el único donde el rehén es el hermano. En el hielo y el volcán no hay rehén, así
## que duplicar la lista solo daría dos sitios donde corregir una errata.
## `image` es la VIÑETA del capítulo, y sin ella los tres epílogos enseñaban la
## ilustración del prólogo: el del hielo hablaba de una tortuga blanca sobre un dibujo
## de bosque nocturno, y el del volcán, de una grieta de cristal sobre lo mismo.
const EPILOGUES: Dictionary = {
	&"forest": {
		"pages": [&"EPILOGUE_FOREST_1", &"EPILOGUE_FOREST_2", &"EPILOGUE_FOREST_3"],
		"pages_nia": [&"EPILOGUE_FOREST_1", &"EPILOGUE_FOREST_NIA_2",
				&"EPILOGUE_FOREST_3"],
		"image": "res://assets/ui/story_epilogue_forest.png",
	},
	&"ice": {
		"pages": [&"EPILOGUE_ICE_1", &"EPILOGUE_ICE_2", &"EPILOGUE_ICE_3"],
		"image": "res://assets/ui/story_epilogue_ice.png",
	},
	&"volcano": {
		"pages": [&"EPILOGUE_VOLCANO_1", &"EPILOGUE_VOLCANO_2", &"EPILOGUE_VOLCANO_3"],
		"image": "res://assets/ui/story_epilogue_volcano.png",
	},
}

## Reproduce el epílogo del mundo si este nivel lo cerraba. Devuelve si lo ha hecho.
func _play_epilogue() -> bool:
	if _config == null or not _config.is_boss_arena:
		return false
	if not EPILOGUES.has(_config.world_id):
		return false
	var story: StoryScreen = get_parent().get_node_or_null("StoryScreen") as StoryScreen
	if story == null:
		# Sin pantalla no se bloquea el paso al mundo siguiente: perderse una escena es
		# un incidente, quedarse sin poder avanzar es perder la partida.
		push_warning("ResultsPanel: no hay StoryScreen para el epílogo")
		return false

	var chapter: Dictionary = EPILOGUES[_config.world_id] as Dictionary
	var pages: Array[StringName] = []
	pages.assign(chapter["pages"] as Array)
	var pages_nia: Array[StringName] = []
	pages_nia.assign(chapter.get("pages_nia", chapter["pages"]) as Array)

	if not story.finished.is_connected(_on_epilogue_finished):
		story.finished.connect(_on_epilogue_finished)
	story.play_chapter(pages, pages_nia, String(chapter.get("image", "")))
	return true

func _on_epilogue_finished() -> void:
	_continue_to_next_level()


func _close_and_continue_after_interstitial(action: Callable) -> void:
	close()
	AdService.continue_after_interstitial(action)


func _continue_to_next_level() -> void:
	AdService.continue_after_interstitial(func() -> void:
		if not GameManager.go_to_next_level():
			GameManager.set_state(GameManager.GameState.PLAYING))

## Arranca el recuento y pone a Timy a celebrar.
##
## Los fotogramas de victoria estaban dibujados desde la v5 y no los usaba ninguna
## transición de estado: el nivel terminaba y el personaje se quedaba en la pose en que
## estuviera, normalmente cayendo.
func _start_count() -> void:
	_count_time = 0.0
	_tick_time = 0.0
	_counting = not _counters.is_empty()
	set_process(true)

	var player: Player = get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		player.celebrate()


func _process(delta: float) -> void:
	if not _counting:
		set_process(false)
		return
	_count_time += delta
	var progress: float = minf(_count_time / COUNT_TIME, 1.0)
	# Curva que frena al final: los últimos números pasan despacio, que es donde está la
	# gracia de ver subir un marcador.
	var eased: float = 1.0 - pow(1.0 - progress, 3.0)

	for counter: _Counter in _counters:
		counter.label.text = counter.format % roundi(float(counter.target) * eased)

	_tick_time += delta
	if _tick_time >= TICK_INTERVAL and progress < 1.0:
		_tick_time = 0.0
		AudioManager.play_sfx(&"ui_move", 1.6, -8.0)

	if progress >= 1.0:
		_counting = false
		AudioManager.play_sfx(&"ui_accept")


## Salta el recuento y deja las cifras finales. Lo llama cualquier pulsación: hacer esperar
## a quien ya ha visto bastante es la forma más rápida de que una celebración moleste.
func skip_count() -> void:
	if not _counting:
		return
	_counting = false
	for counter: _Counter in _counters:
		counter.label.text = counter.format % counter.target


func _unhandled_input(event: InputEvent) -> void:
	if _counting and (event is InputEventKey or event is InputEventScreenTouch
			or event is InputEventJoypadButton) and event.is_pressed():
		skip_count()
		get_viewport().set_input_as_handled()

func _record(records: Dictionary, key: String, prefix: String = "") -> String:
	if not records.has(key):
		return ""
	return "%s%d" % [prefix, int(records[key])]

func _record_time(records: Dictionary) -> String:
	if not records.has("time"):
		return ""
	return UiTheme.format_time(float(records["time"]))
