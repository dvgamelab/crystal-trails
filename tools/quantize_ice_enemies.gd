extends SceneTree
## Reduce los sprites del Mundo 2 a una paleta compartida sin alterar tamaño,
## fotogramas, alfa ni anclajes. Los PNG de origen se conservan como fuente.

const JOBS: Array[Array] = [
	["res://assets/enemies/world2/frost_hopper.png",
			"res://assets/enemies/ice_world/frost_hopper.png"],
	["res://assets/enemies/world2/ice_wisp.png",
			"res://assets/enemies/ice_world/ice_wisp.png"],
	["res://assets/enemies/world2/yeti.png",
			"res://assets/enemies/ice_world/yeti.png"],
]

const PALETTE: Array[Color] = [
	Color("09152f"), Color("10264a"), Color("173c67"), Color("1e5684"),
	Color("2878a2"), Color("369dc0"), Color("58c7d9"), Color("7de6e8"),
	Color("a9f3ef"), Color("d7fbf5"), Color("f4ffff"),
	Color("414c78"), Color("6264a6"), Color("8175c8"), Color("ab8be0"),
	Color("362c40"), Color("68506a"), Color("9b7080"),
	Color("b88655"), Color("e1b978"), Color("ffe2a3"),
]


func _init() -> void:
	var failures: int = 0
	for job: Array in JOBS:
		if not _quantize(String(job[0]), String(job[1])):
			failures += 1
	quit(1 if failures > 0 else 0)


func _quantize(source_path: String, output_path: String) -> bool:
	var image := Image.load_from_file(ProjectSettings.globalize_path(source_path))
	if image == null or image.is_empty():
		push_error("No se pudo abrir %s" % source_path)
		return false
	image.convert(Image.FORMAT_RGBA8)
	for y: int in image.get_height():
		for x: int in image.get_width():
			var source: Color = image.get_pixel(x, y)
			if source.a <= 0.02:
				image.set_pixel(x, y, Color.TRANSPARENT)
				continue
			var nearest: Color = PALETTE[0]
			var nearest_distance: float = INF
			for candidate: Color in PALETTE:
				var dr: float = source.r - candidate.r
				var dg: float = source.g - candidate.g
				var db: float = source.b - candidate.b
				# El verde pesa un poco más porque el ojo percibe mejor sus escalones.
				var distance: float = dr * dr * 0.30 + dg * dg * 0.48 + db * db * 0.22
				if distance < nearest_distance:
					nearest_distance = distance
					nearest = candidate
			nearest.a = source.a
			image.set_pixel(x, y, nearest)

	var absolute_output: String = ProjectSettings.globalize_path(output_path)
	DirAccess.make_dir_recursive_absolute(absolute_output.get_base_dir())
	var error: Error = image.save_png(absolute_output)
	if error != OK:
		push_error("No se pudo guardar %s (error %d)" % [output_path, error])
		return false
	print("cuantizado %s -> %s (%dx%d)" % [source_path, output_path,
			image.get_width(), image.get_height()])
	return true
