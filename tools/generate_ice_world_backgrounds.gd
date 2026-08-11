extends SceneTree
## Genera fondos helados nativos de 640×360 y capas alpha separadas.
## Todas las formas se dibujan en píxeles enteros y con una paleta cerrada.

const ROOT: String = "res://assets/environments/ice_world/"
const WIDTH: int = 640
## KEEP_HEIGHT puede exponer hasta 840 px internos en 21:9. El cielo usa ese ancho
## para recortarse 1:1 en 16:9/20:9/21:9, sin escalar píxeles de forma fraccional.
const SKY_WIDTH: int = 840

const SKY_TOP := Color("09152f")
const SKY_MID := Color("10264a")
const SKY_LOW := Color("173c67")
const STAR_DIM := Color("6fa9c9")
const STAR_BRIGHT := Color("d7fbf5")
const MOON := Color("d7fbf5")
const MOON_SHADE := Color("8fc7d8")
const AURORA_CYAN := Color(0.28, 0.78, 0.78, 0.24)
const AURORA_VIOLET := Color(0.48, 0.38, 0.72, 0.18)
const FAR_DARK := Color("132d55")
const FAR_MID := Color("1b4775")
const FAR_SNOW := Color("6e9fba")
const MID_DARK := Color("102444")
const MID_MID := Color("1b3b64")
const MID_LIGHT := Color("376b8c")
const NEAR_DARK := Color("0c203e")
const NEAR_MID := Color("17466c")
const NEAR_ICE := Color("2d7898")


func _init() -> void:
	var failures: int = 0
	failures += int(not _make_sky())
	failures += int(not _make_aurora())
	failures += int(not _make_far_mountains())
	failures += int(not _make_mid_ruins())
	failures += int(not _make_near_spires())
	failures += int(not _make_particles())
	quit(1 if failures > 0 else 0)


func _make_sky() -> bool:
	var image := Image.create(SKY_WIDTH, 360, false, Image.FORMAT_RGBA8)
	for y: int in image.get_height():
		var color: Color
		if y < 96:
			color = SKY_TOP
		elif y < 220:
			color = SKY_MID
		else:
			color = SKY_LOW
		# Bandas de un píxel muy espaciadas: degradado pixelado, no blur.
		if y % 24 in [0, 1]:
			color = color.lerp(SKY_MID, 0.16)
		image.fill_rect(Rect2i(0, y, SKY_WIDTH, 1), color)

	# Campo estelar determinista y concentrado en el tercio superior.
	for i: int in 118:
		var x: int = posmod(i * 127 + i * i * 13 + 29, SKY_WIDTH)
		var y: int = 12 + posmod(i * 53 + i * i * 7, 150)
		var bright: bool = i % 11 == 0
		_pixel(image, x, y, STAR_BRIGHT if bright else STAR_DIM)
		if bright:
			_pixel(image, x - 1, y, STAR_DIM)
			_pixel(image, x + 1, y, STAR_DIM)
			_pixel(image, x, y - 1, STAR_DIM)
			_pixel(image, x, y + 1, STAR_DIM)

	# Luna pequeña y contenida; no domina la interfaz.
	var center := Vector2i(SKY_WIDTH / 2, 58)
	for y: int in range(-15, 16):
		for x: int in range(-15, 16):
			var distance: int = x * x + y * y
			if distance <= 15 * 15:
				var color: Color = MOON if x + y < 8 else MOON_SHADE
				_pixel(image, center.x + x, center.y + y, color)
	for crater: Vector2i in [Vector2i(-5, -3), Vector2i(4, 2), Vector2i(-1, 7)]:
		image.fill_rect(Rect2i(center + crater, Vector2i(3, 2)), MOON_SHADE)
	return _save(image, ROOT + "backgrounds/ice_sky.png")


