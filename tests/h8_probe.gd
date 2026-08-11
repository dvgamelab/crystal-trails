extends Node
## Sonda automática de H8: pulido, tutorial integrado y contrarreloj.
##
## Ejecutar:
##   godot --headless --path . tests/h8_probe.tscn
##
## H8 es la milestone más peligrosa de verificar a ojo, porque casi todo lo que
## añade es *ausencia* de problema: un efecto que no sale, un aviso que sale cuando
## no debe, un fundido que se queda a medias en negro. Nada de eso lanza un error;
## simplemente hace que el juego parezca roto. Así que se mide.
##
## Se comprueban cinco cosas y en este orden:
##   1. Que los efectos salen de un pool y NUNCA se instancian en caliente.
##   2. Que el fundido siempre vuelve a transparente.
##   3. Que el tutorial aparece donde no puedes morir y desaparece para siempre.
##   4. Que el reloj solo existe en contrarreloj.
##   5. Que reiniciar el nivel 5 recarga el 5 y no el 1.

const DUST_PATH: String = "res://assets/sprites/dust.png"
const SPARK_PATH: String = "res://assets/sprites/spark.png"
const CLOCK_PATH: String = "res://assets/ui/hud_clock.png"

const H8_KEYS: Array[StringName] = [
	&"OPT_FLASH", &"UI_TIME_ATTACK", &"UI_PAR_TIME", &"UI_PAR_BEATEN",
]

## Bloques que TIENEN que llegar al final. Un error de script dentro de una
## corrutina la aborta en silencio: no lanza, no suma un fallo, simplemente deja de
## comprobar. La primera versión de esta sonda dio 69 verdes y 0 fallos habiéndose
## saltado dos bloques enteros por eso. Cada bloque se apunta al terminar y aquí se
## comprueba que están todos.
const SECTIONS: Array[String] = [
	"arte", "localizacion", "ajustes", "formatos", "objetivos",
	"fundido", "efectos", "tutorial", "contrarreloj", "selector", "reinicio",
]

var _failures: int = 0
var _checks: int = 0
var _done: Array[String] = []

func _ready() -> void:
	_start_watchdog()
	_test_fx_art()
	_test_localization()
	_test_settings_flash()
	_test_time_formats()
	_test_par_times()
	await _test_fade()
	await _test_fx_pool()
	await _test_hints()
	await _test_time_attack_hud()
	await _test_level_select_toggle()
	_test_restart_keeps_level()
	await _finish()

func _section_done(name: String) -> void:
	_done.append(name)

# ---------------------------------------------------------------------------
# Arte de los efectos
# ---------------------------------------------------------------------------

## Las hojas tienen que ser de 4 fotogramas en horizontal, porque FxSprite divide
## el ancho entre hframes = 4. Si alguien regenera el arte con otro número, los
## efectos saldrían recortados y no daría ningún error.
func _test_fx_art() -> void:
	for path: String in [DUST_PATH, SPARK_PATH, CLOCK_PATH]:
		_check("existe %s" % path.get_file(), ResourceLoader.exists(path))

	var dust: Texture2D = load(DUST_PATH) as Texture2D
	var spark: Texture2D = load(SPARK_PATH) as Texture2D
	if dust == null or spark == null:
		_fail("las texturas de efectos no cargan")
		return

	_check("la hoja de polvo es divisible en 4 fotogramas cuadrados",
			dust.get_width() == dust.get_height() * 4)
	_check("la hoja de destellos es divisible en 4 fotogramas cuadrados",
			spark.get_width() == spark.get_height() * 4)
	# Cabe en la pantalla de 320x180 sin taparla: un efecto de 32 px de lado sobre
	# un jugador de 20 px sería un fogonazo, no una pista de lo que ha pasado.
	_check("los fotogramas de efecto miden 12 px o menos",
			dust.get_height() <= 12 and spark.get_height() <= 12)
	_section_done("arte")

func _test_localization() -> void:
	for key: StringName in H8_KEYS:
		var es: String = _translate(key, "es")
		var en: String = _translate(key, "en")
		_check("'%s' traducida en es y en" % key,
				es != String(key) and en != String(key) and not es.is_empty()
				and not en.is_empty())
		_check("'%s' no es la misma cadena en los dos idiomas" % key, es != en)
	_section_done("localizacion")

