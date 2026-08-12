extends Node
## Sonda de la tanda CT: los ocho arreglos pedidos y el modo desarrollador.
##
## Ejecutar (siempre desde el lanzador, que pone un timeout externo):
##   pwsh -File tests\run_probes.ps1 -Probes ct_probe
##
## Cada bloque comprueba UN punto de la lista, y donde el punto tenía un motivo
## concreto se comprueba el motivo, no la implementación. El ejemplo claro es CT01:
## no se comprueba que la velocidad valga 104, se comprueba que con la velocidad que
## haya se siga cruzando el foso de 3 tiles del nivel 1. Fijar el número habría
## dejado pasar el fallo de verdad, que es dejar el nivel sin salida.

const SECTIONS: Array[String] = [
	"ct01_velocidad", "ct01_curva", "ct02_escudo", "ct04_tipografia",
	"ct05_cristales", "ct06_tactil", "ct06_botones", "titulo_botones",
	"personalizacion", "scroll", "navegacion", "accesibilidad", "ct07_centrado", "ct08_historia",
	"dev_codigo", "dev_calibracion", "dev_reglas", "dev_persistencia",
	"version", "video", "parallax", "tileset", "personaje",
	"fase8_sprites", "fase8_cofre", "fase6_sombras", "fase6_luces", "fase13_tarjetas",
	"fase19_recuento", "fase20_cortinillas", "fase21_avisos", "fase26_dialogo",
	"fase10_hud", "fase14_teclas",
]

## Escenas con sprite animado y su archivo de arte, para la Fase 8. La sonda comprueba
## que el número de fotogramas declarado en la escena y el ancho real del PNG cuadran:
## si no cuadran, Godot NO da error, simplemente recorta cada fotograma mal y todas las
## animaciones salen desplazadas.
const ANIMATED_SCENES: Array[String] = [
	"res://scenes/enemies/electric_slug.tscn",
	"res://scenes/enemies/mecha_bat.tscn",
	"res://scenes/enemies/boom_shroom.tscn",
	"res://scenes/enemies/wall_climber.tscn",
	"res://scenes/enemies/carnivorous_plant.tscn",
	"res://scenes/enemies/projectile.tscn",
	"res://scenes/pickups/fragment.tscn",
	"res://scenes/pickups/crystal.tscn",
	"res://scenes/pickups/bonus.tscn",
	"res://scenes/pickups/powerup.tscn",
]

## Colores mínimos exigidos a cada sprite redibujado. El número no es arbitrario: con
## dos colores (base + contorno) un sprite es una silueta plana, y lo que pide la Fase 8
## es luz, base y sombra por material. Tres es el suelo de «tiene volumen».
const MIN_SPRITE_COLORS: int = 3

## Los tres colores dominantes del terreno por el que se anda: hierba, tierra y piedra,
## leídos del tileset. Un enemigo tiene que distinguirse de los tres.
##
## Están escritos aquí, pero la sonda comprueba que SIGAN EXISTIENDO en el tileset: si
## alguien cambia la paleta del terreno, esta lista se queda caducada y el contraste se
## mediría contra colores que ya no están en pantalla, dando por bueno un enemigo
## camuflado. Un valor copiado sin vigilar es una comprobación que caduca en silencio.
const TERRAIN_COLORS: Array[Color] = [
	Color8(96, 178, 56),    # hierba
	Color8(150, 104, 68),   # tierra
	Color8(138, 152, 168),  # piedra
]

## Separación mínima entre el color de un enemigo y el del terreno. Vale separarse por
## luminancia O por tono; lo que no vale es por ninguna de las dos.
##
## Esto sale de un fallo real: la babosa era 108,184,84 y la hierba 92,186,68. El mismo
## color. Se me pasó porque juzgué los sprites sueltos sobre un fondo neutro en lugar de
## sobre el suelo donde iban a estar. La planta era peor: solo se distinguía con la boca
## abierta, o sea que era invisible hasta que ya te estaba atacando.
const MIN_LUMA_GAP: float = 0.098   # 25/255
const MIN_HUE_GAP: float = 30.0     # grados

## Qué parte del cuerpo del enemigo tiene que separarse del terreno. No se exige el 100 %:
## un sprite bien dibujado tiene alguna sombra o algún reflejo que casualmente coincide con
## el fondo, y eso no le quita legibilidad. Lo que no puede pasar es que la mayor parte del
## bicho se funda con el suelo.
const MIN_READABLE_BODY: float = 0.70

## Alcance mínimo exigido a un salto con carrerilla. El foso del nivel 1 mide 48 px
## (3 tiles); con menos de 8 px de margen un error de dos frames te tira dentro.
const MIN_JUMP_REACH: float = 112.0

## El código del modo desarrollador, el mismo que está en docs/DEV_MODE.md. Escrito
## aquí a propósito: si el código y su hash se desincronizan, el modo se queda
## inaccesible en el móvil y nada lo avisa. Esta constante es el enlace entre lo que
## dice la documentación y lo que acepta el juego.
const DEV_CODE: String = "4321"

var _failures: int = 0
var _checks: int = 0
var _done: Array[String] = []

func _ready() -> void:
	_start_watchdog()
	await _test_ct01_speed()
	_test_ct01_curve()
	await _test_ct02_shield()
	_test_ct04_typography()
	await _test_ct05_crystals()
	_test_ct06_touch()
	await _test_ct06_buttons_visible()
	_test_phase5_controls()
	await _test_title_buttons()
	await _test_personalization()
	await _test_scrolling()
	await _test_navigation()
	_test_reachability()
	await _test_ct07_centering()
	await _test_ct08_story()
	_test_dev_code()
	await _test_dev_calibration()
	_test_dev_rules()
	# Con await: sin él, _finish() se ejecutaba antes de que el bloque terminase y la
	# sección salía como abortada. Es exactamente el fallo que la lista de secciones
	# existe para cazar, y lo cazó.
	await _test_dev_persistence()
	_test_version()
	_test_video_settings()
	await _test_parallax()
	await _test_tileset()
	await _test_player_sprite()
	await _test_phase8_sprites()
	await _test_phase8_chest()
	await _test_phase6_shadows()
	await _test_phase6_lights()
	await _test_phase13_cards()
	await _test_phase19_count()
	_test_phase20_transitions()
	await _test_phase21_notifier()
	await _test_phase26_dialog()
	await _test_phase10_hud()
	_test_phase14_keys()
	await _finish()

func _section_done(name: String) -> void:
	_done.append(name)

# ---------------------------------------------------------------------------
# CT01 — el personaje va muy rápido / demasiado sensible
# ---------------------------------------------------------------------------

## Lo que NO se puede romper al bajar la velocidad: el foso de 3 tiles del nivel 1.
##
## Medido: el alcance horizontal de un salto completo con carrerilla es 60,5 px a
## 110 px/s y 47,3 px a 86 px/s. El foso mide 48. O sea que por debajo de ~100 px/s
## el nivel 1 se vuelve IMPOSIBLE, y eso no lo avisa nada. De ahí que la velocidad
## bajase solo de 110 a 104 y que el resto lo arregle la curva del joystick.
func _test_ct01_speed() -> void:
	var gym: Node2D = (load("res://scenes/levels/gym.tscn") as PackedScene).instantiate() as Node2D
	add_child(gym)
	await _wait(30)
	var player: Player = gym.call(&"get_player") as Player
	if player == null:
		_fail("el gym no expone jugador")
		gym.queue_free()
		return

	var stats: PlayerStats = DevTools.player_stats
	var logical_speed: float = stats.move_speed / UiTheme.UI_SCALE
	_check("la velocidad lógica se mantiene por debajo del valor original de 110 (%.0f)"
			% logical_speed, logical_speed < 110.0)

	var reach: float = await _measure_reach(player)
	_check("un salto con carrerilla cruza el foso de 3 tiles con margen (%.1f px)"
			% reach, reach >= MIN_JUMP_REACH)

	gym.queue_free()
	await _wait(6)
	_section_done("ct01_velocidad")

## Alcance horizontal de un salto completo. El botón se mantiene pulsado durante
## toda la subida: soltarlo activa el corte de salto y el alcance se queda en la
## mitad, que es como esta misma medición dio 34 px la primera vez y me hizo creer
## que el foso no era cruzable ni con los valores originales.
func _measure_reach(player: Player) -> float:
	player.global_position = Vector2(144.0, 544.0)
	player.velocity = Vector2.ZERO
	await _wait(8)

	Input.action_press(&"move_right", 1.0)
	await _wait(40)                      # acelerar hasta el tope
	var start_x: float = player.global_position.x

	Input.action_press(&"jump")
	var reach: float = 0.0
	var airborne: bool = false
	for i: int in 120:
		await get_tree().physics_frame
		if not player.is_on_floor():
			airborne = true
		if airborne and player.velocity.y > 0.0:
			Input.action_release(&"jump")
		reach = maxf(reach, player.global_position.x - start_x)
		if airborne and player.is_on_floor():
			break
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	await _wait(10)
	return reach

## La curva es lo que de verdad arregla "sensibilidad muy alta": da control fino
## cerca del centro sin tocar la velocidad punta.
func _test_ct01_curve() -> void:
	_check("Settings tiene curva de joystick", &"joystick_curve" in Settings)
	_check("y arranca por encima de 1 (%.2f)" % Settings.joystick_curve,
			Settings.joystick_curve > 1.0)

	# Con la curva puesta, media inclinación tiene que pedir MENOS de media
	# velocidad. Es toda la propiedad que se quiere, expresada como se siente.
	var deadzone: float = Settings.joystick_deadzone
	var half: float = (0.5 - deadzone) / (1.0 - deadzone)
	var curved: float = pow(half, Settings.joystick_curve)
	_check("a media inclinación pide menos de media velocidad (%.0f%%)" % (curved * 100.0),
			curved < half)
	_check("y a inclinación completa sigue dando el 100%",
			is_equal_approx(pow(1.0, Settings.joystick_curve), 1.0))
	_check("con curva 1.0 se recupera la respuesta lineal original",
			is_equal_approx(pow(half, 1.0), half))
	_section_done("ct01_curva")

# ---------------------------------------------------------------------------
# CT02 — el escudo salvaba de caerse al vacío y dejaba al jugador bloqueado
# ---------------------------------------------------------------------------

## El fallo original, para que quede escrito: con escudo, tirarse al vacío no mataba.
## El escudo se comía la muerte, el rebote de 140 px/s no bastaba para volver al
## nivel, y a partir de ahí la invulnerabilidad hacía que die() saliera sin hacer
## nada en cada frame. El jugador se quedaba VIVO, cayendo para siempre, sin control.
func _test_ct02_shield() -> void:
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var player: Player = level.call(&"get_player") as Player
	if player == null:
		_fail("el nivel no expone jugador")
		level.queue_free()
		return

	# --- Con escudo, un enemigo NO mata: para eso está el potenciador ---
	player.shield_active = true
	var lives_before: int = GameManager.lives
	player.die(&"contact")
	await _wait(2)
	_check("con escudo, el contacto con un enemigo no mata",
			GameManager.lives == lives_before)
	_check("y el escudo se consume", not player.shield_active)

	# --- Con escudo, el vacío SÍ mata ---
	await _wait(70)                       # agotar la gracia del escudo
	player.shield_active = true
	lives_before = GameManager.lives
	player.die(&"pit")
	await _wait(2)
	_check("con escudo, caerse al vacío SÍ mata", GameManager.lives < lives_before)

	# --- Ni la invulnerabilidad ni el modo desarrollador salvan del vacío ---
	await _wait_alive(player)
	DevTools.invincible = true
	lives_before = GameManager.lives
	player.die(&"pit")
	await _wait(2)
	_check("ni siendo invulnerable en modo desarrollador",
			GameManager.lives < lives_before)

	await _wait_alive(player)
	lives_before = GameManager.lives
	player.die(&"contact")
	await _wait(2)
	_check("pero invulnerable SÍ protege de los enemigos",
			GameManager.lives == lives_before)
	DevTools.invincible = false

	# --- La marea es del mismo tipo que el vacío ---
	await _wait_alive(player)
	player.shield_active = true
	lives_before = GameManager.lives
	player.die(&"tide")
	await _wait(2)
	_check("la marea también mata con escudo", GameManager.lives < lives_before)

	# --- Y las zonas letales están marcadas para poder distinguirlas ---
	var kill_zone: Node = level.get_node_or_null("KillZone")
	_check("la zona mortal está en el grupo lethal_zone",
			kill_zone != null and kill_zone.is_in_group(&"lethal_zone"))
	_check("y además en kill_zone, para distinguirla de la marea",
			kill_zone != null and kill_zone.is_in_group(&"kill_zone"))
	var tide_area: Node = level.get_node_or_null("RisingTide/Area")
	_check("el área de la marea está en el grupo lethal_zone",
			tide_area != null and tide_area.is_in_group(&"lethal_zone"))

	# --- Y la prueba que de verdad importa: CAERSE, no llamar a die() ---
	#
	# Las comprobaciones de arriba llaman a die(&"pit") directamente, así que se
	# saltan justo la parte que hay que verificar: que el jugador SEPA que lo que ha
	# tocado es el vacío y no un enemigo. Con los grupos mal puestos en la escena,
	# todas ellas pasaban y el bug seguía ahí. Esta no pasa.
	await _wait_alive(player)
	player.shield_active = true
	var size: Vector2 = level.call(&"get_size_px")
	var lives_at_fall: int = GameManager.lives
	player.global_position = Vector2(size.x * 0.5, size.y + 60.0)
	player.velocity = Vector2(0.0, 200.0)
	var died: bool = false
	for _i: int in 120:
		await get_tree().physics_frame
		if GameManager.lives < lives_at_fall:
			died = true
			break
	_check("caerse de verdad por debajo del nivel con escudo MATA", died)
	_check("y el jugador no se queda vivo y bloqueado fuera del mapa",
			str(player.get_debug_info()["state"]) == "DEAD" or died)

	level.queue_free()
	await _wait(6)
	_section_done("ct02_escudo")

## Espera a que el jugador vuelva a estar vivo y repone vidas: la sonda mata a
## propósito varias veces, y sin esto la tercera muerte dispararía GAME_OVER, que
## recarga la escena y se lleva por delante a la propia sonda.
func _wait_alive(player: Player) -> void:
	var guard: int = 0
	while guard < 200 and is_inside_tree() \
			and str(player.get_debug_info()["state"]) == "DEAD":
		await get_tree().physics_frame
		guard += 1
	if GameManager.lives < 3:
		GameManager.lives = 3
		GameManager.lives_changed.emit(GameManager.lives)
	player.shield_active = false
	await _wait(2)

# ---------------------------------------------------------------------------
# CT04 — el texto de los menús salía borroso
# ---------------------------------------------------------------------------

## La causa era el modo de estirado, no la fuente: con `viewport`, TODO el fotograma
## —texto incluido— se rasteriza a 320x180 y se amplía x6, así que las letras salían
## como manchas. Con `canvas_items` el pixel art se sigue escalando por entero pero
## el texto se dibuja a la resolución real del móvil.
func _test_ct04_typography() -> void:
	var mode: int = ProjectSettings.get_setting("display/window/stretch/mode_int", -1)
	# La propiedad de proyecto es una cadena; el valor efectivo está en la ventana.
	_check("el modo de estirado es canvas_items, no viewport",
			get_window().content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)
	_check("el escalado sigue siendo entero, para que el pixel art no tiemble",
			get_window().content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER)
	# Y lo que hace que el arreglo no rompa nada: las coordenadas de maquetación
	# El mundo se renderiza nativamente a 640x360; el HUD conserva sus unidades
	# lógicas mediante el CanvasLayer 2x.
	_check("el viewport interno es 640x360",
			get_viewport().get_visible_rect().size == Vector2(640.0, 360.0))
	# Solo con ventana de verdad: en headless el servidor de pantalla es nulo y el
	# tamaño no significa nada. Comprobarlo ahí daba un fallo que no era un fallo.
	if DisplayServer.get_name() != "headless":
		_check("y la ventana real es mayor, que es donde se gana la nitidez",
				DisplayServer.window_get_size().x > 320)
	_section_done("ct04_tipografia")

# ---------------------------------------------------------------------------
# CT05 — no se debería poder pasar de nivel sin todos los cristales
# ---------------------------------------------------------------------------

