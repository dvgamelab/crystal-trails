extends Node

var checks := 0
var failures := 0

func _ready() -> void:
	await get_tree().process_frame
	var world := load("res://resources/levels/world_ice.tres") as LevelSequence
	_check(world != null, "secuencia del mundo 2 cargada")
	if world == null:
		_finish()
		return
	_check(world.world_id == &"ice", "identidad de mundo")
	_check(world.size() == 10, "diez niveles completos")
	var ids: Dictionary = {}
	for i in world.size():
		var config := world.get_level(i)
		_check(config != null, "configuración %d existe" % (i + 1))
		if config == null:
			continue
		_check(config.world_id == &"ice", "nivel %d pertenece a hielo" % (i + 1))
		_check(not ids.has(config.level_id), "id único %s" % config.level_id)
		ids[config.level_id] = true
		_check(ResourceLoader.exists(config.tileset_path), "tileset de %s" % config.level_id)
		_check(ResourceLoader.exists(config.background_path), "fondo de %s" % config.level_id)
		var issues := config.validate_collectibles()
		_check(issues.is_empty(), "%s coleccionables accesibles: %s" % [
			config.level_id, ", ".join(issues)])
	# CADA MAPA TIENE QUE SER OTRO SITIO, que es el fondo del ticket: los nueve
	# compartían una escalera diagonal idéntica —mismas filas, mismo inicio, misma
	# meta— y solo cambiaban los enemigos y el glifo de la plataforma.
	#
	# Se compara la SILUETA, o sea la fila del primer sólido de cada columna, porque es
	# lo que el jugador percibe como un lugar distinto. Contar entidades no serviría:
	# los mapas viejos tenían enemigos distintos y aun así eran el mismo nivel.
	var profiles: Array = []
	var profile_ids: Array = []
	for i in world.size():
		var config := world.get_level(i)
		if config == null or config.is_boss_arena:
			continue
		profiles.append(_silhouette(config))
		profile_ids.append(String(config.level_id))
	var twins: Array[String] = []
	for a in profiles.size():
		for b in range(a + 1, profiles.size()):
			var same: float = _silhouette_similarity(profiles[a], profiles[b])
			if same > 0.7:
				twins.append("%s~%s %d%%" % [
						profile_ids[a], profile_ids[b], int(same * 100.0)])
	_check(twins.is_empty(), "cada mapa jugable tiene su propia silueta%s" % (
			"" if twins.is_empty() else " (gemelos: %s)" % ", ".join(twins)))

	_check(world.get_level(0).friction_multiplier < 0.5, "la inercia se enseña primero")
	_check("I" in world.get_level(1).map, "el nivel 12 introduce hielo frágil")
	_check(world.get_level(2).gust_force > 0.0, "el nivel 13 introduce ventisca")
	_check("q" in world.get_level(3).map, "el nivel 14 introduce carámbanos")
	_check(world.get_level(4).cold_rate > 0.0 and "r" in world.get_level(4).map,
			"el nivel 15 combina frío con refugios")
	_check("y" in world.get_level(5).map, "enemigo saltador exclusivo")
	_check("u" in world.get_level(6).map, "espíritu de hielo exclusivo")
	_check(world.get_level(9).is_boss_arena and "Y" in world.get_level(9).map,
			"arena final y jefe Yeti")
	for path in [
		"res://assets/enemies/ice_world/frost_hopper.png",
		"res://assets/enemies/ice_world/ice_wisp.png",
		"res://assets/enemies/ice_world/yeti.png",
		"res://assets/audio/music/theme_ice.wav",
		"res://assets/audio/music/theme_ice_boss.wav",
	]:
		_check(ResourceLoader.exists(path), "recurso exportable %s" % path)
	_test_ice_enemy_collision_layers()
	await _test_configurable_ice_hazards()
	var ice_image := (load("res://assets/tilesets/ice_tiles.png") as Texture2D).get_image()
	_check(ice_image.get_size() == Vector2i(256, 448),
			"atlas helado completo de 8×14")
	var transparent := 0
	for y in range(9 * 32, 10 * 32):
		for x in ice_image.get_width():
			if ice_image.get_pixel(x, y).a < 0.05:
				transparent += 1
	_check(transparent > 5000,
			"carámbanos y remates helados conservan alfa (%d píxeles)" % transparent)
	await _instantiate_level(world.get_level(0))
	await _instantiate_level(world.get_level(9))
	_finish()

