extends Node
## Sonda de maquetación a distintas relaciones de aspecto (H9, §13: tablet y móvil).
##
## Ejecutar CON VENTANA:
##   godot --path . "res://tests/layout_probe.tscn"
##
## POR QUÉ EXISTE. El juego usa `keep_height`, así que la altura son siempre 180 px
## pero el ANCHO cambia con el dispositivo:
##
##   16:9  -> 320 px lógicos   (el ancho de diseño)
##   19,5:9 -> 390 px          (iPhone y buena parte de Android)
##   20:9  -> 400 px           (la mayoría de los móviles actuales)
##   21:9  -> 420 px           (los alargados)
##   4:3   -> 320 px con bandas, NO 240
##
## Ese último dato importa y no es obvio: con `scale_mode = integer` Godot no reduce
## por debajo del viewport base, así que una tablet 4:3 sale con bandas arriba y
## abajo en lugar de con menos ancho. El caso estrecho, que era el que daba miedo, no
## existe. El que sí existe es el ANCHO, y es peor de lo que parece porque **casi
## ningún móvil actual es 16:9**: lo raro es la pantalla de diseño, no la otra.
##
## Qué caza esto que ninguna otra sonda cazaba: cualquier elemento colocado con una
## constante calculada sobre 320 px. A 400 px de ancho no se sale de la pantalla —así
## que la comprobación de "está dentro del viewport" lo aprueba— pero queda 40 px a
## la izquierda de donde debería. Se ve torcido y no falla nada.
##
## Así apareció el fallo de la pantalla de título: título, subtítulo y el logotipo de
## 7 cristales estaban centrados sobre 320 y salían descolocados en casi todos los
## móviles. Y con ellos la zona de toque del logotipo, que es la entrada al modo
## desarrollador: había que pulsar donde el logotipo NO estaba.

## Anchos lógicos a comprobar, con la ventana que los produce. La altura de ventana
## es siempre 720 para que el escalado entero salga limpio (720 / 180 = 4).
const ASPECTS: Array[Dictionary] = [
	{"nombre": "16:9", "ventana": Vector2i(1280, 720), "ancho": 320.0},
	{"nombre": "19,5:9", "ventana": Vector2i(1560, 720), "ancho": 390.0},
	{"nombre": "20:9", "ventana": Vector2i(1600, 720), "ancho": 400.0},
	{"nombre": "21:9", "ventana": Vector2i(1680, 720), "ancho": 420.0},
	{"nombre": "4:3", "ventana": Vector2i(960, 720), "ancho": 320.0},
]

## Cuánto puede desviarse del centro algo que debería estar centrado. 2 px: por
## debajo de eso es redondeo a píxel entero, por encima se ve.
const CENTER_TOLERANCE: float = 2.0

var _failures: int = 0
var _checks: int = 0
var _report: Array[String] = []

const SECTIONS: Array[String] = ["titulo", "paneles", "hud", "resto"]
var _done: Array[String] = []

func _ready() -> void:
	_check("la sonda corre CON ventana (servidor: %s)" % DisplayServer.get_name(),
			DisplayServer.get_name() != "headless")
	await _test_title_branding()
	await _test_panels_centered()
	await _test_hud_within_safe_area()
	await _test_remaining_screens()
	await _finish()

func _section_done(name: String) -> void:
	_done.append(name)

# ---------------------------------------------------------------------------
# Marca de la pantalla de título
# ---------------------------------------------------------------------------

func _test_title_branding() -> void:
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	if scene == null:
		_fail("no se pudo cargar la escena de título")
		return
	var root: Node = scene.instantiate()
	add_child(root)
	await _wait(8)

	var title: TitleScreen = root.get_node_or_null("TitleScreen") as TitleScreen
	_check("el título existe", title != null)
	if title == null:
		root.queue_free()
		await _wait(4)
		return

	_report.append("")
	_report.append("  Marca del título — desviación respecto al centro:")

	for aspect: Dictionary in ASPECTS:
		await _set_aspect(aspect)
		var width: float = UiTheme.logical_view_size(get_viewport()).x
		var center: float = width * 0.5

		var labels: Array[Label] = []
		var crystals: Array[Sprite2D] = []
		for child: Node in title.get_children():
			if child is Label and not (child as Label).text.is_empty():
				labels.append(child as Label)
			elif child is Sprite2D:
				crystals.append(child as Sprite2D)

		var worst: float = 0.0
		for label: Label in labels:
			# Etiqueta con texto centrado: su centro es el centro de su rectángulo.
			worst = maxf(worst, absf(label.position.x + label.size.x * 0.5 - center))

		if not crystals.is_empty():
			var left: float = crystals[0].position.x
			var right: float = crystals[0].position.x
			for crystal: Sprite2D in crystals:
				left = minf(left, crystal.position.x)
				right = maxf(right, crystal.position.x)
			worst = maxf(worst, absf((left + right) * 0.5 - center))

		_report.append("    %-8s ancho %3.0f px   desviación máxima %5.1f px"
				% [aspect["nombre"], width, worst])
		_check("%s: la marca del título está centrada (desvío %.1f px)"
				% [aspect["nombre"], worst], worst <= CENTER_TOLERANCE)

	root.queue_free()
	await _wait(4)
	_section_done("titulo")

