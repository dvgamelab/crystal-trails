class_name VolcanoWorldController
extends CanvasLayer
## Director jugable de las Tierras Volcánicas: calor acumulado y presión sobre el
## sendero, para que los niveles solo declaren intensidades.
##
## ES LA INVERSIÓN DEL FRÍO, NO SU COPIA. En las Montañas Heladas el medidor sube
## siempre y BAJA junto a una baliza: buscas puntos de calor. Aquí sube CERCA de la
## lava y baja en la sombra: huyes de focos. Misma pieza de UI, decisión de ruta
## opuesta —y por eso el hielo castiga pararse a esperar y el volcán castiga pararse
## a pensar—.
##
## Y hace algo que ningún bioma anterior hacía: tocar la MECÁNICA CENTRAL. El sendero
## es energía y el calor la disipa, así que el arco vive menos cuanto más caliente
## está el aire. El límite duro vive en `TrailSystem.MINIMUM_LIFETIME_SCALE`, medido
## con las mecánicas reales; aquí solo se interpola hasta él.

## Radio en el que una celda de lava calienta. Dos celdas y media: lo justo para que
## caminar por el borde de una colada sea una decisión y no un accidente.
const LAVA_HEAT_RADIUS: float = 80.0
## Radio de una zona de sombra. Más generoso que el de la lava: el refugio tiene que
## poder verse y alcanzarse, no adivinarse.
const SHADE_RADIUS: float = 96.0
## Cuánto se recupera en sombra respecto a lo que se acumula al sol.
const SHADE_RECOVERY: float = 3.2

var config: LevelConfig
var player: Player

var _heat: float = 0.0
var _heat_bar: ProgressBar
var _warning: Label
var _intro: Label
var _ui_root: Control
var _trails: TrailSystem
var _lava_points: PackedVector2Array = PackedVector2Array()
## Cuánto calor absorbe el personaje elegido, 1,0 si no tiene habilidad. Se lee UNA
## VEZ al configurar y no por fotograma: nadie cambia de personaje a mitad de nivel.
var _heat_intake: float = 1.0


func _ready() -> void:
	layer = 18
	_build_ui()
	_layout_ui.call_deferred()
	get_viewport().size_changed.connect(_layout_ui)
	EventBus.player_respawned.connect(_on_respawn)


func configure(level_config: LevelConfig, level_player: Player,
		trails: TrailSystem, lava_points: PackedVector2Array) -> void:
	config = level_config
	player = level_player
	_trails = trails
	_lava_points = lava_points
	_heat = 0.0
	# El EQUIPO completo: la resonancia con la túnica Brasa baja esto de 0,66 a 0,50.
	_heat_intake = float(AppearanceCatalog.selected_loadout().get("heat_rate_scale", 1.0))
	var active: bool = config != null and config.heat_rate > 0.0
	_heat_bar.visible = active
	if not active and _trails != null:
		_trails.set_environment_lifetime_scale(1.0)
	if config != null and config.show_world_intro:
		_show_intro()


func _process(delta: float) -> void:
	if config == null or player == null or not is_instance_valid(player):
		return
	if config.heat_rate <= 0.0:
		return
	if GameManager.state != GameManager.GameState.PLAYING:
		return
	_update_heat(delta)


func _update_heat(delta: float) -> void:
	var sheltered: bool = _is_sheltered()
	var exposure: float = _lava_exposure()
	var gas: bool = _is_in_sulfur()
	# La sombra manda sobre la cercanía: un refugio junto a la colada sigue siendo un
	# refugio, o colocarlo ahí no serviría de nada.
	#
	# LA RESISTENCIA MULTIPLICA SOLO LO QUE ENTRA. Puesta sobre `config.heat_rate`
	# ahorraría una línea y frenaría también la recuperación en sombra, así que el
	# Guerrero de Lava tardaría más en calentarse Y más en enfriarse: su recompensa
	# sería, a medias, un castigo.
	var change: float = -config.heat_rate * SHADE_RECOVERY if sheltered \
			else config.heat_rate * _heat_intake * (0.35 + 0.65 * exposure)
	# EL GAS MANDA SOBRE TODO, INCLUIDA LA SOMBRA. Un refugio lleno de azufre no es un
	# refugio, y dejar que la sombra lo anulara convertiría la fumarola en decorado
	# justo en el sitio donde más importa. Se suma DESPUÉS de resolver sombra contra
	# exposición, así que meterse en el gas siempre calienta.
	if gas:
		change += SulfurVent.HEAT_PER_SECOND * _heat_intake
	_heat = clampf(_heat + change * delta, 0.0, 1.0)
	_heat_bar.value = _heat * 100.0
	if gas:
		_heat_bar.modulate = Color("e2ea55")
	else:
		_heat_bar.modulate = Color("9fe8ff") if sheltered else Color("ffb15a")

	if _trails != null:
		# Interpolación hasta el suelo duro. Nunca por debajo: de eso se encarga
		# `TrailSystem`, que además tiene en cuenta la habilidad del personaje.
		var floor_scale: float = TrailSystem.MINIMUM_LIFETIME_SCALE
		_trails.set_environment_lifetime_scale(lerpf(1.0, floor_scale, _heat))

	if _heat > 0.72:
		_warning.text = "🔥  " + tr(&"VOLCANO_HEAT_WARNING")
		_warning.visible = true
	else:
		_warning.visible = false

	if _heat >= 1.0 and not player.is_dead():
		_heat = 0.4
		player.die(&"burn")


