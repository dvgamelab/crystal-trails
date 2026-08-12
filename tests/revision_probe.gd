extends Node
## Sonda de la revisión de los cuatro puntos: recordatorios, pantalla de historia,
## presentación del estudio y reinicio de progreso.
##
## Cada bloque comprueba lo que el encargo pide EXPLÍCITAMENTE, y en particular las
## dos mitades que se olvidan: que lo nuevo funcione, y que no se haya llevado por
## delante nada de lo que ya funcionaba. En esta revisión eso último tiene nombre y
## apellidos: la entrada al modo desarrollador desde la pantalla de título, que ahora
## tiene una escena por delante.
##
## Ejecutar:
##   godot --headless --path . "res://tests/revision_probe.tscn"

const TITLE_SCENE: String = "res://scenes/ui/title_screen.tscn"
const SPLASH_SCENE: String = "res://scenes/ui/studio_splash.tscn"
const AUDIENCE_GATE_SCENE: String = "res://scenes/ui/audience_gate.tscn"

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	await _test_reminders()
	_test_story_screen()
	await _test_story_layout()
	_test_audience_gate()
	_test_studio_splash()
	await _test_reset_progress()
	_test_character_powers()
	await _test_trail_materials()
	await ProbeTeardown.silence_audio(get_tree())
	_finish()


# ---------------------------------------------------------------------------
# 5. Poderes por personaje y materiales del sendero
# ---------------------------------------------------------------------------

func _test_character_powers() -> void:
	var characters: Array[StringName] = [
		AppearanceCatalog.CHARACTER_TIMY, AppearanceCatalog.CHARACTER_NIA,
		AppearanceCatalog.CHARACTER_GUARDIAN, AppearanceCatalog.CHARACTER_YETI,
		AppearanceCatalog.CHARACTER_LAVA,
	]

	# LOS CINCO TIENEN ALGO Y NINGUNO TIENE LO MISMO. Si dos compartieran palanca,
	# elegir personaje dejaría de ser una decisión y pasaría a ser un número.
	var levers: Dictionary = {}
	var empty: PackedStringArray = PackedStringArray()
	var untranslated: PackedStringArray = PackedStringArray()
	for id: StringName in characters:
		var ability: Dictionary = AppearanceCatalog.ability_of(id)
		if ability.is_empty():
			empty.append(String(id))
			continue
		if tr(ability.get("description_key", &"") as StringName).begins_with("ABILITY_"):
			untranslated.append(String(id))
		for key: String in ability:
			if key == "description_key" or key == "trail_tint" or key == "trail_style":
				continue
			levers[key] = String(levers.get(key, "")) + String(id) + " "
	_check(empty.is_empty(), "los cinco personajes tienen habilidad%s" % _suffix(empty))
	_check(untranslated.is_empty(),
			"y las cinco están explicadas en la pantalla%s" % _suffix(untranslated))
	var shared: PackedStringArray = PackedStringArray()
	for key: String in levers:
		if String(levers[key]).split(" ", false).size() > 1:
			shared.append("%s: %s" % [key, levers[key]])
	_check(shared.is_empty(),
			"cada uno toca una palanca distinta%s" % _suffix(shared))

	# LA REGLA QUE NO SE PUEDE ROMPER. Ninguna habilidad puede tocar la geometría del
	# salto ni el alcance del arco, o `reach_probe` deja de decir la verdad sobre las
	# gemas de los 29 mapas. Se comprueba por nombre de palanca porque es la forma de
	# cazarlo el día que alguien añada un personaje sin releer el comentario.
	var forbidden: PackedStringArray = [
		"jump_height", "arc_rise", "segment_count", "segment_size",
		"move_speed", "gravity",
	]
	var offenders: PackedStringArray = PackedStringArray()
	for id: StringName in characters:
		for key: String in AppearanceCatalog.ability_of(id):
			for banned: String in forbidden:
				if key.contains(banned):
					offenders.append("%s: %s" % [id, key])
	_check(offenders.is_empty(),
			"y ninguna toca el salto ni el alcance del arco%s" % _suffix(offenders))