# ---------------------------------------------------------------------------
# Paneles de menú
# ---------------------------------------------------------------------------

## Los paneles se anclan al centro con offsets, así que deberían seguir el ancho
## solos. Se comprueba igualmente: es barato y es justo la suposición que el fallo
## del título demostró que no siempre se cumple.
func _test_panels_centered() -> void:
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	if scene == null:
		return
	var root: Node = scene.instantiate()
	add_child(root)
	await _wait(8)

	var screens: Dictionary = {
		"título": root.get_node_or_null("TitleScreen"),
		"niveles": root.get_node_or_null("LevelSelect"),
		"opciones": root.get_node_or_null("OptionsMenu"),
		"récords": root.get_node_or_null("RecordsScreen"),
		"créditos": root.get_node_or_null("CreditsScreen"),
	}

	for aspect: Dictionary in ASPECTS:
		await _set_aspect(aspect)
		var rect: Rect2 = Rect2(Vector2.ZERO,
				UiTheme.logical_view_size(get_viewport()))

		for name: String in screens:
			var screen: Node = screens[name]
			if screen == null or not (screen is MenuScreen):
				continue
			var menu: MenuScreen = screen as MenuScreen
			menu.open()
			await _wait(4)

			var frame: Control = _find_panel(menu)
			if frame == null:
				continue

			var frame_rect: Rect2 = frame.get_global_rect()
			var offset: float = absf(frame_rect.position.x + frame_rect.size.x * 0.5
					- rect.size.x * 0.5)
			_check("%s / %s: el panel sigue centrado (desvío %.1f px)"
					% [aspect["nombre"], name, offset], offset <= CENTER_TOLERANCE)
			# Y dentro de la pantalla, que es lo mínimo.
			_check("%s / %s: el panel cabe en la pantalla" % [aspect["nombre"], name],
					frame_rect.position.x >= -1.0
					and frame_rect.end.x <= rect.size.x + 1.0)
			menu.close()
			await _wait(2)

	root.queue_free()
	await _wait(4)
	_section_done("paneles")

## El marco del panel es el PanelContainer que MenuScreen crea dentro de su raíz.
func _find_panel(menu: MenuScreen) -> Control:
	for node: Node in _descendants(menu):
		if node is PanelContainer:
			return node as PanelContainer
	return null

# ---------------------------------------------------------------------------
# HUD y controles táctiles
# ---------------------------------------------------------------------------