func _is_sheltered() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"volcano_shade"):
		if node is Node2D and player.global_position.distance_to(
				(node as Node2D).global_position) < SHADE_RADIUS:
			return true
	return false


## Contra el RECTÁNGULO de la columna y no contra la distancia a la boca, que es lo
## que hacen la sombra y la lava. Aquí el peligro es alto y estrecho: medir por radio
## calentaría al que pasa por al lado a ras de suelo, que es justo el hueco que la
## fumarola deja abierto a propósito.
func _is_in_sulfur() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"sulfur_vent"):
		var vent := node as SulfurVent
		if vent != null and vent.is_venting() \
				and vent.get_column().has_point(player.global_position):
			return true
	return false


## 0 lejos de toda colada, 1 pegado a una. Se mide contra las celdas de lava que el
## nivel ya calculó, no contra nodos: son datos del mapa y no hay que buscarlos.
func _lava_exposure() -> float:
	if _lava_points.is_empty():
		return 0.0
	var nearest: float = INF
	for point: Vector2 in _lava_points:
		nearest = minf(nearest, player.global_position.distance_squared_to(point))
	var distance: float = sqrt(nearest)
	if distance >= LAVA_HEAT_RADIUS:
		return 0.0
	return 1.0 - distance / LAVA_HEAT_RADIUS


func get_heat() -> float:
	return _heat


func _on_respawn(_position: Vector2) -> void:
	_heat = 0.2
	if _trails != null:
		_trails.set_environment_lifetime_scale(1.0)


func _build_ui() -> void:
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui_root)

	_heat_bar = ProgressBar.new()
	_heat_bar.size = Vector2(150, 12)
	_heat_bar.show_percentage = false
	_heat_bar.max_value = 100.0
	_heat_bar.add_theme_stylebox_override("background", _box(Color("2a1230cc"), 4))
	_heat_bar.add_theme_stylebox_override("fill", _box(Color("f0742a"), 4))
	_ui_root.add_child(_heat_bar)

	_warning = Label.new()
	_warning.size = Vector2(220, 24)
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.add_theme_color_override("font_color", Color("ffd8b0"))
	_warning.add_theme_color_override("font_shadow_color", Color("2a1020"))
	_warning.add_theme_constant_override("shadow_offset_x", 2)
	_warning.add_theme_constant_override("shadow_offset_y", 2)
	_warning.visible = false
	_ui_root.add_child(_warning)

	_intro = Label.new()
	_intro.size = Vector2(360, 20)
	_intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro.add_theme_font_size_override("font_size", 12)
	_intro.add_theme_color_override("font_color", Color("ffe2c0"))
	_intro.add_theme_color_override("font_shadow_color", Color("2a1020"))
	_intro.add_theme_constant_override("shadow_offset_x", 3)
	_intro.add_theme_constant_override("shadow_offset_y", 3)
	_intro.visible = false
	_ui_root.add_child(_intro)
	_layout_ui()


## Mismo criterio que el hielo: la UI del bioma consulta el borde real del HUD y se
## apila debajo, en vez de fijar constantes que se rompen en 21:9.
func _layout_ui() -> void:
	if _heat_bar == null or _warning == null or _intro == null:
		return
	var safe: Rect2 = SafeArea.get_rect(get_viewport())
	_heat_bar.position = Vector2(safe.position.x + 15.0, safe.end.y - 31.0).round()
	var message_y: float = safe.position.y + 104.0
	var hud: Node = get_parent().get_node_or_null("Hud") if get_parent() != null else null
	if hud != null and hud.has_method(&"get_transient_message_y"):
		var hud_message_y: float = float(hud.call(&"get_transient_message_y"))
		if hud_message_y >= 0.0:
			message_y = hud_message_y
	_warning.position = Vector2(safe.get_center().x - _warning.size.x * 0.5,
			message_y).round()
	_intro.position = Vector2(safe.get_center().x - _intro.size.x * 0.5,
			message_y + 26.0).round()


func _show_intro() -> void:
	_intro.text = "◆  " + tr(&"WORLD_03_NAME") + "  ◆"
	_intro.modulate.a = 0.0
	_intro.visible = true
	var tween := create_tween()
	tween.tween_property(_intro, "modulate:a", 1.0, 0.5)
	tween.tween_interval(2.2)
	tween.tween_property(_intro, "modulate:a", 0.0, 0.8)
	tween.tween_callback(func() -> void: _intro.visible = false)


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	return box