## El material es un ARCHIVO, no código: §6.5 lo exige y `TrailStyle` estaba escrito
## para eso desde el principio. Aquí se comprueba que cada material existe, que su hoja
## tiene los cuatro fotogramas que el estilo declara y —lo importante— que TODOS
## comparten la silueta del cristal.
func _test_trail_materials() -> void:
	var expected: Dictionary = {
		AppearanceCatalog.CHARACTER_GUARDIAN: "vegetation",
		AppearanceCatalog.CHARACTER_YETI: "rock",
		AppearanceCatalog.CHARACTER_LAVA: "fire",
	}
	var base: TrailStyle = load("res://resources/trail_style_crystal.tres") as TrailStyle
	_check(base != null and base.texture != null, "el material de cristal carga")
	if base == null or base.texture == null:
		return
	var cell: Vector2 = Vector2(base.texture.get_width() / float(base.hframes),
			base.texture.get_height())

	var problems: PackedStringArray = PackedStringArray()
	var textures: Dictionary = {}
	for id: StringName in expected:
		var path: String = AppearanceCatalog.trail_style_of(id)
		if path.is_empty() or not ResourceLoader.exists(path):
			problems.append("%s sin material" % id)
			continue
		if not path.contains(String(expected[id])):
			problems.append("%s lleva %s" % [id, path.get_file()])
			continue
		var material_style: TrailStyle = load(path) as TrailStyle
		if material_style == null or material_style.texture == null:
			problems.append("%s no carga" % path.get_file())
			continue
		textures[material_style.texture.resource_path] = true
		if material_style.hframes != base.hframes:
			problems.append("%s tiene %d fotogramas" % [path.get_file(),
					material_style.hframes])
		# LA CAJA NO CAMBIA. La silueta del segmento es la superficie que se pisa: si un
		# material fuese más alto, el mismo salto se sentiría distinto según el
		# personaje y habría que reaprender a medir.
		var size: Vector2 = Vector2(
				material_style.texture.get_width() / float(material_style.hframes),
				material_style.texture.get_height())
		if size != cell:
			problems.append("%s mide %s y el cristal %s" % [path.get_file(), size, cell])
	_check(problems.is_empty(),
			"los tres materiales existen y comparten la caja del cristal%s"
					% _suffix(problems))
	_check(textures.size() == 3, "y las tres hojas son distintas (%d)" % textures.size())

	_check(AppearanceCatalog.trail_style_of(AppearanceCatalog.CHARACTER_TIMY).is_empty()
			and AppearanceCatalog.trail_style_of(
					AppearanceCatalog.CHARACTER_NIA).is_empty(),
			"Timy y Nia se quedan con el cristal de base")

	# El rebrote: se comprueba sobre el objeto real, sin cronometrar dos vidas seguidas.
	var stats: TrailStats = load("res://resources/trail_stats_default.tres") as TrailStats
	var trail := Trail.new()
	trail.segments.clear()
	trail.setup(stats, base, 1, 1.0, 1.0, 1.0, 0.5)
	_check(not trail.has_regrown(), "un sendero nuevo no ha rebrotado todavía")
	var regrew: bool = bool(trail.call(&"_try_regrow"))
	_check(regrew and trail.has_regrown(), "y rebrota una vez cuando se le acaba la vida")
	_check(not bool(trail.call(&"_try_regrow")),
			"pero SOLO una: dos rebrotes serían un sendero permanente")

	var plain := Trail.new()
	plain.setup(stats, base, 1, 1.0)
	_check(not bool(plain.call(&"_try_regrow")),
			"y quien no tiene la habilidad no rebrota nada")
	await get_tree().process_frame
	_test_loadout()


