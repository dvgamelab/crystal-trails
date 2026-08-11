extends SceneTree

const ROOT := "res://"

func _init() -> void:
	_process_sheet("assets/concepts/world2/frost_hopper_source.png",
			"assets/enemies/world2/frost_hopper.png", 4, Vector2i(40, 32))
	_process_sheet("assets/concepts/world2/ice_wisp_source.png",
			"assets/enemies/world2/ice_wisp.png", 4, Vector2i(40, 32))
	_process_sheet("assets/concepts/world2/yeti_source.png",
			"assets/enemies/world2/yeti.png", 5, Vector2i(64, 56))
	_make_ice_tiles()
	quit()

func _process_sheet(source_rel: String, output_rel: String, frames: int,
		cell_size: Vector2i) -> void:
	var source := Image.load_from_file(ROOT + source_rel)
	if source == null or source.is_empty():
		push_error("No se pudo abrir " + source_rel)
		return
	var sheet := Image.create(cell_size.x * frames, cell_size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.TRANSPARENT)
	var source_cell_w := source.get_width() / frames
	for frame in frames:
		var bounds := _content_bounds(source, frame * source_cell_w, source_cell_w)
		if bounds.size == Vector2i.ZERO:
			continue
		var crop := source.get_region(bounds)
		crop.convert(Image.FORMAT_RGBA8)
		_chroma_key(crop)
		var max_w := cell_size.x - 4
		var max_h := cell_size.y - 3
		var scale_factor := minf(float(max_w) / crop.get_width(),
				float(max_h) / crop.get_height())
		var target := Vector2i(maxi(1, roundi(crop.get_width() * scale_factor)),
				maxi(1, roundi(crop.get_height() * scale_factor)))
		crop.resize(target.x, target.y, Image.INTERPOLATE_NEAREST)
		var at := Vector2i(frame * cell_size.x + (cell_size.x - target.x) / 2,
				cell_size.y - target.y)
		sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, target), at)
	sheet.save_png(ROOT + output_rel)

func _content_bounds(image: Image, start_x: int, width: int) -> Rect2i:
	var min_x := start_x + width
	var min_y := image.get_height()
	var max_x := start_x
	var max_y := 0
	for y in image.get_height():
		for x in range(start_x, mini(start_x + width, image.get_width())):
			if not _is_chroma(image.get_pixel(x, y)):
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < min_x:
		return Rect2i()
	var pad := 3
	min_x = maxi(start_x, min_x - pad)
	min_y = maxi(0, min_y - pad)
	max_x = mini(start_x + width - 1, max_x + pad)
	max_y = mini(image.get_height() - 1, max_y + pad)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)

