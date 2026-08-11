class_name IceWorldController
extends CanvasLayer
## Director jugable de Montañas Heladas: concentra ventisca, exposición al frío
## y presentación del mundo para que los niveles solo declaren intensidades.

var config: LevelConfig
var player: Player
var _gust_clock: float = 0.0
var _gust_left: float = 0.0
var _gust_direction: float = 1.0
var _cold: float = 0.0
var _cold_bar: ProgressBar
var _warning: Label
var _intro: Label
var _ui_root: Control
var _base_wind: float = 0.0

func _ready() -> void:
	layer = 18
	_build_ui()
	_layout_ui.call_deferred()
	get_viewport().size_changed.connect(_layout_ui)
	EventBus.player_respawned.connect(_on_respawn)

func configure(level_config: LevelConfig, level_player: Player) -> void:
	config = level_config
	player = level_player
	_base_wind = config.wind_force
	_gust_clock = maxf(config.gust_period - 1.8, 0.0)
	_cold = 0.0
	_cold_bar.visible = config.cold_rate > 0.0
	# El nodo vive en la escena genérica, así que TODOS los niveles pasan por aquí.
	# Sin esta comprobación, el primer mapa del volcán anunciaba «Montañas Heladas»
	# encima de su propio rótulo.
	if config.show_world_intro and config.biome_id == &"ice":
		_show_intro()

func _process(delta: float) -> void:
	if config == null or player == null or not is_instance_valid(player):
		return
	if GameManager.state != GameManager.GameState.PLAYING:
		return
	_update_gust(delta)
	_update_cold(delta)

func _update_gust(delta: float) -> void:
	if is_zero_approx(config.gust_force):
		return
	if _gust_left > 0.0:
		_gust_left -= delta
		player.wind_force = _base_wind + config.gust_force * _gust_direction
		_warning.text = "❄  " + tr(&"ICE_GUST_ACTIVE") + ("  →" if _gust_direction > 0 else "  ←")
		_warning.visible = true
		if _gust_left <= 0.0:
			player.wind_force = _base_wind
			_warning.visible = false
		return
	_gust_clock += delta
	var warning_start: float = maxf(config.gust_period - 0.9, 0.0)
	if _gust_clock >= warning_start:
		_warning.text = "⚠  " + tr(&"ICE_GUST_WARNING")
		_warning.visible = true
	if _gust_clock >= config.gust_period:
		_gust_clock = 0.0
		_gust_left = config.gust_duration
		if config.gust_alternates:
			_gust_direction *= -1.0
		AudioManager.play_sfx(&"tide_warning", 1.25, -3.0)

func _update_cold(delta: float) -> void:
	if config.cold_rate <= 0.0:
		return
	var warming: bool = false
	for node: Node in get_tree().get_nodes_in_group(&"warmth_beacon"):
		if node is Node2D and player.global_position.distance_to(
				(node as Node2D).global_position) < 94.0:
			warming = true
			break
	_cold = clampf(_cold + (-config.cold_rate * 3.2 if warming else config.cold_rate) * delta,
			0.0, 1.0)
	_cold_bar.value = _cold * 100.0
	_cold_bar.modulate = Color("ffd36c") if warming else Color("bdefff")
	if _cold >= 1.0 and not player.is_dead():
		_cold = 0.4
		player.die(&"freeze")

func _on_respawn(_position: Vector2) -> void:
	_cold = 0.25
	_gust_left = 0.0
	if player != null:
		player.wind_force = _base_wind

func _build_ui() -> void:
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui_root)
	_cold_bar = ProgressBar.new()
	_cold_bar.size = Vector2(150, 12)
	_cold_bar.show_percentage = false
	_cold_bar.max_value = 100.0
	_cold_bar.add_theme_stylebox_override("background", _box(Color("102747cc"), 4))
	_cold_bar.add_theme_stylebox_override("fill", _box(Color("6ddbf4"), 4))
	_ui_root.add_child(_cold_bar)
	_warning = Label.new()
	_warning.size = Vector2(200, 24)
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.add_theme_color_override("font_color", Color("ecfbff"))
	_warning.add_theme_color_override("font_shadow_color", Color("10213e"))
	_warning.add_theme_constant_override("shadow_offset_x", 2)
	_warning.add_theme_constant_override("shadow_offset_y", 2)
	_warning.visible = false
	_ui_root.add_child(_warning)
	_intro = Label.new()
	_intro.size = Vector2(360, 20)
	_intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro.add_theme_font_size_override("font_size", 12)
	_intro.add_theme_color_override("font_color", Color("dffbff"))
	_intro.add_theme_color_override("font_shadow_color", Color("132449"))
	_intro.add_theme_constant_override("shadow_offset_x", 3)
	_intro.add_theme_constant_override("shadow_offset_y", 3)
	_intro.visible = false
	_ui_root.add_child(_intro)
	_layout_ui()


func _layout_ui() -> void:
	if _cold_bar == null or _warning == null or _intro == null:
		return
	var safe: Rect2 = SafeArea.get_rect(get_viewport())
	_cold_bar.position = Vector2(safe.position.x + 15.0, safe.end.y - 31.0).round()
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
	_intro.text = "◆  " + tr(&"WORLD_02_NAME") + "  ◆"
	_intro.modulate.a = 0.0
	_intro.visible = true
	var tween := create_tween()
	tween.tween_property(_intro, "modulate:a", 1.0, 0.35)
	tween.tween_interval(2.1)
	tween.tween_property(_intro, "modulate:a", 0.0, 0.55)
	tween.tween_callback(func() -> void: _intro.visible = false)

func _box(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style
