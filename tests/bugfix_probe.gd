extends Node
## Regresión del backlog de julio: senderos, límites, checkpoints, llave/cofre,
## muerte de enemigos, jefe y respawn seguro.

var _checks: int = 0
var _failures: int = 0
var _level: Level
var _player: Player

func _ready() -> void:
	await _open_level(0)
	await _test_scale_and_bounds()
	_test_level1_authored_collision_alignment()
	_test_level1_interactive_readability()
	await _test_key_and_chest()
	await _test_checkpoint_snapshot()
	await _test_dead_enemy_is_harmless()
	await _test_stomp()
	_test_boss_epilogue()
	_test_character_ability()
	_test_text_resources_have_no_bom()
	_test_grid_is_not_readable()
	_test_layer_order()
	await _test_bounce_shroom()
	_test_breakable_block()
	await _test_air_current()
	await _test_switch_and_door()
	await _test_vine()
	await _test_trail_surface()
	await _test_safe_respawn()
	await _test_moving_platform_transition()
	await _test_boss_defeat_contract()
	await _test_visual_ui()
	print("\n=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)

func _open_level(index: int) -> void:
	if _level != null and is_instance_valid(_level):
		_level.queue_free()
		await _wait(4)
	GameManager.pending_level_config = GameManager.sequence.get_level(index)
	_level = (load("res://scenes/levels/level.tscn") as PackedScene).instantiate() as Level
	add_child(_level)
	await _wait(24)
	_player = _level.get_player()

func _test_scale_and_bounds() -> void:
	_check("viewport interno migrado a 640x360",
			get_viewport().get_visible_rect().size == Vector2(640.0, 360.0))
	_check("mapa y configuración usan tiles de 32 px", _level.config.tile_size == 32)
	_check("jugador conserva proporción 2x", _player.scale.is_equal_approx(Vector2(2.0, 2.0)))
	# Los OCHO valores acordados como base de diseño, no dos sueltos.
	#
	# Antes esto solo miraba velocidad y salto, así que los otros seis podían
	# desviarse sin que nada avisara. Si se cambian, se cambian aquí a la vez: es la
	# referencia con la que se colocan plataformas, gemas y distancias entre
	# obstáculos, y una física que se mueve en silencio invalida ese trabajo.
	var stats: PlayerStats = _player.stats
	_check("la física del personaje mantiene los valores base acordados",
			is_equal_approx(stats.move_speed, 200.0)
			and is_equal_approx(stats.acceleration, 1370.0)
			and is_equal_approx(stats.ground_friction, 2400.0)
			and is_equal_approx(stats.air_acceleration, 1400.0)
			and is_equal_approx(stats.turn_multiplier, 2.2)
			and is_equal_approx(stats.jump_height, 65.0)
			and is_equal_approx(stats.gravity, 2500.0)
			and is_equal_approx(stats.apex_hang_time, 0.2))
	_check("hay dos barreras laterales sólidas",
			get_tree().get_nodes_in_group(&"level_boundary").size() == 2)

## El mapa 1 oculta el TileMap y enseña una ilustración horneada. Por eso no basta
## con comprobar que existe una colisión: su borde superior tiene que coincidir con
## píxeles visibles. En particular, las plataformas de madera son one-way de 5 px;
## si el tronco queda una fila más abajo, el jugador parece caminar por el aire.
func _test_level1_authored_collision_alignment() -> void:
	var rows: PackedStringArray = _level.config.get_rows()
	var tile_size: int = _level.config.tile_size
	var tiles: AuthoredTerrainLayer = \
			_level.get_node_or_null("Tiles") as AuthoredTerrainLayer
	var terrain_sprite: Sprite2D = \
			_level.get_node_or_null("AuthoredTerrain") as Sprite2D
	var foreground_sprite: Sprite2D = \
			_level.get_node_or_null("AuthoredForeground") as Sprite2D
	if tiles == null or terrain_sprite == null or foreground_sprite == null \
			or terrain_sprite.texture == null or foreground_sprite.texture == null:
		_fail("el mapa 1 tiene TileMap y capas authored para auditar la colisión")
		return

	var terrain: Image = terrain_sprite.texture.get_image()
	var foreground: Image = foreground_sprite.texture.get_image()
	if terrain == null or foreground == null:
		_fail("las capas authored del mapa 1 permiten leer sus píxeles")
		return

	var platform_issues: PackedStringArray = PackedStringArray()
	var terrain_issues: PackedStringArray = PackedStringArray()
	var stone_coverage_issues: PackedStringArray = PackedStringArray()
	var air_issues: PackedStringArray = PackedStringArray()
	var platform_cells: int = 0

	for y: int in rows.size():
		for x: int in rows[y].length():
			var symbol: String = rows[y][x]
			var cell := Vector2i(x, y)

			if symbol == "=":
				platform_cells += 1
				var tile_data: TileData = tiles.get_cell_tile_data(cell)
				var visible_columns := _visible_columns_in_band(
						foreground, cell, tile_size, 0, 5)
				if tile_data == null \
						or tile_data.get_collision_polygons_count(0) == 0 \
						or not tile_data.is_collision_polygon_one_way(0, 0) \
						or visible_columns != tile_size:
					platform_issues.append("(%d,%d): visual %d/%d"
							% [x, y, visible_columns, tile_size])
				continue

			if symbol == "#" or symbol == "S":
				var above: String = "." if y == 0 else rows[y - 1][x]
				if above != "#" and above != "S" and above != "X":
					var visible_columns := _visible_columns_in_band(
							terrain, cell, tile_size, 0, 8)
					# Los remates orgánicos pueden estrecharse, pero nunca deben
					# desaparecer bajo una colisión de suelo.
					if visible_columns < tile_size / 2:
						terrain_issues.append("(%d,%d): %d/%d"
								% [x, y, visible_columns, tile_size])
				# LA INVARIANTE CONTRA LAS PAREDES INVISIBLES, y ahora en su forma
				# correcta: la colisión no puede salirse del dibujo.
				#
				# Antes esto se exigía como «cada celda S cubre sus 32×32 píxeles»,
				# que era la única forma de decirlo mientras la colisión fuese un
				# cuadrado fijo — y obligaba a renunciar al borde erosionado. Desde
				# que `AuthoredTerrainLayer` recorta el polígono de cada celda al
				# alfa real, la pregunta correcta es otra: no «¿está la celda
				# entera pintada?» sino «¿hay algún píxel con colisión y sin
				# dibujo?». Eso permite siluetas orgánicas y sigue prohibiendo lo
				# único que el jugador nota: chocar contra el aire.
				var over_air: int = _collision_pixels_over_air(
						tiles, terrain, cell, tile_size)
				if over_air > 0:
					stone_coverage_issues.append("(%d,%d): %d px"
							% [x, y, over_air])
				continue

			# La capa de terreno puede sobresalir unos píxeles sobre el suelo como
			# hierba o raíces. Fuera de esa franja, no puede rellenar aire ni fosos:
			# esos píxeles serían suelo visible sin su correspondiente colisión.
			var below: String = "." if y + 1 >= rows.size() else rows[y + 1][x]
			if below != "#" and below != "S" and below != "X" \
					and _cell_has_alpha(terrain, cell, tile_size):
				air_issues.append("(%d,%d,'%s')" % [x, y, symbol])

	_check("las 18 celdas de plataformas authored conservan colisión one-way",
			platform_cells == 18)
	_check("cada plataforma coincide horizontal y verticalmente con su colisión%s"
			% ("" if platform_issues.is_empty()
					else " (%s)" % ", ".join(platform_issues)),
			platform_issues.is_empty())
	_check("ningún borde de terreno sólido queda totalmente invisible%s"
			% ("" if terrain_issues.is_empty()
					else " (%s)" % ", ".join(terrain_issues)),
			terrain_issues.is_empty())
	_check("ninguna celda de terreno tiene colisión sobre píxeles sin dibujar%s"
			% ("" if stone_coverage_issues.is_empty()
					else " (%s)" % ", ".join(stone_coverage_issues)),
			stone_coverage_issues.is_empty())
	# Y que el recorte se esté aplicando de verdad. Sin esto, un fallo que dejara
	# `_cell_polygons` vacío daría verde en la comprobación de arriba solo porque el
	# horneado hubiese dejado de tallar: pasaría por el buen camino y por el malo.
	_check("el mapa 1 recorta la colisión de sus celdas expuestas (%d celdas)"
			% tiles.get_custom_cell_count(),
			tiles.get_custom_cell_count() > 0)
	_check("el terreno authored no pinta suelo en aire sin apoyo ni en fosos%s"
			% ("" if air_issues.is_empty()
					else " (%s)" % ", ".join(air_issues)),
			air_issues.is_empty())

func _visible_columns_in_band(image: Image, cell: Vector2i, tile_size: int,
		offset_y: int, band_height: int) -> int:
	var visible_columns: int = 0
	var top: int = cell.y * tile_size + offset_y
	for pixel_x: int in range(cell.x * tile_size, (cell.x + 1) * tile_size):
		var visible: bool = false
		for pixel_y: int in range(top, mini(top + band_height, image.get_height())):
			if image.get_pixel(pixel_x, pixel_y).a > 0.05:
				visible = true
				break
		if visible:
			visible_columns += 1
	return visible_columns

func _cell_has_alpha(image: Image, cell: Vector2i, tile_size: int) -> bool:
	for pixel_y: int in range(cell.y * tile_size, (cell.y + 1) * tile_size):
		for pixel_x: int in range(cell.x * tile_size, (cell.x + 1) * tile_size):
			if image.get_pixel(pixel_x, pixel_y).a > 0.05:
				return true
	return false

## Píxeles con colisión y SIN dibujo en una celda. Cero es lo correcto.
##
## Se lee la colisión que la celda tiene de verdad: si la capa le ha recortado un
## polígono propio se auditan sus rectángulos, y si no, la huella es el tile completo.
## Los dos caminos tienen que dar cero, y ese es el punto — la comprobación no puede
## depender de que el recorte exista, porque entonces desactivarlo la volvería verde.
func _collision_pixels_over_air(layer: AuthoredTerrainLayer, image: Image,
		cell: Vector2i, tile_size: int) -> int:
	var over_air: int = 0
	var polygons: Array = layer.get_alpha_polygons(cell)

	if polygons.is_empty():
		for pixel_y: int in range(cell.y * tile_size, (cell.y + 1) * tile_size):
			for pixel_x: int in range(cell.x * tile_size, (cell.x + 1) * tile_size):
				if image.get_pixel(pixel_x, pixel_y).a <= 0.05:
					over_air += 1
		return over_air

	var half: float = float(tile_size) * 0.5
	for polygon: PackedVector2Array in polygons:
		if polygon.is_empty():
			continue
		var minimum: Vector2 = polygon[0]
		var maximum: Vector2 = polygon[0]
		for point: Vector2 in polygon:
			minimum = Vector2(minf(minimum.x, point.x), minf(minimum.y, point.y))
			maximum = Vector2(maxf(maximum.x, point.x), maxf(maximum.y, point.y))
		var from_x: int = cell.x * tile_size + int(roundf(minimum.x + half))
		var to_x: int = cell.x * tile_size + int(roundf(maximum.x + half))
		var from_y: int = cell.y * tile_size + int(roundf(minimum.y + half))
		var to_y: int = cell.y * tile_size + int(roundf(maximum.y + half))
		for pixel_y: int in range(from_y, to_y):
			for pixel_x: int in range(from_x, to_x):
				if pixel_x < 0 or pixel_y < 0 \
						or pixel_x >= image.get_width() or pixel_y >= image.get_height():
					continue
				if image.get_pixel(pixel_x, pixel_y).a <= 0.05:
					over_air += 1
	return over_air

## El informe visual también detectó dos fallos que no dependen del mapa ASCII:
## el arco quedaba bajo el foreground y los cristales eran demasiado pequeños.
## Se dejan como contrato para que un cambio de escena no los reintroduzca.
func _test_level1_interactive_readability() -> void:
	var trails := _level.call(&"get_trail_system") as TrailSystem
	var foreground := _level.get_node_or_null("AuthoredForeground") as Sprite2D
	var entities := _level.get_node_or_null("Entities") as Node2D
	_check("el sendero se dibuja delante de terreno, vegetación y entidades "
			+ "(z sendero=%d, foreground=%d, entidades=%d)" % [
					-999 if trails == null else trails.z_index,
					-999 if foreground == null else foreground.z_index,
					-999 if entities == null else entities.z_index],
			trails != null and foreground != null and entities != null
			and trails.z_index > foreground.z_index
			and trails.z_index > entities.z_index)

	# Se mide el tamaño EN PANTALLA y la zona de recogida, no la escala de un nodo.
	#
	# La versión anterior comprobaba `sprite.scale >= 1.75` y daba verde con la gema
	# rota: se había escalado el Sprite dentro de la escena, pero el CollisionShape2D
	# es su HERMANO, no su hijo, así que la recogida se quedó en 10 px mientras el
	# dibujo pasaba a 20. La gema se veía el doble de grande de lo que se podía tocar
	# y la comprobación no se enteraba, porque miraba justo el nodo que sí había
	# cambiado. Comparar dibujo contra hitbox es lo único que cierra esa puerta.
	var crystals: Array = _level.call(&"get_crystals")
	var readable_crystals: int = 0
	var matched_hitboxes: int = 0
	for node: Variant in crystals:
		var crystal := node as Pickup
		if crystal == null:
			continue
		var sprite := crystal.get_node_or_null("Sprite") as Sprite2D
		var collision := crystal.get_node_or_null("Shape") as CollisionShape2D
		if sprite == null or sprite.texture == null or collision == null:
			continue
		var frame: Vector2 = sprite.texture.get_size() / Vector2(
				float(maxi(sprite.hframes, 1)), float(maxi(sprite.vframes, 1)))
		var drawn: Vector2 = (frame * sprite.global_scale).abs()
		var rectangle := collision.shape as RectangleShape2D
		if rectangle == null:
			continue
		var reachable: Vector2 = (rectangle.size * collision.global_scale).abs()
		# 18 px de ancho en pantalla: el tamaño original eran 10 y no se distinguían.
		if drawn.x >= 18.0 and drawn.y >= 18.0:
			readable_crystals += 1
		# La zona de recogida no puede ser más pequeña que lo que se ve. Un píxel de
		# tolerancia por el redondeo del atlas.
		if reachable.x >= drawn.x - 1.0 and reachable.y >= drawn.y - 1.0:
			matched_hitboxes += 1
	_check("los 7 cristales del mapa 1 se ven a tamaño ampliado",
			crystals.size() == 7 and readable_crystals == crystals.size())
	_check("la zona de recogida de cada cristal cubre lo que se dibuja",
			crystals.size() == 7 and matched_hitboxes == crystals.size())

func _test_key_and_chest() -> void:
	var keys: Array[Pickup] = []
	var chests: Array[Pickup] = []
	for pickup: Pickup in _level.get_pickups():
		if pickup.kind == Pickup.Kind.KEY:
			keys.append(pickup)
		elif pickup.kind == Pickup.Kind.BONUS:
			chests.append(pickup)
	_check("el nivel contiene exactamente una llave", keys.size() == 1)
	_check("el nivel contiene exactamente un cofre", chests.size() == 1)
	if keys.size() != 1 or chests.size() != 1:
		return

	var chest: Pickup = chests[0]
	chest.call(&"_on_body_entered", _player)
	_check("el cofre no abre sin llave", not chest.collected)

	var key: Pickup = keys[0]
	var start: Vector2 = _player.global_position
	_check("la llave nace en el camino abierto, junto al inicio",
			absf(key.global_position.y - start.y) <= 32.0
			and key.global_position.x > start.x
			and key.global_position.x - start.x <= 64.0)

	# No se invoca el callback a mano: se camina desde el spawn y la física debe
	# producir el solapamiento real. Así una llave encerrada tras el muro X vuelve
	# a fallar aunque siga existiendo en el árbol.
	Input.action_press(&"move_right", 1.0)
	for _frame: int in 40:
		await get_tree().physics_frame
		if key.collected:
			break
	Input.action_release(&"move_right")
	_check("la llave se recoge caminando desde el inicio, sin abrir el secreto",
			key.collected and GameManager.has_level_key())

	# Y QUE DEJE DE VERSE. Comprobar `collected` daba verde con la llave a la vista:
	# el estado era correcto —el HUD ya marcaba la llave— y el dibujo seguía en el
	# escenario, porque la llave no pinta su `Sprite` sino el nodo `Visual`, y al
	# recogerla solo se ocultaba el primero. Un objetivo cumplido que sigue en pantalla
	# le dice al jugador que no lo ha cumplido.
	var key_art: Array[CanvasItem] = []
	for art_name: String in ["Sprite", "Visual"]:
		var art := key.get_node_or_null(NodePath(art_name)) as CanvasItem
		if art != null:
			key_art.append(art)
	var key_still_drawn: bool = false
	for art: CanvasItem in key_art:
		if art.visible:
			key_still_drawn = true
	_check("la llave desaparece del escenario al recogerla",
			key_art.size() == 2 and not key_still_drawn)
	chest.call(&"_on_body_entered", _player)
	_check("la llave permite abrir el cofre", chest.collected)
	_check("abrir el cofre consume la llave", not GameManager.has_level_key())

func _test_checkpoint_snapshot() -> void:
	var fragments: Array[Pickup] = []
	for pickup: Pickup in _level.get_pickups():
		if pickup.kind == Pickup.Kind.FRAGMENT and not pickup.collected:
			fragments.append(pickup)
	if fragments.size() < 2:
		_fail("hay dos fragmentos para probar el checkpoint")
		return

	var before: Pickup = fragments[0]
	var after: Pickup = fragments[1]
	before.call(&"_on_body_entered", _player)
	GameManager.set_checkpoint(_player.global_position)
	EventBus.checkpoint_reached.emit(_player.global_position)
	var checkpoint_score: int = GameManager.level_score
	var checkpoint_fragments: int = GameManager.level_fragments

	after.call(&"_on_body_entered", _player)
	_check("la recogida posterior al checkpoint se registra", after.collected)
	_player.die(&"contact")
	await _wait(70)
	_check("lo recogido antes del checkpoint permanece recogido", before.collected)
	_check("lo recogido después del checkpoint reaparece", not after.collected)
	_check("puntuación y fragmentos vuelven a la fotografía del checkpoint",
			GameManager.level_score == checkpoint_score
			and GameManager.level_fragments == checkpoint_fragments)
	_check("el jugador obtiene gracia al reaparecer",
			float(_player.get(&"_invulnerable_timer")) > 0.0)

func _test_dead_enemy_is_harmless() -> void:
	var enemy: Enemy = null
	for child: Node in _level.get_node("Entities").get_children():
		if child is Enemy and not (child is BossTurtle):
			enemy = child as Enemy
			break
	if enemy == null:
		_fail("hay un enemigo para probar su muerte")
		return
	enemy.revive()
	enemy.kill()
	var hitbox: Area2D = enemy.get_node("Hitbox") as Area2D
	_check("la caja de daño se apaga en el instante de morir",
			enemy.dead and hitbox.collision_layer == 0)
	_check("el jugador ignora la hitbox de un enemigo muerto",
			not bool(_player.call(&"_is_active_hazard", hitbox)))

func _test_trail_surface() -> void:
	var trails: TrailSystem = _level.get_trail_system()
	trails.clear_all()
	var origin: Vector2 = _player.global_position + Vector2(96.0, -96.0)
	var created: bool = trails.create_trail(origin, 1)
	await _wait(12)
	_check("se crea un arco de prueba", created and not trails.get_trails().is_empty())
	if trails.get_trails().is_empty():
		return
	var trail: Trail = trails.get_trails()[0]
	var oriented: int = 0
	var max_gap: float = 0.0
	for i: int in trail.segments.size():
		var shape: CollisionShape2D = trail.segments[i].get_node("Shape") as CollisionShape2D
		if absf(shape.rotation) > 0.02:
			oriented += 1
		if i > 0:
			max_gap = maxf(max_gap, trail.segments[i].global_position.distance_to(
					trail.segments[i - 1].global_position))
	_check("los segmentos siguen la tangente del arco", oriented >= 4)
	_check("la superficie solapa incluso en la máxima curvatura", max_gap <= 25.0)

	var first: TrailSegment = trail.segments[0]
	_player.global_position = first.global_position + Vector2(0.0, -42.0)
	_player.velocity = Vector2.ZERO
	await _wait(16)
	var start_x: float = _player.global_position.x
	Input.action_press(&"move_right")
	await _wait(24)
	Input.action_release(&"move_right")
	_check("el jugador avanza por la curva sin atravesarla",
			_player.global_position.x > start_x + 12.0
			and _player.global_position.y < first.global_position.y + 24.0)
	_check("el sendero sigue reconocido como suelo tras caminar",
			_player.is_on_floor() and _player.is_standing_on_trail())

func _test_safe_respawn() -> void:
	var preferred: Vector2 = _player.global_position
	var enemy: Enemy = null
	for child: Node in _level.get_node("Entities").get_children():
		if child is Enemy:
			enemy = child as Enemy
			break
	if enemy == null:
		_fail("hay enemigo para ocupar el respawn")
		return
	enemy.revive()
	enemy.global_position = preferred
	var safe: Vector2 = _level.get_safe_respawn_position(preferred)
	_check("un respawn ocupado selecciona una posición alternativa",
			not safe.is_equal_approx(preferred))
	_check("la alternativa queda dentro de los límites",
			safe.x > 0.0 and safe.x < _level.get_size_px().x)

func _test_moving_platform_transition() -> void:
	await _open_level(6)
	var platforms: Array[MovingPlatform] = _level.get_platforms()
	_check("el nivel de plataformas contiene plataformas móviles", not platforms.is_empty())
	if platforms.is_empty():
		return
	var platform: MovingPlatform = platforms[0]
	var trails: TrailSystem = _level.get_trail_system()
	var origin: Vector2 = platform.global_position + Vector2(-144.0, 22.0)
	var created: bool = trails.create_trail(origin, 1)
	await _wait(12)
	if not created or trails.get_trails().is_empty():
		_fail("se crea un sendero junto a la plataforma móvil")
		return
	var trail: Trail = trails.get_trails()[0]
	var launch: TrailSegment = trail.segments[trail.segments.size() - 1]
	_player.global_position = launch.global_position + Vector2(0.0, -42.0)
	_player.velocity = Vector2.ZERO
	await _wait(16)

	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	await _wait(24)
	Input.action_release(&"move_right")
	await _wait(20)

	var tiles: TileMapLayer = _level.get_node("Tiles") as TileMapLayer
	var camera: Camera2D = _level.get_node("Camera") as Camera2D
	_check("el salto sendero-plataforma no pierde el estado del nivel",
			is_instance_valid(_level) and tiles.visible
			and not tiles.get_used_cells().is_empty()
			and _level.get_node("Entities").get_child_count() > 0)
	_check("jugador, cámara y plataforma conservan posiciones finitas",
			_player.global_position.is_finite()
			and camera.global_position.is_finite()
			and platform.global_position.is_finite())

func _test_boss_defeat_contract() -> void:
	var boss: BossTurtle = (load("res://scenes/bosses/boss_turtle.tscn") as PackedScene
			).instantiate() as BossTurtle
	add_child(boss)
	await _wait(2)
	boss.set_physics_process(false)

	var segment: TrailSegment = (load("res://scenes/trails/trail_segment.tscn") as PackedScene
			).instantiate() as TrailSegment
	add_child(segment)
	await _wait(2)
	segment.falling = true
	for _i: int in boss.max_health:
		boss.vulnerable = true
		boss.hit_by_trail(segment)
	_check("el jefe recibe todos los impactos y llega a cero",
			boss.health == 0 and boss.dead)
	var hitbox: Area2D = boss.get_node("Hitbox") as Area2D
	_check("el jefe derrotado deja de hacer daño", hitbox.collision_layer == 0)
	segment.queue_free()
	boss.queue_free()
	await _wait(3)

func _test_visual_ui() -> void:
	_level.queue_free()
	_level = null
	await _wait(5)
	var root: Node = (load("res://scenes/ui/title_screen.tscn") as PackedScene).instantiate()
	add_child(root)
	await _wait(8)
	var title: TitleScreen = root.get_node("TitleScreen") as TitleScreen
	_check("la portada incluye una escena pixel-art animada",
			title.get_children().any(func(node: Node) -> bool: return node is TitleBackdrop))
	var select: LevelSelect = root.get_node("LevelSelect") as LevelSelect
	title.visible = false
	select.open()
	await _wait(4)
	_check("el selector genera una miniatura distinta por nivel",
			_count_type(select, &"LevelThumbnail") == GameManager.sequence.size())
	root.queue_free()

func _count_type(node: Node, type_name: StringName) -> int:
	var count: int = 1 if node.get_class() == String(type_name) else 0
	if type_name == &"LevelThumbnail" and node is LevelThumbnail:
		count = 1
	for child: Node in node.get_children():
		count += _count_type(child, type_name)
	return count

## Interruptor y puerta: que la puerta bloquee antes y deje pasar después.
##
## Lo que se comprueba de verdad es que la puerta SEA sólida al empezar. Una puerta que
## nace abierta no rompe nada visible —el jugador pasa y no se entera—, así que el puzle
## desaparecería en silencio y ninguna captura lo delataría.
func _test_switch_and_door() -> void:
	var switches: Array = get_tree().get_nodes_in_group(&"crystal_switch")
	var doors: Array = get_tree().get_nodes_in_group(&"gate_door")
	_check("el mapa 1 tiene interruptor y puerta",
			not switches.is_empty() and not doors.is_empty())
	if switches.is_empty() or doors.is_empty():
		return

	var switch: CrystalSwitch = switches[0] as CrystalSwitch
	var door: GateDoor = doors[0] as GateDoor
	var shape: CollisionShape2D = door.get_node_or_null("Shape") as CollisionShape2D
	_check("la puerta bloquea antes de activar el interruptor",
			not door.opened and shape != null and not shape.disabled)
	_check("el interruptor no está en la capa que mata al jugador",
			switch.collision_layer & 4 == 0
			and switch.collision_layer & BreakableBlock.DESTRUCTIBLE_LAYER != 0)

	switch.kill()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("golpear el interruptor lo activa", switch.activated)
	_check("y abre la puerta", door.opened and shape != null and shape.disabled)

## La liana: que se agarre en el aire, que NO se agarre caminando, y que se suelte.
##
## La segunda es la que evita el enganche accidental: rozar una liana en mitad de una
## carrera y quedarse pegado se lee como un fallo del control, no como una mecanica.
## Y la tercera es la que impide que el nivel se atasque: el agarre sustituye al bucle
## normal del jugador, asi que una liana de la que no se pueda salir deja la partida
## muerta con el personaje vivo.
func _test_vine() -> void:
	await _wait(60)
	var vines: Array = get_tree().get_nodes_in_group(&"vine")
	_check("el mapa 1 tiene una liana", not vines.is_empty())
	if vines.is_empty():
		return
	var vine: Node2D = vines[0] as Node2D

	# Caminando por el suelo no engancha. La liana llega hasta el suelo justamente para
	# que este caso exista: si solo colgase en alto, el guardia de `is_on_floor` nunca
	# se ejercitaria y el enganche accidental aparecería el dia que alguien baje una.
	# Se ENTRA CAMINANDO, no se teletransporta dentro: al aparecer de golpe en una
	# celda el motor aun no ha resuelto el suelo, `is_on_floor` es falso durante ese
	# frame y la liana engancharia con razon. Lo que hay que probar es lo que hace el
	# jugador de verdad, que es llegar andando.
	_player.global_position = vine.global_position - Vector2(40.0, 0.0)
	_player.velocity = Vector2.ZERO
	await _wait(24)
	# Se confirma que de verdad esta de pie antes de andar. Sin esto, un punto de
	# partida mal elegido —dentro del terreno, o sobre un foso— haria fallar la prueba
	# por un motivo que no tiene nada que ver con la liana.
	_check("el jugador arranca de pie junto a la liana", _player.is_on_floor())
	Input.action_press(&"move_right", 1.0)
	for _frame: int in 40:
		await get_tree().physics_frame
		if _player.is_on_vine():
			break
	Input.action_release(&"move_right")
	_check("caminar junto a una liana no engancha (x %+.0f)"
			% (_player.global_position.x - vine.global_position.x),
			not _player.is_on_vine())

	# Cayendo sobre ella, si.
	_player.global_position = vine.global_position + Vector2(0.0, -46.0)
	_player.velocity = Vector2(0.0, 60.0)
	for _frame: int in 40:
		await get_tree().physics_frame
		if _player.is_on_vine():
			break
	_check("caer sobre la liana la agarra", _player.is_on_vine())
	if not _player.is_on_vine():
		return
	_check("colgado no se cae", is_zero_approx(_player.velocity.y))

	# Se suelta desde ARRIBA del todo para que quede aire debajo: si se soltase a ras
	# de suelo aterrizaria en el mismo frame y no se veria si la gravedad ha vuelto.
	_player.global_position.y = vine.global_position.y - 60.0
	_player.release_vine()
	await get_tree().physics_frame
	_check("se puede soltar la liana", not _player.is_on_vine())
	await _wait(3)
	# Si el bucle normal no se reanudase, el jugador quedaria flotando para siempre.
	_check("al soltarse vuelve la gravedad", _player.velocity.y > 0.0)

	# Se devuelve al inicio: las pruebas siguientes usan al jugador y no deben
	# heredarlo colgando ni cayendo por un foso.
	_player.global_position = _player.get_spawn_position()
	_player.velocity = Vector2.ZERO
	await _wait(20)

## La corriente ascendente: que suba, que tenga techo y que se APAGUE al salir.
##
## Lo tercero es lo que puede arruinar una partida. El empuje vive en el jugador, no en
## el área, así que si alguna ruta de salida no lo limpia el jugador se queda flotando
## para siempre y el nivel deja de poder terminarse. Se comprueba explícitamente.
func _test_air_current() -> void:
	await _wait(60)
	var currents: Array = get_tree().get_nodes_in_group(&"air_current")
	_check("el mapa 1 tiene una corriente ascendente", not currents.is_empty())
	if currents.is_empty():
		return

	var current: Node2D = currents[0] as Node2D
	_player.global_position = current.global_position + Vector2(0.0, -4.0)
	_player.velocity = Vector2(0.0, 60.0)
	var rise: float = 0.0
	for _frame: int in 40:
		await get_tree().physics_frame
		rise = minf(rise, _player.velocity.y)
	_check("dentro de la corriente el jugador asciende (%.0f px/s)" % rise, rise < 0.0)
	_check("el ascenso tiene tope y no dispara al jugador",
			absf(rise) <= AirCurrent.MAX_RISE + 1.0)

	# Fuera de la corriente el empuje tiene que desaparecer.
	_player.global_position = _level.get_player().get_spawn_position()
	_player.velocity = Vector2.ZERO
	await _wait(20)
	_check("al salir de la corriente el empuje se apaga",
			is_zero_approx(_player.lift_force))

## El bloque rompible: que lo rompa el sendero y que NO mate al jugador.
##
## Lo segundo es la comprobación que de verdad importa. Lo cómodo al implementarlo era
## ponerle la hitbox en la capa de los enemigos, porque es la que ya mira el área de daño
## del sendero — y esa misma capa la vigila la hurtbox del jugador, así que tocar el
## bloque lo mataría. Vive en una capa propia y esto lo fija: si alguien la mueve a la de
## enemigos para «simplificar», salta aquí y no en la cara del jugador.
func _test_breakable_block() -> void:
	var blocks: Array = get_tree().get_nodes_in_group(&"breakable_block")
	_check("el mapa 1 tiene un bloque rompible", not blocks.is_empty())
	if blocks.is_empty():
		return
	var block: BreakableBlock = blocks[0] as BreakableBlock
	var hitbox: Area2D = block.get_node_or_null("Hitbox") as Area2D
	_check("el bloque es sólido antes de romperse",
			block.collision_layer & 1 != 0 and not block.broken)
	_check("el bloque NO está en la capa que mata al jugador",
			hitbox != null and hitbox.collision_layer & 4 == 0
			and hitbox.collision_layer & BreakableBlock.DESTRUCTIBLE_LAYER != 0)

	# Y que el sendero mire esa capa: sin esto el bloque sería indestructible y
	# bloquearía la ruta que esconde.
	var segment_scene: PackedScene = load(
			"res://scenes/trails/trail_segment.tscn") as PackedScene
	var probe_segment: Node = segment_scene.instantiate()
	var damage: Area2D = probe_segment.get_node_or_null("Damage") as Area2D
	_check("el daño del sendero alcanza a los destructibles",
			damage != null
			and damage.collision_mask & BreakableBlock.DESTRUCTIBLE_LAYER != 0)
	probe_segment.free()

	block.kill()
	_check("el derrumbe rompe el bloque", block.broken)

## El orden de capas del escenario, de atrás hacia delante.
##
## Es correcto hoy, y esta comprobación existe para que siga siéndolo. Ninguna de estas
## capas declara su z-index cerca de las otras —unas están en la escena, otra la fija
## `level.gd` en tiempo de carga— así que es de las cosas que se rompen tocando algo que
## parecía no tener nada que ver, y el síntoma es sutil: vegetación tapando al jugador,
## o el sendero desapareciendo detrás de una rama.
##
## La regla del encargo que sujeta el orden: el primer plano NO puede tapar al personaje,
## y el sendero —que es la acción del jugador— va por delante de todo.
func _test_layer_order() -> void:
	var layers: Array = [
		["BackDecorTiles", -10], ["DecorTiles", -5],
		["AuthoredTerrain", 0], ["AuthoredForeground", 4],
		["Entities", 5], ["TrailSystem", 50],
	]
	var wrong: PackedStringArray = PackedStringArray()
	var previous: int = -1000
	for entry: Variant in layers:
		var pair: Array = entry as Array
		var node: CanvasItem = _level.get_node_or_null(NodePath(pair[0])) as CanvasItem
		if node == null:
			wrong.append("falta %s" % pair[0])
			continue
		if node.z_index != int(pair[1]):
			wrong.append("%s z=%d (esperado %d)" % [pair[0], node.z_index, pair[1]])
		if node.z_index < previous:
			wrong.append("%s va por detrás de la capa anterior" % pair[0])
		previous = node.z_index
	_check("las capas del escenario van de fondo a primer plano%s"
			% ("" if wrong.is_empty() else " (%s)" % ", ".join(wrong)),
			wrong.is_empty())

	# Y las dos reglas que de verdad importan al jugar.
	var foreground: CanvasItem = _level.get_node_or_null("AuthoredForeground") as CanvasItem
	var entities: CanvasItem = _level.get_node_or_null("Entities") as CanvasItem
	var trails: CanvasItem = _level.call(&"get_trail_system") as CanvasItem
	_check("la vegetación de primer plano no tapa al personaje",
			foreground != null and entities != null
			and foreground.z_index < entities.z_index)
	_check("el sendero se dibuja por delante de todo",
			trails != null and entities != null
			and trails.z_index > entities.z_index)

## La cuadrícula no se lee: ni costura en los bordes de celda, ni repetición cada 32 px.
##
## «Que el jugador no detecte la cuadrícula» suena a juicio estético, pero se deja medir
## con dos preguntas concretas, que son las dos formas en que una rejilla se delata:
##
##   COSTURA. Si el salto de color entre dos columnas vecinas es más brusco justo en los
##   múltiplos de 32 que en cualquier otro sitio, se ve la línea donde acaba una celda y
##   empieza la siguiente. Es lo que pasaba cuando cada tile se dibujaba por su cuenta.
##
##   REPETICIÓN. Si la columna x se parece a la x+32 mucho más que a la x+31 o la x+33,
##   el terreno es el mismo dibujo estampado, y el ojo encadena el patrón aunque no sepa
##   decir por qué.
##
## Se comparan contra un control tomado del mismo mapa, no contra un umbral inventado:
## lo que importa no es cuánto contraste hay, sino si se concentra en la rejilla.
func _test_grid_is_not_readable() -> void:
	var seams: PackedStringArray = PackedStringArray()
	var patterns: PackedStringArray = PackedStringArray()
	for level: int in range(1, 10):
		var path: String = "res://assets/generated/level_%02d_terrain.png" % level
		if not ResourceLoader.exists(path):
			continue
		var texture: Texture2D = load(path) as Texture2D
		if texture == null:
			continue
		var image: Image = texture.get_image()
		if image == null:
			continue

		var on_grid: float = _column_contrast(image, 32, 0)
		var off_grid: float = _column_contrast(image, 32, 16)
		if on_grid > off_grid * 1.3 and off_grid > 0.0:
			seams.append("nivel %d: %.1f vs %.1f" % [level, on_grid, off_grid])

		var repeat: float = _column_difference(image, 32)
		var control: float = minf(_column_difference(image, 31),
				_column_difference(image, 33))
		if repeat < control * 0.7:
			patterns.append("nivel %d: %.1f vs %.1f" % [level, repeat, control])

	_check("ningún mapa marca una costura en los bordes de celda%s"
			% ("" if seams.is_empty() else " (%s)" % ", ".join(seams)),
			seams.is_empty())
	_check("ningún mapa repite su dibujo cada 32 px%s"
			% ("" if patterns.is_empty() else " (%s)" % ", ".join(patterns)),
			patterns.is_empty())

## Salto medio de color entre columnas vecinas, mirando solo las que caen en
## `x % tile == offset`. Se ignoran los píxeles transparentes: el borde del alfa es un
## contraste enorme que no tiene nada que ver con la rejilla.
func _column_contrast(image: Image, tile: int, offset: int) -> float:
	var total: float = 0.0
	var samples: int = 0
	var x: int = maxi(offset, 1)
	while x < image.get_width():
		if x % tile == offset:
			for y: int in range(0, image.get_height(), 4):
				var left: Color = image.get_pixel(x - 1, y)
				var right: Color = image.get_pixel(x, y)
				if left.a < 0.95 or right.a < 0.95:
					continue
				total += absf(left.r - right.r) + absf(left.g - right.g) \
						+ absf(left.b - right.b)
				samples += 1
		x += 1
	return 0.0 if samples == 0 else total / float(samples) * 100.0

## Diferencia media entre cada columna y la que está `lag` píxeles a su derecha.
func _column_difference(image: Image, lag: int) -> float:
	var total: float = 0.0
	var samples: int = 0
	for x: int in range(0, image.get_width() - lag, 7):
		for y: int in range(0, image.get_height(), 4):
			var here: Color = image.get_pixel(x, y)
			var there: Color = image.get_pixel(x + lag, y)
			if here.a < 0.95 or there.a < 0.95:
				continue
			total += absf(here.r - there.r) + absf(here.g - there.g) \
					+ absf(here.b - there.b)
			samples += 1
	return 0.0 if samples == 0 else total / float(samples) * 100.0

## Ningún recurso de texto puede empezar con BOM.
##
## Godot escribe sus `.tres` y `.tscn` en UTF-8 SIN marca de orden de bytes, y su parser
## falla en la línea 1 si la encuentra: «Parse Error: Expected '['».
##
## ESTO NO ES HIPOTÉTICO. Pasó al preparar la v23: tres recursos —las estadísticas del
## jugador y dos de enemigos— quedaron con BOM al editarlos desde PowerShell, donde
## `Set-Content -Encoding utf8` lo añade siempre. Lo cazó el EXPORT, no las pruebas: las
## 960 comprobaciones de aquel momento pasaron en verde con el proyecto en un estado que
## no se podía empaquetar. Tres bytes invisibles al principio de un archivo no los ve
## nadie leyendo un diff.
func _test_text_resources_have_no_bom() -> void:
	var offenders: PackedStringArray = PackedStringArray()
	for root: String in ["res://resources", "res://scenes", "res://localization"]:
		_scan_for_bom(root, offenders)
	_check("ningún recurso de texto empieza con BOM%s"
			% ("" if offenders.is_empty() else " (%s)" % ", ".join(offenders)),
			offenders.is_empty())

func _scan_for_bom(path: String, offenders: PackedStringArray) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		var full: String = path.path_join(entry)
		if dir.current_is_dir():
			_scan_for_bom(full, offenders)
		elif entry.get_extension() in ["tres", "tscn", "csv", "cfg"]:
			var file: FileAccess = FileAccess.open(full, FileAccess.READ)
			if file != null:
				var head: PackedByteArray = file.get_buffer(3)
				file.close()
				if head.size() == 3 and head[0] == 0xEF and head[1] == 0xBB \
						and head[2] == 0xBF:
					offenders.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()

## La seta elástica: que impulse de verdad y que impulse MÁS que un salto.
##
## Lo segundo es lo que la justifica. Si el rebote no supera al salto, el elemento no
## abre nada que no estuviese ya abierto y solo es un adorno con sonido.
func _test_bounce_shroom() -> void:
	await _wait(90)
	var shrooms: Array = get_tree().get_nodes_in_group(&"bounce_shroom")
	_check("el mapa 1 tiene una seta elástica", not shrooms.is_empty())
	if shrooms.is_empty():
		return

	var shroom: Node2D = shrooms[0] as Node2D
	_player.global_position = shroom.global_position + Vector2(0.0, -40.0)
	_player.velocity = Vector2(0.0, 40.0)
	var launch: float = 0.0
	for _frame: int in 60:
		await get_tree().physics_frame
		if _player.velocity.y < -10.0:
			launch = _player.velocity.y
			break
	_check("caer sobre la seta impulsa hacia arriba (%.0f px/s)" % launch, launch < 0.0)
	_check("el impulso supera al salto normal",
			absf(launch) > absf(_player.stats.get_jump_velocity()))
	_check("la seta no mata al jugador", not _player.is_dead())

## La habilidad del Guardián: que exista, que esté traducida y —lo importante— que NO
## toque el alcance.
##
## El ticket proponía «salta más alto» y es justo el modificador prohibido: los niveles
## están medidos contra 72 px efectivos y un desnivel de 2 celdas se supera por 8. Un
## personaje con más salto llegaría a sitios que el diseño da por inalcanzables y
## `reach_probe` dejaría de decir la verdad. Esta comprobación es la que impide que
## alguien lo añada más adelante sin darse cuenta.
func _test_character_ability() -> void:
	var ability: Dictionary = AppearanceCatalog.ability_of(
			AppearanceCatalog.CHARACTER_GUARDIAN)
	_check("el Guardián del Bosque tiene habilidad declarada", not ability.is_empty())
	if ability.is_empty():
		return
	var description: StringName = ability["description_key"] as StringName
	_check("la habilidad del Guardián está traducida", tr(description) != String(description))

	var forbidden: PackedStringArray = PackedStringArray()
	for id: StringName in AppearanceCatalog.ABILITIES:
		var data: Dictionary = AppearanceCatalog.ABILITIES[id] as Dictionary
		for field: String in ["jump_height", "jump_scale", "gravity", "trail_length",
				"trail_segments", "move_speed"]:
			if data.has(field):
				forbidden.append("%s.%s" % [id, field])
	_check("ninguna habilidad modifica salto, gravedad ni alcance del arco%s"
			% ("" if forbidden.is_empty() else " (%s)" % ", ".join(forbidden)),
			forbidden.is_empty())

## El epílogo del mundo: que exista la pantalla, que los textos estén traducidos y que
## NO se interponga en un nivel normal.
##
## Lo último es lo que puede arruinar una partida: una escena que se cuele al terminar
## cualquier nivel es una interrupción cada pocos minutos, y una que se quede abierta sin
## salida deja al jugador sin poder avanzar. Por eso se comprueban las dos caras.
func _test_boss_epilogue() -> void:
	var story: StoryScreen = _level.get_node_or_null("StoryScreen") as StoryScreen
	_check("el nivel hospeda la pantalla de historia para los epílogos", story != null)
	_check("el nivel 1 no es arena de jefe, así que no le toca epílogo",
			not _level.config.is_boss_arena)

	var results: ResultsPanel = _level.call(&"get_results_panel") as ResultsPanel
	_check("hay epílogo declarado para el bosque",
			results != null and ResultsPanel.EPILOGUES.has(&"forest"))
	if results == null or not ResultsPanel.EPILOGUES.has(&"forest"):
		return

	# Las claves tienen que estar traducidas: `tr()` devuelve la clave tal cual cuando
	# falta la fila, así que un olvido en el CSV se vería en pantalla como
	# "EPILOGUE_FOREST_1" y ninguna comprobación de "hay texto" lo notaría.
	var chapter: Dictionary = ResultsPanel.EPILOGUES[&"forest"] as Dictionary
	var untranslated: PackedStringArray = PackedStringArray()
	for list_name: String in ["pages", "pages_nia"]:
		for key: Variant in chapter[list_name] as Array:
			var id: StringName = key as StringName
			if tr(id) == String(id):
				untranslated.append(String(id))
	_check("los textos del epílogo del bosque están traducidos%s"
			% ("" if untranslated.is_empty() else " (%s)" % ", ".join(untranslated)),
			untranslated.is_empty())

## Pisotón: derrota al que lo admite, rebota, y NO se lo aplica a quien no lo admite.
##
## Se deja caer al jugador de verdad en lugar de llamar al método a mano. Es la misma
## razón por la que la llave se recoge caminando: lo que falla en una mecánica de
## contacto es el margen y la geometría, y llamando a la función esos dos no se prueban.
func _test_stomp() -> void:
	# La invulnerabilidad de la reaparición bloquea el contacto, y las pruebas
	# anteriores han matado y revivido al jugador. Sin esta espera el pisotón no se
	# intentaría siquiera y el fallo apuntaría al sitio equivocado.
	await _wait(90)

	var target: Enemy = null
	var protected: Enemy = null
	for node: Node in _level.get_node("Entities").get_children():
		if not (node is Enemy) or (node as Enemy).dead:
			continue
		var enemy: Enemy = node as Enemy
		if enemy.is_stompable() and target == null:
			target = enemy
		elif not enemy.is_stompable() and protected == null:
			protected = enemy
	_check("el mapa 1 tiene enemigos pisables y no pisables",
			target != null and protected != null)
	if target == null:
		return

	# El aviso existe SOLO en los pisables. Es la mitad que faltaba del ticket: sin él,
	# activar la mecánica en un enemigo nuevo obligaría al jugador a descubrirlo
	# muriendo, y un golpe mata.
	_check("los enemigos pisables llevan aviso y los demás no",
			target.get_node_or_null("StompMarker") != null
			and (protected == null or protected.get_node_or_null("StompMarker") == null))

	_player.global_position = target.global_position + Vector2(0.0, -56.0)
	_player.velocity = Vector2(0.0, 30.0)
	var bounce: float = 0.0
	for _frame: int in 60:
		await get_tree().physics_frame
		if target.dead:
			bounce = _player.velocity.y
			break
	_check("caer sobre un enemigo pisable lo derrota", target.dead)
	_check("pisar impulsa hacia arriba (%.0f px/s)" % bounce, bounce < 0.0)
	_check("pisar no mata al jugador", not _player.is_dead())
	# Y la regla que protege el diseño de alturas: el rebote no puede llegar más alto
	# que un salto, o pisar sería un atajo para alcanzar lo que no se debe alcanzar.
	_check("el rebote no supera al salto normal",
			absf(bounce) < absf(_player.stats.get_jump_velocity()))

func _wait(frames: int) -> void:
	for _i: int in frames:
		await get_tree().physics_frame

func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("[ OK ] %s" % label)
	else:
		_failures += 1
		print("[FALLO] %s" % label)

func _fail(label: String) -> void:
	_check(label, false)