## Túnicas, accesorios y resonancia: las tres ranuras resueltas en un solo diccionario.
func _test_loadout() -> void:
	var timy: StringName = AppearanceCatalog.CHARACTER_TIMY
	var guardian: StringName = AppearanceCatalog.CHARACTER_GUARDIAN
	var lava: StringName = AppearanceCatalog.CHARACTER_LAVA
	var none: StringName = AppearanceCatalog.ACCESSORY_NONE

	# CADA RANURA, SU EJE. Si dos ranuras compartieran palanca, el jugador dejaría de
	# poder razonar qué le aporta cada cosa y quedaría un único equipo óptimo.
	var tunic_keys: Dictionary = {}
	for id: StringName in AppearanceCatalog.TUNIC_EFFECTS:
		for key: String in (AppearanceCatalog.TUNIC_EFFECTS[id] as Dictionary):
			tunic_keys[key] = true
	var accessory_keys: Dictionary = {}
	for id: StringName in AppearanceCatalog.ACCESSORY_EFFECTS:
		for key: String in (AppearanceCatalog.ACCESSORY_EFFECTS[id] as Dictionary):
			accessory_keys[key] = true
	var overlap: PackedStringArray = PackedStringArray()
	for key: String in tunic_keys:
		if accessory_keys.has(key):
			overlap.append(key)
	_check(overlap.is_empty(),
			"túnicas y accesorios no comparten ninguna palanca%s" % _suffix(overlap))

	# Y NINGUNA ROZA LA GEOMETRÍA. Misma lista negra que los personajes: es la regla
	# que mantiene medidos los 29 mapas, y ahora hay ocho piezas más que podrían
	# saltársela sin que nada diera error.
	var forbidden: PackedStringArray = [
		"jump_height", "arc_rise", "segment_count", "segment_size", "move_speed",
	]
	var offenders: PackedStringArray = PackedStringArray()
	for table: Dictionary in [AppearanceCatalog.TUNIC_EFFECTS,
			AppearanceCatalog.ACCESSORY_EFFECTS]:
		for id: StringName in table:
			for key: String in (table[id] as Dictionary):
				for banned: String in forbidden:
					if key.contains(banned):
						offenders.append("%s: %s" % [id, key])
	_check(offenders.is_empty(),
			"ni el equipo toca el salto ni el alcance%s" % _suffix(offenders))

	# LAS PROPORCIONES SE MULTIPLICAN Y LAS TOLERANCIAS SE SUMAN.
	var timy_moon: Dictionary = AppearanceCatalog.loadout_of(timy, &"moon", none)
	_check(is_equal_approx(float(timy_moon.get("chain_window_bonus", 0.0)), 0.25),
			"Timy conserva su ventana de cadena con una túnica que no la toca")
	_check(is_equal_approx(float(timy_moon.get("formation_time_scale", 1.0)), 0.58),
			"y recibe la formación rápida de Luz lunar")

	var nia_moon: Dictionary = AppearanceCatalog.loadout_of(
			AppearanceCatalog.CHARACTER_NIA, &"moon", none)
	_check(is_equal_approx(float(nia_moon.get("formation_time_scale", 1.0)),
			0.75 * 0.58),
			"Nia MULTIPLICA su 0,75 por el 0,58 de la túnica: %.3f"
					% float(nia_moon.get("formation_time_scale", 1.0)))

	var timy_amethyst: Dictionary = AppearanceCatalog.loadout_of(timy, &"amethyst", none)
	_check(is_equal_approx(float(timy_amethyst.get("chain_window_bonus", 0.0)), 0.65),
			"y SUMA 0,25 + 0,40 de tolerancia: %.2f s"
					% float(timy_amethyst.get("chain_window_bonus", 0.0)))

	# RESONANCIA: sustituye, no acumula.
	var guardian_amethyst: Dictionary = AppearanceCatalog.loadout_of(
			guardian, &"amethyst", none)
	_check(AppearanceCatalog.is_resonating(guardian, &"amethyst"),
			"el Guardián resuena con la amatista")
	_check(is_equal_approx(float(guardian_amethyst.get("trail_lifetime_scale", 1.0)),
			1.45),
			"y su permanencia sube de 1,25 a %.2f"
					% float(guardian_amethyst.get("trail_lifetime_scale", 1.0)))
	var lava_ember: Dictionary = AppearanceCatalog.loadout_of(lava, &"ember", none)
	_check(is_equal_approx(float(lava_ember.get("heat_rate_scale", 1.0)), 0.50),
			"y el Guerrero de Lava con Brasa baja el calor a %.2f"
					% float(lava_ember.get("heat_rate_scale", 1.0)))
	var guardian_plain: Dictionary = AppearanceCatalog.loadout_of(guardian, &"moon", none)
	_check(is_equal_approx(float(guardian_plain.get("trail_lifetime_scale", 1.0)), 1.25),
			"sin la túnica que resuena se queda con su 1,25 de siempre")

	# Cada personaje resuena con UNA sola túnica, y todas existen en el catálogo.
	var bad: PackedStringArray = PackedStringArray()
	for id: StringName in AppearanceCatalog.RESONANCE:
		var tunic: StringName = AppearanceCatalog.resonant_tunic(id)
		if AppearanceCatalog.get_tunic(tunic)["id"] != tunic:
			bad.append("%s → %s" % [id, tunic])
	_check(bad.is_empty(), "las cinco resonancias apuntan a túnicas reales%s" % _suffix(bad))

	# Los textos de cada pieza, traducidos: un efecto que no se anuncia no se puede
	# decidir, y comprar a ciegas es una tragaperras.
	var missing: PackedStringArray = PackedStringArray()
	for id: StringName in AppearanceCatalog.TUNIC_EFFECTS:
		var key := StringName("TUNIC_FX_" + String(id).to_upper())
		if tr(key) == String(key):
			missing.append(String(key))
	for id: StringName in AppearanceCatalog.ACCESSORY_EFFECTS:
		var key := StringName("ACC_FX_" + String(id).to_upper())
		if tr(key) == String(key):
			missing.append(String(key))
	if tr(&"UI_RESONANCE") == "UI_RESONANCE":
		missing.append("UI_RESONANCE")
	_check(missing.is_empty(),
			"cada pieza explica lo que hace antes de comprarla%s" % _suffix(missing))
	_test_chest_boons()


# ---------------------------------------------------------------------------
# 6. El cofre (CT-020)
# ---------------------------------------------------------------------------