func _translate(key: StringName, locale: String) -> String:
	var previous: String = TranslationServer.get_locale()
	TranslationServer.set_locale(locale)
	var value: String = TranslationServer.translate(key)
	TranslationServer.set_locale(previous)
	return value

## El ajuste de fogonazos tiene que ser INDEPENDIENTE del de sacudida: son dos
## necesidades de accesibilidad distintas y compartirlas obligaría a renunciar a
## una para apagar la otra.
func _test_settings_flash() -> void:
	_check("Settings tiene flash_intensity", &"flash_intensity" in Settings)
	_check("y arranca al 100%", is_equal_approx(Settings.flash_intensity, 1.0))

	var shake: float = Settings.screen_shake
	Settings.flash_intensity = 0.0
	_check("apagar los fogonazos no toca la sacudida",
			is_equal_approx(Settings.screen_shake, shake))

	# Ida y vuelta por disco: un ajuste que no se persiste hay que volver a poner en
	# cada arranque, y eso en accesibilidad es inaceptable.
	Settings.save_settings()
	Settings.flash_intensity = 1.0
	Settings.load_settings()
	_check("flash_intensity sobrevive a guardar y cargar",
			is_equal_approx(Settings.flash_intensity, 0.0))
	Settings.flash_intensity = 1.0
	Settings.save_settings()
	_section_done("ajustes")

func _test_time_formats() -> void:
	_check("format_time(0) = 0:00.0", UiTheme.format_time(0.0) == "0:00.0")
	_check("format_time(95.4) = 1:35.4", UiTheme.format_time(95.4) == "1:35.4")
	_check("format_time(600) = 10:00.0", UiTheme.format_time(600.0) == "10:00.0")
	# Un tiempo negativo no debería existir, pero si llega no puede salir "-1:59".
	_check("format_time no produce basura con negativos",
			UiTheme.format_time(-3.0) == "0:00.0")
	_check("format_time_short(0) = -", UiTheme.format_time_short(0.0) == "-")
	_check("format_time_short(95.4) = 1:35", UiTheme.format_time_short(95.4) == "1:35")
	_section_done("formatos")

## Sin objetivo no hay contrarreloj: un nivel con par_time 0 dejaría el reloj sin
## nada contra lo que competir y los resultados sin fila de objetivo.
func _test_par_times() -> void:
	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		_fail("no hay secuencia de niveles")
		return
	var missing: Array[String] = []
	for i: int in sequence.size():
		var config: LevelConfig = sequence.get_level(i)
		if config == null or config.par_time <= 0.0:
			missing.append("%d" % (i + 1))
	_check("los %d niveles tienen tiempo objetivo%s" % [sequence.size(),
			"" if missing.is_empty() else " (faltan: %s)" % ", ".join(missing)],
			missing.is_empty())
	_section_done("objetivos")

# ---------------------------------------------------------------------------
# Fundido entre escenas
# ---------------------------------------------------------------------------

