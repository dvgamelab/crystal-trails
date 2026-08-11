extends SceneTree
## Generador determinista del atlas modular del mundo de hielo.
##
## Las filas 0..13 conservan el contrato de coordenadas de level.gd y del TileSet
## existente. Las filas 14..24 son exclusivamente visuales y no llevan fisica.

const TILE := 32
const COLS := 8
const ROWS := 25
const ATLAS_PATH := "res://assets/environments/ice_world/tiles/ice_world_atlas.png"
const PALETTE_PATH := "res://assets/environments/ice_world/palettes/ice_world.gpl"

# Paleta cerrada: 31 colores opacos mas transparencia. No se interpolan colores.
const CLEAR := Color(0, 0, 0, 0)
const INK := Color("08142c")
const VOID := Color("0d1d3b")
const NAVY := Color("102a50")
const DEEP_BLUE := Color("174273")
const BLUE_SHADOW := Color("20598b")
const BLUE := Color("2f76ad")
const ICE_DARK := Color("347faf")
const ICE_MID := Color("4b9fc8")
const ICE_LIGHT := Color("75cde4")
const CYAN := Color("93e5f2")
const PALE := Color("c8f3f8")
const SNOW_SHADE := Color("d8f2f5")
const SNOW := Color("f4feff")
const WHITE := Color("ffffff")
const ROCK_DARK := Color("24263e")
const ROCK := Color("363a57")
const ROCK_MID := Color("505979")
const ROCK_LIGHT := Color("71809d")
const VIOLET_DARK := Color("3c2867")
const VIOLET := Color("6647a4")
const VIOLET_MID := Color("8b6ad1")
const VIOLET_LIGHT := Color("c1a7f4")
const GOLD_DARK := Color("8c5b2b")
const GOLD := Color("d7a64a")
const GOLD_LIGHT := Color("ffe39b")
const WOOD_DARK := Color("3a2b38")
const WOOD := Color("62506a")
const FROSTED_METAL := Color("6d778c")
const BONE := Color("c9c7b8")
const ROOT := Color("324861")


func _init() -> void:
	var atlas := Image.create(COLS * TILE, ROWS * TILE, false, Image.FORMAT_RGBA8)
	atlas.fill(CLEAR)
	_draw_legacy_contract(atlas)
	_draw_extension_rows(atlas)

	var atlas_dir := ProjectSettings.globalize_path(ATLAS_PATH.get_base_dir())
	var palette_dir := ProjectSettings.globalize_path(PALETTE_PATH.get_base_dir())
	var dir_error := DirAccess.make_dir_recursive_absolute(atlas_dir)
	if dir_error != OK:
		push_error("No se pudo crear %s: %s" % [atlas_dir, error_string(dir_error)])
		quit(1)
		return
	dir_error = DirAccess.make_dir_recursive_absolute(palette_dir)
	if dir_error != OK:
		push_error("No se pudo crear %s: %s" % [palette_dir, error_string(dir_error)])
		quit(1)
		return

	var save_error := atlas.save_png(ATLAS_PATH)
	if save_error != OK:
		push_error("No se pudo guardar %s: %s" % [ATLAS_PATH, error_string(save_error)])
		quit(1)
		return
	if not _write_palette():
		quit(1)
		return
	print("Atlas helado generado: %s (%dx%d)" % [ATLAS_PATH, atlas.get_width(), atlas.get_height()])
	print("Paleta helada generada: %s" % PALETTE_PATH)
	quit()