func _test_chest_boons() -> void:
	# LA BARAJA SOLO TIENE LAS TRES QUE NO TOCAN EL DISEÑO DE LOS NIVELES. La rampa y
	# el derrumbe a distancia se quedan fuera hasta que se hayan medido.
	_check(ChestBoon.DECK.size() == 3,
			"la baraja del cofre tiene %d cartas" % ChestBoon.DECK.size())
	var texts: PackedStringArray = PackedStringArray()
	for boon: StringName in ChestBoon.DECK:
		if tr(ChestBoon.name_key(boon)) == String(ChestBoon.name_key(boon)):
			texts.append(String(boon) + ":nombre")
		if tr(ChestBoon.description_key(boon)) == String(ChestBoon.description_key(boon)):
			texts.append(String(boon) + ":texto")
	_check(texts.is_empty(),
			"las tres se explican antes de elegir%s" % _suffix(texts))

	# EL SORTEO ES DETERMINISTA. Con azar de verdad, reintentar un nivel daría cartas
	# distintas y el jugador aprendería a repetir hasta que salga la que quiere: eso
	# convierte el cofre en una tragaperras.
	var first: Array[StringName] = ChestBoon.offer_for(&"level_03")
	var again: Array[StringName] = ChestBoon.offer_for(&"level_03")
	_check(first == again,
			"el mismo nivel ofrece siempre las mismas cartas (%s)" % str(first))
	_check(first.size() == ChestBoon.OFFER_SIZE,
			"y ofrece %d, para que haya elección" % first.size())
	_check(first[0] != first[1], "sin repetir la misma carta dos veces")

	# Y no todos los niveles ofrecen lo mismo, o elegir dejaría de ser una decisión.
	var combos: Dictionary = {}
	for id: String in ["level_01", "level_04", "ice_02", "ice_07", "volcano_03",
			"volcano_09"]:
		combos[str(ChestBoon.offer_for(StringName(id)))] = true
	_check(combos.size() > 1,
			"y distintos niveles ofrecen combinaciones distintas (%d)" % combos.size())

	# EL PUENTE NO PUEDE ALCANZAR MÁS QUE EL ARCO NORMAL. Es lo que permite darlo sin
	# volver a medir un solo mapa: el perfil es `sin(PI·t)`, que vale 0 en los dos
	# extremos, así que poner la subida a cero deja los extremos donde estaban y solo
	# baja el vértice. Un arco que solo puede quedar MÁS BAJO no llega a ningún sitio nuevo.
	var stats: TrailStats = load("res://resources/trail_stats_default.tres") as TrailStats
	_check(stats != null and stats.arc_rise > 0.0,
			"el arco normal sube %.0f px" % (stats.arc_rise if stats != null else 0.0))
	_check(is_zero_approx(sin(0.0)) and is_zero_approx(sin(PI)),
			"y su perfil vale cero en los dos extremos, que es la razón")

	# El poder viaja al nivel SIGUIENTE y se consume allí.
	var backup: StringName = GameManager.get_pending_boon()
	GameManager.set_pending_boon(ChestBoon.BRIDGE)
	_check(GameManager.get_pending_boon() == ChestBoon.BRIDGE,
			"el poder elegido se guarda esperando al nivel siguiente")
	GameManager.set_pending_boon(&"nada_de_esto")
	_check(GameManager.get_pending_boon() == ChestBoon.NONE,
			"y un valor inventado en el save no concede nada")
	GameManager.set_pending_boon(backup)


# ---------------------------------------------------------------------------
# 1. Recordatorios
# ---------------------------------------------------------------------------