## Lo que se mide aquí es que el fundido SIEMPRE termina transparente. Un fundido
## que se queda a medias en negro no da error: deja el juego aparentemente colgado,
## y es el fallo más caro de esta milestone porque parece un cuelgue de verdad.
##
## No se llama a change_scene_faded porque cambiaría la escena de la propia sonda.
func _test_fade() -> void:
	var rect: ColorRect = GameManager._fade_rect
	_check("GameManager tiene su rectángulo de fundido", rect != null)
	if rect == null:
		return

	# Se pregunta por la COBERTURA, no por el alfa del rectángulo: desde que la cortinilla
	# la dibuja un shader, el rectángulo está siempre opaco y quien decide lo que se ve es
	# el avance. Mirar color.a era mirar el cómo, no el qué.
	_check("el fundido arranca transparente",
			is_equal_approx(GameManager.get_transition_coverage(), 0.0))
	_check("y no se come los toques",
			rect.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var layer: CanvasLayer = rect.get_parent() as CanvasLayer
	_check("va por encima del HUD (capa 80) y de los menús",
			layer != null and layer.layer > 80)
	# Más de medio segundo en un móvil se percibe como que la app se ha quedado
	# pensando. §6.9 pide transiciones rápidas.
	_check("el fundido dura menos de 0,4 s", GameManager.FADE_TIME < 0.4)

	await GameManager._fade_to(1.0)
	_check("fundir a negro llega a opaco",
			is_equal_approx(GameManager.get_transition_coverage(), 1.0))
	await GameManager._fade_to(0.0)
	_check("y volver deja la pantalla limpia",
			is_equal_approx(GameManager.get_transition_coverage(), 0.0))

	# Interrumpir un fundido a mitad no debe dejar dos tweens peleándose por el
	# mismo alfa: el segundo mata al primero.
	GameManager._fade_to(1.0)
	await _wait(2)
	await GameManager._fade_to(0.0)
	_check("un fundido interrumpido termina igualmente en transparente",
			is_equal_approx(GameManager.get_transition_coverage(), 0.0))
	_section_done("fundido")

# ---------------------------------------------------------------------------
# Efectos
# ---------------------------------------------------------------------------

func _test_fx_pool() -> void:
	var level: Node2D = await _load_level(0)
	if level == null:
		return

	var fx: FxPool = level.call(&"get_fx_pool") as FxPool
	_check("el nivel tiene un FxPool", fx != null)
	if fx == null:
		level.queue_free()
		await _wait(4)
		return

	var children_before: int = fx.get_child_count()
	_check("el pool se construye al arrancar (%d hijos)" % children_before,
			children_before >= FxPool.POOL_SIZE * 2)

	# --- Cada señal produce su efecto ---
	var sparks: int = fx.spawned_sparks
	EventBus.fragment_collected.emit(1, Vector2(100.0, 100.0))
	await _wait(1)
	_check("recoger un fragmento suelta un destello", fx.spawned_sparks > sparks)

	sparks = fx.spawned_sparks
	EventBus.crystal_collected.emit(3, Vector2(100.0, 100.0))
	await _wait(1)
	_check("recoger un cristal suelta varios destellos",
			fx.spawned_sparks >= sparks + 3)

	sparks = fx.spawned_sparks
	EventBus.trail_created.emit(Vector2(80.0, 200.0), 1, 5)
	await _wait(1)
	_check("crear un sendero suelta un destello", fx.spawned_sparks > sparks)

	# --- El umbral del polvo al aterrizar ---
	var dust: int = fx.spawned_dust
	EventBus.player_landed.emit(FxPool.LAND_DUST_SPEED - 40.0)
	await _wait(1)
	_check("un aterrizaje suave NO levanta polvo", fx.spawned_dust == dust)

	EventBus.player_landed.emit(FxPool.LAND_DUST_MAX_SPEED)
	await _wait(1)
	_check("una caída fuerte levanta dos nubes de polvo",
			fx.spawned_dust == dust + 2)

	# --- Un derrumbe largo levanta más polvo que uno corto ---
	dust = fx.spawned_dust
	EventBus.trail_collapsed.emit(Vector2(120.0, 200.0), 3)
	await _wait(1)
	var short_collapse: int = fx.spawned_dust - dust
	dust = fx.spawned_dust
	EventBus.trail_collapsed.emit(Vector2(120.0, 200.0), 16)
	await _wait(1)
	_check("un derrumbe de 16 segmentos levanta más polvo que uno de 3",
			fx.spawned_dust - dust > short_collapse)

	# --- CERO instanciación en caliente (§8) ---
	# Esta es la comprobación que de verdad importa: 200 efectos seguidos, muchos
	# más de los que caben en el pool, y ni un nodo nuevo.
	for i: int in 200:
		EventBus.fragment_collected.emit(1, Vector2(float(i), 100.0))
	await _wait(2)
	_check("200 efectos seguidos no crean ni un nodo nuevo",
			fx.get_child_count() == children_before)

	# --- Los efectos se apagan solos ---
	await _wait(30)  # de sobra para 0,30 s de polvo a 60 Hz
	var busy: int = 0
	for child: Node in fx.get_children():
		if child is FxSprite and (child as FxSprite).is_busy():
			busy += 1
	_check("pasada su duración no queda ningún efecto encendido", busy == 0)

	# --- El fogonazo respeta la accesibilidad ---
	Settings.flash_intensity = 0.0
	var flashes: int = fx.flashes
	EventBus.player_died.emit(&"probe")
	await _wait(1)
	_check("con los fogonazos a 0 no se dispara ninguno", fx.flashes == flashes)

	Settings.flash_intensity = 1.0
	EventBus.player_died.emit(&"probe")
	await _wait(1)
	_check("y al 100% sí", fx.flashes > flashes)

	# Y que el fogonazo llegue de verdad a taparse: contar llamadas no basta, porque
	# un fogonazo al 6% de opacidad es indistinguible de no tener fogonazo. Se mide
	# el alfa justo al dispararlo, con el árbol pausado para que el tween de apagado
	# no haya podido avanzar todavía.
	get_tree().paused = true
	EventBus.secret_unlocked.emit(&"level_01")
	_check("el fogonazo arranca con opacidad visible (%.2f)" % fx._flash.color.a,
			fx._flash.color.a >= 0.25)
	# Pero nunca opaco: un blanco total tapa la acción y en un móvil al sol duele.
	_check("y nunca llega a tapar la pantalla", fx._flash.color.a <= 0.6)
	get_tree().paused = false
	await _wait(20)
	_check("y se apaga solo", fx._flash.color.a < 0.05)

	level.queue_free()
	await _wait(4)
	_section_done("efectos")

# ---------------------------------------------------------------------------
# Tutorial integrado (§6.4)
# ---------------------------------------------------------------------------

func _test_hints() -> void:
	# Save limpio: si el tutorial ya estuviese marcado como aprendido, las zonas se
	# autodestruirían y esta prueba no probaría nada.
	var tutorial: Dictionary = SaveSystem.get_data()["tutorial"] as Dictionary
	tutorial.clear()

	var config: LevelConfig = GameManager.sequence.get_level(0)
	var rows: PackedStringArray = config.get_rows()
	var trail_cells: Array[Vector2i] = _find_symbol(rows, "h")
	var collapse_cells: Array[Vector2i] = _find_symbol(rows, "H")
	_check("el nivel 1 tiene una zona de tutorial del sendero",
			trail_cells.size() == 1)
	_check("y una del derrumbe", collapse_cells.size() == 1)

	# §6.4: se enseña DONDE NO PUEDES MORIR. La del sendero va sobre suelo firme y
	# sin un solo enemigo en el rectángulo de la zona.
	if not trail_cells.is_empty():
		var cell: Vector2i = trail_cells[0]
		_check("la zona del sendero pisa suelo firme",
				_is_solid(rows, cell + Vector2i(0, 1)))
		_check("y no tiene ningún enemigo dentro",
				_enemies_near(rows, cell, 3) == 0)
		# Y tiene que servir para algo: dentro del alcance de la zona hay un muro de 3
		# tiles, que es la altura que el salto NO alcanza por diseño.
		#
		# Se busca en el ANCHO DE LA ZONA (5 celdas a cada lado) y no en las dos celdas
		# pegadas. El aviso se ve desde cualquier punto de su rectángulo, así que exigir
		# que el muro esté en la celda de al lado era una restricción inventada: al
		# mover el aviso a un sitio al que de verdad se puede llegar, el muro quedó a
		# dos celdas y la comprobación falló sin que nada estuviera mal.
		var wall_near: bool = false
		for dx: int in range(-5, 6):
			if _wall_height(rows, cell + Vector2i(dx, 0)) >= 3:
				wall_near = true
				break
		_check("y hay un muro que no se puede saltar dentro de su zona", wall_near)

		# Lo que de verdad importaba y no se comprobaba: que se pueda LLEGAR al aviso.
		# El de H8 acabó dentro de la habitación secreta del nivel 1, sellada hasta
		# resolver el secreto cromático, así que el aviso que enseña la mecánica central
		# del juego era invisible hasta el final. Todo lo de arriba pasaba igual.
		_check("y sobre todo: se puede LLEGAR hasta el aviso",
				_is_reachable(rows, cell))

	# La del derrumbe es al contrario: sin enemigo debajo no hay nada que enseñar.
	if not collapse_cells.is_empty():
		var cell: Vector2i = collapse_cells[0]
		_check("la zona del derrumbe tiene un enemigo cerca",
				_enemies_near(rows, cell, 4) >= 1)
		_check("y se llega a ella por suelo firme",
				_is_solid(rows, cell + Vector2i(-2, 1)))

	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var hints: Array[HintZone] = level.call(&"get_hints") as Array[HintZone]
	_check("el nivel instancia las 2 zonas", hints.size() == 2)
	if hints.size() < 2:
		level.queue_free()
		await _wait(4)
		return

	var actions: Array[int] = []
	for zone: HintZone in hints:
		actions.append(int(zone.action))
	_check("las dos zonas enseñan mecánicas distintas",
			actions.has(int(HintZone.Action.TRAIL))
			and actions.has(int(HintZone.Action.COLLAPSE)))

	# --- Sin texto: es el punto de §6.4 ---
	var labels: int = 0
	for zone: HintZone in hints:
		for child: Node in zone.get_children():
			if child is Label or child is RichTextLabel:
				labels += 1
	_check("el tutorial no usa ni una etiqueta de texto", labels == 0)

	# --- El icono aparece al entrar y no antes ---
	var zone_trail: HintZone = hints[0] if hints[0].action == HintZone.Action.TRAIL else hints[1]
	_check("el icono arranca invisible", zone_trail._alpha <= 0.001)

	# El jugador empieza junto a la zona del sendero, así que se le mete dentro a
	# mano en lugar de esperar a que llegue andando.
	var player: Player = level.call(&"get_player") as Player
	if player != null:
		player.global_position = zone_trail.global_position
		await _wait(20)
		_check("entrar en la zona hace aparecer el icono", zone_trail._alpha > 0.3)

	# --- Hacer la mecánica la aprende para siempre ---
	EventBus.trail_created.emit(Vector2.ZERO, 1, 4)
	await _wait(30)
	# La zona se desvanece y se libera sola. Se comprueba justo eso — que ya no
	# está — y no su alfa: leer una propiedad de un nodo liberado es un error de
	# script, y un error de script aborta la corrutina y se lleva por delante las
	# comprobaciones siguientes sin sumar ni un fallo. Así fue como esta misma
	# prueba dio verde sin haber comprobado la mitad de lo que dice comprobar.
	_check("aprender la mecánica hace desaparecer la zona",
			not is_instance_valid(zone_trail))
	var saved: Dictionary = SaveSystem.get_data()["tutorial"] as Dictionary
	_check("y queda guardado en el save", bool(saved.get("trail", false)))

	level.queue_free()
	await _wait(4)

	# --- Con la mecánica aprendida, la zona ni se construye ---
	var level2: Node2D = await _load_level(0)
	if level2 == null:
		return
	var hints2: Array[HintZone] = level2.call(&"get_hints") as Array[HintZone]
	var alive: int = 0
	for zone: HintZone in hints2:
		if is_instance_valid(zone) and not zone.is_queued_for_deletion():
			alive += 1
	_check("al volver al nivel ya no queda la zona aprendida", alive == 1)

	level2.queue_free()
	await _wait(4)
	(SaveSystem.get_data()["tutorial"] as Dictionary).clear()
	SaveSystem.save_game()
	_section_done("tutorial")

# ---------------------------------------------------------------------------
# Contrarreloj
# ---------------------------------------------------------------------------

func _test_time_attack_hud() -> void:
	# --- Fuera del modo, el HUD no lleva reloj (§7: el HUD es sagrado) ---
	GameManager.time_attack = false
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var hud: Hud = level.call(&"get_hud") as Hud
	_check("el nivel tiene HUD", hud != null)
	if hud == null:
		level.queue_free()
		await _wait(4)
		return

	_check("en partida normal no hay reloj en el HUD",
			not hud._clock_icon.visible and not hud._time_label.visible)
	level.queue_free()
	await _wait(4)

	# --- En contrarreloj sí, y avanza ---
	GameManager.time_attack = true
	var level2: Node2D = await _load_level(0)
	if level2 == null:
		return
	var hud2: Hud = level2.call(&"get_hud") as Hud
	_check("en contrarreloj el reloj está visible",
			hud2._clock_icon.visible and hud2._time_label.visible)
	_check("el reloj tiene icono", hud2._clock_icon.texture != null)

	await _wait(40)
	var shown: String = hud2._time_label.text
	_check("el reloj marca el tiempo con formato m:ss.d (%s)" % shown,
			shown.match("*:??.?"))
	_check("y coincide con el cronómetro del gestor",
			shown == UiTheme.format_time(GameManager.level_time))

	# Pasado el objetivo el reloj se tiñe: es el aviso de que el récord ya no cae.
	GameManager.level_time = level2.call(&"get_config").par_time + 10.0
	await _wait(2)
	_check("pasado el objetivo el reloj cambia de color",
			hud2._time_label.modulate != Color(1, 1, 1))

	# --- Los resultados comparan contra el objetivo ---
	var results: ResultsPanel = level2.call(&"get_results_panel") as ResultsPanel
	_check("el nivel tiene panel de resultados", results != null)
	if results != null:
		var config: LevelConfig = level2.call(&"get_config") as LevelConfig
		EventBus.level_completed.emit(config.level_id, 1000,
				config.par_time - 5.0, 12, 4)
		await _wait(6)
		_check("los resultados muestran el tiempo objetivo",
				_labels_contain(results, tr(&"UI_PAR_TIME")))
		_check("y avisan de haberlo batido",
				_labels_contain(results, tr(&"UI_PAR_BEATEN")))
		results.close()
		await _wait(2)

	GameManager.time_attack = false
	level2.queue_free()
	await _wait(4)
	_section_done("contrarreloj")

## La selección de nivel no es una escena suelta: es un nodo del título, porque en
## todo el juego solo hay DOS escenas de nivel superior (§8). Así que se instancia
## el título y se saca de dentro.
func _test_level_select_toggle() -> void:
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	_check("la escena del título carga", scene != null)
	if scene == null:
		return
	var title: Node = scene.instantiate()
	add_child(title)
	await _wait(6)

	var select: LevelSelect = title.get_node_or_null("LevelSelect") as LevelSelect
	_check("el título contiene la selección de nivel", select != null)
	if select == null:
		title.queue_free()
		await _wait(4)
		return

	select.open()
	await _wait(4)

	var rows: Node = select._rows
	_check("el interruptor de contrarreloj es la primera fila",
			rows.get_child_count() > 0 and rows.get_child(0) is HBoxContainer)

	# El foco inicial NO puede estar en el interruptor: quien abre esta pantalla
	# viene a jugar, y pulsar aceptar tiene que arrancar el nivel 1.
	#
	# Antes esto se comprobaba mirando de quién colgaba el botón enfocado: los niveles eran
	# hijos directos del VBox y el interruptor vivía dentro de una fila HBox, así que el
	# padre servía para distinguirlos. Ese atajo dejó de valer cuando los niveles pasaron a
	# ser tarjetas con récords y medalla, que también son filas HBox. La comprobación fallaba
	# sin que hubiera nada mal: era un proxy de la estructura, no de lo que importa.
	#
	# Ahora se comprueba lo que de verdad significa «el foco está en un nivel»: que el botón
	# enfocado sea el del primer nivel, el que el jugador espera arrancar al pulsar aceptar.
	var focused: Button = _focused_button(select)
	var first_level: String = "1. %s" % tr(GameManager.sequence.get_level(0).name_key)
	_check("el foco inicial está en el nivel 1, no en el interruptor (%s)"
			% ("nada" if focused == null else focused.text),
			focused != null and focused.text == first_level)

	var toggle: Button = _first_button_in(rows.get_child(0))
	_check("el interruptor tiene botón", toggle != null)
	if toggle != null:
		var before: bool = GameManager.time_attack
		toggle.pressed.emit()
		await _wait(2)
		_check("pulsarlo cambia el modo", GameManager.time_attack != before)
		_check("y la etiqueta refleja el estado nuevo",
				toggle.text == tr(&"OPT_ON" if GameManager.time_attack else &"OPT_OFF"))
		toggle.pressed.emit()
		await _wait(2)
		_check("y volver a pulsarlo lo deja como estaba",
				GameManager.time_attack == before)

	title.queue_free()
	await _wait(4)
	_section_done("selector")

## El fallo que esta comprobación existe para cazar: al pasar el reinicio a recargar
## la escena, la escena Level carga su configuración por DEFECTO si nadie le dice
## otra cosa. Reiniciar el nivel 5 te habría dejado en el 1.
func _test_restart_keeps_level() -> void:
	var sequence: LevelSequence = GameManager.sequence
	if sequence == null or sequence.size() < 5:
		_fail("no hay suficientes niveles para probar el reinicio")
		return

	GameManager.current_level_id = sequence.get_level(4).level_id
	var config: LevelConfig = GameManager.get_current_level_config()
	_check("reiniciar el nivel 5 recarga el 5, no el 1",
			config != null and config.level_id == sequence.get_level(4).level_id)

	# El gym no está en la secuencia: ahí el reinicio tiene que recargar la escena
	# actual en lugar de cargar un nivel que no existe.
	GameManager.current_level_id = &"gym"
	_check("un nivel fuera de la secuencia (el gym) no resuelve configuración",
			GameManager.get_current_level_config() == null)
	_section_done("reinicio")

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _load_level(index: int) -> Node2D:
	GameManager.pending_level_config = GameManager.sequence.get_level(index)
	var scene: PackedScene = load("res://scenes/levels/level.tscn") as PackedScene
	if scene == null:
		_fail("no se pudo cargar la escena de nivel")
		return null
	var level: Node2D = scene.instantiate() as Node2D
	add_child(level)
	await _wait(20)
	return level

func _find_symbol(rows: PackedStringArray, symbol: String) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			if row[x] == symbol:
				found.append(Vector2i(x, y))
	return found

func _at(rows: PackedStringArray, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size():
		return "."
	var row: String = rows[cell.y]
	if cell.x < 0 or cell.x >= row.length():
		return "."
	return row[cell.x]

func _is_solid(rows: PackedStringArray, cell: Vector2i) -> bool:
	var symbol: String = _at(rows, cell)
	return symbol == "#" or symbol == "S" or symbol == "X" or symbol == "="

## Cuántas celdas de enemigo hay en un radio de `radius` celdas.
func _enemies_near(rows: PackedStringArray, cell: Vector2i, radius: int) -> int:
	var total: int = 0
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if "smpbc".contains(_at(rows, cell + Vector2i(dx, dy))):
				total += 1
	return total

## ¿Se puede llegar a esta celda desde el punto de aparición sin resolver el secreto?
##
## Relleno por inundación sobre el espacio libre, con los muros secretos como SÓLIDOS.
## No simula saltos: responde a "¿está conectado con el aire donde nace el jugador?",
## que es lo que distingue un sitio difícil de un sitio sellado.
func _is_reachable(rows: PackedStringArray, target: Vector2i) -> bool:
	var spawn: Vector2i = Vector2i(-1, -1)
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] == "P":
				spawn = Vector2i(x, y)
	if spawn.x < 0:
		return false

	var seen: Dictionary = {spawn: true}
	var queue: Array[Vector2i] = [spawn]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if cell == target:
			return true
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if next.y < 0 or next.y >= rows.size():
				continue
			if next.x < 0 or next.x >= rows[next.y].length():
				continue
			if seen.has(next) or _is_solid(rows, next):
				continue
			seen[next] = true
			queue.append(next)
	return seen.has(target)

## Altura de la columna sólida que empieza en `cell` y sube.
func _wall_height(rows: PackedStringArray, cell: Vector2i) -> int:
	var height: int = 0
	var probe: Vector2i = cell
	while _is_solid(rows, probe):
		height += 1
		probe += Vector2i(0, -1)
	return height

func _labels_contain(node: Node, needle: String) -> bool:
	if needle.is_empty():
		return false
	for child: Node in _descendants(node):
		if child is Label and (child as Label).text.contains(needle):
			return true
	return false

func _focused_button(node: Node) -> Button:
	for child: Node in _descendants(node):
		if child is Button and (child as Button).has_focus():
			return child as Button
	return null

func _first_button_in(node: Node) -> Button:
	for child: Node in _descendants(node):
		if child is Button:
			return child as Button
	return null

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
	# Sin esto, un error de script a mitad de una corrutina daría un verde falso:
	# lo que no se ejecuta no falla.
	var missing: Array[String] = []
	for section: String in SECTIONS:
		if not _done.has(section):
			missing.append(section)
	_check("los %d bloques de la sonda llegan al final%s" % [SECTIONS.size(),
			"" if missing.is_empty() else " (abortados: %s)" % ", ".join(missing)],
			missing.is_empty())

	# Se vacía la cola de borrado antes de salir. Sin esto, los niveles y el título
	# que la sonda ha ido creando siguen pendientes de liberar cuando llega el quit,
	# y Godot los cuenta como fugas: cinco avisos de fuga que no eran del juego sino
	# de la sonda, justo el ruido que hace que se dejen de mirar los avisos.
	for child: Node in get_children():
		child.queue_free()
	await _wait(6)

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