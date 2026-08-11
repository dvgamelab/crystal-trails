extends Node
## MEDICIÓN EXPLORATORIA — Fase 4 del Mundo 3 (Tierras Volcánicas).
##
## Responde a una sola pregunta técnica antes de construir nada:
##
##   la lava tiene que MOVERSE, pero el nivel se dibuja con dos Sprite2D de textura
##   fija. ¿Se puede animar sin añadir un tercer plano, sin un shader y sin salirse
##   del presupuesto de 220 draw calls?
##
## LA HIPÓTESIS. `Level._configure_authored_art()` oculta `BackDecorTiles`,
## `DecorTiles` y `FrontDecorTiles` cuando activa la ilustración horneada. Son tres
## TileMapLayer que YA existen en la escena y YA cuentan en el presupuesto de nodos,
## pero no dibujan nada. Un TileSet de Godot admite tiles animados de forma nativa,
## así que la lava puede vivir en una de esas capas: cero nodos nuevos, cero
## shaders, y como `BackDecorTiles` va a z=-10 asoma exactamente por los huecos donde
## la ilustración del terreno es transparente.
##
## Se mide el coste de esa capa llena de tiles animados frente a la misma capa
## oculta. La textura se fabrica aquí mismo: para medir coste da igual el dibujo.
##
## Ejecutar:
##   godot --headless --path . "res://tests/world3_lava_probe.tscn"
##   (con ventana para contadores de GPU reales:)
##   godot --path . --rendering-driver opengl3 "res://tests/world3_lava_probe.tscn"

const TILE: int = 32
const FRAMES: int = 8
const FRAME_SECONDS: float = 0.12
## Un mapa de hielo típico mide 64x15 celdas. Se llena entero para medir el peor
## caso, aunque en pantalla solo se vean 20x11.
const MAP_WIDTH: int = 64
const MAP_HEIGHT: int = 15
const SAMPLE_FRAMES: int = 150

var _checks: int = 0
var _failures: int = 0
var _report: PackedStringArray = PackedStringArray()


func _ready() -> void:
	var texture: ImageTexture = _build_lava_texture()
	_check(texture != null and texture.get_width() == TILE * FRAMES,
			"la tira de lava mide %d x %d" % [TILE * FRAMES, TILE])

	var tile_set: TileSet = _build_animated_tileset(texture)
	_check(tile_set != null, "el TileSet con tile animado se construye")
	if tile_set == null:
		_finish()
		return

	var source: TileSetAtlasSource = tile_set.get_source(0) as TileSetAtlasSource
	var frames: int = source.get_tile_animation_frames_count(Vector2i.ZERO)
	_check(frames == FRAMES,
			"el tile declara %d fotogramas de animación" % frames)
	var total: float = source.get_tile_animation_total_duration(Vector2i.ZERO)
	_check(is_equal_approx(total, FRAME_SECONDS * FRAMES),
			"el ciclo dura %.2f s" % total)

	var layer := TileMapLayer.new()
	layer.tile_set = tile_set
	layer.z_index = -10
	add_child(layer)
	for y: int in MAP_HEIGHT:
		for x: int in MAP_WIDTH:
			layer.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	_check(layer.get_used_cells().size() == MAP_WIDTH * MAP_HEIGHT,
			"la capa se llena con %d celdas" % (MAP_WIDTH * MAP_HEIGHT))

	# Línea base: la capa existe pero está oculta, que es como está hoy.
	layer.visible = false
	var off: Dictionary = await _sample()
	# Con la lava encendida.
	layer.visible = true
	var on: Dictionary = await _sample()

	_report.append("capa oculta:    %5.1f FPS   %3d draw calls   %4d objetos" % [
		off["fps"], off["draws"], off["objects"]])
	_report.append("lava animada:   %5.1f FPS   %3d draw calls   %4d objetos" % [
		on["fps"], on["draws"], on["objects"]])
	_report.append("coste:          %+5.1f FPS   %+3d draw calls   %+4d objetos" % [
		on["fps"] - off["fps"], on["draws"] - off["draws"],
		on["objects"] - off["objects"]])

	var extra_draws: int = int(on["draws"]) - int(off["draws"])
	_check(extra_draws <= 8,
			"la lava animada cuesta %d draw calls (presupuesto de holgura: 8)"
					% extra_draws)

	print("")
	for line: String in _report:
		print("  " + line)
	print("")

	layer.queue_free()
	await get_tree().process_frame
	_finish()


## Textura de la tira. El dibujo definitivo saldrá del atlas del bioma; aquí solo
## hace falta que existan 8 fotogramas distintos para que el renderer los recorra.
func _build_lava_texture() -> ImageTexture:
	var image: Image = Image.create(TILE * FRAMES, TILE, false, Image.FORMAT_RGBA8)
	var ramp: Array[Color] = [
		Color8(96, 20, 10), Color8(168, 48, 12), Color8(232, 108, 20),
		Color8(252, 178, 62), Color8(255, 236, 176),
	]
	for frame: int in FRAMES:
		for y: int in TILE:
			for x: int in TILE:
				var wave: float = sin((x + frame * 4) * 0.31) \
						+ 0.6 * cos((y - frame * 2) * 0.24)
				var index: int = clampi(int((wave + 1.6) * 1.5), 0, ramp.size() - 1)
				image.set_pixel(frame * TILE + x, y, ramp[index])
	return ImageTexture.create_from_image(image)


func _build_animated_tileset(texture: Texture2D) -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(TILE, TILE)
	source.create_tile(Vector2i.ZERO)
	# Los fotogramas de un tile animado son consecutivos HACIA LA DERECHA en el
	# atlas, empezando en la propia celda. Por eso la tira es horizontal.
	source.set_tile_animation_frames_count(Vector2i.ZERO, FRAMES)
	for frame: int in FRAMES:
		source.set_tile_animation_frame_duration(Vector2i.ZERO, frame, FRAME_SECONDS)
	tile_set.add_source(source, 0)
	return tile_set


func _sample() -> Dictionary:
	# Unos frames de asentamiento antes de contar.
	for _warm: int in 20:
		await get_tree().process_frame
	var frames: int = 0
	var seconds: float = 0.0
	var draws: int = 0
	var objects: int = 0
	while frames < SAMPLE_FRAMES:
		await get_tree().process_frame
		frames += 1
		seconds += get_process_delta_time()
		draws = maxi(draws, int(Performance.get_monitor(
				Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		objects = maxi(objects, int(Performance.get_monitor(
				Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
	return {
		"fps": float(frames) / maxf(seconds, 0.0001),
		"draws": draws,
		"objects": objects,
	}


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