func _draw_legacy_contract(image: Image) -> void:
	# Fila 0: superficie, cuerpo, plataforma fina, roca y remates laterales.
	_surface(image, 0, 0, 1, 0)
	_ice_body(image, 1, 0, 2, false)
	_frozen_beam(image, 2, 0, 0)
	_rock_body(image, 3, 0, 3)
	_surface(image, 4, 0, 4, -1)
	_surface(image, 5, 0, 5, 1)
	_surface(image, 6, 0, 6, 2)
	_surface(image, 7, 0, 7, 0)

	# Fila 1: tres superficies y cinco piezas de hielo superficial/laterales.
	for col: int in 3:
		_surface(image, col, 1, 10 + col, 0)
	for col: int in range(3, 8):
		_ice_body(image, col, 1, 20 + col, false)
		if col == 6:
			_edge_frost(image, col, 1, -1)
		elif col == 7:
			_edge_frost(image, col, 1, 1)

	# Fila 2: columna, hielo profundo, esquinas exteriores e interiores.
	_ice_body(image, 0, 2, 31, true)
	_edge_frost(image, 0, 2, 2)
	for col: int in range(1, 4):
		_deep_ice(image, col, 2, 40 + col)
	_surface(image, 4, 2, 44, -1)
	_surface(image, 5, 2, 45, 1)
	_ice_body(image, 6, 2, 46, true)
	_edge_frost(image, 6, 2, -1)
	_ice_body(image, 7, 2, 47, true)
	_edge_frost(image, 7, 2, 1)

	# Fila 3: plataformas de hielo (0..3), madera congelada (4..6) y roca superior.
	for col: int in 4:
		_thin_ice_platform(image, col, 3, col)
	for col: int in range(4, 7):
		_frozen_beam(image, col, 3, col - 4)
	_rock_body(image, 7, 3, 57)
	_snow_cap(image, 7, 3, 57)

	# Fila 4: roca, mamposteria helada, fondo de masa y sombra de contacto.
	_rock_body(image, 0, 4, 60)
	_rock_body(image, 1, 4, 61)
	for col: int in range(2, 6):
		_ruin_block(image, col, 4, col)
	_ice_body(image, 6, 4, 66, true)
	_bottom_frost(image, 6, 4)
	_contact_shadow(image, 7, 4, 67)

	# Fila 5: decoracion apoyada, siempre con alpha y sin colision.
	for col: int in 8:
		_surface_prop(image, col, 5, col)

	# Fila 6: trece variantes de superficie se resuelven con estas ocho piezas.
	for col: int in 8:
		_surface(image, col, 6, 80 + col, 0)
		if col in [1, 5]:
			_small_crystal(image, _origin(col, 6) + Vector2i(22, 25), false)
		elif col == 3:
			_bubble_cluster(image, _origin(col, 6), 83)

	# Fila 7: hielo interior con vetas, inclusiones y variacion de profundidad.
	for col: int in 8:
		_ice_body(image, col, 7, 100 + col, col >= 5)
		if col in [1, 4, 7]:
			_embedded_vein(image, col, 7, false, 110 + col)

	# Fila 8: pared retrasada de cavidad, sin colision.
	for col: int in 8:
		_cavity_wall(image, col, 8, 120 + col)

	# Fila 9: remates colgantes e iciculos, sin colision.
	for col: int in 8:
		_hanging_detail(image, col, 9, 130 + col, false)

	# Fila 10: bordes alternativos, plataformas y roca superior.
	_surface(image, 0, 10, 140, -1)
	_surface(image, 1, 10, 141, 1)
	_surface(image, 2, 10, 142, 2)
	for col: int in range(3, 7):
		_thin_ice_platform(image, col, 10, 20 + col)
	_rock_body(image, 7, 10, 147)
	_snow_cap(image, 7, 10, 147)

	# Fila 11: overlays de transicion, sin colision.
	for col: int in 8:
		_transition_overlay(image, col, 11, 150 + col)

	# Fila 12: laterales, piezas aisladas y variantes de roca congelada.
	for col: int in 8:
		_rock_body(image, col, 12, 170 + col)
		if col in [0, 3]:
			_edge_frost(image, col, 12, -1)
		elif col in [1, 4]:
			_edge_frost(image, col, 12, 1)
		if col in [3, 4, 5]:
			_snow_cap(image, col, 12, 170 + col)

	# Fila 13: plataformas de madera/ruina congelada, todas one-way.
	for col: int in 8:
		_frozen_beam(image, col, 13, col)


func _draw_extension_rows(image: Image) -> void:
	# 14: fondos de cavidad.
	for col: int in 8:
		_cavity_wall(image, col, 14, 210 + col)
		if col in [2, 6]:
			_draw_rune(image, _origin(col, 14) + Vector2i(16, 16), col)

	# 15: vena cian conectable: H, V, NE, NW, SE, SW, cruz, terminal.
	for col: int in 8:
		_vein_connector(image, col, 15, col, false)

	# 16: objetos atrapados en hielo.
	for col: int in 8:
		_trapped_inclusion(image, col, 16, col)

	# 17: ruinas de la civilizacion congelada.
	for col: int in 8:
		_ruin_overlay(image, col, 17, col)

	# 18: props pequenos de superficie.
	for col: int in 8:
		_surface_prop(image, col, 18, 20 + col)

	# 19: detalles de techo y elementos colgantes.
	for col: int in 8:
		_hanging_detail(image, col, 19, 240 + col, true)

	# 20: transiciones hielo-roca.
	for col: int in 8:
		_geology_transition(image, col, 20, col)

	# 21: variantes raras violetas con el mismo contrato conectable que la fila 15.
	for col: int in 8:
		_vein_connector(image, col, 21, col, true)

	# 22/23: terminales L/R/U/D y uniones T sin L/R/U/D. Las ocho orientaciones
	# completan el contrato de las filas 15/21 sin depender de flips del TileSet;
	# se separan cian y violeta para conservar la continuidad cromatica.
	for col: int in 4:
		_vein_endpoint(image, col, 22, col, false)
		_vein_endpoint(image, col, 23, col, true)
	for col: int in range(4, 8):
		_vein_t_junction(image, col, 22, col - 4, false)
		_vein_t_junction(image, col, 23, col - 4, true)

	# 24: ventanas translúcidas dentro del hielo sólido. No se reutiliza el negro
	# de las cavidades de aire porque sugeriría un pasadizo donde sigue habiendo
	# colisión.
	for col: int in 8:
		_ice_window(image, col, 24, 270 + col)