func _chroma_key(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if _is_chroma(color):
				image.set_pixel(x, y, Color.TRANSPARENT)

func _is_chroma(color: Color) -> bool:
	return color.r > 0.70 and color.b > 0.62 and color.g < 0.42 \
			and color.r > color.g * 1.6 and color.b > color.g * 1.45

func _make_ice_tiles() -> void:
	var source := Image.load_from_file(ROOT + "assets/tilesets/forest_tiles.png")
	if source == null or source.is_empty():
		push_error("No se encontró forest_tiles.png")
		return
	var ice := source.duplicate()
	for y in ice.get_height():
		for x in ice.get_width():
			var c := source.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var value := maxf(c.r, maxf(c.g, c.b))
			var green_bias := c.g - c.r
			var out: Color
			if green_bias > 0.08 or value > 0.72:
				out = Color(0.62 + value * 0.28, 0.82 + value * 0.16,
						0.92 + value * 0.08, c.a)
			elif value < 0.24:
				out = Color(0.055, 0.12, 0.23, c.a)
			else:
				out = Color(0.09 + value * 0.22, 0.27 + value * 0.38,
						0.48 + value * 0.42, c.a)
			ice.set_pixel(x, y, out)
	# Cornisas de nieve en los tiles solidos, no en decoracion ni muros de fondo.
	for tile_y: int in [0, 1, 2, 3, 4, 6, 7, 10]:
		for tile_x in source.get_width() / 32 as int:
			for local_x in 32:
				var px := tile_x * 32 + local_x
				for local_y in 5:
					var py := tile_y * 32 + local_y
					if source.get_pixel(px, py).a > 0.05:
						var snow := Color("eafcff") if local_y < 2 else Color("a9e9f5")
						ice.set_pixel(px, py, snow)
	_replace_ice_identity(ice)
	ice.save_png(ROOT + "assets/tilesets/ice_tiles.png")

## El hielo no puede ser un simple recolor del bosque. Sustituye las tres filas
## decorativas por nieve rota, carambanos, grietas y cristales propios del bioma.
func _replace_ice_identity(image: Image) -> void:
	for row: int in [5, 9, 11]:
		image.fill_rect(Rect2i(0, row * 32, image.get_width(), 32), Color.TRANSPARENT)

	var snow := Color("eafcff")
	var snow_shadow := Color("9eddea")
	var ice_light := Color("8eeaff")
	var ice_mid := Color("3ba5da")
	var ice_dark := Color("165287")
	var rock := Color("52779b")

	# Fila 5: decoracion apoyada sobre superficies.
	for col in 8:
		var ox := col * 32
		var oy := 5 * 32
		match col:
			0:
				_draw_mound(image, ox + 16, oy + 30, 11, snow, snow_shadow)
			1:
				_draw_ice_shard(image, ox + 10, oy + 30, 12, ice_light, ice_mid, ice_dark)
				_draw_ice_shard(image, ox + 18, oy + 30, 18, ice_light, ice_mid, ice_dark)
				_draw_ice_shard(image, ox + 24, oy + 30, 9, ice_light, ice_mid, ice_dark)
			2:
				_draw_mound(image, ox + 16, oy + 30, 9, rock, ice_dark)
				_draw_snow_line(image, ox + 8, ox + 24, oy + 23, snow, snow_shadow)
			3:
				_draw_snowflake(image, ox + 16, oy + 20, ice_light)
			4:
				_draw_mound(image, ox + 15, oy + 31, 12, ice_mid, ice_dark)
				_draw_crack(image, ox + 14, oy + 20, 10, ice_light)
			5:
				_draw_frozen_branch(image, ox, oy, snow_shadow, ice_dark)
			6:
				_draw_ice_shard(image, ox + 13, oy + 30, 14, snow, ice_mid, ice_dark)
				_draw_ice_shard(image, ox + 20, oy + 30, 19, ice_light, ice_mid, ice_dark)
			7:
				_draw_mound(image, ox + 10, oy + 31, 7, snow, snow_shadow)
				_draw_mound(image, ox + 21, oy + 31, 9, snow, snow_shadow)

	# Fila 9: siluetas colgantes. Cada columna tiene longitud y ritmo distintos.
	for col in 8:
		var ox := col * 32
		var oy := 9 * 32
		if col == 7:
			for p: Vector2i in [Vector2i(5, 6), Vector2i(14, 18),
					Vector2i(23, 10), Vector2i(28, 25), Vector2i(9, 29)]:
				_draw_snowflake(image, ox + p.x, oy + p.y, snow)
			continue
		var count := 3 + (col % 3)
		for i in count:
			var x := 4 + floori(float(i * 24) / maxi(1, count - 1))
			var height := 7 + ((i * 7 + col * 5) % 20)
			_draw_down_icicle(image, ox + x, oy, height,
					snow if i % 2 == 0 else ice_light, ice_mid, ice_dark)
		if col in [2, 4, 6]:
			_draw_snow_line(image, ox + 1, ox + 30, oy + 1, snow, snow_shadow)

	# Fila 11: transiciones superpuestas entre nieve, hielo y roca.
	for col in 8:
		var ox := col * 32
		var oy := 11 * 32
		match col:
			0, 1:
				_draw_crack(image, ox + 15, oy + 2, 28, ice_light)
			2:
				_draw_snow_line(image, ox + 1, ox + 30, oy + 5, snow, snow_shadow)
				for x in range(4, 30, 8):
					_draw_down_icicle(image, ox + x, oy + 6, 5 + x % 9,
							ice_light, ice_mid, ice_dark)
			3, 7:
				_draw_ice_shard(image, ox + 12, oy + 29, 16, snow, ice_mid, ice_dark)
				_draw_ice_shard(image, ox + 20, oy + 29, 22, ice_light, ice_mid, ice_dark)
			4:
				_draw_snow_line(image, ox, ox + 31, oy + 3, snow, snow_shadow)
			5:
				for x in [6, 15, 24]:
					_draw_mound(image, ox + x, oy + 21, 5, rock, ice_dark)
			6:
				for x in range(3, 31, 6):
					_draw_ice_shard(image, ox + x, oy + 15, 6 + x % 5,
							snow, ice_mid, ice_dark)

func _set_px(image: Image, x: int, y: int, color: Color) -> void:
	if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
		image.set_pixel(x, y, color)

func _draw_mound(image: Image, cx: int, baseline: int, radius: int,
		light: Color, shadow: Color) -> void:
	for y in range(-radius, 1):
		for x in range(-radius, radius + 1):
			if x * x + y * y <= radius * radius:
				_set_px(image, cx + x, baseline + y, light if y < -radius / 2 else shadow)

func _draw_snow_line(image: Image, from_x: int, to_x: int, y: int,
		light: Color, shadow: Color) -> void:
	for x in range(from_x, to_x + 1):
		var wave := absi((x * 7) % 5 - 2)
		_set_px(image, x, y + wave / 2 as int, light)
		_set_px(image, x, y + wave / 2 as int + 1, shadow)

func _draw_ice_shard(image: Image, cx: int, baseline: int, height: int,
		light: Color, mid: Color, dark: Color) -> void:
	for y in height:
		var half := maxi(0, mini(4, (height - y) / 4 as int))
		for x in range(-half, half + 1):
			var color := light if x < 0 else (dark if x == half else mid)
			_set_px(image, cx + x, baseline - y, color)

func _draw_down_icicle(image: Image, cx: int, top: int, height: int,
		light: Color, mid: Color, dark: Color) -> void:
	for y in height:
		var half := maxi(0, mini(3, (height - y) / 5 as int))
		for x in range(-half, half + 1):
			var color := light if x < 0 else (dark if x == half else mid)
			_set_px(image, cx + x, top + y, color)

func _draw_crack(image: Image, x: int, y: int, length: int, color: Color) -> void:
	for step in length:
		var px := x + roundi(sin(float(step) * 0.8) * 3.0)
		_set_px(image, px, y + step, color)
		if step % 8 == 5:
			_set_px(image, px + 1, y + step, color)

func _draw_snowflake(image: Image, cx: int, cy: int, color: Color) -> void:
	for d in range(-3, 4):
		_set_px(image, cx + d, cy, color)
		_set_px(image, cx, cy + d, color)
		if absi(d) <= 2:
			_set_px(image, cx + d, cy + d, color)
			_set_px(image, cx + d, cy - d, color)

func _draw_frozen_branch(image: Image, ox: int, oy: int,
		light: Color, dark: Color) -> void:
	for x in range(5, 28):
		var y := oy + 27 + roundi(sin(float(x) * 0.45) * 2.0)
		_set_px(image, ox + x, y, dark)
		_set_px(image, ox + x, y - 1, light)
		if x in [10, 18, 24]:
			for branch_y in 6:
				_set_px(image, ox + x - branch_y / 2 as int, y - branch_y, dark)