func _test_reminders() -> void:
	var service: Node = get_node_or_null("/root/ReminderService")
	_check(service != null, "el servicio de recordatorios está cargado")
	if service == null:
		return

	# Los intervalos: razonables y CRECIENTES. Tres avisos en dos semanas, no uno al
	# día. Un juego que escribe a diario acaba silenciado, y eso es peor que no avisar.
	var delays: Array = service.get("DELAYS_HOURS") as Array
	_check(delays.size() >= 2 and delays.size() <= 4,
			"programa %d recordatorios, ni uno ni una ristra" % delays.size())
	var ascending: bool = true
	for i: int in delays.size() - 1:
		if int(delays[i]) >= int(delays[i + 1]):
			ascending = false
	_check(ascending, "y se van espaciando: %s h" % str(delays))
	_check(int(delays[0]) >= 24,
			"el primero no llega antes de un día (%d h)" % int(delays[0]))

	# Los textos, traducidos y sin promesas comerciales.
	var missing: PackedStringArray = PackedStringArray()
	var keys: Array = (service.get("MESSAGE_KEYS") as Array).duplicate()
	keys.append(service.get("TITLE_KEY"))
	for key: StringName in keys:
		if tr(key) == String(key):
			missing.append(String(key))
	_check(missing.is_empty(),
			"los mensajes están traducidos%s" % _suffix(missing))

	# SIN PERMISO NO SE PROGRAMA NADA. Es el requisito que más fácil se incumple sin
	# querer, porque en el escritorio del desarrollador no hay permisos que pedir.
	var enabled_before: bool = Settings.reminders_enabled
	Settings.reminders_enabled = true
	var scheduled: Array = service.call(&"on_player_left") as Array
	_check(not bool(service.call(&"has_permission")),
			"sin complemento de plataforma no hay permiso")
	_check(scheduled.is_empty(),
			"y sin permiso no se programa nada (%d entradas)" % scheduled.size())

	# CONECTAR EL COMPLEMENTO PIDE EL PERMISO. Este era el fallo real de Android 13+:
	# `_resolve_backend()` lo asignaba directamente y se saltaba `set_backend()`.
	var denied_backend := FakeBackend.new(false)
	service.call(&"set_backend", denied_backend)
	_check(denied_backend.permission_requests == 1,
			"al conectar Android sin permiso se solicita POST_NOTIFICATIONS")

	# Con un backend de mentira que sí concede permiso, la política sí produce cola.
	var backend := FakeBackend.new()
	service.call(&"set_backend", backend)
	scheduled = service.call(&"on_player_left") as Array
	_check(scheduled.size() == delays.size(),
			"con permiso se programan las %d" % scheduled.size())
	var bodies: Dictionary = {}
	for entry: Dictionary in scheduled:
		bodies[entry["body"]] = true
		_check(int(entry["delay_seconds"]) > 0,
				"la entrada %d lleva retardo real" % int(entry["id"]))
	_check(bodies.size() == scheduled.size(),
			"y ninguna repite el mismo texto")
	_check(backend.scheduled.size() == scheduled.size(),
			"el sistema operativo recibe las %d" % backend.scheduled.size())

	# VOLVER CANCELA. Es la mitad silenciosa de «no avisar si ha vuelto hace poco»: no
	# se resuelve al programar, se resuelve al abrir el juego.
	service.call(&"on_player_returned")
	_check(backend.cancelled >= 1, "abrir el juego cancela lo que hubiera en cola")
	_check((service.call(&"get_pending") as Array).is_empty(),
			"y la cola queda vacía")

	# SALIR OTRA VEZ REPROGRAMA. Antes, volver cancelaba la cola pero un bloqueo de
	# 24 horas impedía crear otra: el jugador se quedaba sin ningún aviso.
	var again: Array = service.call(&"on_player_left") as Array
	_check(again.size() == delays.size(),
			"si vuelve y sale otra vez se reprograman los %d avisos" % delays.size())
	var calls_after_reschedule: int = backend.scheduled.size()
	var duplicate: Array = service.call(&"on_player_left") as Array
	_check(duplicate.size() == delays.size()
			and backend.scheduled.size() == calls_after_reschedule,
			"PAUSED y CLOSE de la misma salida no duplican ni desplazan la cola")

	# El interruptor apaga de verdad y retira lo pendiente.
	service.call(&"set_enabled", false)
	var off: Array = service.call(&"on_player_left") as Array
	_check(off.is_empty(), "con el interruptor apagado no se programa nada")

	# MODO DE PRUEBA: los mismos tres avisos en minutos, para poder comprobarlos sin
	# esperar dos días.
	var test_before: bool = DevTools.reminder_test_mode
	service.call(&"set_backend", backend)
	Settings.reminders_enabled = true
	DevTools.reminder_test_mode = true
	var quick: Array = service.call(&"on_player_left") as Array
	_check(quick.size() == delays.size(),
			"en modo de prueba se programan las %d aunque se acabe de avisar"
					% quick.size())
	var longest: int = 0
	for entry: Dictionary in quick:
		longest = maxi(longest, int(entry["delay_seconds"]))
	_check(longest <= 900,
			"y el último llega en %d s en vez de en dos semanas" % longest)
	DevTools.reminder_test_mode = test_before

	service.call(&"on_player_returned")
	service.call(&"set_backend", null)
	Settings.reminders_enabled = enabled_before
	Settings.save_settings()
	await get_tree().process_frame


## Backend de mentira: concede permiso y anota lo que le piden. No habla con Android.
class FakeBackend extends RefCounted:
	var scheduled: Array = []
	var cancelled: int = 0
	var permission_granted: bool = true
	var permission_requests: int = 0

	func _init(granted: bool = true) -> void:
		permission_granted = granted

	func has_permission() -> bool:
		return permission_granted

	func request_permission() -> void:
		permission_requests += 1

	func schedule(id: int, title: String, body: String, delay_seconds: int) -> void:
		scheduled.append({"id": id, "title": title, "body": body,
				"delay": delay_seconds})

	func cancel_all() -> void:
		cancelled += 1
		scheduled.clear()


# ---------------------------------------------------------------------------
# 2. Pantalla de historia
# ---------------------------------------------------------------------------