func _surface(image: Image, col: int, row: int, seed: int, edge: int) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, TILE, TILE, ICE_DARK)
	# Macroformas internas: pocas, grandes y alejadas de los bordes para no crear costuras.
	for i: int in 5:
		var x := 3 + _hash(i, seed, 1) % 25
		var y := 10 + _hash(i, seed, 2) % 18
		var w := 3 + _hash(i, seed, 3) % 6
		var h := 2 + _hash(i, seed, 4) % 4
		_rect(image, o, x, y, mini(w, 29 - x), h, ICE_MID if i % 2 == 0 else BLUE)
	_snow_cap(image, col, row, seed)
	if seed % 3 == 0:
		_draw_crack(image, o + Vector2i(11 + seed % 7, 15), 8, seed, BLUE_SHADOW)
	if edge == -1:
		_rect(image, o, 0, 6, 3, 26, CLEAR)
		_line(image, o + Vector2i(3, 7), o + Vector2i(3, 31), PALE)
	elif edge == 1:
		_rect(image, o, 29, 6, 3, 26, CLEAR)
		_line(image, o + Vector2i(28, 7), o + Vector2i(28, 31), BLUE_SHADOW)
	elif edge == 2:
		_rect(image, o, 0, 7, 3, 25, CLEAR)
		_rect(image, o, 29, 7, 3, 25, CLEAR)


func _snow_cap(image: Image, col: int, row: int, seed: int) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, 32, 3, SNOW)
	for x: int in 32:
		var lip := 4 + _hash(x / 5, seed, 30) % 3
		_px(image, o.x + x, o.y + 3, SNOW_SHADE)
		for y: int in range(4, lip + 1):
			_px(image, o.x + x, o.y + y, PALE if y == lip else SNOW_SHADE)
	for x: int in range(2, 31, 7):
		_px(image, o.x + x, o.y + 1, WHITE)


func _ice_body(image: Image, col: int, row: int, seed: int, deep: bool) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, 32, 32, DEEP_BLUE if deep else ICE_DARK)
	for i: int in 7:
		var x := 2 + _hash(i, seed, 5) % 27
		var y := 2 + _hash(i, seed, 6) % 27
		var w := 2 + _hash(i, seed, 7) % 6
		var h := 2 + _hash(i, seed, 8) % 5
		var color := BLUE_SHADOW if deep else ICE_MID
		if i % 3 == 0:
			color = NAVY if deep else BLUE
		_rect(image, o, x, y, mini(w, 30 - x), mini(h, 30 - y), color)
	if seed % 2 == 0:
		_bubble_cluster(image, o, seed)
	if seed % 4 == 1:
		_draw_crack(image, o + Vector2i(12 + seed % 6, 3), 16, seed, CYAN)


func _deep_ice(image: Image, col: int, row: int, seed: int) -> void:
	_ice_body(image, col, row, seed, true)
	var o := _origin(col, row)
	_rect(image, o, 0, 27, 32, 5, NAVY)
	if seed % 2 == 0:
		_embedded_vein(image, col, row, seed % 4 == 0, seed)


func _rock_body(image: Image, col: int, row: int, seed: int) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, 32, 32, ROCK)
	for i: int in 6:
		var x := 2 + _hash(i, seed, 10) % 25
		var y := 2 + _hash(i, seed, 11) % 25
		var w := 4 + _hash(i, seed, 12) % 7
		var h := 3 + _hash(i, seed, 13) % 6
		_rect(image, o, x, y, mini(w, 30 - x), mini(h, 30 - y), ROCK_MID if i % 2 == 0 else ROCK_DARK)
	_line(image, o + Vector2i(2, 2), o + Vector2i(29, 2), ROCK_LIGHT)
	if seed % 3 == 0:
		_draw_crack(image, o + Vector2i(17, 5), 17, seed, INK)
	if seed % 4 == 1:
		_rect(image, o, 4, 4, 8, 2, PALE)