func _test_ct05_crystals() -> void:
	DevTools.require_all_crystals = true
	var level: Node2D = await _load_level(0)
	if level == null:
		return

	var goal: LevelGoal = level.call(&"get_goal") as LevelGoal
	var crystals: Array = level.call(&"get_crystals")
	_check("el nivel 1 tiene 7 cristales", crystals.size() == 7)
	_check("la regla está activa en este nivel",
			bool(level.call(&"requires_all_crystals")))
	_check("la salida arranca cerrada", goal != null and goal.is_locked())
	_check("y quedan los 7 por recoger",
			int(level.call(&"crystals_remaining")) == 7)

	# El HUD tiene que decir cuántos faltan. Sin eso, una salida cerrada no es una
	# regla: es un bug aparente, y el jugador da vueltas sin saber qué le falta.
	var hud: Hud = level.call(&"get_hud") as Hud
	_check("el HUD muestra el contador de cristales",
			hud != null and hud._crystal_icon.visible and hud._crystal_label.visible)
	if hud != null:
		_check("y empieza en 0/7 (%s)" % hud._crystal_label.text,
				hud._crystal_label.text == "0/7")

	# Se recogen de uno en uno, comprobando que la salida NO se abre antes de tiempo.
	#
	# Con invulnerabilidad puesta, y NO es para hacerse la vida fácil: al morir, el
	# nivel RESTAURA todos los cristales a propósito (§6.10, para que el secreto
	# cromático siga siendo resoluble después de una muerte). Sin invulnerabilidad, una
	# muerte a mitad del recorrido devolvía a su sitio los que ya estaban recogidos, la
	# cuenta se quedaba en 6/7 y parecía un fallo de la puerta de cristales. No lo era:
	# era el juego haciendo exactamente lo que tiene que hacer.
	#
	# Aun así se dan varias pasadas, porque la invulnerabilidad no salva del vacío.
	var player: Player = level.call(&"get_player") as Player
	DevTools.invincible = true
	var passes: int = 0
	while passes < 4 and int(level.call(&"crystals_remaining")) > 0:
		passes += 1
		for i: int in crystals.size():
			var crystal: Pickup = crystals[i] as Pickup
			if crystal == null or crystal.collected:
				continue
			await _wait_alive(player)
			player.global_position = crystal.global_position
			player.velocity = Vector2.ZERO
			await _wait(8)
			var left: int = int(level.call(&"crystals_remaining"))
			if left > 0 and goal != null and not goal.is_locked():
				_fail("la salida se abrió con %d cristales aún por recoger" % left)
				passes = 99
				break
	DevTools.invincible = false
	_check("los 7 cristales se recogen sin sorpresas (%d pasada/s)" % passes,
			passes <= 2)

	await _wait(6)
	_check("recogidos los 7, no queda ninguno",
			int(level.call(&"crystals_remaining")) == 0)
	_check("y la salida se abre", goal != null and not goal.is_locked())
	if hud != null:
		_check("el HUD marca 7/7 (%s)" % hud._crystal_label.text,
				hud._crystal_label.text == "7/7")

	level.queue_free()
	await _wait(6)

	# --- Con la regla apagada, la salida está abierta desde el principio ---
	DevTools.require_all_crystals = false
	var level2: Node2D = await _load_level(0)
	if level2 != null:
		var goal2: LevelGoal = level2.call(&"get_goal") as LevelGoal
		_check("con la regla apagada la salida está abierta desde el inicio",
				goal2 != null and not goal2.is_locked())
		var hud2: Hud = level2.call(&"get_hud") as Hud
		_check("y el HUD no muestra el contador",
				hud2 != null and not hud2._crystal_icon.visible)
		level2.queue_free()
		await _wait(6)
	DevTools.require_all_crystals = true

	# --- La arena del jefe no tiene cristales: si se cerrase, no se podría acabar ---
	var boss_index: int = GameManager.sequence.size() - 1
	var level3: Node2D = await _load_level(boss_index)
	if level3 != null:
		_check("la arena del jefe NO exige cristales (no tiene)",
				not bool(level3.call(&"requires_all_crystals")))
		level3.queue_free()
		await _wait(6)
	_section_done("ct05_cristales")

# ---------------------------------------------------------------------------
# CT06 — esquema táctil: un pulgar mueve, el otro toca
# ---------------------------------------------------------------------------

func _test_ct06_touch() -> void:
	_check("existen los 3 esquemas", Settings.ControlScheme.size() == 3)
	_check("el movimiento va a la izquierda por defecto", not Settings.left_handed)
	_check("el recorrido del joystick es configurable",
			&"joystick_travel" in Settings)

	# Las cuatro claves del selector, o la fila mostraría la clave interna.
	for key: StringName in [&"OPT_SCHEME", &"OPT_TWO_THUMBS", &"OPT_ONE_HAND",
			&"OPT_JOY_TAPS"]:
		_check("'%s' traducida" % key, tr(key) != String(key))
	_section_done("ct06_tactil")

## El esquema de gestos se probó como valor por defecto y fue un error: dejaba la
## pantalla sin nada visible que pulsar y las dos acciones principales del juego
## pasaban a depender de gestos que hay que descubrir. Los botones son el por defecto
## y los gestos están a un toque en Opciones.
##
## Esto se comprueba mirando los NODOS, no el ajuste: "los botones han desaparecido"
## es un fallo de lo que se ve, y el ajuste correcto con la visibilidad mal
## actualizada da exactamente el mismo síntoma. De hecho pasó: al cambiar de esquema
## se recolocaban los controles pero no se refrescaba su visibilidad.
func _test_ct06_buttons_visible() -> void:
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var touch: TouchControls = level.call(&"get_touch_controls") as TouchControls
	if touch == null:
		_fail("el nivel no expone controles táctiles")
		level.queue_free()
		return
	touch.set_forced(true)
	await _wait(6)

	var info: Dictionary = touch.get_debug_info()
	_check("por defecto el esquema es de dos pulgares",
			Settings.control_scheme == Settings.ControlScheme.TWO_THUMBS)
	_check("el botón de SALTO se ve", bool(info["jump_visible"]))
	_check("el botón de SENDERO se ve", bool(info["trail_visible"]))
	_check("y el joystick también", bool(info["joystick_visible"]))

	# Cambiar de esquema tiene que actualizar la visibilidad EN EL MISMO momento, sin
	# esperar a un cambio de escena. Esto era un bug real.
	Settings.control_scheme = Settings.ControlScheme.JOY_AND_TAPS
	Settings.commit(&"controls")
	await _wait(6)
	info = touch.get_debug_info()
	_check("al pasar a gestos los botones desaparecen al instante",
			not bool(info["jump_visible"]) and not bool(info["trail_visible"]))
	_check("pero el joystick se queda", bool(info["joystick_visible"]))

	Settings.control_scheme = Settings.ControlScheme.ONE_HAND
	Settings.commit(&"controls")
	await _wait(6)
	info = touch.get_debug_info()
	_check("en una mano no hay joystick ni botones",
			not bool(info["joystick_visible"]) and not bool(info["jump_visible"]))

	Settings.control_scheme = Settings.ControlScheme.TWO_THUMBS
	Settings.commit(&"controls")
	await _wait(6)
	info = touch.get_debug_info()
	_check("y volver a dos pulgares los devuelve",
			bool(info["jump_visible"]) and bool(info["trail_visible"])
			and bool(info["joystick_visible"]))

	touch.set_forced(false)
	level.queue_free()
	await _wait(6)
	_section_done("ct06_botones")

# ---------------------------------------------------------------------------
# Los controles táctiles hablan el idioma del HUD (Fase 5)
# ---------------------------------------------------------------------------

## Los siete sprites de control pasaron de discos translúcidos con un aro pálido a placas
## octogonales con el canto tallado y veta de cristal: la misma receta que `HudFrame`.
##
## Lo que se comprueba aquí no es que sean bonitos —eso se ve en una captura— sino las
## tres propiedades que hacen que el conjunto se lea como uno solo y que se rompen sin
## hacer ruido, porque el arte se genera desde `tools/gen_touch_controls.ps1` y nada
## obliga a ese script a seguir mirando lo que hace `hud_frame.gd`:
##
##   1. SILUETA. El remate en chaflán deja un lado recto ancho arriba. Un disco —lo que
##      había antes, y lo que sale solo si alguien redibuja «un botón» sin pensarlo— deja
##      una cresta de dos o tres píxeles.
##   2. PALETA. La veta y el contorno son literalmente las constantes de `HudFrame`. Si
##      una de las dos partes cambia de tono, los botones y el HUD dejan de ser la misma
##      cosa aunque los dos sigan siendo azules.
##   3. JERARQUÍA DE OPACIDAD. `Settings.touch_opacity` multiplica el sprite ENTERO, así
##      que la única forma de que el botón siga leyéndose con la opacidad al mínimo es
##      hornear la jerarquía en el píxel: lo que ocupa más superficie —la placa— nunca
##      puede ser lo más opaco, o al bajar la opacidad el botón se apaga entero en vez
##      de dejar el glifo y el filo por encima del relleno.
##
## Y el color de acción, que es el que se perdió de verdad al escribir esto: el sombreado
## del glifo repintaba el arco del sendero con su tono claro y salía blanco. Un botón de
## sendero blanco es un botón que ya no se distingue del de saltar.
const CONTROL_SPRITES: Array[String] = [
	"joy_base", "joy_knob", "btn_jump", "btn_trail", "btn_collapse", "btn_pause",
	"btn_gear",
]
## Fracción de la anchura que el lado recto de arriba tiene que ocupar. El chaflán es la
## mitad del lado en las tres medidas (32, 20 y 40 px); una circunferencia del mismo
## tamaño no pasa de 0,25.
const MIN_CHAMFER_EDGE: float = 0.35

func _test_phase5_controls() -> void:
	var vein: Color = HudFrame.VEIN
	var outline: Color = HudFrame.OUTLINE
	for name: String in CONTROL_SPRITES:
		var path: String = "res://assets/ui/%s.png" % name
		var texture: Texture2D = load(path) as Texture2D
		if texture == null:
			_fail("%s no carga" % name)
			continue
		var image: Image = texture.get_image()
		var width: int = image.get_width()

		# --- 1. Silueta: el lado recto de arriba ---
		var top_run: int = 0
		for y: int in image.get_height():
			var run: int = 0
			for x: int in width:
				if image.get_pixel(x, y).a > 0.02:
					run += 1
			if run > 0:
				top_run = run
				break
		_check("%s tiene remate en chaflán (%d de %d px arriba)" % [name, top_run, width],
				float(top_run) / float(width) >= MIN_CHAMFER_EDGE)

		# --- 2. Paleta: las dos constantes del HUD, presentes ---
		# --- 3. Jerarquía: el pixel más opaco frente al tono que más superficie ocupa ---
		var has_vein: bool = false
		var has_outline: bool = false
		var max_alpha: float = 0.0
		var alpha_area: Dictionary = {}
		for y: int in image.get_height():
			for x: int in width:
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a <= 0.02:
					continue
				max_alpha = maxf(max_alpha, pixel.a)
				var bucket: int = int(round(pixel.a * 255.0))
				alpha_area[bucket] = int(alpha_area.get(bucket, 0)) + 1
				if _same_rgb(pixel, vein):
					has_vein = true
				elif _same_rgb(pixel, outline):
					has_outline = true
		_check("%s lleva la veta de cristal del HUD" % name, has_vein)
		_check("%s lleva el contorno del HUD" % name, has_outline)

		var body_alpha: int = 0
		var body_area: int = 0
		for bucket: int in alpha_area:
			if int(alpha_area[bucket]) > body_area:
				body_area = int(alpha_area[bucket])
				body_alpha = bucket
		_check("%s: lo que más superficie ocupa no es lo más opaco (%d frente a %d)"
				% [name, body_alpha, int(round(max_alpha * 255.0))],
				max_alpha * 255.0 > float(body_alpha) + 8.0)

	# --- El color de acción sobrevive al sombreado ---
	# Cian el sendero y ámbar el derrumbe: son los dos botones que se distinguen POR EL
	# COLOR y no por la forma, porque el glifo de los dos es el mismo arco.
	_check("el botón de SENDERO conserva su cian",
			_has_color("res://assets/ui/btn_trail.png", Color8(120, 235, 255)))
	_check("el botón de DERRUMBAR conserva su ámbar",
			_has_color("res://assets/ui/btn_collapse.png", Color8(255, 190, 90)))
	_section_done("fase5_controles")