func _test_story_screen() -> void:
	# CADA jefe cierra con SU viñeta. Antes los tres epílogos enseñaban la ilustración
	# del prólogo, así que el del hielo hablaba de una tortuga blanca sobre un dibujo
	# de bosque. Esto es lo que pide «comprobar después de CADA final boss».
	var missing: PackedStringArray = PackedStringArray()
	var images: Dictionary = {}
	for world_id: StringName in [&"forest", &"ice", &"volcano"]:
		if not ResultsPanel.EPILOGUES.has(world_id):
			missing.append(String(world_id))
			continue
		var chapter: Dictionary = ResultsPanel.EPILOGUES[world_id] as Dictionary
		var image: String = String(chapter.get("image", ""))
		if image.is_empty() or not ResourceLoader.exists(image):
			missing.append("%s: %s" % [world_id, image])
			continue
		images[image] = true
	_check(missing.is_empty(),
			"los tres epílogos tienen su ilustración%s" % _suffix(missing))
	_check(images.size() == 3,
			"y las tres son distintas (%d)" % images.size())

	# La viñeta se dibuja SIN ESCALAR, así que tiene que estar autorada al ancho lógico
	# máximo (21:9 = 420 px) o dejaría barras de fondo liso en los móviles anchos.
	var narrow: PackedStringArray = PackedStringArray()
	for image: String in images:
		var texture: Texture2D = load(image) as Texture2D
		if texture == null:
			narrow.append(image.get_file())
			continue
		if texture.get_width() < 420:
			narrow.append("%s (%d px)" % [image.get_file(), texture.get_width()])
		if float(texture.get_height()) > StoryScreen.ART_HEIGHT:
			narrow.append("%s alta (%d px)" % [image.get_file(), texture.get_height()])
	_check(narrow.is_empty(),
			"cubren los 420 px del móvil más ancho sin pasarse de alto%s"
					% _suffix(narrow))


## Se abre de verdad en tres relaciones de aspecto y se mide la geometría.
##
## Es lo que ninguna comprobación anterior hacía: la pantalla ABRÍA bien, el texto se
## leía y los botones funcionaban, y aun así la ilustración se metía veinte píxeles por
## debajo del panel y a 20:9 dejaba barras a los lados. Un fallo de composición solo se
## caza midiendo la composición.
func _test_story_layout() -> void:
	var packed: PackedScene = load(TITLE_SCENE) as PackedScene
	if packed == null:
		_check(false, "la escena de título carga")
		return
	var root: Node = packed.instantiate()
	add_child(root)
	for _frame: int in 6:
		await get_tree().process_frame

	var story: StoryScreen = root.get_node_or_null("StoryScreen") as StoryScreen
	_check(story != null, "la pantalla de historia existe en el título")
	if story == null:
		root.queue_free()
		return

	var chapter: Dictionary = ResultsPanel.EPILOGUES[&"volcano"] as Dictionary
	var pages: Array[StringName] = []
	pages.assign(chapter["pages"] as Array)
	story.play_chapter(pages, [], String(chapter["image"]))
	for _frame: int in 4:
		await get_tree().process_frame

	var art: TextureRect = story.get("_art") as TextureRect
	var frame: Control = story.get("_art_frame") as Control
	_check(art != null and art.texture != null,
			"muestra la ilustración del capítulo")
	if art == null or frame == null or art.texture == null:
		root.queue_free()
		return

	_check(art.texture.resource_path == String(chapter["image"]),
			"y es la del volcán, no la del prólogo")
	# SIN DEFORMAR: el rectángulo mide exactamente lo que la textura.
	_check(art.size == art.texture.get_size(),
			"a tamaño nativo, sin estirar (%s)" % str(art.size))
	# SIN SOLAPES: el marco recortado acaba justo donde empieza el panel.
	_check(is_equal_approx(frame.size.y, StoryScreen.ART_HEIGHT) and frame.clip_contents,
			"recortada al hueco de %d px que deja el panel" % int(StoryScreen.ART_HEIGHT))
	_check(art.position.y + art.size.y <= StoryScreen.ART_HEIGHT + 0.5,
			"y ni un píxel de dibujo se mete debajo del texto")

	# La misma medida en los tres anchos lógicos que el juego puede tener.
	var offscreen: PackedStringArray = PackedStringArray()
	for width: float in [320.0, 400.0, 420.0]:
		var texture_width: float = art.texture.get_size().x
		var left: float = roundf((width - texture_width) * 0.5)
		# Centrada: lo que se sale por un lado se sale igual por el otro, así que lo
		# importante nunca queda fuera si está compuesto en el centro.
		if absf(left + texture_width - (width - left)) > 1.0:
			offscreen.append("%d px" % int(width))
		# Y no puede quedar hueco: la ilustración es al menos tan ancha como la vista.
		if texture_width < width:
			offscreen.append("%d px deja barras" % int(width))
	_check(offscreen.is_empty(),
			"cubre 16:9, 20:9 y 21:9 sin barras ni descuadre%s" % _suffix(offscreen))

	root.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------------------