func _ruin_block(image: Image, col: int, row: int, seed: int) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, 32, 32, ROCK_MID)
	for y: int in range(0, 32, 8):
		_rect(image, o, 0, y, 32, 1, ROCK_DARK)
		var shift := 0 if (y / 8) % 2 == 0 else 8
		for x: int in range(shift, 32, 16):
			_rect(image, o, x, y, 1, 8, ROCK_DARK)
	_line(image, o + Vector2i(1, 1), o + Vector2i(30, 1), PALE)
	if seed % 2 == 0:
		_draw_rune(image, o + Vector2i(16, 17), seed)


func _thin_ice_platform(image: Image, col: int, row: int, seed: int) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, 32, 2, SNOW)
	_rect(image, o, 0, 2, 32, 3, PALE)
	_rect(image, o, 1, 5, 30, 2, ICE_MID)
	for x: int in range(3 + seed % 3, 31, 8):
		_icicle(image, o + Vector2i(x, 6), 4 + _hash(x, seed, 91) % 5, false)


func _frozen_beam(image: Image, col: int, row: int, seed: int) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, 32, 2, SNOW)
	_rect(image, o, 0, 2, 32, 2, PALE)
	_rect(image, o, 1, 4, 30, 4, WOOD)
	_rect(image, o, 1, 7, 30, 2, WOOD_DARK)
	for x: int in range(5 + seed % 3, 30, 8):
		_rect(image, o, x, 4, 1, 4, GOLD_DARK)
	if seed % 2 == 1:
		_icicle(image, o + Vector2i(9 + seed % 12, 9), 5 + seed % 5, false)


func _edge_frost(image: Image, col: int, row: int, side: int) -> void:
	var o := _origin(col, row)
	if side < 0:
		_rect(image, o, 0, 0, 2, 32, PALE)
		for y: int in range(6, 30, 8):
			_rect(image, o, 2, y, 2, 4, CYAN)
	elif side > 0:
		_rect(image, o, 30, 0, 2, 32, BLUE_SHADOW)
		for y: int in range(4, 30, 8):
			_rect(image, o, 28, y, 2, 4, ICE_LIGHT)
	else:
		_rect(image, o, 0, 0, 32, 2, PALE)


func _bottom_frost(image: Image, col: int, row: int) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 29, 32, 3, BLUE_SHADOW)
	for x: int in range(4, 30, 7):
		_px(image, o.x + x, o.y + 28, ICE_LIGHT)


func _contact_shadow(image: Image, col: int, row: int, seed: int) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, 32, 3, INK)
	for x: int in 32:
		var height := 4 + _hash(x / 4, seed, 70) % 5
		for y: int in range(3, height):
			_px(image, o.x + x, o.y + y, VOID if y < 6 else NAVY)


func _cavity_wall(image: Image, col: int, row: int, seed: int) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, 32, 32, VOID)
	for i: int in 6:
		var x := 2 + _hash(i, seed, 21) % 25
		var y := 2 + _hash(i, seed, 22) % 25
		var w := 4 + _hash(i, seed, 23) % 8
		var h := 3 + _hash(i, seed, 24) % 7
		_rect(image, o, x, y, mini(w, 30 - x), mini(h, 30 - y), NAVY if i % 2 == 0 else ROCK_DARK)
	# Destellos cortos interiores; una raya de borde a borde revelaría la retícula
	# al apilar varias celdas de cavidad.
	for i: int in 3:
		var glint_x: int = 3 + _hash(i, seed, 25) % 22
		var glint_y: int = 3 + _hash(i, seed, 26) % 24
		_rect(image, o, glint_x, glint_y, 3 + i, 1, DEEP_BLUE)
	if seed % 3 == 0:
		_small_crystal(image, o + Vector2i(22, 27), seed % 2 == 0)