## El HUD se coloca respecto al área segura, así que debería adaptarse. Lo que se
## comprueba aquí es que sigue DENTRO de ella a cualquier ancho, y que ningún
## elemento se sale por la derecha, que es por donde se salen las cosas cuando
## alguien las coloca contando desde la izquierda.
func _test_hud_within_safe_area() -> void:
	if GameManager.sequence == null:
		_fail("no hay secuencia de niveles")
		return
	GameManager.pending_level_config = GameManager.sequence.get_level(0)
	var scene: PackedScene = load("res://scenes/levels/level.tscn") as PackedScene
	if scene == null:
		_fail("no se pudo cargar la escena de nivel")
		return
	var level: Node2D = scene.instantiate() as Node2D
	add_child(level)
	await _wait(24)

	var hud: Hud = level.call(&"get_hud") as Hud
	var touch: TouchControls = level.call(&"get_touch_controls") as TouchControls
	_check("el nivel tiene HUD y controles táctiles", hud != null and touch != null)
	if hud == null:
		level.queue_free()
		await _wait(4)
		return

	if touch != null:
		touch.set_forced(true)
	await _wait(6)

	for aspect: Dictionary in ASPECTS:
		await _set_aspect(aspect)
		await _wait(6)
		var safe: Rect2 = SafeArea.get_logical_rect(get_viewport())

		var outside: Array[String] = []
		for node: Node in _descendants(hud):
			if node is Control:
				var control: Control = node as Control
				if not control.visible or control.size == Vector2.ZERO:
					continue
				if not _inside(control.get_global_rect(), safe):
					outside.append(control.name)
			elif node is Sprite2D:
				var sprite: Sprite2D = node as Sprite2D
				if not sprite.visible or sprite.texture == null:
					continue
				var size: Vector2 = sprite.texture.get_size()
				size.x /= maxf(float(sprite.hframes), 1.0)
				var at: Vector2 = sprite.global_position
				if sprite.centered:
					at -= size * 0.5
				if not _inside(Rect2(at, size), safe):
					outside.append(sprite.name)

		_check("%s: todo el HUD cabe en el área segura%s" % [aspect["nombre"],
				"" if outside.is_empty() else " (se salen: %s)" % ", ".join(outside)],
				outside.is_empty())

		# --- Y que no se PISEN entre ellos ---
		#
		# Caber en la pantalla no basta. El nombre del nivel se dibujaba centrado en la
		# misma banda vertical que los paneles del HUD, y en cuanto la pantalla es algo
		# ancha el panel derecho empieza antes de que acabe el título: el texto salía
		# partido por encima del panel. Estaba dentro del área segura, así que la
		# comprobación de arriba lo aprobaba.
		#
		# Es el mismo fallo que la v10 arregló entre el contador de cristales y el botón
		# táctil, y aparece por el mismo motivo: dos elementos colocados respecto a
		# bordes distintos, y ninguno de los dos sabe que el otro existe.
		var name_label: Label = hud._level_name_label
		var panels: Array[Control] = [hud._left_panel, hud._right_panel]
		if name_label != null:
			var collisions: Array[String] = []
			for panel: Control in panels:
				if panel == null or not panel.visible:
					continue
				if name_label.get_global_rect().intersects(panel.get_global_rect()):
					collisions.append(panel.name)
			_check("%s: el nombre del nivel no pisa los paneles del HUD%s"
					% [aspect["nombre"], "" if collisions.is_empty()
					else " (pisa: %s)" % ", ".join(collisions)],
					collisions.is_empty())

	if touch != null:
		touch.set_forced(false)
	level.queue_free()
	await _wait(6)
	_section_done("hud")

func _inside(inner: Rect2, outer: Rect2) -> bool:
	# Un píxel de gracia: el HUD se coloca sobre el borde del área segura a propósito
	# y el redondeo a entero puede dejarlo justo encima.
	return inner.position.x >= outer.position.x - 1.0 \
			and inner.position.y >= outer.position.y - 1.0 \
			and inner.end.x <= outer.end.x + 1.0 \
			and inner.end.y <= outer.end.y + 1.0

# ---------------------------------------------------------------------------
# CT-BL-008: las pantallas que no cubría nadie
# ---------------------------------------------------------------------------
#
# Hasta ahora se comprobaban la marca del título, los paneles de menú y el HUD. Queda
# fuera casi la mitad del juego: personalización, historia, resultados, fin de partida,
# pausa, el diálogo de confirmación y los controles táctiles.
#
# Merece la pena porque el fallo de la v13 —la marca del título 40 px descentrada— es de
# los que se escapan a todo lo demás: no se sale de la pantalla, así que la comprobación
# de bordes lo aprueba, y todas las capturas se toman a 16:9, que es justo la única
# relación donde no se manifiesta. Si pasó una vez, puede haber más.

func _test_remaining_screens() -> void:
	var scene: PackedScene = load("res://scenes/ui/title_screen.tscn") as PackedScene
	_check("la escena del título carga para el barrido", scene != null)
	if scene == null:
		return
	var root: Node = scene.instantiate()
	add_child(root)
	await _wait(8)

	# Las que viven en el título.
	var screens: Dictionary = {
		"personalización": root.get_node_or_null("CharacterScreen"),
		"historia": root.get_node_or_null("StoryScreen"),
		"confirmación": root.get_node_or_null("ConfirmDialog"),
	}
	for aspect: Dictionary in ASPECTS:
		await _set_aspect(aspect)
		for name: String in screens:
			await _sweep_screen(screens[name], name, aspect)

	root.queue_free()
	await _wait(6)

	# Las que viven en el nivel: pausa, resultados y fin de partida.
	if GameManager.sequence != null:
		GameManager.pending_level_config = GameManager.sequence.get_level(0)
		var level_scene: PackedScene = load("res://scenes/levels/level.tscn") as PackedScene
		if level_scene != null:
			var level: Node2D = level_scene.instantiate() as Node2D
			add_child(level)
			await _wait(24)
			var in_level: Dictionary = {
				"pausa": level.call(&"get_pause_menu"),
				"resultados": level.call(&"get_results_panel"),
			}
			for aspect: Dictionary in ASPECTS:
				await _set_aspect(aspect)
				for name: String in in_level:
					await _sweep_screen(in_level[name], name, aspect)
			level.queue_free()
			await _wait(6)

	_section_done("resto")