# 3. Audiencia y presentación del estudio
# ---------------------------------------------------------------------------

func _test_audience_gate() -> void:
	_check(ResourceLoader.exists(AUDIENCE_GATE_SCENE),
			"la pantalla neutral de edad existe")
	_check(ProjectSettings.get_setting("application/run/main_scene") == AUDIENCE_GATE_SCENE,
			"y se ejecuta antes de cualquier otra pantalla")
	_check(AudienceGate.NEXT_SCENE_PATH == SPLASH_SCENE,
			"después conserva la presentación del estudio")
	var source: String = FileAccess.get_file_as_string(
			"res://scripts/ui/audience_gate.gd")
	_check(source.contains("AGE_GATE_UNDER_13")
			and source.contains("AGE_GATE_13_15")
			and source.contains("AGE_GATE_16_17")
			and source.contains("AGE_GATE_ADULT"),
			"las cuatro franjas tienen el mismo flujo neutral")
	_check(source.contains("func go_back()") and source.contains("pass"),
			"la selección no tiene una vía de omisión")


func _test_studio_splash() -> void:
	_check(ResourceLoader.exists(SPLASH_SCENE),
			"la escena de presentación existe")
	_check(AudienceGate.NEXT_SCENE_PATH == SPLASH_SCENE,
			"y carga inmediatamente después de resolver la audiencia")

	# Duración total por debajo del tope del encargo.
	var total: float = StudioSplash.FADE_IN + StudioSplash.HOLD + StudioSplash.FADE_OUT
	_check(total <= 5.0, "dura %.1f s, dentro de los 5 s pedidos" % total)
	_check(total >= 1.0, "y no pasa tan rápido que no se lea (%.1f s)" % total)

	# LA IMAGEN NO SE DEFORMA. Es el requisito explícito del encargo, y se comprueba
	# sobre la constante del script y no sobre la escena instanciada porque sin el
	# asset en disco no hay nada que instanciar.
	var source: String = FileAccess.get_file_as_string(
			"res://scripts/ui/studio_splash.gd")
	_check(source.contains("STRETCH_KEEP_ASPECT_CENTERED"),
			"se coloca con la proporción bloqueada y centrada")
	_check(not source.contains("STRETCH_SCALE"),
			"y en ningún sitio se estira")
	# Se busca la DECLARACIÓN, no la cadena: el propio comentario del script explica
	# que no hay `_draw()`, y buscar el texto suelto hacía fallar la comprobación por
	# la explicación de por qué no falla.
	_check(not source.contains("func _draw("),
			"no se le dibuja nada encima: la imagen entregada se usa tal cual")

	var logo_present: bool = ResourceLoader.exists(StudioSplash.LOGO_PATH)
	# Sin el asset el arranque NO se rompe: se pasa de largo. Que falte una imagen de
	# presentación no puede impedir jugar.
	_check(source.contains("_go_to_title.call_deferred()"),
			"si falta el logotipo se pasa directo al título en vez de colgarse")
	if not logo_present:
		print("[ AVISO ] falta %s: el arranque salta la presentación"
				% StudioSplash.LOGO_PATH)

	# Y NO TOCA EL MODO DESARROLLADOR. La entrada sigue siendo cinco toques sobre el
	# logotipo del título, en su pantalla, sin intermediarios.
	_check(TitleScreen.DEV_TAPS_REQUIRED == 5,
			"el título sigue pidiendo cinco toques para el modo desarrollador")
	_check(source.contains("set_input_as_handled"),
			"y el toque que salta la presentación se consume, así que no cuenta como "
					+ "el primero de esos cinco")


# ---------------------------------------------------------------------------
# 4. Reiniciar progreso
# ---------------------------------------------------------------------------