func _ice_window(image: Image, col: int, row: int, seed: int) -> void:
	var o := _origin(col, row)
	# Centro azul, nunca negro: se lee como una lente gruesa dentro de un bloque
	# sólido, no como una entrada practicable.
	_rect(image, o, 3, 4, 26, 24, BLUE_SHADOW)
	_rect(image, o, 6, 7, 20, 18, DEEP_BLUE)
	_rect(image, o, 3, 4, 26, 2, ICE_LIGHT)
	_rect(image, o, 3, 26, 26, 2, ICE_DARK)
	_rect(image, o, 3, 6, 2, 20, CYAN)
	_rect(image, o, 27, 6, 2, 20, BLUE)
	# Esquinas biseladas y burbujas refuerzan el material transparente.
	for corner: Vector2i in [Vector2i(3, 4), Vector2i(28, 4),
			Vector2i(3, 27), Vector2i(28, 27)]:
		_px(image, o.x + corner.x, o.y + corner.y, CLEAR)
	for i: int in 3:
		var bubble := o + Vector2i(9 + _hash(i, seed, 27) % 14,
				10 + _hash(i, seed, 28) % 12)
		_circle(image, bubble, 1, PALE)
		_px(image, bubble.x, bubble.y, DEEP_BLUE)
	if seed % 2 == 0:
		_line(image, o + Vector2i(8, 23), o + Vector2i(21, 9), ICE_MID)


func _surface_prop(image: Image, col: int, row: int, variant: int) -> void:
	var o := _origin(col, row)
	match variant % 8:
		0:
			_snow_mound(image, o + Vector2i(16, 29), 10)
		1:
			_crystal_cluster(image, o + Vector2i(16, 30), false, 1)
		2:
			_rect(image, o, 9, 25, 15, 4, ROCK_MID)
			_rect(image, o, 11, 23, 11, 2, SNOW)
		3:
			_draw_rune(image, o + Vector2i(16, 20), variant)
		4:
			_rect(image, o, 8, 25, 16, 4, FROSTED_METAL)
			for x: int in range(10, 24, 4):
				_px(image, o.x + x, o.y + 24, CYAN)
		5:
			_line(image, o + Vector2i(6, 29), o + Vector2i(25, 23), ROOT)
			_line(image, o + Vector2i(16, 26), o + Vector2i(12, 19), PALE)
		6:
			_crystal_cluster(image, o + Vector2i(16, 30), false, 2)
		7:
			_rect(image, o, 10, 24, 12, 6, WOOD)
			_rect(image, o, 12, 22, 8, 2, SNOW_SHADE)


func _hanging_detail(image: Image, col: int, row: int, seed: int, ancient: bool) -> void:
	var o := _origin(col, row)
	_rect(image, o, 0, 0, 32, 2, SNOW_SHADE)
	_rect(image, o, 0, 2, 32, 2, ICE_MID)
	var count := 3 + seed % 3
	for i: int in count:
		var x := 4 + int(float(i) * 24.0 / float(maxi(1, count - 1)))
		var length := 7 + _hash(i, seed, 33) % 18
		_icicle(image, o + Vector2i(x, 4), length, ancient and i % 2 == 0)
	if ancient:
		_line(image, o + Vector2i(3, 5), o + Vector2i(3, 25), FROSTED_METAL)
		_rect(image, o, 1, 24, 5, 3, GOLD_DARK)


func _transition_overlay(image: Image, col: int, row: int, seed: int) -> void:
	var o := _origin(col, row)
	if col % 2 == 0:
		for x: int in range(0, 32, 4):
			var height := 5 + _hash(x, seed, 40) % 9
			_rect(image, o, x, 32 - height, 4, height, ROCK_MID if x % 8 == 0 else ICE_DARK)
	else:
		for y: int in range(0, 32, 4):
			var width := 5 + _hash(y, seed, 41) % 10
			_rect(image, o, 0, y, width, 4, ICE_LIGHT if y % 8 == 0 else BLUE_SHADOW)
	if col in [3, 7]:
		_small_crystal(image, o + Vector2i(20, 24), col == 7)


func _geology_transition(image: Image, col: int, row: int, variant: int) -> void:
	var o := _origin(col, row)
	match variant:
		0, 1:
			for y: int in 32:
				var width := 5 + (y * 3 + variant * 5) % 10
				_rect(image, o, 0 if variant == 0 else 32 - width, y, width, 1, ROCK_MID if y % 3 else ICE_DARK)
		2, 3:
			for x: int in 32:
				var height := 5 + (x * 5 + variant) % 9
				_rect(image, o, x, 0 if variant == 2 else 32 - height, 1, height, ROCK if x % 3 else CYAN)
		4:
			_draw_crack(image, o + Vector2i(16, 0), 31, 9, ROCK_LIGHT)
		5:
			_crystal_cluster(image, o + Vector2i(16, 30), false, 2)
		6:
			_rect(image, o, 3, 10, 26, 12, ROCK_DARK)
			_embedded_vein(image, col, row, false, 66)
		7:
			_rect(image, o, 0, 14, 32, 5, ICE_MID)
			for x: int in range(3, 31, 6):
				_px(image, o.x + x, o.y + 13, VIOLET_LIGHT)