func _make_aurora() -> bool:
	var image := Image.create(WIDTH, 104, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for x: int in WIDTH:
		var center: int = 35 + roundi(sin(TAU * float(x) / 320.0) * 10.0) \
				+ roundi(sin(TAU * float(x) / 128.0) * 4.0)
		for offset: int in range(-12, 13):
			if posmod(x + offset, 4) != 0:
				continue
			var fade: float = 1.0 - absf(float(offset)) / 13.0
			# 160 y 4 dividen 640: color y tramado cierran exactamente al repetir.
			var color: Color = AURORA_CYAN if x % 160 < 104 else AURORA_VIOLET
			color.a *= 0.35 + fade * 0.65
			_pixel(image, x, center + offset, color)
	_close_horizontal_loop(image)
	return _save(image, ROOT + "backgrounds/ice_aurora.png")


func _make_far_mountains() -> bool:
	var image := Image.create(WIDTH, 150, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for x: int in WIDTH:
		var ridge: int = 48 + roundi(sin(TAU * float(x) / 320.0) * 18.0) \
				+ roundi(absf(sin(TAU * float(x + 37) / 128.0)) * 26.0)
		ridge = clampi(116 - ridge, 24, 108)
		for y: int in range(ridge, image.get_height()):
			var depth: int = y - ridge
			var color: Color = FAR_SNOW if depth < 4 else FAR_MID
			if depth >= 4 and posmod(x * 17 + y * 31, 47) == 0:
				color = FAR_DARK
			_pixel(image, x, y, color)
	_close_horizontal_loop(image)
	return _save(image, ROOT + "backgrounds/ice_mountains_far.png")


func _make_mid_ruins() -> bool:
	var image := Image.create(WIDTH, 132, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	# Meseta glaciar discontinua y oscura.
	for x: int in WIDTH:
		var top: int = 91 + roundi(sin(TAU * float(x) / 160.0) * 5.0)
		for y: int in range(top, image.get_height()):
			var color: Color = MID_DARK
			if posmod(x * 19 + y * 23, 53) == 0:
				color = MID_MID
			_pixel(image, x, y, color)

	# Fragmentos de observatorio/columnas. Son siluetas de fondo, nunca superficies.
	for base_x: int in [62, 184, 326, 478, 574]:
		var height: int = 26 + posmod(base_x * 7, 30)
		var width: int = 9 + posmod(base_x, 7)
		image.fill_rect(Rect2i(base_x, 91 - height, width, height), MID_MID)
		image.fill_rect(Rect2i(base_x - 3, 91 - height, width + 6, 3), MID_LIGHT)
		for y: int in range(91 - height + 6, 88, 9):
			image.fill_rect(Rect2i(base_x + width / 2, y, 2, 3), MID_DARK)
	# Arco circular sugerido con bloques, sin hueco navegable.
	for step: int in 13:
		var angle: float = PI + PI * float(step) / 12.0
		var px: int = 398 + roundi(cos(angle) * 24.0)
		var py: int = 90 + roundi(sin(angle) * 24.0)
		image.fill_rect(Rect2i(px - 3, py - 3, 7, 7), MID_LIGHT)
	_close_horizontal_loop(image)
	return _save(image, ROOT + "backgrounds/ice_ruins_mid.png")


func _make_near_spires() -> bool:
	var image := Image.create(WIDTH, 112, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for x: int in WIDTH:
		# Periodos divisores de 640: la silueta conserva la pendiente cuando el
		# Parallax2D vuelve de la última columna a la primera.
		var wave: int = posmod(x + 11, 64)
		var height: int = 10 + (32 - absi(wave - 32)) / 2
		var local_peak: int = posmod(x, 128)
		if local_peak in range(8, 20):
			height += 24 - absi(local_peak - 14) * 3
		height = maxi(height, 6)
		for y: int in range(image.get_height() - height, image.get_height()):
			var edge: bool = y == image.get_height() - height
			var color: Color = NEAR_ICE if edge else NEAR_DARK
			if not edge and posmod(x * 29 + y * 11, 43) == 0:
				color = NEAR_MID
			_pixel(image, x, y, color)
	_close_horizontal_loop(image)
	return _save(image, ROOT + "backgrounds/ice_spires_near.png")


func _make_particles() -> bool:
	var image := Image.create(32, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	# Lejana, copo, racha horizontal y destello cristalino.
	_pixel(image, 4, 4, Color("a8dbe8"))
	for point: Vector2i in [Vector2i(11, 3), Vector2i(12, 3), Vector2i(11, 4)]:
		_pixel(image, point.x, point.y, Color("d7fbf5"))
	for x: int in range(17, 23):
		_pixel(image, x, 4, Color("a8dbe8"))
	_pixel(image, 18, 3, Color("d7fbf5"))
	for offset: int in range(-2, 3):
		_pixel(image, 28 + offset, 4, Color("7de6e8"))
		_pixel(image, 28, 4 + offset, Color("7de6e8"))
	_pixel(image, 28, 4, Color("f4ffff"))
	return _save(image, ROOT + "particles/ice_particles.png")


func _pixel(image: Image, x: int, y: int, color: Color) -> void:
	if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
		image.set_pixel(x, y, color)


func _close_horizontal_loop(image: Image) -> void:
	# La columna posterior a x=639 vuelve a x=0. Igualar ambos extremos elimina
	# cualquier discontinuidad de máscara o tramado al desplazarse el parallax.
	for y: int in image.get_height():
		image.set_pixel(image.get_width() - 1, y, image.get_pixel(0, y))


func _save(image: Image, path: String) -> bool:
	var absolute: String = ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
	var error: Error = image.save_png(absolute)
	if error != OK:
		push_error("No se pudo guardar %s (error %d)" % [path, error])
		return false
	print("generado %s (%dx%d)" % [path, image.get_width(), image.get_height()])
	return true
