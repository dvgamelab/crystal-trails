extends SceneTree
## Deriva todos los tamaños de icono desde las fuentes de branding elegidas.
##
## Uso:
##   godot --headless --path . --script res://tools/build_app_icons.gd

const FULL_SOURCE: String = "res://assets/branding/proposals/icon_timy_arc.png"
const CHROMA_SOURCE: String = "res://assets/branding/icon_timy_foreground_chroma.png"
const FOREGROUND_SOURCE: String = "res://assets/branding/icon_timy_foreground.png"
const NAVY: Color = Color("060b35")

func _initialize() -> void:
	var failures: PackedStringArray = PackedStringArray()

	var full: Image = _load_image(FULL_SOURCE)
	if full == null:
		failures.append("no carga %s" % FULL_SOURCE)
	else:
		_save_resized(full, 512, "res://assets/icon.png", failures)
		_save_resized(full, 192, "res://assets/android/icon_192.png", failures)

	var chroma: Image = _load_image(CHROMA_SOURCE)
	var foreground: Image
	if chroma == null:
		failures.append("no carga %s" % CHROMA_SOURCE)
	else:
		foreground = _remove_magenta(chroma)
		if foreground.save_png(ProjectSettings.globalize_path(FOREGROUND_SOURCE)) != OK:
			failures.append("no guarda %s" % FOREGROUND_SOURCE)

	if foreground != null:
		var fitted: Image = foreground.duplicate()
		fitted.resize(300, 300, Image.INTERPOLATE_NEAREST)
		var layer: Image = Image.create_empty(432, 432, false, Image.FORMAT_RGBA8)
		layer.fill(Color.TRANSPARENT)
		layer.blit_rect(fitted, Rect2i(0, 0, 300, 300), Vector2i(66, 66))
		if layer.save_png(ProjectSettings.globalize_path(
				"res://assets/android/icon_adaptive_fg_432.png")) != OK:
			failures.append("no guarda el foreground adaptativo")

		var mono: Image = layer.duplicate()
		for y: int in mono.get_height():
			for x: int in mono.get_width():
				var pixel: Color = mono.get_pixel(x, y)
				mono.set_pixel(x, y, Color(1.0, 1.0, 1.0, pixel.a))
		if mono.save_png(ProjectSettings.globalize_path(
				"res://assets/android/icon_adaptive_mono_432.png")) != OK:
			failures.append("no guarda el icono monocromo")

	var background: Image = Image.create_empty(432, 432, false, Image.FORMAT_RGBA8)
	background.fill(NAVY)
	if background.save_png(ProjectSettings.globalize_path(
			"res://assets/android/icon_adaptive_bg_432.png")) != OK:
		failures.append("no guarda el fondo adaptativo")

	if failures.is_empty():
		print("Iconos generados: tienda 512, launcher 192, adaptativo y monocromo 432.")
		quit(0)
	else:
		for message: String in failures:
			push_error(message)
		quit(1)

func _load_image(path: String) -> Image:
	var image: Image = Image.new()
	var error: Error = image.load(ProjectSettings.globalize_path(path))
	return image if error == OK else null

func _save_resized(source: Image, side: int, path: String,
		failures: PackedStringArray) -> void:
	var image: Image = source.duplicate()
	image.resize(side, side, Image.INTERPOLATE_NEAREST)
	if image.save_png(ProjectSettings.globalize_path(path)) != OK:
		failures.append("no guarda %s" % path)

## El generador no respetó un magenta matemáticamente plano, pero sí mantuvo
## separado el sujeto. Esta clave por dominancia elimina las variaciones del
## fondo y conserva azules, violetas, piel y cabello.
func _remove_magenta(source: Image) -> Image:
	var result: Image = source.duplicate()
	result.convert(Image.FORMAT_RGBA8)
	for y: int in result.get_height():
		for x: int in result.get_width():
			var pixel: Color = result.get_pixel(x, y)
			var key_strength: float = minf(pixel.r, pixel.b) - pixel.g
			if pixel.r > 0.58 and pixel.b > 0.58 and key_strength > 0.34:
				result.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	return result