func _vein_connector(image: Image, col: int, row: int, connector: int, violet: bool) -> void:
	var o := _origin(col, row)
	var endpoints: Array[Vector2i] = []
	match connector:
		0: endpoints = [o + Vector2i(0, 16), o + Vector2i(31, 16)]
		1: endpoints = [o + Vector2i(16, 0), o + Vector2i(16, 31)]
		2: endpoints = [o + Vector2i(16, 0), o + Vector2i(31, 16)]
		3: endpoints = [o + Vector2i(16, 0), o + Vector2i(0, 16)]
		4: endpoints = [o + Vector2i(31, 16), o + Vector2i(16, 31)]
		5: endpoints = [o + Vector2i(0, 16), o + Vector2i(16, 31)]
		6: endpoints = [o + Vector2i(0, 16), o + Vector2i(31, 16), o + Vector2i(16, 0), o + Vector2i(16, 31)]
		7: endpoints = [o + Vector2i(0, 16)]
	_draw_vein_paths(image, o, endpoints, violet)
	if connector == 7:
		_crystal_cluster(image, o + Vector2i(22, 26), violet, 1)


## direction: 0 izquierda, 1 derecha, 2 arriba, 3 abajo.
func _vein_endpoint(image: Image, col: int, row: int, direction: int,
		violet: bool) -> void:
	var o := _origin(col, row)
	var endpoints: Array[Vector2i] = [
		o + [Vector2i(0, 16), Vector2i(31, 16), Vector2i(16, 0),
				Vector2i(16, 31)][direction]
	]
	_draw_vein_paths(image, o, endpoints, violet)
	var center := o + Vector2i(16, 16)
	_circle(image, center, 2, VIOLET_MID if violet else CYAN)
	_px(image, center.x - 1, center.y - 1, VIOLET_LIGHT if violet else PALE)


## missing_direction usa el mismo orden y declara el brazo que NO existe.
func _vein_t_junction(image: Image, col: int, row: int,
		missing_direction: int, violet: bool) -> void:
	var o := _origin(col, row)
	var ports: Array[Vector2i] = [
		o + Vector2i(0, 16), o + Vector2i(31, 16),
		o + Vector2i(16, 0), o + Vector2i(16, 31),
	]
	var endpoints: Array[Vector2i] = []
	for direction: int in 4:
		if direction != missing_direction:
			endpoints.append(ports[direction])
	_draw_vein_paths(image, o, endpoints, violet)


func _draw_vein_paths(image: Image, o: Vector2i,
		endpoints: Array[Vector2i], violet: bool) -> void:
	var center := o + Vector2i(16, 16)
	var dark := VIOLET_DARK if violet else BLUE_SHADOW
	var main := VIOLET_MID if violet else CYAN
	var light := VIOLET_LIGHT if violet else PALE
	for endpoint: Vector2i in endpoints:
		_line(image, center, endpoint, dark)
		var shifted := endpoint
		if endpoint.x == center.x:
			shifted.x += 1
		else:
			shifted.y += 1
		_line(image, center + Vector2i(1, 1), shifted, main)
	_px(image, center.x, center.y, light)


func _trapped_inclusion(image: Image, col: int, row: int, variant: int) -> void:
	var o := _origin(col, row)
	# Marco de hielo transparente sugerido con bordes duros, centro vacio.
	_rect(image, o, 3, 4, 26, 2, ICE_LIGHT)
	_rect(image, o, 3, 26, 26, 2, BLUE_SHADOW)
	_rect(image, o, 3, 6, 2, 20, CYAN)
	_rect(image, o, 27, 6, 2, 20, ICE_DARK)
	match variant:
		0:
			_circle(image, o + Vector2i(16, 16), 5, GOLD)
			_circle(image, o + Vector2i(16, 16), 2, GOLD_LIGHT)
		1:
			_line(image, o + Vector2i(10, 22), o + Vector2i(22, 10), FROSTED_METAL)
			_rect(image, o, 8, 21, 7, 3, ROCK_DARK)
		2:
			_line(image, o + Vector2i(9, 21), o + Vector2i(22, 11), BONE)
			_circle(image, o + Vector2i(8, 22), 3, BONE)
		3:
			_rect(image, o, 9, 14, 14, 10, WOOD)
			_rect(image, o, 8, 12, 16, 3, GOLD_DARK)
		4:
			_circle(image, o + Vector2i(16, 17), 7, FROSTED_METAL)
			_circle(image, o + Vector2i(16, 17), 3, VOID)
		5:
			_line(image, o + Vector2i(8, 24), o + Vector2i(22, 9), ROOT)
			_line(image, o + Vector2i(14, 18), o + Vector2i(8, 12), ROOT)
		6:
			_draw_rune(image, o + Vector2i(16, 17), 6)
		7:
			_small_crystal(image, o + Vector2i(16, 24), true)