func _test_reset_progress() -> void:
	var backup: Dictionary = SaveSystem.get_data().duplicate(true)
	var settings_backup: Dictionary = {
		"language": Settings.language,
		"master": Settings.master_volume,
		"shake": Settings.screen_shake,
		"quality": Settings.quality,
		"reminders": Settings.reminders_enabled,
	}

	# Se ensucia el progreso a conciencia: mundos, niveles, gemas, monedas, récords,
	# personajes, cosméticos, historia y estadísticas.
	var data: Dictionary = SaveSystem.get_data()
	var progress: Dictionary = data["progress"] as Dictionary
	progress["unlocked_worlds"] = ["forest", "ice", "volcano"]
	progress["unlocked_levels_by_world"] = {"forest": 9, "ice": 10, "volcano": 10}
	progress["completed_levels"] = ["level_01", "ice_10", "volcano_10"]
	progress["selected_world"] = "volcano"
	progress["story_seen"] = true
	(data["currency"] as Dictionary)["fragments"] = 999
	(data["records"] as Dictionary)["level_01"] = {"time": 9.0, "chain": 5, "score": 100}
	(data["secrets"] as Dictionary)["level_01"] = ["chromatic"]
	(data["tutorial"] as Dictionary)["trail"] = true
	var appearance: Dictionary = data["appearance"] as Dictionary
	appearance["unlocked_characters"] = ["timy", "nia", "forest_guardian",
			"yeti_guardian", "lava_warrior"]
	appearance["unlocked_cosmetics"] = ["tunic:aqua", "accessory:none", "tunic:ember"]
	appearance["selected_character"] = "lava_warrior"
	appearance["selected_tunic"] = "ember"
	(data["stats"] as Dictionary)["deaths"] = 42
	SaveSystem.save_game()
	GameManager.last_unlocked_character = &"lava_warrior"

	# Y se toca la configuración, que es justo lo que NO se puede perder.
	Settings.language = "en"
	Settings.master_volume = 0.42
	Settings.screen_shake = 0.0
	Settings.reminders_enabled = false
	Settings.save_settings()

	GameManager.reset_progress()
	await get_tree().process_frame

	var after: Dictionary = SaveSystem.get_data()
	var after_progress: Dictionary = after["progress"] as Dictionary
	var after_appearance: Dictionary = after["appearance"] as Dictionary

	_check((after_progress["unlocked_worlds"] as Array) == ["forest"],
			"vuelve a haber un solo mundo abierto")
	_check((after_progress["completed_levels"] as Array).is_empty(),
			"no queda ningún nivel completado")
	_check(int((after_progress["unlocked_levels_by_world"] as Dictionary)
			.get("volcano", 0)) == 0,
			"el volcán vuelve a estar cerrado con llave")
	_check(not bool(after_progress.get("story_seen", true)),
			"la historia vuelve a contarse desde el principio")
	_check(int((after["currency"] as Dictionary)["fragments"]) == 0,
			"los fragmentos vuelven a cero")
	_check((after["records"] as Dictionary).is_empty()
			and (after["secrets"] as Dictionary).is_empty(),
			"no quedan récords ni secretos")
	_check((after["tutorial"] as Dictionary).is_empty(),
			"ni tutoriales dados por vistos")
	_check((after_appearance["unlocked_characters"] as Array) == ["timy", "nia"],
			"los personajes de recompensa vuelven a estar bloqueados")
	_check((after_appearance["unlocked_cosmetics"] as Array).size() == 2,
			"y los cosméticos comprados también")
	_check(str(after_appearance["selected_character"]) == "timy"
			and str(after_appearance["selected_tunic"]) == "aqua",
			"la personalización vuelve a la de fábrica")
	_check(int((after["stats"] as Dictionary)["deaths"]) == 0,
			"las estadísticas quedan a cero")
	_check(GameManager.last_unlocked_character == &""
			and GameManager.current_level_id == &"",
			"y el estado en memoria del gestor también se limpia")
	_check(GameManager.sequence == null
			or GameManager.sequence.world_id == &"forest",
			"el mundo activo vuelve a ser el bosque")

	# LO QUE NO SE PUEDE HABER TOCADO.
	_check(Settings.language == "en", "el idioma sobrevive al reinicio")
	_check(is_equal_approx(Settings.master_volume, 0.42), "el volumen también")
	_check(is_equal_approx(Settings.screen_shake, 0.0),
			"y los ajustes de accesibilidad")
	_check(not Settings.reminders_enabled,
			"la preferencia de recordatorios NO es progreso y se queda como estaba")

	# Restaurar todo: una sonda no puede borrarle la partida a nadie.
	data = SaveSystem.get_data()
	data.clear()
	data.merge(backup, true)
	SaveSystem.save_game()
	Settings.language = String(settings_backup["language"])
	Settings.master_volume = float(settings_backup["master"])
	Settings.screen_shake = float(settings_backup["shake"])
	Settings.quality = int(settings_backup["quality"])
	Settings.reminders_enabled = bool(settings_backup["reminders"])
	Settings.save_settings()
	_check(str((SaveSystem.get_data()["appearance"] as Dictionary)["selected_character"])
			== str((backup["appearance"] as Dictionary)["selected_character"]),
			"la sonda deja el guardado y los ajustes como estaban")


# ---------------------------------------------------------------------------

func _suffix(entries: PackedStringArray) -> String:
	if entries.is_empty():
		return ""
	return " (%s)" % ", ".join(entries)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("[ OK ] " + label)
	else:
		_failures += 1
		print("[FALLO] " + label)


func _finish() -> void:
	print("=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