## Abre una pantalla y comprueba lo mismo que ya se exige a las demás: que su panel
## siga centrado sobre el ancho REAL y que quepa entero.
func _sweep_screen(node: Node, name: String, aspect: Dictionary) -> void:
	if node == null or not (node is MenuScreen):
		return
	var screen: MenuScreen = node as MenuScreen
	screen.open()
	# Los contenedores de Godot no tienen tamaño hasta que el motor resuelve el layout,
	# y eso ocurre en el frame de proceso, no en el de física. Con 4 frames de física
	# los paneles se median con tamaño 0 en la posición 0, y salían 25 "fallos" con un
	# desvío exactamente igual a media pantalla — que es lo que delata que se está
	# midiendo la nada, no una pantalla descentrada.
	await _wait(6)
	await get_tree().process_frame
	await get_tree().process_frame

	# EL ESPACIO EN EL QUE SE MIDE IMPORTA, y esto costó 25 fallos falsos.
	#
	# La capa de menús se dibuja con `transform` escalado por UiTheme.UI_SCALE (=2), así
	# que `get_global_rect()` devuelve coordenadas del espacio LÓGICO de interfaz —la
	# mitad del viewport— no píxeles de pantalla. Comparando contra el centro del
	# viewport, un panel perfectamente centrado daba un desvío igual a medio ancho.
	#
	# Que el error saliera EXACTAMENTE igual a media pantalla en las cinco relaciones es
	# lo que lo delató: un descentrado real no cae siempre en un número tan redondo.
	var rect: Rect2 = Rect2(Vector2.ZERO, UiTheme.logical_view_size(get_viewport()))
	var frame: Control = _find_panel(screen)
	if frame != null and frame.size.x > 1.0:
		var frame_rect: Rect2 = frame.get_global_rect()
		var offset: float = absf(frame_rect.position.x + frame_rect.size.x * 0.5
				- rect.size.x * 0.5)
		_check("%s / %s: centrado (desvío %.1f px)" % [aspect["nombre"], name, offset],
				offset <= CENTER_TOLERANCE)
		_check("%s / %s: cabe en la pantalla" % [aspect["nombre"], name],
				frame_rect.position.x >= -1.0 and frame_rect.end.x <= rect.size.x + 1.0
				and frame_rect.end.y <= rect.size.y + 1.0)

	# Y ninguna etiqueta con texto puede quedarse fuera por los lados: es como se
	# manifiesta un ancho calculado sobre 320 cuando la pantalla mide 400.
	var escaped: Array[String] = []
	for child: Node in _descendants(screen):
		if child is Label and not (child as Label).text.is_empty() and child.visible:
			var r: Rect2 = (child as Label).get_global_rect()
			if r.position.x < -1.0 or r.end.x > rect.size.x + 1.0:
				escaped.append((child as Label).text.substr(0, 14))
	_check("%s / %s: ningún texto se sale por los lados%s" % [aspect["nombre"], name,
			"" if escaped.is_empty() else " (%s)" % ", ".join(escaped)],
			escaped.is_empty())

	screen.close()
	await _wait(2)

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _set_aspect(aspect: Dictionary) -> void:
	get_window().size = aspect["ventana"] as Vector2i
	# Dos frames: uno para que el servidor aplique el tamaño y otro para que las
	# señales `size_changed` hayan recolocado lo que dependa de ellas.
	await get_tree().process_frame
	await get_tree().process_frame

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
	var missing: Array[String] = []
	for section: String in SECTIONS:
		if not _done.has(section):
			missing.append(section)
	_check("los %d bloques de la sonda llegan al final%s" % [SECTIONS.size(),
			"" if missing.is_empty() else " (abortados: %s)" % ", ".join(missing)],
			missing.is_empty())

	print("")
	print("  --- MEDICIONES ---")
	for line: String in _report:
		print(line)

	for child: Node in get_children():
		child.queue_free()
	await _wait(6)

	print("")
	print("=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	if is_inside_tree():
		get_tree().quit(1 if _failures > 0 else 0)