func _ruin_overlay(image: Image, col: int, row: int, variant: int) -> void:
	var o := _origin(col, row)
	match variant:
		0:
			_rect(image, o, 5, 10, 6, 21, ROCK_MID)
			_rect(image, o, 21, 10, 6, 21, ROCK_MID)
			_rect(image, o, 4, 8, 24, 4, ROCK_LIGHT)
		1:
			_rect(image, o, 3, 25, 26, 5, ROCK)
			_rect(image, o, 7, 13, 18, 12, ROCK_MID)
			_circle(image, o + Vector2i(16, 18), 5, VOID)
		2:
			_rect(image, o, 13, 5, 6, 26, ROCK_MID)
			_rect(image, o, 8, 4, 16, 5, ROCK_LIGHT)
			_draw_rune(image, o + Vector2i(16, 18), 2)
		3:
			_rect(image, o, 4, 21, 24, 7, ROCK)
			_crystal_cluster(image, o + Vector2i(16, 21), true, 1)
		4:
			_rect(image, o, 4, 6, 4, 24, FROSTED_METAL)
			_rect(image, o, 24, 6, 4, 24, FROSTED_METAL)
			_line(image, o + Vector2i(8, 8), o + Vector2i(24, 28), GOLD_DARK)
		5:
			_rect(image, o, 5, 8, 22, 20, ROCK_DARK)
			for y: int in range(11, 27, 5):
				_rect(image, o, 8, y, 16, 2, ROCK_LIGHT)
		6:
			_line(image, o + Vector2i(4, 28), o + Vector2i(27, 8), FROSTED_METAL)
			_line(image, o + Vector2i(8, 30), o + Vector2i(29, 12), FROSTED_METAL)
		7:
			_rect(image, o, 4, 22, 24, 6, ROCK_MID)
			for x: int in range(7, 27, 6):
				_icicle(image, o + Vector2i(x, 28), 3, false)


func _embedded_vein(image: Image, col: int, row: int, violet: bool, seed: int) -> void:
	var o := _origin(col, row)
	var color := VIOLET_MID if violet else CYAN
	var shade := VIOLET_DARK if violet else BLUE_SHADOW
	_line(image, o + Vector2i(1, 20), o + Vector2i(30, 11 + seed % 9), shade)
	_line(image, o + Vector2i(2, 19), o + Vector2i(30, 10 + seed % 9), color)


func _bubble_cluster(image: Image, o: Vector2i, seed: int) -> void:
	for i: int in 3:
		var p := o + Vector2i(7 + _hash(i, seed, 50) % 18, 9 + _hash(i, seed, 51) % 16)
		_circle(image, p, 1 + i % 2, PALE)
		_px(image, p.x, p.y, DEEP_BLUE)


func _draw_crack(image: Image, start: Vector2i, length: int, seed: int, color: Color) -> void:
	var p := start
	for i: int in length:
		_px(image, p.x, p.y, color)
		if i % 5 == 3:
			_px(image, p.x + (1 if i % 2 == 0 else -1), p.y, color)
		p.y += 1
		p.x += [-1, 0, 1][_hash(i, seed, 60) % 3]


func _draw_rune(image: Image, center: Vector2i, variant: int) -> void:
	var color := GOLD_LIGHT if variant % 2 == 0 else CYAN
	_line(image, center + Vector2i(0, -5), center + Vector2i(4, 0), color)
	_line(image, center + Vector2i(4, 0), center + Vector2i(0, 5), color)
	_line(image, center + Vector2i(0, 5), center + Vector2i(-4, 0), color)
	_line(image, center + Vector2i(-4, 0), center + Vector2i(0, -5), color)
	_px(image, center.x, center.y, WHITE)


func _snow_mound(image: Image, center: Vector2i, radius: int) -> void:
	for y: int in range(-radius, 1):
		for x: int in range(-radius, radius + 1):
			if x * x + y * y <= radius * radius:
				_px(image, center.x + x, center.y + y, SNOW if y < -radius / 2 else SNOW_SHADE)


func _crystal_cluster(image: Image, base: Vector2i, violet: bool, variant: int) -> void:
	_crystal(image, base + Vector2i(-6, 0), 9 + variant, 3, violet)
	_crystal(image, base, 15 + variant * 2, 4, violet)
	_crystal(image, base + Vector2i(7, 0), 7 + variant, 3, violet)