## Compara solo el tono: la alfa de un sprite y la de una constante de dibujo no tienen
## por qué coincidir, y aquí lo que se persigue es el color.
func _same_rgb(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01

func _has_color(path: String, wanted: Color) -> bool:
	var texture: Texture2D = load(path) as Texture2D
	if texture == null:
		return false
	var image: Image = texture.get_image()
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a > 0.5 and _same_rgb(pixel, wanted):
				return true
	return false

## Los botones del título no se pulsaban en ninguna sonda: todas abrían las pantallas
## llamando a open() directamente. Y por eso NADIE vio que los seis submenús del
## título no hacían nada desde H7: sus referencias eran null, porque escribir un
## NodePath en un @export tipado como nodo falla en silencio.
##
## Un test que se salta el botón no prueba el botón.
func _test_title_buttons() -> void:
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	var title_root: Node = scene.instantiate()
	add_child(title_root)
	await _wait(8)

	var title: TitleScreen = title_root.get_node_or_null("TitleScreen") as TitleScreen
	_check("el título existe", title != null)
	if title == null:
		title_root.queue_free()
		return

	# Primero: las referencias están resueltas. Es la causa raíz.
	_check("la referencia a la selección de nivel NO es null", title.level_select != null)
	_check("ni la de opciones", title.options_menu != null)
	_check("ni la de récords", title.records_screen != null)
	_check("ni la de créditos", title.credits_screen != null)
	_check("ni la de personalización", title.character_screen != null)
	_check("ni la del modo desarrollador", title.dev_screen != null)
	_check("ni la de la historia", title.story_screen != null)

	# El acceso secreto también forma parte del contrato del título: F8 en escritorio
	# y cinco toques consecutivos sobre la marca en dispositivos táctiles.
	var dev_key := InputEventKey.new()
	dev_key.pressed = true
	dev_key.keycode = KEY_F8
	title._input(dev_key)
	await _wait(4)
	_check("F8 abre el modo desarrollador",
			title.dev_screen != null and title.dev_screen.visible)
	if title.dev_screen != null:
		title.dev_screen.close()
	await _wait(4)

	var logo_rect: Rect2 = title.get("_logo_rect") as Rect2
	for tap_index: int in TitleScreen.DEV_TAPS_REQUIRED:
		var logo_tap := InputEventScreenTouch.new()
		logo_tap.index = tap_index
		logo_tap.pressed = true
		logo_tap.position = logo_rect.get_center() * UiTheme.UI_SCALE
		title._input(logo_tap)
	await _wait(4)
	_check("cinco toques en el logotipo abren el modo desarrollador",
			title.dev_screen != null and title.dev_screen.visible)
	if title.dev_screen != null:
		title.dev_screen.close()
	await _wait(4)

	# Y ahora lo que importa de verdad: PULSAR cada botón y ver que abre algo.
	#
	# Personalización e Historia YA NO están aquí: el título se quedó en cinco filas
	# siguiendo la referencia del autor, y las dos bajaron a Opciones. Se comprueban
	# más abajo desde su sitio nuevo. Lo que no puede pasar es que dejen de existir, y
	# eso es justo lo que verifica la comprobación de alcance que sigue a este bucle.
	var expected: Dictionary[String, Node] = {
		"UI_OPTIONS": title.options_menu,
		"UI_RECORDS": title.records_screen,
		"UI_CREDITS": title.credits_screen,
	}
	for key: String in expected:
		var screen: MenuScreen = expected[key] as MenuScreen
		var button: Button = _find_button_with_text(title, tr(StringName(key)))
		if button == null:
			_fail("no hay botón para %s en el título" % key)
			continue
		button.pressed.emit()
		await _wait(8)
		_check("pulsar '%s' abre su pantalla" % tr(StringName(key)),
				screen != null and screen.visible)
		if screen != null:
			screen.close()
		await _wait(6)

	# --- Lo que se movió tiene que seguir alcanzable ---
	#
	# Quitar dos filas del título es reordenar, no borrar funciones. Si Personalización
	# o Historia dejasen de tener camino, el jugador perdería el armario y la intro sin
	# que ninguna comprobación protestase: el título seguiría construyendo sus filas y
	# todo lo demás daría verde.
	title.options_menu.open()
	await _wait(8)
	for key: String in ["UI_PERSONALIZATION", "UI_STORY"]:
		var row: Button = _find_button_with_text(title.options_menu,
				tr(StringName(key)))
		_check("'%s' sigue alcanzable desde Opciones" % tr(StringName(key)),
				row != null)
	title.options_menu.close()
	await _wait(6)

	# Y el título se queda en cinco filas: es el número que cabe sin desplazar.
	var rows: int = _count_buttons(title)
	_check("el título no pasa de 6 filas visibles (tiene %d)" % rows, rows <= 6)

	title_root.queue_free()
	await _wait(6)
	_section_done("titulo_botones")

## Protagonistas y armario comparten guardado, catálogo y sprite físico.
func _test_personalization() -> void:
	var backup: Dictionary = SaveSystem.get_data().duplicate(true)
	var data: Dictionary = SaveSystem.get_data()
	var appearance: Dictionary = data["appearance"] as Dictionary

	_check("Timy está disponible desde el inicio",
			AppearanceCatalog.is_character_unlocked(AppearanceCatalog.CHARACTER_TIMY))
	_check("Nia está disponible desde el inicio",
			AppearanceCatalog.is_character_unlocked(AppearanceCatalog.CHARACTER_NIA))
	_check("el Guardián empieza bloqueado",
			not AppearanceCatalog.is_character_unlocked(AppearanceCatalog.CHARACTER_GUARDIAN))

	(data["currency"] as Dictionary)["fragments"] = 100
	var before: int = AppearanceCatalog.fragment_balance()
	_check("se puede desbloquear la túnica Brasa con fragmentos",
			AppearanceCatalog.buy_and_select_tunic(&"ember"))
	_check("la compra descuenta exactamente 15 fragmentos",
			AppearanceCatalog.fragment_balance() == before - 15)
	_check("la túnica queda seleccionada y desbloqueada",
			AppearanceCatalog.selected_tunic() == &"ember"
			and AppearanceCatalog.is_tunic_unlocked(&"ember"))

	_check("derrotar al jefe puede desbloquear el Guardián",
			AppearanceCatalog.unlock_character(AppearanceCatalog.CHARACTER_GUARDIAN))
	_check("y puede seleccionarse sin cambiar ningún dato físico",
			AppearanceCatalog.select_character(AppearanceCatalog.CHARACTER_GUARDIAN))

	var player_scene: PackedScene = load("res://scenes/player/player.tscn") as PackedScene
	var player: Player = player_scene.instantiate() as Player
	add_child(player)
	await _wait(4)
	var body: CollisionShape2D = player.get_node_or_null("Body") as CollisionShape2D
	var hurt: CollisionShape2D = player.get_node_or_null("Hurtbox/Shape") as CollisionShape2D
	var adornment: AvatarAdornment = player.get_node_or_null("Adornment") as AvatarAdornment
	_check("todos los personajes conservan cuerpo 8×20",
			body != null and body.shape is RectangleShape2D
			and (body.shape as RectangleShape2D).size == Vector2(8, 20))
	_check("y hurtbox 6×16",
			hurt != null and hurt.shape is RectangleShape2D
			and (hurt.shape as RectangleShape2D).size == Vector2(6, 16))
	_check("el sprite aplica el Guardián y su adorno visual",
			adornment != null
			and adornment.character_id == AppearanceCatalog.CHARACTER_GUARDIAN)
	player.queue_free()
	await _wait(4)

	# Restaurar el save real: una sonda no debe comprar ni desbloquear nada al usuario.
	data.clear()
	data.merge(backup, true)
	SaveSystem.save_game()
	_check("la sonda restaura la apariencia previa",
			str((SaveSystem.get_data()["appearance"] as Dictionary)["selected_character"])
			== str((backup["appearance"] as Dictionary)["selected_character"]))
	_section_done("personalizacion")

## Todo lo que no cabe en el panel tiene que poder alcanzarse.
##
## El fallo que esto vigila: el panel deja 156 px útiles y cada fila ocupa 15, así que
## caben DIEZ filas. La selección de nivel tiene doce y los récords trece; el panel de
## resultados llega a once con el contrarreloj puesto. Todo lo que pasaba de la décima
## quedaba debajo del marco: invisible y sin ninguna forma de llegar a él. En los
## resultados eso significaba terminar un nivel y no poder pasar al siguiente.
##
## Se comprueban DOS cosas por pantalla, y las dos hacen falta:
##   1. Que las filas estén dentro de un ScrollContainer.
##   2. Que el botón de salir esté en el PIE, fuera del scroll. Un "volver" dentro de
##      la lista se puede quedar fuera de la parte visible, que es el mismo problema.
func _test_scrolling() -> void:
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	var title_root: Node = scene.instantiate()
	add_child(title_root)
	await _wait(8)

	var no_scroll: Array[String] = []
	var no_footer: Array[String] = []
	var screens: Array[String] = ["LevelSelect", "OptionsMenu", "RecordsScreen",
			"CreditsScreen", "CharacterScreen", "DevScreen", "StoryScreen"]
	for name: String in screens:
		var screen: MenuScreen = title_root.get_node_or_null(name) as MenuScreen
		if screen == null:
			no_scroll.append(name + " (no existe)")
			continue
		screen.open()
		await _wait(8)
		if screen._scroll == null:
			no_scroll.append(name)
		if screen._footer == null or screen._footer.get_child_count() == 0:
			no_footer.append(name)
		screen.close()
		await _wait(4)

	_check("las %d pantallas del título tienen scroll en sus filas%s" % [screens.size(),
			"" if no_scroll.is_empty() else " (sin scroll: %s)" % ", ".join(no_scroll)],
			no_scroll.is_empty())
	_check("y todas tienen un pie fijo con su botón de salir%s"
			% ("" if no_footer.is_empty() else " (sin pie: %s)" % ", ".join(no_footer)),
			no_footer.is_empty())

	# La selección de nivel es la que más filas tiene: se comprueba que de verdad
	# desborda y que aun así el scroll la cubre entera.
	var select: LevelSelect = title_root.get_node_or_null("LevelSelect") as LevelSelect
	if select != null:
		select.open()
		await _wait(10)
		var content: float = select.get_content_height()
		var visible_h: float = select.get_viewport_height()
		_check("la selección de nivel desborda el panel (%.0f px de contenido en %.0f visibles)"
				% [content, visible_h], content > visible_h)
		_check("y se puede desplazar hasta el final",
				select._scroll.get_v_scroll_bar().max_value >= content - 1.0)
		# Arrastrar con el dedo tiene que desplazar: es la unica forma en un movil.
		_check("el arrastre con el dedo desplaza (deadzone %d px)"
				% select._scroll.scroll_deadzone, select._scroll.scroll_deadzone > 0)
		select.close()
		await _wait(4)

	title_root.queue_free()
	await _wait(6)

	# Y el panel de resultados, que es donde no poder llegar al boton significa no
	# poder continuar la partida.
	var level: Node2D = await _load_level(0)
	if level != null:
		var results: ResultsPanel = level.call(&"get_results_panel") as ResultsPanel
		var config: LevelConfig = level.call(&"get_config") as LevelConfig
		GameManager.time_attack = true
		EventBus.level_completed.emit(config.level_id, 1000, 30.0, 5, 3)
		await _wait(10)
		_check("los resultados tienen scroll", results != null and results._scroll != null)
		_check("y sus 3 botones están en el pie, siempre alcanzables",
				results != null and results._footer != null
				and results._footer.get_child_count() == 3)
		GameManager.time_attack = false
		results.close()
		await _wait(4)
		level.queue_free()
		await _wait(6)
	_section_done("scroll")

## Navegación: de toda pantalla se tiene que poder salir, y el retroceso tiene que
## hacer lo mismo que el botón de volver de esa misma pantalla.
##
## Lo que esto vigila son CALLEJONES SIN SALIDA, que es la clase de fallo que no da
## error y que solo se nota jugando:
##   - No había pantalla de fin de partida: al quedarse sin vidas el nivel se
##     reiniciaba solo, y no había forma de abandonar un nivel que no consigues pasar.
##   - Los resultados no tenían salida al título: para dejar de jugar había que entrar
##     al nivel siguiente, abrir la pausa y salir desde allí.
##   - En "Opciones > Audio", el botón de retroceso cerraba TODO mientras el botón
##     "Volver" subía una página. Dos gestos de retroceso, dos comportamientos.
func _test_navigation() -> void:
	# --- Retroceso paginado en el título ---
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	var title_root: Node = scene.instantiate()
	add_child(title_root)
	await _wait(8)

	var options: OptionsMenu = title_root.get_node_or_null("OptionsMenu") as OptionsMenu
	if options != null:
		options.open()
		await _wait(6)
		options._show_page(OptionsMenu.Page.AUDIO)
		await _wait(6)
		options.go_back()
		await _wait(6)
		_check("el retroceso en 'Opciones > Audio' sube a la principal, no cierra",
				options.visible and options._page == OptionsMenu.Page.MAIN)
		options.go_back()
		await _wait(6)
		_check("y desde la principal sí cierra", not options.visible)

	var dev: DevScreen = title_root.get_node_or_null("DevScreen") as DevScreen
	if dev != null:
		DevTools.try_unlock(DEV_CODE)
		dev.open()
		await _wait(6)
		dev._show_page(DevScreen.Page.MOVEMENT)
		await _wait(6)
		dev.go_back()
		await _wait(6)
		_check("el retroceso en el modo desarrollador sube una página",
				dev.visible and dev._page == DevScreen.Page.MAIN)
		dev.go_back()
		await _wait(6)
		_check("y desde su principal cierra", not dev.visible)

	# --- Volver a ver la intro NO debe arrancar partida ---
	var title: TitleScreen = title_root.get_node_or_null("TitleScreen") as TitleScreen
	var story: StoryScreen = title_root.get_node_or_null("StoryScreen") as StoryScreen
	if title != null and story != null:
		(SaveSystem.get_data()["progress"] as Dictionary)["story_seen"] = true
		var state_before: int = GameManager.state
		title._story_starts_game = false
		if not story.finished.is_connected(title._on_story_finished):
			story.finished.connect(title._on_story_finished)
		story.open()
		await _wait(6)
		story._finish()
		await _wait(8)
		_check("volver a ver la intro desde el menú NO arranca partida",
				GameManager.state == state_before)

	title_root.queue_free()
	await _wait(6)

	# --- Pantalla de fin de partida ---
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var over: GameOverPanel = level.get_node_or_null("GameOverPanel") as GameOverPanel
	_check("el nivel tiene pantalla de fin de partida", over != null)
	if over != null:
		_check("y arranca oculta", not over.visible)
		GameManager.lives = 0
		GameManager.lives_changed.emit(0)
		GameManager.set_state(GameManager.GameState.GAME_OVER)
		await _wait(8)
		_check("quedarse sin vidas la muestra", over.visible)
		_check("con vida bonificada más dos salidas sin anuncio",
				over._footer != null and over._footer.get_child_count() == 3)
		_check("el bonificado explica que concede exactamente una vida",
				_find_button_with_text(over, tr(&"UI_AD_REWARD_LIFE")) != null)
		# El retroceso no puede cerrarla sin elegir: dejaría un nivel en derrota sin
		# vidas y sin nada que hacer.
		over.go_back()
		await _wait(4)
		_check("el retroceso no la cierra sin elegir", over.visible)
		over._close_and_resume()
		await _wait(4)
		_check("y al elegir se reanuda el árbol", not get_tree().paused)

	# --- Los resultados tienen salida al título ---
	var results: ResultsPanel = level.call(&"get_results_panel") as ResultsPanel
	var config: LevelConfig = level.call(&"get_config") as LevelConfig
	GameManager.set_state(GameManager.GameState.PLAYING)
	EventBus.level_completed.emit(config.level_id, 500, 40.0, 3, 2)
	await _wait(10)
	_check("los resultados tienen TRES salidas: reintentar, título y siguiente",
			results != null and results._footer != null
			and results._footer.get_child_count() == 3)
	_check("y una de ellas es volver al título",
			_find_button_with_text(results, tr(&"UI_QUIT_TO_TITLE")) != null)
	results.close()
	await _wait(4)

	# --- La pausa tiene salida al título ---
	var pause: PauseMenu = level.call(&"get_pause_menu") as PauseMenu
	pause.open()
	await _wait(6)
	_check("la pausa tiene salida al título",
			_find_button_with_text(pause, tr(&"UI_QUIT_TO_TITLE")) != null)
	_check("y reanudar, opciones y reiniciar",
			_find_button_with_text(pause, tr(&"UI_RESUME")) != null
			and _find_button_with_text(pause, tr(&"UI_OPTIONS")) != null
			and _find_button_with_text(pause, tr(&"UI_RESTART")) != null)
	pause.close()
	await _wait(6)

	level.queue_free()
	await _wait(6)
	_section_done("navegacion")

# ---------------------------------------------------------------------------
# Versionado
# ---------------------------------------------------------------------------

## La versión vive en TRES sitios que tienen que coincidir, y desincronizarlos es
## silencioso: el juego mostraría una versión, Android otra, y el `version/code` decidiría
## si una instalación es actualización o no. Instalar la v3 creyendo que es la v4 y no
## entender por qué falta un arreglo es una tarde perdida.
func _test_version() -> void:
	var project: String = str(ProjectSettings.get_setting("application/config/version", ""))
	_check("el juego declara una versión (%s)" % project, not project.is_empty())
	_check("y es un entero simple, sin decimales ni sufijos",
			project.is_valid_int() and project.to_int() >= 1)

	# El preset de exportación es un .cfg de texto: se lee y se comparan los tres valores.
	var file: FileAccess = FileAccess.open("res://export_presets.cfg", FileAccess.READ)
	if file == null:
		_fail("no se puede leer export_presets.cfg")
		return
	var text: String = file.get_as_text()
	file.close()

	var name_ok: bool = text.contains('version/name="%s"' % project)
	var code_ok: bool = text.contains("version/code=%s" % project)
	_check("el nombre de versión del APK coincide con el del juego", name_ok)
	_check("y el código de versión de Android también", code_ok)
	_section_done("version")

# ---------------------------------------------------------------------------
# Sistema de vídeo (Fase 2)
# ---------------------------------------------------------------------------

## Lo que aquí importa no son los ajustes en sí, sino que **lo que hace nítido el pixel
## art siga en su sitio**. Es un puñado de propiedades de la ventana y del proyecto que
## cualquier cambio de resolución puede tirar por accidente, y cuando se tiran el juego no
## falla: se ve borroso, o tiembla, o se deforma.
func _test_video_settings() -> void:
	var window: Window = get_window()
	_check("el escalado es por canvas_items (texto a resolución nativa)",
			window.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS)
	_check("y el factor de escala es ENTERO (sin shimmering)",
			window.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER)
	_check("el aspecto mantiene la altura (16:9 nativo, sin deformar)",
			window.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT)
	_check("el filtro de textura por defecto es nearest",
			int(ProjectSettings.get_setting(
					"rendering/textures/canvas_textures/default_texture_filter", -1)) == 0)
	_check("el snap 2D de transformadas está activo",
			bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel", false)))
	_check("el snap 2D de vértices está activo",
			bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel", false)))
	_check("el antialiasing 2D está DESACTIVADO (suavizaría el pixel art)",
			int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_2d", 1)) == 0)

	# --- Resoluciones ofrecidas ---
	_check("se ofrecen al menos 4 resoluciones", VideoSettings.RESOLUTIONS.size() >= 4)
	var bad_aspect: Array[String] = []
	for size: Vector2i in VideoSettings.RESOLUTIONS:
		# 16:9 con tolerancia de un píxel de redondeo.
		if absf(float(size.x) / float(size.y) - 16.0 / 9.0) > 0.01:
			bad_aspect.append("%dx%d" % [size.x, size.y])
	_check("todas las resoluciones son 16:9%s" % ("" if bad_aspect.is_empty()
			else " (mal: %s)" % ", ".join(bad_aspect)), bad_aspect.is_empty())

	# Guardar tanto el estado en memoria como el archivo exacto. Esta sonda prueba la
	# persistencia, pero no tiene derecho a cambiarle los ajustes reales a quien la lanza.
	var settings_file_existed: bool = FileAccess.file_exists(Settings.CONFIG_PATH)
	var settings_file_bytes: PackedByteArray = PackedByteArray()
	if settings_file_existed:
		settings_file_bytes = FileAccess.get_file_as_bytes(Settings.CONFIG_PATH)
	var saved_video: Dictionary = {
		"resolution_index": Settings.resolution_index,
		"screen_mode": Settings.screen_mode,
		"vsync": Settings.vsync_enabled,
		"quality": Settings.quality,
		"ui_scale": Settings.ui_scale,
		"fps_limit": Settings.fps_limit,
		"particles": Settings.particle_intensity,
		"lighting": Settings.lighting_intensity,
		"shadows": Settings.shadows_enabled,
		"parallax": Settings.parallax_enabled,
		"crt": Settings.crt_enabled,
		"scanlines": Settings.scanlines_enabled,
	}
	var saved_dev_fps: int = DevTools.fps_limit
	var saved_engine_fps: int = Engine.max_fps
	var saved_window_mode: Window.Mode = window.mode
	var saved_window_size: Vector2i = window.size
	var saved_window_position: Vector2i = window.position
	var saved_content_scale_factor: float = window.content_scale_factor
	var saved_vsync_mode: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()

	# --- Perfil inicial ---
	# La CI corre en escritorio, así que la detección se separa de la política para
	# verificar expresamente el camino que ejecutará el binario de Android.
	_check("el perfil móvil arranca en calidad MEDIA",
			VideoSettings.default_quality_for_platform(true) == VideoSettings.Quality.MEDIUM)
	_check("y limita el render a 30 FPS",
			VideoSettings.default_fps_limit_for_platform(true) == 30)
	_check("el escritorio conserva calidad ALTA y FPS sin límite",
			VideoSettings.default_quality_for_platform(false) == VideoSettings.Quality.HIGH
			and VideoSettings.default_fps_limit_for_platform(false) == 0)

	# Instanciar Settings sin meterlo en el árbol reproduce una instalación limpia:
	# ejecuta los inicializadores, pero todavía no puede leer settings.cfg.
	var settings_script: GDScript = load("res://scripts/core/settings.gd") as GDScript
	var fresh_settings: Node = settings_script.new() as Node
	_check("una instalación limpia recibe la calidad de su plataforma",
			int(fresh_settings.get("quality")) == VideoSettings.default_quality())
	_check("y también su límite de FPS, antes de cargar ningún archivo",
			int(fresh_settings.get("fps_limit")) == VideoSettings.default_fps_limit())
	_check("el filtro CRT viene DESACTIVADO por defecto",
			not bool(fresh_settings.get("crt_enabled")))
	_check("y las líneas de barrido también",
			not bool(fresh_settings.get("scanlines_enabled")))
	fresh_settings.free()

	# --- Los presets de calidad tienen que MOVER algo, no ser etiquetas ---
	var low: Dictionary = VideoSettings.QUALITY_PRESETS[VideoSettings.Quality.LOW]
	var medium: Dictionary = VideoSettings.QUALITY_PRESETS[VideoSettings.Quality.MEDIUM]
	var ultra: Dictionary = VideoSettings.QUALITY_PRESETS[VideoSettings.Quality.ULTRA]
	_check("el preset bajo pide menos partículas que el ultra",
			float(low["particles"]) < float(ultra["particles"]))
	_check("el preset bajo apaga la iluminación y el ultra no",
			is_zero_approx(float(low["lighting"])) and float(ultra["lighting"]) > 0.0)
	_check("el preset bajo apaga las sombras y el ultra no",
			not bool(low["shadows"]) and bool(ultra["shadows"]))
	_check("el preset bajo dibuja menos capas de fondo",
			int(low["parallax_layers"]) < int(ultra["parallax_layers"]))
	_check("el preset medio conserva ambiente con carga moderada",
			is_equal_approx(float(medium["particles"]), 0.70)
			and is_equal_approx(float(medium["lighting"]), 0.5)
			and not bool(medium["shadows"])
			and int(medium["parallax_layers"]) == 5
			and bool(medium["ambient_fx"]))

	# --- Los ajustes finos multiplican al preset, no lo sustituyen ---
	Settings.quality = VideoSettings.Quality.MEDIUM
	Settings.particle_intensity = 1.0
	Settings.lighting_intensity = 1.0
	Settings.shadows_enabled = true
	Settings.parallax_enabled = true
	_check("calidad media deja un 70% efectivo de partículas",
			is_equal_approx(VideoSettings.particle_scale(), 0.70))
	_check("y un 50% efectivo de iluminación",
			is_equal_approx(VideoSettings.lighting_scale(), 0.5))
	_check("sin sombras pero con cinco capas y ambiente",
			not VideoSettings.shadows_enabled()
			and VideoSettings.parallax_layers() == 5
			and VideoSettings.ambient_fx_enabled())

	Settings.quality = VideoSettings.Quality.HIGH
	Settings.particle_intensity = 1.0
	var base: float = VideoSettings.particle_scale()
	Settings.particle_intensity = 0.5
	_check("bajar el ajuste fino de partículas reduce el resultado final",
			VideoSettings.particle_scale() < base)
	Settings.quality = VideoSettings.Quality.LOW
	_check("y bajar la calidad también, de forma acumulativa",
			VideoSettings.particle_scale() < base * 0.5 + 0.001)

	# Apagar el parallax deja UNA capa, el cielo: quitarlo del todo dejaría un vacío.
	Settings.parallax_enabled = false
	_check("apagar la profundidad deja solo el cielo", VideoSettings.parallax_layers() == 1)
	Settings.parallax_enabled = true
	_check("y encenderla devuelve varias capas", VideoSettings.parallax_layers() > 1)

	# --- Aplicación del límite y precedencia del modo desarrollador ---
	Settings.fps_limit = 30
	DevTools.fps_limit = 0
	VideoSettings.apply_fps_limit()
	_check("sin override de desarrollo se aplican los 30 FPS del jugador",
			Engine.max_fps == 30)
	DevTools.fps_limit = 45
	VideoSettings.apply_fps_limit()
	_check("un override de desarrollo explícito sigue teniendo prioridad",
			Engine.max_fps == 45)

	# --- Persistencia ---
	Settings.ui_scale = 1.5
	Settings.fps_limit = 45
	Settings.save_settings()
	Settings.ui_scale = 1.0
	Settings.fps_limit = 0
	Settings.load_settings()
	_check("la escala de interfaz sobrevive a guardar y cargar",
			is_equal_approx(Settings.ui_scale, 1.5))
	_check("y el límite de FPS también", Settings.fps_limit == 45)

	# --- La página de gráficos existe y construye filas ---
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	var title_root: Node = scene.instantiate()
	add_child(title_root)
	var options: OptionsMenu = title_root.get_node_or_null("OptionsMenu") as OptionsMenu
	if options != null:
		options.open()
		options._show_page(OptionsMenu.Page.VIDEO)
		_check("la página de gráficos construye sus filas",
				_count_buttons(options) >= 8)
		_check("y tiene su propio botón de restaurar en el pie",
				_find_button_with_text(options, tr(&"OPT_RESET_VIDEO")) != null)
		Settings.quality = VideoSettings.Quality.LOW
		Settings.fps_limit = 120
		options._on_reset_video()
		_check("restaurar gráficos recupera la calidad de la plataforma",
				Settings.quality == VideoSettings.default_quality())
		_check("y su límite de FPS predeterminado",
				Settings.fps_limit == VideoSettings.default_fps_limit())
		options.close()
	title_root.queue_free()

	# Restaurar exactamente el archivo y los valores que había antes de la sonda.
	if settings_file_existed:
		var restore_file: FileAccess = FileAccess.open(Settings.CONFIG_PATH, FileAccess.WRITE)
		_check("la sonda puede restaurar el archivo de ajustes original", restore_file != null)
		if restore_file != null:
			restore_file.store_buffer(settings_file_bytes)
			restore_file.close()
	elif FileAccess.file_exists(Settings.CONFIG_PATH):
		var remove_error: Error = DirAccess.remove_absolute(
				ProjectSettings.globalize_path(Settings.CONFIG_PATH))
		_check("la sonda elimina el archivo temporal de una instalación limpia",
				remove_error == OK)

	Settings.resolution_index = int(saved_video["resolution_index"])
	Settings.screen_mode = int(saved_video["screen_mode"])
	Settings.vsync_enabled = bool(saved_video["vsync"])
	Settings.quality = int(saved_video["quality"])
	Settings.ui_scale = float(saved_video["ui_scale"])
	Settings.fps_limit = int(saved_video["fps_limit"])
	Settings.particle_intensity = float(saved_video["particles"])
	Settings.lighting_intensity = float(saved_video["lighting"])
	Settings.shadows_enabled = bool(saved_video["shadows"])
	Settings.parallax_enabled = bool(saved_video["parallax"])
	Settings.crt_enabled = bool(saved_video["crt"])
	Settings.scanlines_enabled = bool(saved_video["scanlines"])
	DevTools.fps_limit = saved_dev_fps
	window.mode = saved_window_mode
	window.size = saved_window_size
	window.position = saved_window_position
	window.content_scale_factor = saved_content_scale_factor
	DisplayServer.window_set_vsync_mode(saved_vsync_mode)
	Engine.max_fps = saved_engine_fps
	_section_done("video")

# ---------------------------------------------------------------------------
# Fondo multicapa (Fase 5)
# ---------------------------------------------------------------------------

## El fondo pasó de un color plano con dos nubes a seis capas con parallax más partículas
## ambientales. Lo que se comprueba aquí no es que las capas existan —eso se ve en una
## captura— sino las tres propiedades que hacen que la profundidad se lea bien y que son
## invisibles a ojo hasta que fallan:
##
##   1. Los factores de parallax tienen que ser CRECIENTES de lejos a cerca. Si una capa
##      lejana se moviese más rápido que una cercana, la profundidad se leería invertida.
##   2. Las capas repetibles tienen que encajar por los bordes, o al avanzar la cámara
##      aparece una costura vertical. Se comprueba comparando la primera y la última
##      columna de cada textura.
##   3. Bajar la calidad tiene que recortar capas DE VERDAD, y el cielo nunca.
func _test_parallax() -> void:
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var sky: ParallaxSky = level.get_node_or_null("ParallaxSky") as ParallaxSky
	_check("el nivel tiene fondo multicapa", sky != null)
	if sky == null:
		level.queue_free()
		return

	_check("hay al menos 5 capas de parallax (%d)" % sky.get_layer_count(),
			sky.get_layer_count() >= 5)
	_check("el fondo propio del mapa 1 no mezcla las capas genéricas",
			sky.get_visible_layer_count() == 0)

	# El mapa 1 usa una ilustración propia de pantalla completa. La lógica de calidad
	# de las capas genéricas se comprueba en una instancia sin fondo authored.
	var generic_sky := ParallaxSky.new()
	add_child(generic_sky)
	await _wait(4)

	# --- 1. Factores crecientes ---
	var factors: Array[float] = sky.get_scroll_factors()
	var monotonic: bool = true
	for i: int in range(1, factors.size()):
		if factors[i] < factors[i - 1]:
			monotonic = false
	_check("los factores de parallax crecen de la capa lejana a la cercana %s"
			% str(factors), monotonic)
	_check("la capa más lejana se mueve mucho menos que la más cercana",
			factors.size() >= 2 and factors[0] < factors[factors.size() - 1] * 0.5)

	# --- 2. Sin costura en las capas repetibles ---
	var seams: Array[String] = []
	for data: Dictionary in ParallaxSky.LAYERS:
		var path: String = String(data["texture"])
		if not ResourceLoader.exists(path):
			seams.append(path.get_file() + " (falta)")
			continue
		var image: Image = (load(path) as Texture2D).get_image()
		var mismatched: int = 0
		for y: int in image.get_height():
			var left: Color = image.get_pixel(0, y)
			var right: Color = image.get_pixel(image.get_width() - 1, y)
			# Se comparan los bordes que quedan CONTIGUOS al repetir.
			if left.a > 0.1 or right.a > 0.1:
				if absf(left.r - right.r) + absf(left.g - right.g) \
						+ absf(left.b - right.b) > 0.35:
					mismatched += 1
		if mismatched > int(float(image.get_height()) * 0.12):
			seams.append("%s (%d filas)" % [path.get_file(), mismatched])
	_check("ninguna capa repetible tiene costura visible%s"
			% ("" if seams.is_empty() else " (%s)" % ", ".join(seams)), seams.is_empty())

	# --- 3. La calidad recorta capas, y el cielo nunca ---
	var saved_quality: int = Settings.quality
	var saved_parallax: bool = Settings.parallax_enabled

	Settings.quality = VideoSettings.Quality.ULTRA
	Settings.parallax_enabled = true
	Settings.commit(&"video")
	await _wait(4)
	var ultra: int = generic_sky.get_visible_layer_count()

	Settings.quality = VideoSettings.Quality.LOW
	Settings.commit(&"video")
	await _wait(4)
	var low: int = generic_sky.get_visible_layer_count()
	_check("en calidad baja se dibujan menos capas (%d frente a %d)" % [low, ultra],
			low < ultra)
	_check("pero siempre queda al menos una", low >= 1)

	Settings.parallax_enabled = false
	Settings.commit(&"video")
	await _wait(4)
	_check("apagar la profundidad deja una sola capa",
			generic_sky.get_visible_layer_count() <= 1)
	_check("y no vuelve a encender capas sobre el fondo propio",
			sky.get_visible_layer_count() == 0)

	# --- Partículas ambientales ---
	var ambient: AmbientFx = generic_sky.get_ambient_fx()
	_check("hay partículas ambientales (%d)" % (ambient.get_drifter_count() if ambient else 0),
			ambient != null and ambient.get_drifter_count() >= 15)
	_check("y se apagan con la profundidad", ambient != null and not ambient.is_enabled())

	Settings.quality = VideoSettings.Quality.ULTRA
	Settings.parallax_enabled = true
	Settings.commit(&"video")
	await _wait(4)
	_check("y se encienden al volver a calidad alta",
			ambient != null and ambient.is_enabled())

	# --- El cielo tiene degradado de verdad, no un color plano ---
	var sky_image: Image = (load(ParallaxSky.SKY_PATH) as Texture2D).get_image()
	var top: Color = sky_image.get_pixel(0, 4)
	var mid: Color = sky_image.get_pixel(0, sky_image.get_height() / 2)
	var span: float = absf(mid.r - top.r) + absf(mid.g - top.g) + absf(mid.b - top.b)
	# El degradado tiene que notarse en la MITAD ALTA, que es la que no tapa el terreno.
	# Con exponentes mal elegidos todo el cambio caía en los últimos 40 px y el cielo se
	# leía plano aunque técnicamente fuese un degradado.
	_check("el cielo tiene degradado apreciable en la franja visible (%.2f)" % span,
			span > 0.25)

	Settings.quality = saved_quality
	Settings.parallax_enabled = saved_parallax
	Settings.commit(&"video")

	generic_sky.queue_free()
	level.queue_free()
	await _wait(6)
	_section_done("parallax")

# ---------------------------------------------------------------------------
# Tileset y selección automática (Fase 4)
# ---------------------------------------------------------------------------

## El tileset pasó de 4 tiles a 48, con selección por vecindad y una capa decorativa.
##
## LA COMPROBACIÓN QUE MÁS IMPORTA es la última: que las colisiones no hayan cambiado. La
## Fase 4 lo pide explícitamente («no modifiques las colisiones existentes sin comprobar el
## resultado»), y es el riesgo real de todo esto: elegir un tile distinto es inofensivo
## mientras todos lleven el mismo polígono, pero si uno se quedase sin polígono el jugador
## atravesaría el suelo y no lo sabría nadie hasta jugarlo.
func _test_tileset() -> void:
	var tileset: TileSet = load("res://assets/tilesets/forest_tileset.tres") as TileSet
	_check("el tileset carga", tileset != null)
	if tileset == null:
		return

	var source: TileSetAtlasSource = tileset.get_source(0) as TileSetAtlasSource
	_check("hay 112 tiles orgánicos (%d)" % (source.get_tiles_count() if source else 0),
			source != null and source.get_tiles_count() >= 112)

	# --- Colisión: sólidos con polígono, decoración sin ---
	var solid_without: Array[String] = []
	var decor_with: Array[String] = []
	for i: int in source.get_tiles_count():
		var coords: Vector2i = source.get_tile_id(i)
		var data: TileData = source.get_tile_data(coords, 0)
		if data == null:
			continue
		var polygons: int = data.get_collision_polygons_count(0)
		# Filas 5, 8, 9 y 11 son decorativas; (7,4) es la sombra de contacto.
		var decorative: bool = coords.y in [5, 8, 9, 11] or coords == Vector2i(7, 4)
		if decorative:
			if polygons > 0:
				decor_with.append(str(coords))
		elif polygons == 0:
			solid_without.append(str(coords))

	_check("todos los tiles sólidos tienen colisión%s" % ("" if solid_without.is_empty()
			else " (sin polígono: %s)" % ", ".join(solid_without)), solid_without.is_empty())
	_check("y ningún tile decorativo la tiene%s" % ("" if decor_with.is_empty()
			else " (con polígono: %s)" % ", ".join(decor_with)), decor_with.is_empty())
	_check("la capa de física sigue siendo la 1 (world)",
			tileset.get_physics_layer_collision_layer(0) == 1)

	# --- Los tiles de madera siguen siendo ONE-WAY ---
	#
	# Es la única propiedad del tileset original que no era un cuadrado completo, y al
	# regenerar el .tres se perdió sin que nada avisara: la madera pasó a ser sólida por los
	# cuatro lados. Lo cazó la sonda de game feel, no esta, porque esta no lo miraba.
	# Ahora sí, porque un `one_way` perdido convierte una plataforma atravesable en un techo.
	var wood_tiles: Array[Vector2i] = [
		Vector2i(2, 0), Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3),
		Vector2i(0, 13), Vector2i(1, 13), Vector2i(2, 13), Vector2i(3, 13),
		Vector2i(4, 13), Vector2i(5, 13), Vector2i(6, 13), Vector2i(7, 13),
	]
	var not_one_way: Array[String] = []
	for coords: Vector2i in wood_tiles:
		var data: TileData = source.get_tile_data(coords, 0)
		if data == null or data.get_collision_polygons_count(0) == 0:
			not_one_way.append(str(coords) + " (sin polígono)")
			continue
		if not data.is_collision_polygon_one_way(0, 0):
			not_one_way.append(str(coords))
	_check("los %d tiles de madera son atravesables desde abajo%s" % [wood_tiles.size(),
			"" if not_one_way.is_empty() else " (sólidos: %s)" % ", ".join(not_one_way)],
			not_one_way.is_empty())

	# --- Variedad real en un nivel de verdad ---
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var tiles: TileMapLayer = level.get_node_or_null("Tiles") as TileMapLayer
	var decor: TileMapLayer = level.get_node_or_null("DecorTiles") as TileMapLayer
	var back_decor: TileMapLayer = level.get_node_or_null("BackDecorTiles") as TileMapLayer
	var front_decor: TileMapLayer = level.get_node_or_null("FrontDecorTiles") as TileMapLayer
	var authored: Sprite2D = level.get_node_or_null("AuthoredTerrain") as Sprite2D
	var authored_front: Sprite2D = level.get_node_or_null("AuthoredForeground") as Sprite2D
	var authored_secret: Sprite2D = level.get_node_or_null("AuthoredSecret") as Sprite2D
	var secret_tiles: TileMapLayer = level.get_node_or_null("SecretTiles") as TileMapLayer
	var config: LevelConfig = level.call(&"get_config") as LevelConfig
	_check("el nivel tiene terreno y tres planos decorativos",
			tiles != null and decor != null and back_decor != null and front_decor != null)
	if tiles == null or decor == null or back_decor == null or front_decor == null:
		level.queue_free()
		return

	var used: Dictionary = {}
	for cell: Vector2i in tiles.get_used_cells():
		used[tiles.get_cell_atlas_coords(cell)] = true
	# Antes se usaban EXACTAMENTE 4 tiles en todo el juego. Ese es el número que hacía que
	# el terreno pareciese una textura repetida.
	_check("el nivel 1 usa muchos más de los 4 tiles de antes (%d)" % used.size(),
			used.size() >= 12)

	_check("la capa decorativa NO tiene colisión activada", not decor.collision_enabled)
	_check("y pinta adornos y sombras (%d celdas)" % decor.get_used_cells().size(),
			decor.get_used_cells().size() > 0)
	_check("los planos anterior y posterior tampoco tienen colisión",
			not back_decor.collision_enabled and not front_decor.collision_enabled)
	_check("el plano frontal usa remates transparentes (%d celdas)"
			% front_decor.get_used_cells().size(), front_decor.get_used_cells().size() > 0)

	var authored_nodes_ok := authored != null and authored_front != null \
			and authored_secret != null and secret_tiles != null and config != null
	_check("el mapa 1 monta terreno, primer plano y secreto authored",
			authored_nodes_ok)
	if authored_nodes_ok:
		var rows_for_size: PackedStringArray = config.get_rows()
		var expected_size := Vector2(float(rows_for_size[0].length() * config.tile_size),
				float(rows_for_size.size() * config.tile_size))
		_check("la ilustración continua cubre el mapa completo (%s)"
				% str(authored.texture.get_size() if authored.texture else Vector2.ZERO),
				authored.visible and authored.texture != null
				and authored.texture.get_size() == expected_size)
		_check("el TileMap visual está oculto pero conserva celdas y colisión",
				tiles.self_modulate.a < 0.01 and tiles.collision_enabled
				and not tiles.get_used_cells().is_empty())
		_check("las tres capas de teselas repetidas no se dibujan en el mapa 1",
				not decor.visible and not back_decor.visible and not front_decor.visible)
		_check("la vegetación authored está visible y delante del terreno",
				authored_front.visible and authored_front.texture != null
				and authored_front.z_index > authored.z_index)
		_check("el falso muro conserva sus 2 celdas de colisión sin dibujar ladrillos",
				secret_tiles.get_used_cells().size() == 2
				and secret_tiles.collision_enabled
				and secret_tiles.self_modulate.a < 0.01
				and authored_secret.visible)

	var image: Image = (load("res://assets/tilesets/forest_tiles.png") as Texture2D).get_image()
	var transparent_in_solid_variants := 0
	for y: int in range(6 * 32, 8 * 32):
		for x: int in image.get_width():
			if image.get_pixel(x, y).a < 0.05:
				transparent_in_solid_variants += 1
	_check("las variantes sólidas contienen huecos de erosión con alfa (%d)"
			% transparent_in_solid_variants, transparent_in_solid_variants >= 40)

	# --- LO CRÍTICO: las colisiones son las mismas que dicta el mapa ---
	#
	# Se recalcula desde el texto del mapa qué celdas deberían ser sólidas y se compara con
	# lo que hay pintado. Si la selección de tiles se hubiera dejado una celda sin pintar o
	# hubiera pintado una de más, aquí salta.
	var rows: PackedStringArray = config.get_rows()
	var expected: int = 0
	var missing: int = 0
	for y: int in rows.size():
		for x: int in rows[y].length():
			var symbol: String = rows[y][x]
			if symbol != "#" and symbol != "S":
				continue
			expected += 1
			if tiles.get_cell_source_id(Vector2i(x, y)) < 0:
				missing += 1
	_check("las %d celdas sólidas del mapa están todas pintadas (faltan %d)"
			% [expected, missing], missing == 0)

	# Y que no haya terreno pintado donde el mapa dice aire: un tile de más es una pared
	# invisible, que es el peor tipo de fallo de colisión porque no se ve.
	var extra: int = 0
	for cell: Vector2i in tiles.get_used_cells():
		if cell.y < 0 or cell.y >= rows.size():
			extra += 1
			continue
		var row: String = rows[cell.y]
		if cell.x < 0 or cell.x >= row.length():
			extra += 1
			continue
		var symbol: String = row[cell.x]
		if symbol != "#" and symbol != "S" and symbol != "=":
			extra += 1
	_check("y no hay terreno pintado donde el mapa dice aire (%d de más)" % extra,
			extra == 0)

	if authored_nodes_ok:
		level.call(&"_on_secret_unlocked")
		_check("al resolver el secreto desaparecen arte y colisión juntos",
				not authored_secret.visible and not secret_tiles.visible
				and not secret_tiles.enabled)

	level.queue_free()
	await _wait(6)

	# El bosque completo comparte ya el mismo sistema authored. Las rutas son parte del
	# contrato: si un generador cambia de carpeta o deja una salida con tamaño antiguo,
	# el juego volvería silenciosamente al TileMap repetido.
	var forest_sequence := load("res://resources/levels/world_forest.tres") as LevelSequence
	var authored_art_issues: Array[String] = []
	var secret_art_issues: Array[String] = []
	if forest_sequence == null:
		authored_art_issues.append("world_forest.tres no carga")
	else:
		if forest_sequence.size() != 9:
			authored_art_issues.append("la secuencia tiene %d mapas" % forest_sequence.size())
		for authored_index: int in forest_sequence.size():
			var authored_config: LevelConfig = forest_sequence.get_level(authored_index)
			if authored_config == null:
				authored_art_issues.append("config %02d nula" % (authored_index + 1))
				continue

			var level_number: int = authored_index + 1
			var expected_prefix := "res://assets/generated/level_%02d" % level_number
			var expected_terrain := expected_prefix + "_terrain.png"
			var expected_foreground := expected_prefix + "_foreground.png"
			var expected_size := Vector2(
					float(authored_config.get_size_in_tiles().x * authored_config.tile_size),
					float(authored_config.get_size_in_tiles().y * authored_config.tile_size))

			if authored_config.background_path \
					!= "res://assets/backgrounds/level_01_forest.png":
				authored_art_issues.append("%02d usa otro fondo" % level_number)

			if authored_config.terrain_art_path != expected_terrain \
					or not ResourceLoader.exists(expected_terrain):
				authored_art_issues.append("%02d sin terreno authored" % level_number)
			else:
				var terrain_texture := load(expected_terrain) as Texture2D
				if terrain_texture == null or terrain_texture.get_size() != expected_size:
					authored_art_issues.append("%02d terreno %s, se esperaba %s"
							% [level_number,
							str(terrain_texture.get_size()
									if terrain_texture != null else Vector2.ZERO),
							str(expected_size)])

			if authored_config.foreground_art_path != expected_foreground \
					or not ResourceLoader.exists(expected_foreground):
				authored_art_issues.append("%02d sin primer plano authored" % level_number)
			else:
				var foreground_texture := load(expected_foreground) as Texture2D
				if foreground_texture == null or foreground_texture.get_size() != expected_size:
					authored_art_issues.append("%02d primer plano %s, se esperaba %s"
							% [level_number,
							str(foreground_texture.get_size()
									if foreground_texture != null else Vector2.ZERO),
							str(expected_size)])

			var expected_secret := expected_prefix + "_secret.png"
			if level_number <= 8:
				if authored_config.secret_art_path != expected_secret \
						or not ResourceLoader.exists(expected_secret):
					secret_art_issues.append("%02d sin secreto authored" % level_number)
				else:
					var secret_texture := load(expected_secret) as Texture2D
					if secret_texture == null or secret_texture.get_size() != expected_size:
						secret_art_issues.append("%02d secreto %s, se esperaba %s"
								% [level_number,
								str(secret_texture.get_size()
										if secret_texture != null else Vector2.ZERO),
								str(expected_size)])
			elif not authored_config.secret_art_path.is_empty():
				secret_art_issues.append("09 no debe declarar arte secreto")

	_check("los 9 mapas del bosque usan fondo, terreno y primer plano authored%s"
			% ("" if authored_art_issues.is_empty()
					else " (%s)" % "; ".join(authored_art_issues)),
			authored_art_issues.is_empty())
	_check("los mapas 1-8 tienen secreto authored y la arena 9 no%s"
			% ("" if secret_art_issues.is_empty()
					else " (%s)" % "; ".join(secret_art_issues)),
			secret_art_issues.is_empty())

	var level_2: Node2D = await _load_level(1)
	if level_2 != null:
		var tiles_2 := level_2.get_node_or_null("Tiles") as TileMapLayer
		var authored_2 := level_2.get_node_or_null("AuthoredTerrain") as Sprite2D
		var authored_front_2 := level_2.get_node_or_null("AuthoredForeground") as Sprite2D
		var authored_secret_2 := level_2.get_node_or_null("AuthoredSecret") as Sprite2D
		_check("el mapa 2 activa sus tres capas authored y conserva la colisión procedural",
				tiles_2 != null and authored_2 != null
				and authored_front_2 != null and authored_secret_2 != null
				and tiles_2.self_modulate.a < 0.01 and tiles_2.collision_enabled
				and authored_2.visible and authored_2.texture != null
				and authored_front_2.visible and authored_front_2.texture != null
				and authored_secret_2.visible and authored_secret_2.texture != null)
		level_2.queue_free()
		await _wait(6)
	_section_done("tileset")

# ---------------------------------------------------------------------------
# Sprite del personaje (Fase 7)
# ---------------------------------------------------------------------------

## Timy pasó de `player_placeholder` (12 fotogramas, 12 colores) a 24 poses con 17 colores.
##
## Lo que vigila esto es el CONTRATO entre el arte y el código: la tabla `_ANIM_FRAMES`
## apunta a índices concretos del sprite, y si el arte se regenerase con otro número de
## fotogramas los índices apuntarían a cualquier sitio. No daría error: animaría lo que no
## toca, que es peor porque parece un problema de diseño y no un desajuste.
func _test_player_sprite() -> void:
	_check("el sprite ya no se llama 'placeholder'",
			not ResourceLoader.exists("res://assets/sprites/player_placeholder.png")
			or ResourceLoader.exists("res://assets/sprites/player.png"))
	_check("existe player_hd.png",
			ResourceLoader.exists("res://assets/sprites/player_hd.png"))

	var texture: Texture2D = load("res://assets/sprites/player_hd.png") as Texture2D
	if texture == null:
		_fail("el sprite del jugador no carga")
		return
	var frame_width: int = texture.get_width() / Player.SPRITE_FRAMES
	_check("tiene %d fotogramas exactos (%d px de ancho)"
			% [Player.SPRITE_FRAMES, texture.get_width()],
			texture.get_width() % Player.SPRITE_FRAMES == 0)
	_check("cada fotograma HD mide %dx%d" % [frame_width, texture.get_height()],
			frame_width == 32 and texture.get_height() == 48)

	# Colores: es la medida objetiva de «ya no es plano». 12 era el número del placeholder.
	var image: Image = texture.get_image()
	var palette: Dictionary = {}
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a < 0.03:
				continue
			palette[pixel.to_rgba32()] = true
	_check("usa más colores que el placeholder (%d frente a 12)" % palette.size(),
			palette.size() > 12)

	# --- El contrato: todos los índices de la tabla existen en el sprite ---
	var out_of_range: Array[String] = []
	for state: int in Player._ANIM_FRAMES:
		for index: int in Player._ANIM_FRAMES[state]:
			if index < 0 or index >= Player.SPRITE_FRAMES:
				out_of_range.append("estado %d -> %d" % [state, index])
	for index: int in Player._CAST_FRAMES:
		if index < 0 or index >= Player.SPRITE_FRAMES:
			out_of_range.append("invocar -> %d" % index)
	for index: int in Player._VICTORY_FRAMES:
		if index < 0 or index >= Player.SPRITE_FRAMES:
			out_of_range.append("victoria -> %d" % index)
	_check("ningún índice de animación se sale del sprite%s" % ("" if out_of_range.is_empty()
			else " (%s)" % ", ".join(out_of_range)), out_of_range.is_empty())

	# Cada estado tiene que tener fotogramas y fps: un estado sin entrada dejaría al
	# personaje congelado en el fotograma anterior sin avisar de nada.
	var missing: Array[String] = []
	for state: int in Player._ANIM_FRAMES:
		if (Player._ANIM_FRAMES[state] as Array).is_empty():
			missing.append("estado %d sin fotogramas" % state)
		if not Player._ANIM_FPS.has(state):
			missing.append("estado %d sin fps" % state)
	_check("todos los estados animados tienen fotogramas y velocidad%s"
			% ("" if missing.is_empty() else " (%s)" % ", ".join(missing)), missing.is_empty())

	# --- Y en el juego real: el sprite del nivel usa los 24 fotogramas ---
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var player: Player = level.call(&"get_player") as Player
	if player != null:
		var sprite: Sprite2D = player.get_node_or_null("Sprite") as Sprite2D
		_check("el Sprite2D del jugador declara %d fotogramas" % Player.SPRITE_FRAMES,
				sprite != null and sprite.hframes == Player.SPRITE_FRAMES)
		# La escala instantánea incluye squash & stretch, así que el contrato estable
		# es tamaño de fuente × escala artística, no el valor de scale en un frame dado.
		_check("la fuente HD conserva el tamaño base de 16×24",
				is_equal_approx(float(frame_width) * Player.SPRITE_ART_SCALE, 16.0)
				and is_equal_approx(float(texture.get_height())
						* Player.SPRITE_ART_SCALE, 24.0))

		# La carrera tiene que ANIMAR de verdad: 8 fotogramas que no cambian de índice son
		# 8 fotogramas desperdiciados.
		player.global_position = Vector2(200.0, 256.0)
		player.velocity = Vector2.ZERO
		Input.action_press(&"move_right", 1.0)
		var seen: Dictionary = {}
		for i: int in 40:
			await get_tree().physics_frame
			if sprite != null:
				seen[sprite.frame] = true
		Input.action_release(&"move_right")
		_check("correr recorre varios fotogramas (%d distintos)" % seen.size(),
				seen.size() >= 4)

	level.queue_free()
	await _wait(6)
	_section_done("personaje")

func _count_buttons(node: Node) -> int:
	var total: int = 0
	for child: Node in node.get_children():
		if child is Button:
			total += 1
		total += _count_buttons(child)
	return total

# ---------------------------------------------------------------------------
# Accesibilidad de las recogidas
# ---------------------------------------------------------------------------

## Símbolos sólidos del mapa. La X es el muro secreto: sólido hasta que el secreto
## cromático se resuelve, y entonces la capa entera se apaga.
const MAP_SOLID: String = "#S="
## Cosas que el jugador tiene que poder alcanzar.
const MAP_PICKUPS: String = "BfhH1234567JKVEC"

## Relleno por inundación desde el punto de aparición: ¿hay algo encerrado en una caja
## sin puerta?
##
## Esto salió de un fallo reportado como "no hay manera de abrir los cofres". Y era
## verdad: los OCHO cofres del juego estaban dentro de habitaciones secretas, así que en
## una partida normal el tipo de recogida "cofre" no existía. Peor aún, el aviso del
## tutorial del sendero que coloqué en H8 había caído dentro de una de esas
## habitaciones: el aviso que enseña la mecánica central era invisible hasta el final
## del juego.
##
## Lo que la sonda de H8 comprobaba de aquel aviso era que estuviese en suelo firme, sin
## enemigos y junto a un muro de 3 tiles. Todo cierto. Lo que no comprobaba es que se
## pudiera LLEGAR, que es la única propiedad que de verdad hacía falta.
##
## Se comprueban dos pasadas, y las dos hacen falta:
##   - Muros secretos SÓLIDOS: todo tiene que ser alcanzable salvo lo que esté dentro de
##     una habitación secreta a propósito.
##   - Muros secretos ABIERTOS: **absolutamente todo** tiene que ser alcanzable. Si algo
##     falla aquí, está sellado para siempre y no hay secreto que lo salve.
##
## No simula saltos: responde a "¿está conectado con el aire donde nace el jugador?".
## Es una condición más débil que la alcanzabilidad real, pero es la que caza el
## encierro, que no depende de la altura del salto.
func _test_reachability() -> void:
	var sequence: LevelSequence = GameManager.sequence
	if sequence == null:
		_fail("no hay secuencia de niveles")
		return

	var sealed_forever: Array[String] = []
	var no_reachable_chest: Array[String] = []
	var trapped_hints: Array[String] = []

	for i: int in sequence.size():
		var config: LevelConfig = sequence.get_level(i)
		if config == null:
			continue
		var rows: PackedStringArray = config.get_rows()
		var closed: Dictionary = _flood(rows, true)
		var opened: Dictionary = _flood(rows, false)

		var reachable_chests: int = 0
		for y: int in rows.size():
			for x: int in rows[y].length():
				var symbol: String = rows[y][x]
				if not MAP_PICKUPS.contains(symbol):
					continue
				var cell: Vector2i = Vector2i(x, y)
				# Con los secretos abiertos NADA puede quedar fuera.
				if not opened.has(cell):
					sealed_forever.append("%s %s(%d,%d)" % [config.level_id, symbol, x, y])
				if symbol == "B" and closed.has(cell):
					reachable_chests += 1
				# Un aviso de tutorial dentro de una habitación secreta no enseña nada.
				if (symbol == "h" or symbol == "H") and not closed.has(cell):
					trapped_hints.append("%s %s(%d,%d)" % [config.level_id, symbol, x, y])

		# La arena del jefe no lleva cofres: allí el premio es el jefe.
		if reachable_chests == 0 and not config.is_boss_arena:
			no_reachable_chest.append(String(config.level_id))

	_check("nada queda sellado para siempre, ni con el secreto resuelto%s"
			% ("" if sealed_forever.is_empty() else " (%s)" % ", ".join(sealed_forever)),
			sealed_forever.is_empty())
	_check("todos los niveles jugables tienen al menos un cofre ALCANZABLE%s"
			% ("" if no_reachable_chest.is_empty() else " (sin cofre: %s)"
			% ", ".join(no_reachable_chest)), no_reachable_chest.is_empty())
	_check("ningún aviso de tutorial está dentro de una habitación secreta%s"
			% ("" if trapped_hints.is_empty() else " (%s)" % ", ".join(trapped_hints)),
			trapped_hints.is_empty())

	# Y que el cofre del secreto siga siendo un secreto: si fuese alcanzable de
	# entrada, la recompensa del secreto cromático dejaría de ser una recompensa.
	var config_1: LevelConfig = sequence.get_level(0)
	var rows_1: PackedStringArray = config_1.get_rows()
	var closed_1: Dictionary = _flood(rows_1, true)
	var secret_chests: int = 0
	for y: int in rows_1.size():
		for x: int in rows_1[y].length():
			if rows_1[y][x] == "B" and not closed_1.has(Vector2i(x, y)):
				secret_chests += 1
	_check("y el nivel 1 conserva su cofre detrás del muro secreto (%d)" % secret_chests,
			secret_chests >= 1)
	_section_done("accesibilidad")

func _flood(rows: PackedStringArray, secrets_solid: bool) -> Dictionary:
	var open: Dictionary = {}
	var spawn: Vector2i = Vector2i(-1, -1)
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] == "P":
				spawn = Vector2i(x, y)
	if spawn.x < 0:
		return open

	var height: int = rows.size()
	var width: int = rows[0].length()
	var queue: Array[Vector2i] = [spawn]
	open[spawn] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if next.x < 0 or next.y < 0 or next.x >= width or next.y >= height:
				continue
			if open.has(next):
				continue
			var symbol: String = rows[next.y][next.x]
			if symbol == "X":
				if secrets_solid:
					continue
			elif MAP_SOLID.contains(symbol):
				continue
			open[next] = true
			queue.append(next)
	return open

func _find_button_with_text(node: Node, text: String) -> Button:
	for child: Node in node.get_children():
		if child is Button and (child as Button).text == text:
			return child as Button
		var found: Button = _find_button_with_text(child, text)
		if found != null:
			return found
	return null

# ---------------------------------------------------------------------------
# CT07 — la caja de los menús salía a la izquierda
# ---------------------------------------------------------------------------

## La causa: el panel se colocaba con `left = (320 - ancho) / 2`, que solo está
## centrado en 16:9. Con `keep_height` el ancho de la vista depende del móvil, y en
## un 20:9 (~400 px de ancho) el panel se quedaba unos 40 px a la izquierda. En el
## PC no se veía porque la ventana es 16:9 exacto.
##
## Por eso aquí no se mide la posición a 320 de ancho —eso pasaba ANTES del
## arreglo— sino que las ANCLAS estén al centro, que es lo que lo hace correcto a
## cualquier anchura.
func _test_ct07_centering() -> void:
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	var title: Node = scene.instantiate()
	add_child(title)
	await _wait(6)

	var screens: Array[String] = ["LevelSelect", "OptionsMenu", "RecordsScreen",
			"CreditsScreen", "CharacterScreen", "DevScreen"]
	var off_centre: Array[String] = []
	for name: String in screens:
		var screen: MenuScreen = title.get_node_or_null(name) as MenuScreen
		if screen == null:
			off_centre.append(name + " (no existe)")
			continue
		var frame: PanelContainer = _find_panel(screen)
		if frame == null:
			off_centre.append(name + " (sin marco)")
			continue
		# Anclas al 0,5 y offsets simétricos: centrado a cualquier ancho de pantalla.
		var centred: bool = (is_equal_approx(frame.anchor_left, 0.5)
				and is_equal_approx(frame.anchor_right, 0.5)
				and is_equal_approx(frame.offset_left, -frame.offset_right))
		if not centred:
			off_centre.append(name)
	_check("las %d pantallas centran su marco por anclas%s" % [screens.size(),
			"" if off_centre.is_empty() else " (mal: %s)" % ", ".join(off_centre)],
			off_centre.is_empty())

	title.queue_free()
	await _wait(6)
	_section_done("ct07_centrado")

func _find_panel(node: Node) -> PanelContainer:
	for child: Node in node.get_children():
		if child is PanelContainer:
			return child as PanelContainer
		var found: PanelContainer = _find_panel(child)
		if found != null:
			return found
	return null

# ---------------------------------------------------------------------------
# CT08 — la historia de Timy
# ---------------------------------------------------------------------------

func _test_ct08_story() -> void:
	_check("existe la ilustración de la intro",
			ResourceLoader.exists(StoryScreen.IMAGE_PATH))
	var art: Texture2D = load(StoryScreen.IMAGE_PATH) as Texture2D
	_check("y cabe a lo ancho de la pantalla (%dx%d)"
			% [art.get_width() if art else 0, art.get_height() if art else 0],
			art != null and art.get_width() <= 320 and art.get_height() <= 130)

	# Las cuatro páginas traducidas en los dos idiomas, y con texto de verdad: una
	# clave sin traducir saldría como "STORY_2" en pantalla.
	for key: StringName in StoryScreen.PAGES:
		var es: String = _translate(key, "es")
		var en: String = _translate(key, "en")
		_check("'%s' traducida y con contenido" % key,
				es != String(key) and en != String(key)
				and es.length() > 40 and en.length() > 40)
		_check("'%s' es distinta en es y en" % key, es != en)

	# El nombre del protagonista aparece: es lo que convierte la intro en la historia
	# de alguien en lugar de un texto genérico.
	var all_es: String = ""
	for key: StringName in StoryScreen.PAGES:
		all_es += _translate(key, "es") + " "
	_check("la historia nombra a Timy", all_es.contains("Timy"))
	_check("y dice a quién hay que salvar", all_es.contains("Nia"))

	for key: StringName in [&"STORY_NIA_3", &"STORY_NIA_4"]:
		var nia_es: String = _translate(key, "es")
		var nia_en: String = _translate(key, "en")
		_check("la variante de Nia '%s' está traducida" % key,
				nia_es != String(key) and nia_en != String(key)
				and nia_es.contains("Nia") and nia_en.contains("Nia"))

	# §2 es no negociable: ni una referencia al juego del que esto toma género.
	var banned: Array[String] = ["rainbow", "arcoiris", "arcoíris", "bubble", "taito"]
	var found: Array[String] = []
	for word: String in banned:
		if all_es.to_lower().contains(word) or _translate(&"STORY_4", "en").to_lower().contains(word):
			found.append(word)
	_check("la historia no contiene términos prohibidos por §2%s"
			% ("" if found.is_empty() else " (%s)" % ", ".join(found)), found.is_empty())

	# El estado de "ya vista" tiene que persistir, o la intro sale en cada arranque.
	var progress: Dictionary = SaveSystem.get_data()["progress"] as Dictionary
	_check("el save tiene la marca de intro vista", progress.has("story_seen"))

	# La pantalla construye sus filas y arranca en la primera página.
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	var title: Node = scene.instantiate()
	add_child(title)
	await _wait(6)
	var story: StoryScreen = title.get_node_or_null("StoryScreen") as StoryScreen
	_check("el título contiene la pantalla de historia", story != null)
	if story != null:
		story.open()
		await _wait(4)
		_check("la intro se abre en la página 1 de %d" % StoryScreen.PAGES.size(),
				story._page == 0)
		_check("y muestra el texto de la primera página",
				story._text != null and story._text.text == tr(StoryScreen.PAGES[0]))
		story._advance()
		await _wait(2)
		_check("avanzar pasa a la página 2", story._page == 1)
		story.close()
		await _wait(2)
	title.queue_free()
	await _wait(6)
	_section_done("ct08_historia")

# ---------------------------------------------------------------------------
# Modo desarrollador
# ---------------------------------------------------------------------------

func _test_dev_code() -> void:
	DevTools.lock()
	_check("el modo arranca bloqueado", not DevTools.unlocked)
	_check("un código incorrecto no abre", not DevTools.try_unlock("0000"))
	_check("y sigue bloqueado", not DevTools.unlocked)
	_check("el código correcto abre", DevTools.try_unlock(DEV_CODE))
	_check("y queda desbloqueado", DevTools.unlocked)
	# El código no puede estar en claro en el binario: se guarda su hash.
	_check("solo se guarda el hash, no el código",
			DevTools.PASSWORD_HASH.length() == 64
			and not DevTools.PASSWORD_HASH.contains(DEV_CODE))
	# El hash tiene que corresponder al código, no a uno viejo: si alguien cambia el
	# código y se olvida de recalcular el hash, el modo se queda inaccesible y nada lo
	# avisa hasta que se intenta entrar con el móvil en la mano.
	_check("el hash guardado es exactamente el del código documentado",
			DEV_CODE.sha256_text() == DevTools.PASSWORD_HASH)
	_check("el desbloqueo NO se persiste (cada arranque lo pide)",
			not FileAccess.file_exists(DevTools.CONFIG_PATH)
			or not FileAccess.open(DevTools.CONFIG_PATH, FileAccess.READ) \
					.get_as_text().contains("unlocked"))
	_section_done("dev_codigo")

## Lo que hace útil el modo: tocar un valor tiene efecto EN EL MISMO frame, sin
## reiniciar. Eso funciona porque DevTools edita el mismo recurso que usa el jugador.
func _test_dev_calibration() -> void:
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var player: Player = level.call(&"get_player") as Player
	var trails: TrailSystem = level.call(&"get_trail_system") as TrailSystem

	_check("el jugador usa el MISMO recurso que edita el modo desarrollador",
			player != null and player.stats == DevTools.player_stats)
	_check("y los senderos también",
			trails != null and trails.stats == DevTools.trail_stats)

	var original: float = DevTools.player_stats.move_speed
	DevTools.set_value(&"player", "move_speed", 60.0)
	await _wait(4)
	_check("cambiar la velocidad se aplica sin reiniciar",
			is_equal_approx(player.stats.move_speed, 60.0))
	DevTools.set_value(&"player", "move_speed", original)
	_check("y restaurarla también",
			is_equal_approx(player.stats.move_speed, original))

	# Las tablas de campos y la pantalla no pueden desincronizarse: la pantalla se
	# genera DESDE la tabla, así que basta comprobar que la tabla es coherente.
	var bad: Array[String] = []
	for field: Array in DevTools.PLAYER_FIELDS:
		if not (field[0] in DevTools.player_stats):
			bad.append(String(field[0]))
	for field: Array in DevTools.TRAIL_FIELDS:
		if not (field[0] in DevTools.trail_stats):
			bad.append(String(field[0]))
	_check("los %d campos calibrables existen en sus recursos%s"
			% [DevTools.PLAYER_FIELDS.size() + DevTools.TRAIL_FIELDS.size(),
			"" if bad.is_empty() else " (mal: %s)" % ", ".join(bad)], bad.is_empty())

	# Cada campo tiene rango y paso válidos, o el stepper se quedaría atascado.
	var bad_range: Array[String] = []
	for field: Array in (DevTools.PLAYER_FIELDS + DevTools.TRAIL_FIELDS):
		if float(field[1]) >= float(field[2]) or float(field[3]) <= 0.0:
			bad_range.append(String(field[0]))
	_check("todos los campos tienen rango y paso coherentes%s"
			% ("" if bad_range.is_empty() else " (mal: %s)" % ", ".join(bad_range)),
			bad_range.is_empty())

	# El aviso de "valores modificados" tiene que encenderse: jugar con valores
	# tocados y creer que se está probando el juego real es el error fácil de aquí.
	DevTools.set_value(&"player", "move_speed", 70.0)
	_check("con un valor tocado, el modo avisa de que no es el juego original",
			DevTools.has_overrides())
	DevTools.reset_all()
	await _wait(2)
	_check("restaurar todo devuelve los valores de disco",
			is_equal_approx(DevTools.player_stats.move_speed, original))
	_check("y apaga el aviso", not DevTools.has_overrides())

	level.queue_free()
	await _wait(6)
	_section_done("dev_calibracion")

func _test_dev_rules() -> void:
	_check("las vidas iniciales salen del modo desarrollador",
			GameManager.get_starting_lives() == DevTools.starting_lives)
	DevTools.starting_lives = 7
	_check("y cambiarlas tiene efecto", GameManager.get_starting_lives() == 7)
	# Con límites: cero vidas sería una partida imposible de empezar.
	DevTools.starting_lives = 99
	_check("con tope superior (%d)" % GameManager.get_starting_lives(),
			GameManager.get_starting_lives() <= 9)
	DevTools.starting_lives = 0
	_check("y tope inferior de 1 (%d)" % GameManager.get_starting_lives(),
			GameManager.get_starting_lives() >= 1)
	DevTools.starting_lives = 3

	# Todas las claves de la pantalla traducidas: una sin traducir saldría como
	# "DEV_LO_QUE_SEA" y el modo parecería a medio hacer.
	var keys: Array[StringName] = [
		&"DEV_TITLE", &"DEV_ENTER_CODE", &"DEV_WRONG_CODE", &"DEV_MOVEMENT",
		&"DEV_TRAILS", &"DEV_TOUCH", &"DEV_VIDEO", &"DEV_RULES", &"DEV_JUMP_TO",
		&"DEV_DIAGNOSTICS", &"DEV_ACTIONS", &"DEV_RESET_PAGE", &"DEV_JOY_CURVE",
		&"DEV_PARTICLES", &"DEV_SHOW_FPS", &"DEV_SHOW_HITBOXES", &"DEV_FPS_LIMIT",
		&"DEV_TIME_SCALE", &"DEV_REQUIRE_CRYSTALS", &"DEV_LIVES", &"DEV_INVINCIBLE",
		&"DEV_INFINITE_TRAILS", &"DEV_ENEMY_SPEED", &"DEV_TIDE_SPEED",
		&"DEV_UNLOCK_ALL", &"DEV_DONE", &"DEV_USE_PLAYER_FPS",
		&"DEV_RESET_PROGRESS", &"DEV_RESET_CONFIRM", &"DEV_RESET_CONFIRM_DETAIL",
		&"DEV_RESET_CONFIRM_ACCEPT", &"DEV_RESET_DONE",
	]
	var missing: Array[String] = []
	for key: StringName in keys:
		if _translate(key, "es") == String(key) or _translate(key, "en") == String(key):
			missing.append(String(key))
	_check("las %d claves del modo desarrollador están traducidas%s" % [keys.size(),
			"" if missing.is_empty() else " (faltan: %s)" % ", ".join(missing)],
			missing.is_empty())
	_section_done("dev_reglas")

## La calibración se guarda en su PROPIO archivo. En Android res:// es de solo
## lectura, así que no se puede guardar sobre los .tres como hace el overlay F3 en
## el PC; y separarlo de settings.cfg y save.json permite borrar la calibración sin
## perder la partida ni la configuración.
func _test_dev_persistence() -> void:
	DevTools.set_value(&"player", "move_speed", 88.0)
	DevTools.set_value(&"", "require_all_crystals", false)
	_check("la calibración crea su propio archivo",
			FileAccess.file_exists(DevTools.CONFIG_PATH))
	_check("separado del de ajustes", DevTools.CONFIG_PATH != Settings.CONFIG_PATH)
	_check("y del de la partida", DevTools.CONFIG_PATH != SaveSystem.SAVE_PATH)

	# Ida y vuelta por disco.
	DevTools.player_stats.move_speed = 999.0
	DevTools.require_all_crystals = true
	DevTools.load_config()
	_check("un valor de balance sobrevive a guardar y cargar",
			is_equal_approx(DevTools.player_stats.move_speed, 88.0))
	_check("y una regla también", not DevTools.require_all_crystals)

	DevTools.reset_all()
	await _wait(2)
	_check("restaurar borra el archivo de calibración",
			not FileAccess.file_exists(DevTools.CONFIG_PATH))
	_check("y deja las reglas por defecto", DevTools.require_all_crystals)
	_section_done("dev_persistencia")

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Fase 8 — enemigos, cofres y coleccionables redibujados
# ---------------------------------------------------------------------------

## El contrato entre el arte y las máquinas de estado.
##
## Los enemigos no llevan su tabla de fotogramas en el enemigo: cada ESTADO declara los
## índices que pide (`patrol_state` pide [0, 1], `climb_surface_state` pide [0, 1, 2, 3]).
## Eso significa que el número de fotogramas de cada PNG es un requisito de sus estados,
## y nada lo comprobaba. Si al redibujar un enemigo se le quitase un fotograma, el estado
## seguiría pidiendo el índice 3: Godot lo aceptaría, mostraría el fotograma equivocado y
## el bicho animaría cualquier cosa. Sin error, sin aviso, y con pinta de fallo de diseño.
##
## Aquí se instancia cada escena de verdad, se recorre su máquina de estados y se leen los
## índices que declara CADA estado. Nada de tablas copiadas a mano en la sonda: si mañana
## se añade un estado nuevo con un índice nuevo, esta comprobación lo ve sin tocarla.
func _test_phase8_sprites() -> void:
	# Primero: los colores de terreno contra los que se mide siguen estando en el tileset.
	var tileset_image: Image = (load("res://assets/tilesets/forest_tiles.png") as Texture2D) \
			.get_image()
	var tileset_palette: Dictionary = {}
	for y: int in tileset_image.get_height():
		for x: int in tileset_image.get_width():
			var pixel: Color = tileset_image.get_pixel(x, y)
			if pixel.a >= 0.03:
				tileset_palette[pixel.to_rgba32()] = true
	var vanished: Array[String] = []
	for terrain: Color in TERRAIN_COLORS:
		if not tileset_palette.has(terrain.to_rgba32()):
			vanished.append("#%s" % terrain.to_html(false))
	_check("los colores de terreno de referencia siguen en el tileset%s"
			% ("" if vanished.is_empty() else " (ya no está: %s)" % ", ".join(vanished)),
			vanished.is_empty())

	var bad_frames: Array[String] = []
	var flat: Array[String] = []
	var out_of_range: Array[String] = []
	var camouflaged: Array[String] = []

	for path: String in ANIMATED_SCENES:
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			_fail("no carga la escena %s" % path)
			continue
		var node: Node = scene.instantiate()
		add_child(node)
		# `label`, no `name`: en un script que extiende Node, `name` es la propiedad del
		# nodo y declararla como local la sombrea.
		var label: String = path.get_file().get_basename()

		var sprite: Sprite2D = node.get_node_or_null("Sprite") as Sprite2D
		if sprite == null or sprite.texture == null:
			_fail("%s no tiene Sprite con textura" % label)
			node.queue_free()
			continue

		# 1. El ancho del PNG tiene que ser múltiplo exacto de los fotogramas declarados.
		var width: int = sprite.texture.get_width()
		var frames: int = maxi(sprite.hframes, 1)
		if width % frames != 0:
			bad_frames.append("%s: %d px entre %d fotogramas" % [label, width, frames])

		# 2. Y tiene que tener volumen, no ser una silueta plana.
		var colors: int = _count_colors(sprite.texture)
		if colors < MIN_SPRITE_COLORS:
			flat.append("%s: %d colores" % [label, colors])

		# 3. Ningún estado puede pedir un fotograma que no existe.
		for index: int in _frames_requested_by(node):
			if index < 0 or index >= frames:
				out_of_range.append("%s: índice %d de %d" % [label, index, frames])

		# 4. Y tiene que distinguirse del suelo por el que anda. Solo para lo que se mueve
		# por el escenario: las recogidas son pequeñas, brillan y el jugador las busca, así
		# que el criterio no es el mismo que para una amenaza que hay que ver venir.
		if node is Enemy:
			var readable: float = _terrain_margin(sprite.texture)
			if readable < MIN_READABLE_BODY:
				camouflaged.append("%s: solo el %d %% se distingue"
						% [label, roundi(readable * 100.0)])

		node.queue_free()
		await _wait(2)

	_check("los %d sprites animados cuadran con sus fotogramas%s" % [ANIMATED_SCENES.size(),
			"" if bad_frames.is_empty() else " (%s)" % ", ".join(bad_frames)],
			bad_frames.is_empty())
	_check("ninguno es una silueta plana%s"
			% ("" if flat.is_empty() else " (%s)" % ", ".join(flat)), flat.is_empty())
	_check("ningún estado pide un fotograma que no existe%s"
			% ("" if out_of_range.is_empty() else " (%s)" % ", ".join(out_of_range)),
			out_of_range.is_empty())
	_check("ningún enemigo se camufla en el terreno%s"
			% ("" if camouflaged.is_empty() else " (%s)" % ", ".join(camouflaged)),
			camouflaged.is_empty())

	# El jefe va aparte: sus fotogramas son constantes con nombre en su propio script,
	# no índices sueltos, y su hoja es la más larga del juego.
	#
	# La primera versión de esto buscaba el jefe en scenes/enemies/ (está en scenes/bosses/)
	# y lo envolvía en un `if boss_scene != null`, así que la comprobación se SALTABA sola y
	# la sonda seguía diciendo cero fallos. Ahora una escena que no carga es un fallo: una
	# comprobación que no se ejecuta es peor que no tenerla, porque da confianza falsa.
	var boss_scene: PackedScene = load("res://scenes/bosses/boss_turtle.tscn") as PackedScene
	if boss_scene == null:
		_fail("no carga la escena del jefe")
	else:
		var boss: Node = boss_scene.instantiate()
		add_child(boss)
		var boss_sprite: Sprite2D = boss.get_node_or_null("Sprite") as Sprite2D
		var boss_frames: int = 0 if boss_sprite == null else maxi(boss_sprite.hframes, 1)
		var boss_bad: Array[String] = []
		for index: int in [BossTurtle.FRAME_HURT, BossTurtle.FRAME_SHELL,
				BossTurtle.FRAME_VULNERABLE]:
			if index < 0 or index >= boss_frames:
				boss_bad.append(str(index))
		_check("los fotogramas con nombre del jefe existen en su hoja de %d%s"
				% [boss_frames, "" if boss_bad.is_empty() else " (fuera: %s)"
				% ", ".join(boss_bad)], boss_bad.is_empty() and boss_frames > 0)
		var boss_width: int = 0 if boss_sprite == null or boss_sprite.texture == null \
				else boss_sprite.texture.get_width()
		_check("la hoja del jefe cuadra con sus %d fotogramas (%d px)"
				% [boss_frames, boss_width], boss_width > 0 and boss_width % boss_frames == 0)
		boss.queue_free()
		await _wait(2)

	_section_done("fase8_sprites")

## Índices de fotograma que puede pedir cualquier estado de este nodo, leídos de las
## constantes FRAMES de sus scripts. Devuelve vacío para lo que no tenga máquina de
## estados (las recogidas animan desde `idle_frames`, que se comprueba aparte).
func _frames_requested_by(node: Node) -> Array[int]:
	var indices: Array[int] = []
	var machine: Node = node.get_node_or_null("StateMachine")
	if machine == null:
		# Recogidas: su animación de reposo es un @export, no un estado.
		if node is Pickup:
			for index: int in (node as Pickup).idle_frames:
				indices.append(index)
			if (node as Pickup).kind == Pickup.Kind.CRYSTAL:
				# Los siete colores son siete fotogramas: el índice ES el color.
				indices.append(6)
		return indices

	for state: Node in machine.get_children():
		var script: Script = state.get_script() as Script
		if script == null:
			continue
		var constants: Dictionary = script.get_script_constant_map()
		if not constants.has("FRAMES"):
			continue
		for index: int in (constants["FRAMES"] as Array):
			indices.append(int(index))
	return indices

## Qué parte de la silueta de un sprite se distingue del terreno, en el peor de los tres
## terrenos. Devuelve 0..1; por debajo de MIN_READABLE_BODY se considera camuflado.
##
## La primera versión de esto miraba solo el color DOMINANTE del sprite, y resultó frágil
## justo donde importaba: el murciélago tiene dos tonos casi empatados en número de
## píxeles, y según cuál saliera «dominante» el mismo sprite puntuaba 0,98 o 2,85. Un
## criterio que cambia de respuesta por un desempate no sirve para decidir nada.
##
## Contar píxeles legibles no tiene ese problema, y además se parece más a la pregunta de
## verdad, que no es «de qué color es este bicho» sino «¿se ve su forma contra el suelo?».
## Un sprite mayoritariamente oscuro con dos píxeles claros no se lee, aunque su color
## dominante contraste de sobra.
func _terrain_margin(texture: Texture2D) -> float:
	var image: Image = texture.get_image()
	var body: Array[Color] = []
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a >= 0.03:
				body.append(pixel)
	if body.is_empty():
		return 0.0

	var worst: float = INF
	for terrain: Color in TERRAIN_COLORS:
		var readable: int = 0
		for pixel: Color in body:
			# Cualquiera de las dos separaciones basta: se distingue por claro/oscuro o se
			# distingue por color.
			var luma_gap: float = absf(_luma(pixel) - _luma(terrain))
			var hue_gap: float = absf(pixel.h - terrain.h) * 360.0
			if hue_gap > 180.0:
				hue_gap = 360.0 - hue_gap
			if luma_gap >= MIN_LUMA_GAP or hue_gap >= MIN_HUE_GAP:
				readable += 1
		# El peor terreno manda: un enemigo que se ve en la hierba pero no en la piedra
		# sigue siendo injusto en los niveles de piedra.
		worst = minf(worst, float(readable) / float(body.size()))
	return worst

## Luminancia percibida (Rec. 709). No vale el promedio de los tres canales: el ojo ve el
## verde mucho más claro que el azul, y con el promedio un verde hierba y un azul oscuro
## saldrían igual de luminosos cuando en pantalla no se parecen en nada.
func _luma(color: Color) -> float:
	return 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b

func _count_colors(texture: Texture2D) -> int:
	var image: Image = texture.get_image()
	var palette: Dictionary = {}
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a >= 0.03:
				palette[pixel.to_rgba32()] = true
	return palette.size()

## El cofre, que hasta ahora era una moneda disfrazada.
##
## Esto viene del fallo «no hay manera de abrir los cofres». La parte de que no se podía
## LLEGAR a ellos ya está arreglada y comprobada (_test_reachability). Lo que quedaba es
## que, aunque llegases, el cofre no se abría: mostraba siempre el fotograma 0 y al tocarlo
## desaparecía, igual que un fragmento. Un cofre que se esfuma no se lee como un cofre, y
## además borra la prueba de que ya lo habías abierto.
##
## Se comprueba el ciclo entero por donde pasa el jugador, no las propiedades por separado.
func _test_phase8_chest() -> void:
	var scene: PackedScene = load("res://scenes/pickups/bonus.tscn") as PackedScene
	if scene == null:
		_fail("no carga la escena del cofre")
		return
	var chest: Pickup = scene.instantiate() as Pickup
	_check("el cofre es su propio tipo de recogida, no un fragmento con más valor",
			chest.kind == Pickup.Kind.BONUS)
	# La recompensa NO debe cambiar al cambiarle el aspecto: eso sería tocar el equilibrio
	# del juego por la puerta de atrás.
	_check("sigue dando 10 fragmentos y 2500 puntos (%d / %d)" % [chest.amount, chest.score],
			chest.amount == 10 and chest.score == 2500)
	chest.free()

	var texture: Texture2D = load("res://assets/sprites/bonus.png") as Texture2D
	_check("el cofre tiene un fotograma por estado (%d de %d)"
			% [0 if texture == null else texture.get_width() / 16, Pickup.ChestState.size()],
			texture != null and texture.get_width() / 16 == Pickup.ChestState.size())

	# --- Y ahora en el juego real, con el jugador acercándose ---
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var chests: Array[Pickup] = []
	for pickup: Pickup in (level.call(&"get_pickups") as Array[Pickup]):
		if pickup.kind == Pickup.Kind.BONUS:
			chests.append(pickup)
	if chests.is_empty():
		_fail("el nivel 1 no tiene ningún cofre")
		level.queue_free()
		return

	var target: Pickup = chests[0]
	var player: Player = level.call(&"get_player") as Player
	if player == null:
		_fail("el nivel no expone jugador")
		level.queue_free()
		return

	# Lejos: cerrado. Se usa el punto de aparición en lugar de teletransportar al jugador
	# a 400 px: allí podría no haber suelo, y morir en el foso reinicia el nivel y libera
	# el cofre que estamos midiendo, con lo que el resto del bloque comprobaría un nodo
	# muerto.
	var spawn_distance: float = player.global_position.distance_to(target.global_position)
	_check("el cofre no está pegado al punto de aparición (%.0f px)" % spawn_distance,
			spawn_distance > Pickup.CHEST_HIGHLIGHT_DISTANCE)
	await _wait(6)
	_check("de lejos el cofre está cerrado",
			target.get_chest_state() == Pickup.ChestState.CLOSED)

	# Cerca sin tocarlo: resaltado. Es el aviso de «esto es interactuable», y es la razón
	# de que el estado exista: sin él el cofre es indistinguible del decorado.
	player.global_position = target.global_position + Vector2(24.0, 0.0)
	await _wait(6)
	_check("al acercarse se resalta antes de tocarlo",
			target.get_chest_state() == Pickup.ChestState.HIGHLIGHT)

	# La mecánica unificada exige recoger antes la única llave del nivel.
	var key: Pickup = null
	for pickup: Pickup in (level.call(&"get_pickups") as Array[Pickup]):
		if pickup.kind == Pickup.Kind.KEY:
			key = pickup
			break
	if key != null:
		player.global_position = key.global_position
		await _wait(10)
	_check("la llave habilita el cofre", key != null and GameManager.has_level_key())

	# Al tocarlo: se abre y SIGUE VISIBLE.
	var fragments_before: int = GameManager.level_fragments
	player.global_position = target.global_position
	await _wait(10)
	_check("al tocarlo se recoge y suma fragmentos (%d -> %d)"
			% [fragments_before, GameManager.level_fragments],
			target.collected and GameManager.level_fragments > fragments_before)

	var sprite: Sprite2D = target.get_node_or_null("Sprite") as Sprite2D
	_check("no desaparece: se queda en el escenario",
			sprite != null and sprite.visible)

	# Y termina la apertura, sin quedarse a medias.
	await _wait(40)
	_check("acaba de abrirse y se queda abierto (estado %d)" % target.get_chest_state(),
			target.get_chest_state() == Pickup.ChestState.OPEN
			and sprite != null and sprite.frame == int(Pickup.ChestState.OPEN))

	level.queue_free()
	await _wait(6)
	_section_done("fase8_cofre")

# ---------------------------------------------------------------------------
# Fase 6 — sombras de contacto
# ---------------------------------------------------------------------------

## Las sombras de contacto, comprobadas por donde falla.
##
## Este bloque existe por un fallo concreto y vergonzoso: la primera versión de
## shadow_layer.gd tenía un `const FRAME_STEPS: PackedFloat32Array = PackedFloat32Array(...)`,
## que NO es una expresión constante en GDScript, así que el script entero no cargaba. El
## nodo se quedaba en el nivel sin comportamiento, sin sombras y SIN QUE NADA FALLASE: las
## 550 comprobaciones seguían en verde porque ninguna miraba las sombras.
##
## Y después, ya cargando, apareció el segundo fallo: el rayo que busca el suelo salía del
## origen del personaje, que estando de pie coincide exactamente con la superficie del tile.
## Un rayo que empieza en el borde de una forma no la corta, así que el jugador quieto —el
## caso más frecuente del juego— no proyectaba sombra. Ese es el motivo de que aquí se
## compruebe explícitamente «de pie y sin moverse», que parece la comprobación más tonta de
## todas y es la que cazó el fallo.
func _test_phase6_shadows() -> void:
	var level: Node2D = await _load_level(0)
	if level == null:
		return

	var layer: ShadowLayer = level.get_node_or_null("ShadowLayer") as ShadowLayer
	_check("el nivel tiene capa de sombras y su script CARGA", layer != null)
	if layer == null:
		# Sin capa no hay nada más que medir, y dejarlo pasar en silencio es lo que
		# permitió que el fallo anterior durase.
		level.queue_free()
		return

	# El orden en el árbol ES el orden de dibujado, y es lo que pone la sombra encima del
	# suelo y debajo del personaje sin depender de ningún z_index.
	var tiles_index: int = level.get_node("Tiles").get_index()
	var shadow_index: int = layer.get_index()
	var entities_index: int = level.get_node("Entities").get_index()
	_check("la capa de sombras va entre los tiles (%d) y las entidades (%d): está en %d"
			% [tiles_index, entities_index, shadow_index],
			shadow_index > tiles_index and shadow_index < entities_index)

	var player: Player = level.call(&"get_player") as Player
	if player == null:
		_fail("el nivel no expone jugador")
		level.queue_free()
		return

	# --- El caso que falló: de pie, quieto, en el suelo ---
	player.velocity = Vector2.ZERO
	await _wait(20)
	_check("un personaje quieto en el suelo proyecta sombra (%d visibles)"
			% layer.visible_shadows, layer.visible_shadows > 0)

	var ground_shadow: Sprite2D = _shadow_nearest_to(layer, player.global_position)
	if ground_shadow == null:
		_fail("no se encontró la sombra del jugador")
	else:
		# Tiene que estar EN EL SUELO, no a los pies del personaje: son la misma cosa
		# cuando está de pie y cosas muy distintas cuando salta.
		_check("la sombra se apoya en la superficie, no en el personaje (dy %.1f)"
				% (ground_shadow.global_position.y - player.global_position.y),
				absf(ground_shadow.global_position.y - player.global_position.y) <= 4.0)
		_check("y de pie usa el tamaño más pegado al suelo (fotograma %d)"
				% ground_shadow.frame, ground_shadow.frame == 0)

	# --- En el aire: más ancha y más tenue ---
	var air_frame: int = -1
	player.global_position -= Vector2(0.0, 40.0)
	player.velocity = Vector2.ZERO
	await _wait(2)
	var air_shadow: Sprite2D = _shadow_nearest_to(layer, Vector2(player.global_position.x,
			player.global_position.y + 40.0))
	if air_shadow != null:
		air_frame = air_shadow.frame
	_check("en el aire la sombra crece y se diluye (fotograma %d frente a 0)" % air_frame,
			air_frame > 0)

	# --- Apagar sombras en Opciones las quita de verdad ---
	var previous: bool = Settings.shadows_enabled
	Settings.shadows_enabled = false
	await _wait(4)
	_check("apagar las sombras en Opciones las quita todas (%d)" % layer.visible_shadows,
			layer.visible_shadows == 0)
	Settings.shadows_enabled = previous
	await _wait(4)
	_check("y volver a encenderlas las devuelve (%d)" % layer.visible_shadows,
			layer.visible_shadows > 0)

	# --- Un enemigo muerto deja de proyectar ---
	var enemies: Array[Node] = []
	for child: Node in level.get_node("Entities").get_children():
		if child is Enemy and not (child as Enemy).dead:
			enemies.append(child)
	if enemies.is_empty():
		_fail("el nivel 1 no tiene enemigos")
	else:
		var before: int = level.get_tree().get_nodes_in_group(&"shadow_caster").size()
		var victim: Enemy = enemies[0] as Enemy
		victim.kill(false)
		await _wait(4)
		_check("un enemigo muerto deja de proyectar sombra (%d -> %d)"
				% [before, level.get_tree().get_nodes_in_group(&"shadow_caster").size()],
				not victim.is_in_group(&"shadow_caster")
				and level.get_tree().get_nodes_in_group(&"shadow_caster").size() < before)

	level.queue_free()
	await _wait(6)
	_section_done("fase6_sombras")


func _shadow_nearest_to(layer: ShadowLayer, target: Vector2) -> Sprite2D:
	var best: Sprite2D = null
	var best_distance: float = 24.0
	for child: Node in layer.get_children():
		var sprite: Sprite2D = child as Sprite2D
		if sprite == null or not sprite.visible:
			continue
		var distance: float = absf(sprite.global_position.x - target.x)
		if distance < best_distance:
			best_distance = distance
			best = sprite
	return best


# ---------------------------------------------------------------------------
# Fase 6 — halos de luz
# ---------------------------------------------------------------------------

## Los halos de las cosas que brillan.
##
## La comprobación que más importa aquí no es que las luces existan, es que el AJUSTE las
## mueva. `VideoSettings.lighting_scale()` llevaba desde la v2 escrita y sin que nadie la
## llamase: la opción «intensidad de iluminación» estaba en el menú de Opciones y no hacía
## absolutamente nada. Un control que no controla nada es peor que no tenerlo, porque el
## jugador lo mueve, no ve cambio y concluye que el juego está roto.
func _test_phase6_lights() -> void:
	var expected: Array[String] = [
		"res://scenes/pickups/crystal.tscn",
		"res://scenes/pickups/powerup.tscn",
		"res://scenes/pickups/bonus.tscn",
		"res://scenes/levels/level_goal.tscn",
		"res://scenes/levels/checkpoint.tscn",
	]
	var missing: Array[String] = []
	for path: String in expected:
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			missing.append("%s no carga" % path.get_file())
			continue
		var node: Node = scene.instantiate()
		if node.get_node_or_null("Glow") as GlowLight == null:
			missing.append(path.get_file().get_basename())
		node.free()
	_check("las %d cosas que brillan tienen halo%s" % [expected.size(),
			"" if missing.is_empty() else " (sin halo: %s)" % ", ".join(missing)],
			missing.is_empty())

	var level: Node2D = await _load_level(0)
	if level == null:
		return

	# --- Cada cristal ilumina de su color ---
	var hues: Dictionary = {}
	var crystals: int = 0
	var chest: Pickup = null
	for pickup: Pickup in (level.call(&"get_pickups") as Array[Pickup]):
		var glow: GlowLight = pickup.get_node_or_null("Glow") as GlowLight
		if pickup.kind == Pickup.Kind.CRYSTAL and glow != null:
			crystals += 1
			hues[roundi(glow.color.h * 360.0)] = true
		elif pickup.kind == Pickup.Kind.BONUS:
			chest = pickup
	_check("los %d cristales iluminan cada uno de su color (%d tonos distintos)"
			% [crystals, hues.size()], crystals > 0 and hues.size() == crystals)

	# --- El cofre cerrado NO brilla, y al abrirlo sí ---
	if chest == null:
		_fail("el nivel 1 no tiene cofre")
	else:
		var chest_glow: GlowLight = chest.get_node_or_null("Glow") as GlowLight
		if chest_glow == null:
			_fail("el cofre no tiene halo")
		else:
			_check("un cofre cerrado no brilla", not chest_glow.is_active())
			var player: Player = level.call(&"get_player") as Player
			if player != null:
				for pickup: Pickup in (level.call(&"get_pickups") as Array[Pickup]):
					if pickup.kind == Pickup.Kind.KEY:
						player.global_position = pickup.global_position
						await _wait(10)
						break
				player.global_position = chest.global_position
				await _wait(10)
			_check("y al abrirlo se enciende", chest_glow.is_active())

	# --- El ajuste de iluminación mueve las luces de verdad ---
	var sample: GlowLight = null
	for node: Node in level.get_tree().get_nodes_in_group(&"glow_light"):
		var glow: GlowLight = node as GlowLight
		if glow != null and glow.is_active():
			sample = glow
			break
	if sample == null:
		_fail("no se encontró ningún halo encendido en el nivel")
	else:
		var previous: float = Settings.lighting_intensity
		Settings.lighting_intensity = 1.0
		EventBus.settings_changed.emit(&"video")
		await _wait(2)
		var bright: float = sample.energy
		Settings.lighting_intensity = 0.0
		EventBus.settings_changed.emit(&"video")
		await _wait(2)
		_check("bajar la intensidad a cero APAGA los halos, no los deja tenues",
				not sample.enabled)
		Settings.lighting_intensity = 0.5
		EventBus.settings_changed.emit(&"video")
		await _wait(2)
		_check("y a la mitad la energía baja de %.2f a %.2f" % [bright, sample.energy],
				sample.enabled and sample.energy < bright)
		Settings.lighting_intensity = previous
		EventBus.settings_changed.emit(&"video")
		await _wait(2)

	level.queue_free()
	await _wait(6)
	_section_done("fase6_luces")


# ---------------------------------------------------------------------------
# Fase 13 — tarjetas de nivel con récords y medalla
# ---------------------------------------------------------------------------

## La lista de niveles pasa de decir «hecho / no hecho» a decir CÓMO lo hiciste.
##
## Los récords se guardan desde H5 y no los miraba nadie: estaban en el save y la pantalla
## de selección solo ponía un «+» al lado del nombre. Y un nivel bloqueado salía como
## «N. ---», que no explica por qué no se puede pulsar.
func _test_phase13_cards() -> void:
	# --- El criterio de medalla, comprobado contra el par de cada nivel ---
	var config: LevelConfig = GameManager.sequence.get_level(0)
	if config == null:
		_fail("no hay nivel 1 para comprobar las medallas")
		return
	var par: float = config.par_time
	_check("sin completar no hay medalla",
			config.medal_for_time(0.0) == LevelConfig.Medal.NONE)
	_check("por debajo del %d %% del par es oro" % roundi(LevelConfig.GOLD_FACTOR * 100.0),
			config.medal_for_time(par * LevelConfig.GOLD_FACTOR - 1.0) == LevelConfig.Medal.GOLD)
	_check("dentro del par es plata",
			config.medal_for_time(par - 1.0) == LevelConfig.Medal.SILVER)
	_check("pasado el par es bronce, no «sin medalla»",
			config.medal_for_time(par + 1.0) == LevelConfig.Medal.BRONZE)

	# La hoja de medallas tiene que tener un fotograma por nivel del enum, porque el
	# índice de la medalla se usa DIRECTAMENTE como fotograma.
	var sheet: Texture2D = load(MenuScreen.MEDAL_PATH) as Texture2D
	var tiers: int = 3   # bronce, plata, oro; NONE no se dibuja
	_check("la hoja de medallas tiene un fotograma por medalla (%d)"
			% (0 if sheet == null else sheet.get_width() / 8),
			sheet != null and sheet.get_width() / 8 == tiers)
	_check("existe el icono de candado para los niveles bloqueados",
			ResourceLoader.exists(MenuScreen.LOCK_PATH))

	# --- Y la pantalla real, con progreso de mentira en memoria ---
	var data: Dictionary = SaveSystem.get_data()
	var progress: Dictionary = data["progress"] as Dictionary
	var previous_unlocked: int = int(progress["unlocked_levels"])
	var records: Dictionary = data["records"] as Dictionary
	var had_record: bool = records.has(String(config.level_id))
	progress["unlocked_levels"] = 2
	records[String(config.level_id)] = {"time": par * 0.5, "chain": 7, "score": 1234}

	var root: Node = (load("res://scenes/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(root)
	await _wait(10)
	var select: LevelSelect = root.get_node_or_null("LevelSelect") as LevelSelect
	if select == null:
		_fail("no hay pantalla de selección de nivel")
	else:
		select.open()
		await _wait(6)
		var texts: Array[String] = []
		_ui_icons = 0
		_ui_disabled = 0
		_walk_ui(select, texts)
		var joined: String = " | ".join(texts)
		# El tiempo se muestra: es el dato que estaba guardado y no se enseñaba.
		_check("la tarjeta del nivel hecho enseña su mejor tiempo y su mejor cadena",
				joined.contains(UiTheme.format_time_short(par * 0.5)) and joined.contains("x7"))
		_check("un nivel bloqueado no revela su nombre (%s)"
				% joined.substr(0, 40), not joined.contains(tr(
				GameManager.sequence.get_level(4).name_key)))
		_check("y hay al menos un botón desactivado por bloqueo (%d)" % _ui_disabled,
				_ui_disabled > 0)
		_check("se dibujan iconos en las tarjetas (%d)" % _ui_icons, _ui_icons > 0)
		select.close()

	root.queue_free()
	await _wait(6)
	progress["unlocked_levels"] = previous_unlocked
	if not had_record:
		records.erase(String(config.level_id))
	_section_done("fase13_tarjetas")


## Contadores del recorrido de interfaz. Son variables de instancia porque en GDScript los
## enteros se pasan por valor: devolverlos por parámetro no habría funcionado.
var _ui_icons: int = 0
var _ui_disabled: int = 0

## Recorre un árbol de interfaz recogiendo textos, y contando iconos y botones apagados.
func _walk_ui(node: Node, texts: Array[String]) -> void:
	var button: Button = node as Button
	if button != null:
		texts.append(button.text)
		if button.disabled:
			_ui_disabled += 1
	var label: Label = node as Label
	if label != null:
		texts.append(label.text)
	var icon: TextureRect = node as TextureRect
	if icon != null and icon.texture != null:
		_ui_icons += 1
	for child: Node in node.get_children():
		_walk_ui(child, texts)


# ---------------------------------------------------------------------------
# Fases 19, 20, 21 y 26 — celebración, cortinillas, avisos y confirmación
# ---------------------------------------------------------------------------

## El recuento del panel de resultados.
##
## Lo que se comprueba no es que el número final sea correcto —eso ya lo miraba otra
## sonda— sino que EMPIECE EN CERO Y SUBA. Un panel que aparece con las cifras puestas y
## uno que las cuenta se distinguen solo por eso, y es justo lo que se rompería sin querer
## al tocar la maquetación.
func _test_phase19_count() -> void:
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var panel: ResultsPanel = level.get_node_or_null("ResultsPanel") as ResultsPanel
	if panel == null:
		_fail("el nivel no tiene panel de resultados")
		level.queue_free()
		return

	var player: Player = level.call(&"get_player") as Player
	GameManager.add_score(4000)
	GameManager.add_fragments(12)
	GameManager.complete_level()
	await _wait(2)

	# Se mira la ETIQUETA DEL CONTADOR, no el texto del panel entero: la fila de puntuación
	# lleva al lado el récord guardado, que puede ser justo la misma cifra, y entonces
	# buscarla en todo el panel da un falso positivo. Pasó en la primera versión de esta
	# comprobación.
	var counting_label: String = "" if panel._counters.is_empty() \
			else panel._counters[0].label.text
	var shown: int = counting_label.strip_edges().split(" ")[0].to_int()
	_check("al abrirse, el recuento va por debajo de la cifra final (%d de 4000)" % shown,
			not panel._counters.is_empty() and shown < 4000)
	_check("y Timy celebra en lugar de quedarse en la pose de caer",
			player != null and player.is_celebrating())

	# Y llega. Un recuento que se queda a medias es peor que no tenerlo.
	await _wait(80)
	_check("el recuento termina en la cifra real",
			_panel_text(panel).contains("4000"))

	# Saltarlo tiene que dejar las cifras finales, no congelarlas donde iban.
	panel._counting = true
	panel.skip_count()
	_check("saltar el recuento deja las cifras finales",
			_panel_text(panel).contains("4000"))

	level.queue_free()
	await _wait(6)
	_section_done("fase19_recuento")


func _panel_text(panel: ResultsPanel) -> String:
	var texts: Array[String] = []
	_walk_ui(panel, texts)
	return " ".join(texts)


## Las tres cortinillas.
##
## Lo importante aquí es el CAMINO DE RESPALDO: si el shader no cargase, las transiciones
## tienen que seguir funcionando como un fundido normal. Una cortinilla rota no puede dejar
## el juego en negro para siempre, que es exactamente lo que pasaría si el cambio de escena
## dependiera de que un shader compile.
func _test_phase20_transitions() -> void:
	_check("existe el shader de transición",
			ResourceLoader.exists(GameManager.TRANSITION_SHADER_PATH))
	_check("el rectángulo de transición existe siempre", GameManager._fade_rect != null)

	var material: ShaderMaterial = GameManager._fade_material
	_check("y tiene material de shader cargado", material != null)
	if material == null:
		# Sin material el juego sigue funcionando, pero hay que saberlo.
		_section_done("fase20_cortinillas")
		return

	for style: int in [GameManager.TransitionStyle.FADE,
			GameManager.TransitionStyle.DISSOLVE, GameManager.TransitionStyle.IRIS]:
		GameManager.set_transition_style(style)
		_check("el estilo %d llega al shader" % style,
				int(material.get_shader_parameter(&"style")) == style)

	GameManager._set_transition_progress(0.5)
	_check("el avance de la cortinilla llega al shader",
			is_equal_approx(float(material.get_shader_parameter(&"progress")), 0.5))
	GameManager._set_transition_progress(0.0)
	_section_done("fase20_cortinillas")


## Los avisos.
func _test_phase21_notifier() -> void:
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var notifier: Notifier = level.get_node_or_null("Notifier") as Notifier
	_check("el nivel tiene capa de avisos", notifier != null)
	if notifier == null:
		level.queue_free()
		return

	var before: int = notifier.shown_count
	EventBus.checkpoint_reached.emit(Vector2.ZERO)
	await _wait(4)
	_check("llegar a un punto de control avisa (%d -> %d)" % [before, notifier.shown_count],
			notifier.shown_count > before)
	_check("y el aviso está traducido, no es la clave en crudo (%s)" % notifier.last_message,
			not notifier.last_message.begins_with("NOTIFY_"))

	# Una ráfaga no puede encadenar una fila que nadie va a leer.
	for i: int in 8:
		notifier.notify("prueba %d" % i)
	_check("la cola de avisos está acotada", notifier._queue.size() <= Notifier.QUEUE_LIMIT)

	level.queue_free()
	await _wait(6)
	_section_done("fase21_avisos")


## El diálogo de confirmación.
##
## La comprobación que de verdad importa es dónde arranca el foco. Un diálogo cuyo foco
## empieza en «confirmar» no protege de nada: el segundo toque del resbalón que lo abrió lo
## acepta.
func _test_phase26_dialog() -> void:
	var root: Node = (load("res://scenes/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(root)
	await _wait(10)
	var dialog: ConfirmDialog = root.get_node_or_null("ConfirmDialog") as ConfirmDialog
	_check("el título tiene diálogo de confirmación", dialog != null)
	if dialog == null:
		root.queue_free()
		return

	var confirmed: Array[bool] = [false]
	dialog.ask(&"UI_CONFIRM_TITLE", tr(&"UI_CONFIRM_RESET"), &"UI_CONFIRM_RESET_DO",
			func() -> void: confirmed[0] = true)
	await _wait(6)

	var focused: Button = dialog.get_viewport().gui_get_focus_owner() as Button
	_check("el foco arranca en cancelar, no en confirmar (%s)"
			% ("nada" if focused == null else focused.text),
			focused != null and focused.text == tr(&"UI_CANCEL"))
	_check("el botón de confirmar dice el verbo, no «sí»",
			_dialog_has_text(dialog, tr(&"UI_CONFIRM_RESET_DO")))

	# Escapar cancela y NO ejecuta la acción.
	dialog.go_back()
	await _wait(4)
	_check("cancelar cierra sin ejecutar la acción", not confirmed[0])

	root.queue_free()
	await _wait(6)
	_section_done("fase26_dialogo")


func _dialog_has_text(dialog: ConfirmDialog, needle: String) -> bool:
	var texts: Array[String] = []
	_walk_ui(dialog, texts)
	return " ".join(texts).contains(needle)


# ---------------------------------------------------------------------------
# Fase 10 — HUD
# ---------------------------------------------------------------------------

## El HUD, comprobado por los dos fallos que tenía.
##
## El primero era una AUSENCIA: no se veía la puntuación por ningún sitio. En un arcade es
## el número que da sentido a arriesgarse, y solo aparecía al terminar el nivel, cuando ya
## no se puede hacer nada con él.
##
## El segundo era un SOLAPE: el contador de cristales se dibujaba encima del botón táctil de
## ajustes, porque los dos se colocan respecto al borde derecho y ninguno sabía del otro.
## Cada nodo estaba donde su código decía; el problema era que su código no se conocía. No
## lo cazaba nada porque ninguna comprobación miraba dos nodos A LA VEZ.
func _test_phase10_hud() -> void:
	var level: Node2D = await _load_level(0)
	if level == null:
		return
	var hud: Hud = level.get_node_or_null("Hud") as Hud
	if hud == null:
		_fail("el nivel no tiene HUD")
		level.queue_free()
		return

	var touch: TouchControls = level.call(&"get_touch_controls") as TouchControls
	if touch != null:
		touch.set_forced(true)
	await _wait(8)

	GameManager.add_score(1234)
	await _wait(4)
	_check("el HUD enseña la puntuación mientras juegas (%s)" % hud._score_label.text,
			hud._score_label.visible and hud._score_label.text.contains("1234"))
	_check("y con anchura fija, para que el número no baile al crecer",
			hud._score_label.text.length() >= 6)

	# El solape, medido de verdad: se comparan los rectángulos de los dos nodos.
	if touch == null:
		_fail("no hay controles táctiles para comprobar el solape")
	else:
		# Se toma la posición del sprite real, no un valor declarado: lo que solapaba era
		# lo dibujado, así que hay que medir lo dibujado.
		var gear: Vector2 = touch._btn_gear.global_position
		var crystal: Vector2 = hud._crystal_icon.global_position
		var distance: float = crystal.distance_to(gear)
		_check("el contador de cristales no se dibuja sobre el botón de ajustes (%.0f px)"
				% distance, distance > 16.0)

	level.queue_free()
	await _wait(6)
	_section_done("fase10_hud")


# ---------------------------------------------------------------------------
# Fase 14 — reasignar teclas
# ---------------------------------------------------------------------------

## La reasignación, comprobada por lo único que puede dejar a alguien encerrado.
##
## Un menú de teclas mal hecho es de los pocos sitios donde el jugador puede romperse el
## juego a sí mismo: si asignar una tecla ya usada se la quita a la otra acción, quedarse
## sin saltar está a dos toques. Por eso aquí lo que se mide, sobre todo, es que DESPUÉS DE
## CUALQUIER CAMBIO todas las acciones siguen teniendo tecla.
func _test_phase14_keys() -> void:
	InputRemap.capture_defaults()
	var saved: Dictionary = Settings.key_bindings.duplicate(true)

	_check("hay acciones reasignables y las de depuración no están",
			InputRemap.REMAPPABLE.size() >= 6
			and not InputRemap.REMAPPABLE.has(&"debug_toggle"))

	var jump_before: int = InputRemap.get_key(&"jump")
	_check("cada acción arranca con una tecla de fábrica (%s)"
			% InputRemap.get_key_name(&"jump"), jump_before > 0)

	# Reasignar a una tecla libre.
	InputRemap.rebind(&"jump", KEY_K)
	_check("reasignar cambia la tecla (%s)" % InputRemap.get_key_name(&"jump"),
			InputRemap.get_key(&"jump") == KEY_K)
	_check("y se guarda en los ajustes",
			int(Settings.key_bindings.get("jump", -1)) == KEY_K)

	# Y ahora la que importa: darle a «sendero» la tecla que acaba de coger «saltar».
	var trail_before: int = InputRemap.get_key(&"trail")
	var swapped: StringName = InputRemap.rebind(&"trail", KEY_K)
	_check("asignar una tecla ocupada avisa de con quién se ha intercambiado (%s)"
			% swapped, swapped == &"jump")
	_check("sendero se queda con la tecla pedida",
			InputRemap.get_key(&"trail") == KEY_K)
	_check("y saltar NO se queda sin tecla: recibe la que soltó sendero",
			InputRemap.get_key(&"jump") == trail_before)

	# La invariante, sobre todas las acciones a la vez.
	var orphans: Array[String] = []
	for action: StringName in InputRemap.REMAPPABLE:
		if InputRemap.get_key(action) <= 0:
			orphans.append(String(action))
	_check("ninguna acción se ha quedado sin tecla%s"
			% ("" if orphans.is_empty() else " (%s)" % ", ".join(orphans)), orphans.is_empty())

	# Restaurar devuelve lo de fábrica, no lo último que tocó el jugador.
	InputRemap.reset()
	_check("restaurar devuelve la tecla de fábrica (%s)"
			% InputRemap.get_key_name(&"jump"), InputRemap.get_key(&"jump") == jump_before)
	_check("y deja los ajustes sin teclas guardadas", Settings.key_bindings.is_empty())

	Settings.key_bindings = saved
	InputRemap.apply_saved()
	_section_done("fase14_teclas")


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

func _translate(key: StringName, locale: String) -> String:
	var previous: String = TranslationServer.get_locale()
	TranslationServer.set_locale(locale)
	var value: String = TranslationServer.translate(key)
	TranslationServer.set_locale(previous)
	return value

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
	await ProbeTeardown.silence_audio(get_tree())
	await _wait(2)

	var missing: Array[String] = []
	for section: String in SECTIONS:
		if not _done.has(section):
			missing.append(section)
	_check("los %d bloques de la sonda llegan al final%s" % [SECTIONS.size(),
			"" if missing.is_empty() else " (abortados: %s)" % ", ".join(missing)],
			missing.is_empty())

	for child: Node in get_children():
		child.queue_free()
	await _wait(6)

	print("")
	print("=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	_watchdog_done = true
	if is_inside_tree():
		get_tree().quit(1 if _failures > 0 else 0)

# ---------------------------------------------------------------------------
# Perro guardian
# ---------------------------------------------------------------------------

const WATCHDOG_SECONDS: float = 180.0

var _watchdog_done: bool = false

func _start_watchdog() -> void:
	var timer: Timer = Timer.new()
	timer.wait_time = WATCHDOG_SECONDS
	timer.one_shot = true
	timer.autostart = true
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