## El cuerpo cinemático solo sirve para mover al enemigo contra el terreno: no
## debe formar parte del propio mundo. El daño vive en Hitbox, en la capa enemy.
## Si el cuerpo cae por defecto en layer 1, el jugador choca con él como con una
## pared y TrailSystem lo detecta como terreno antes de que el arco pueda dañarlo.
func _test_ice_enemy_collision_layers() -> void:
	for path: String in [
		"res://scenes/enemies/frost_hopper.tscn",
		"res://scenes/enemies/ice_wisp.tscn",
		"res://scenes/bosses/boss_yeti.tscn",
	]:
		var packed := load(path) as PackedScene
		var enemy: CharacterBody2D = null
		if packed != null:
			enemy = packed.instantiate() as CharacterBody2D
		_check(enemy != null, "%s instancia cuerpo enemigo" % path.get_file())
		if enemy == null:
			continue
		_check(enemy.collision_layer == 0,
				"%s no se registra como geometría del mundo" % path.get_file())
		var hitbox := enemy.get_node_or_null("Hitbox") as Area2D
		_check(hitbox != null and hitbox.collision_layer == 4,
				"%s conserva el daño en la capa enemy" % path.get_file())
		enemy.free()


func _test_configurable_ice_hazards() -> void:
	var fragile_scene := load("res://scenes/levels/fragile_ice_platform.tscn") as PackedScene
	var fragile := fragile_scene.instantiate() as FragileIcePlatform
	fragile.enabled = false
	add_child(fragile)
	await get_tree().physics_frame
	fragile.call(&"_physics_process", 1.0)
	_check(not bool(fragile.get("_falling")),
			"el hielo frágil puede desactivarse desde el editor")
	fragile.enabled = true
	fragile.warning_time = 0.05
	fragile.regenerate_automatically = true
	fragile.regeneration_delay = 0.05
	fragile.set("_timer", 0.01)
	fragile.call(&"_physics_process", 0.02)
	_check(bool(fragile.get("_falling")),
			"el hielo frágil anticipa y entra en caída")
	fragile.call(&"_physics_process", 0.06)
	_check(not bool(fragile.get("_falling")),
			"el hielo frágil admite regeneración configurable")
	fragile.queue_free()
	await get_tree().process_frame

	var icicle_scene := load("res://scenes/levels/falling_icicle.tscn") as PackedScene
	var icicle := icicle_scene.instantiate() as FallingIcicle
	icicle.enabled = false
	add_child(icicle)
	await get_tree().physics_frame
	icicle.call(&"_physics_process", 1.0)
	_check(not bool(icicle.get("_falling")),
			"el carámbano puede desactivarse desde el editor")
	icicle.enabled = true
	icicle.warning_time = 0.05
	icicle.regenerate_automatically = true
	icicle.regeneration_delay = 0.05
	icicle.set("_armed", false)
	icicle.set("_warning", 0.01)
	icicle.call(&"_physics_process", 0.02)
	_check(bool(icicle.get("_falling")),
			"el carámbano conserva una fase de aviso antes de caer")
	icicle.call(&"_physics_process", 0.06)
	_check(not bool(icicle.get("_falling")) and bool(icicle.get("_armed")),
			"el carámbano admite regeneración configurable")
	icicle.queue_free()
	await get_tree().process_frame

func _instantiate_level(config: LevelConfig) -> void:
	GameManager.pending_level_config = config
	var packed := load("res://scenes/levels/level.tscn") as PackedScene
	var level := packed.instantiate()
	add_child(level)
	for _i in 4:
		await get_tree().physics_frame
	_check(level.get_player() != null, "%s instancia jugador" % config.level_id)
	_check(level.get_node_or_null("IceWorldController") != null,
			"%s instancia director helado" % config.level_id)
	var front := level.get_node_or_null("FrontDecorTiles") as TileMapLayer
	_check(front != null and not front.collision_enabled,
			"%s usa remates helados delante sin colisión" % config.level_id)
	if config.is_boss_arena:
		_check(not get_tree().get_nodes_in_group(&"enemies").is_empty(),
				"%s instancia jefe" % config.level_id)
	level.queue_free()
	await get_tree().process_frame

## Fila del primer sólido de cada columna: la línea del terreno tal como se ve.
func _silhouette(config: LevelConfig) -> PackedInt32Array:
	var rows: PackedStringArray = config.get_rows()
	var out := PackedInt32Array()
	var width: int = 0 if rows.is_empty() else rows[0].length()
	for x in width:
		var top: int = -1
		for y in rows.size():
			if x < rows[y].length() and rows[y][x] in ["#", "S", "=", "I"]:
				top = y
				break
		out.append(top)
	return out

## Cuánto se parecen dos siluetas, de 0 a 1.
##
## Se divide entre la anchura MAYOR, no entre el tramo común: dos mapas de anchos
## distintos ya son sitios distintos aunque su parte solapada coincida.
func _silhouette_similarity(a: PackedInt32Array, b: PackedInt32Array) -> float:
	var count: int = mini(a.size(), b.size())
	var largest: int = maxi(a.size(), b.size())
	if largest == 0:
		return 0.0
	var same: int = 0
	for i in count:
		if a[i] == b[i]:
			same += 1
	return float(same) / float(largest)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[OK] " + label)
	else:
		failures += 1
		print("[FALLO] " + label)

func _finish() -> void:
	print("=== %d comprobaciones, %d fallos ===" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)