func _small_crystal(image: Image, base: Vector2i, violet: bool) -> void:
	_crystal(image, base, 10, 3, violet)


func _crystal(image: Image, base: Vector2i, height: int, half_width: int, violet: bool) -> void:
	var dark := VIOLET_DARK if violet else BLUE_SHADOW
	var mid := VIOLET_MID if violet else ICE_LIGHT
	var light := VIOLET_LIGHT if violet else PALE
	for yy: int in height:
		var width := maxi(0, mini(half_width, int(float(yy) * float(half_width + 1) / float(height))))
		var y := base.y - height + yy
		for x: int in range(-width, width + 1):
			var color := mid
			if x < 0:
				color = light
			elif x == width:
				color = dark
			_px(image, base.x + x, y, color)


func _icicle(image: Image, top: Vector2i, height: int, violet: bool) -> void:
	var mid := VIOLET_MID if violet else ICE_LIGHT
	var light := VIOLET_LIGHT if violet else PALE
	var dark := VIOLET_DARK if violet else BLUE_SHADOW
	for y: int in height:
		var half := maxi(0, mini(3, int(float(height - y) / 4.0)))
		for x: int in range(-half, half + 1):
			_px(image, top.x + x, top.y + y, light if x < 0 else (dark if x == half else mid))


func _circle(image: Image, center: Vector2i, radius: int, color: Color) -> void:
	for y: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			if x * x + y * y <= radius * radius:
				_px(image, center.x + x, center.y + y, color)


func _line(image: Image, from: Vector2i, to: Vector2i, color: Color) -> void:
	var x0 := from.x
	var y0 := from.y
	var x1 := to.x
	var y1 := to.y
	var dx := absi(x1 - x0)
	var sx := 1 if x0 < x1 else -1
	var dy := -absi(y1 - y0)
	var sy := 1 if y0 < y1 else -1
	var error := dx + dy
	while true:
		_px(image, x0, y0, color)
		if x0 == x1 and y0 == y1:
			break
		var twice := error * 2
		if twice >= dy:
			error += dy
			x0 += sx
		if twice <= dx:
			error += dx
			y0 += sy


func _rect(image: Image, o: Vector2i, x: int, y: int, width: int, height: int,
		color: Color) -> void:
	if width <= 0 or height <= 0:
		return
	image.fill_rect(Rect2i(o + Vector2i(x, y), Vector2i(width, height)), color)


func _px(image: Image, x: int, y: int, color: Color) -> void:
	if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
		image.set_pixel(x, y, color)


func _origin(col: int, row: int) -> Vector2i:
	return Vector2i(col * TILE, row * TILE)


func _hash(x: int, y: int, seed: int) -> int:
	return absi((x * 73 + y * 151 + seed * 199 + x * y * 17) % 9973)


func _write_palette() -> bool:
	var entries: Array = [
		["ink", 8, 20, 44], ["void", 13, 29, 59], ["navy", 16, 42, 80],
		["deep blue", 23, 66, 115], ["blue shadow", 32, 89, 139],
		["blue", 47, 118, 173], ["ice dark", 52, 127, 175],
		["ice mid", 75, 159, 200], ["ice light", 117, 205, 228],
		["cyan", 147, 229, 242], ["pale", 200, 243, 248],
		["snow shade", 216, 242, 245], ["snow", 244, 254, 255],
		["white", 255, 255, 255], ["rock dark", 36, 38, 62],
		["rock", 54, 58, 87], ["rock mid", 80, 89, 121],
		["rock light", 113, 128, 157], ["violet dark", 60, 40, 103],
		["violet", 102, 71, 164], ["violet mid", 139, 106, 209],
		["violet light", 193, 167, 244], ["gold dark", 140, 91, 43],
		["gold", 215, 166, 74], ["gold light", 255, 227, 155],
		["wood dark", 58, 43, 56], ["wood", 98, 80, 106],
		["frosted metal", 109, 119, 140], ["bone", 201, 199, 184],
		["frozen root", 50, 72, 97],
	]
	var text := "GIMP Palette\nName: Crystal Trails - Ice World\nColumns: 8\n"
	text += "# Deterministic 30-color production palette. Alpha is binary in the atlas.\n"
	for entry: Array in entries:
		text += "%3d %3d %3d\t%s\n" % [entry[1], entry[2], entry[3], entry[0]]
	var file := FileAccess.open(PALETTE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("No se pudo escribir %s" % PALETTE_PATH)
		return false
	file.store_string(text)
	file.close()
	return true
