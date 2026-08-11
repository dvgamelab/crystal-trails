extends CanvasLayer
## Overlay de depuración y afinado en caliente.
##
## Existe para una sola cosa: poder cambiar los valores MIENTRAS se juega y
## quedarse con lo que se siente bien. Afinar un plataformas editando un .tres,
## guardando y relanzando es tan lento que en la práctica no se afina.
##
## Cubre PlayerStats y TrailStats, porque §6.3 dice que el hito del sendero no
## está cerrado hasta que derrumbarlo sea placentero, y eso solo se encuentra
## probando decenas de combinaciones de cascada y velocidad de caída.
##
## Teclas:
##   F3          mostrar / ocultar
##   Tab         siguiente parámetro   (Shift+Tab: anterior)
##   Q / E       menos / más           (Shift: x5)
##   F5          guardar los valores actuales en sus .tres
##   F6          descartar y recargar del disco
##   R           reiniciar el nivel
##
## Solo se construye en builds de depuración: en release no existe.

const PLAYER_STATS_PATH: String = "res://resources/player_stats_default.tres"
const TRAIL_STATS_PATH: String = "res://resources/trail_stats_default.tres"

const TARGET_PLAYER: StringName = &"player"
const TARGET_TRAIL: StringName = &"trail"

## Filas visibles a la vez. En 320x180 no caben más sin tapar el juego.
const VISIBLE_ROWS: int = 18

## Parámetros afinables: destino, propiedad, mínimo, máximo, paso.
const TUNABLE: Array[Dictionary] = [
	{"target": TARGET_PLAYER, "prop": &"move_speed", "min": 40.0, "max": 240.0, "step": 5.0},
	{"target": TARGET_PLAYER, "prop": &"acceleration", "min": 200.0, "max": 3000.0, "step": 50.0},
	{"target": TARGET_PLAYER, "prop": &"ground_friction", "min": 200.0, "max": 4000.0, "step": 50.0},
	{"target": TARGET_PLAYER, "prop": &"air_acceleration", "min": 100.0, "max": 2000.0, "step": 50.0},
	{"target": TARGET_PLAYER, "prop": &"air_friction", "min": 0.0, "max": 2000.0, "step": 25.0},
	{"target": TARGET_PLAYER, "prop": &"turn_multiplier", "min": 1.0, "max": 4.0, "step": 0.1},
	{"target": TARGET_PLAYER, "prop": &"jump_height", "min": 16.0, "max": 96.0, "step": 2.0},
	{"target": TARGET_PLAYER, "prop": &"gravity", "min": 400.0, "max": 3000.0, "step": 50.0},
	{"target": TARGET_PLAYER, "prop": &"fall_gravity", "min": 400.0, "max": 4000.0, "step": 50.0},
	{"target": TARGET_PLAYER, "prop": &"max_fall_speed", "min": 120.0, "max": 900.0, "step": 20.0},
	{"target": TARGET_PLAYER, "prop": &"jump_cut_multiplier", "min": 0.0, "max": 1.0, "step": 0.05},
	{"target": TARGET_PLAYER, "prop": &"coyote_time", "min": 0.0, "max": 0.25, "step": 0.01},
	{"target": TARGET_PLAYER, "prop": &"jump_buffer_time", "min": 0.0, "max": 0.3, "step": 0.01},
	{"target": TARGET_PLAYER, "prop": &"apex_hang_time", "min": 0.0, "max": 0.2, "step": 0.01},
	{"target": TARGET_PLAYER, "prop": &"apex_gravity_scale", "min": 0.0, "max": 1.0, "step": 0.05},
	{"target": TARGET_PLAYER, "prop": &"land_squash", "min": 1.0, "max": 1.6, "step": 0.05},
	{"target": TARGET_PLAYER, "prop": &"jump_stretch", "min": 1.0, "max": 1.6, "step": 0.05},
	{"target": TARGET_TRAIL, "prop": &"arc_rise", "min": 8.0, "max": 64.0, "step": 2.0},
	{"target": TARGET_TRAIL, "prop": &"segment_count", "min": 2.0, "max": 12.0, "step": 1.0},
	{"target": TARGET_TRAIL, "prop": &"lifetime", "min": 0.5, "max": 8.0, "step": 0.1},
	{"target": TARGET_TRAIL, "prop": &"blink_time", "min": 0.0, "max": 2.0, "step": 0.05},
	{"target": TARGET_TRAIL, "prop": &"formation_time", "min": 0.0, "max": 0.5, "step": 0.01},
	{"target": TARGET_TRAIL, "prop": &"max_simultaneous", "min": 1.0, "max": 9.0, "step": 1.0},
	{"target": TARGET_TRAIL, "prop": &"cooldown", "min": 0.0, "max": 1.0, "step": 0.02},
	{"target": TARGET_TRAIL, "prop": &"collapse_segment_delay", "min": 0.0, "max": 0.3, "step": 0.005},
	{"target": TARGET_TRAIL, "prop": &"collapse_fall_speed", "min": 100.0, "max": 1200.0, "step": 20.0},
	{"target": TARGET_TRAIL, "prop": &"slow_motion_links", "min": 2.0, "max": 10.0, "step": 1.0},
	{"target": TARGET_TRAIL, "prop": &"slow_motion_scale", "min": 0.05, "max": 1.0, "step": 0.05},
	{"target": TARGET_TRAIL, "prop": &"slow_motion_duration", "min": 0.0, "max": 1.0, "step": 0.02},
]

## Propiedades que son enteras: se redondean al ajustarlas.
const INTEGER_PROPS: Array[StringName] = [
	&"segment_count", &"max_simultaneous", &"slow_motion_links",
]

var _readout: Label
var _params: Label
var _selected: int = 0
var _player: Player
var _player_stats: PlayerStats
var _trail_system: TrailSystem
var _trail_stats: TrailStats
var _touch_controls: TouchControls
var _touch_forced: bool = false
var _notice: String = ""
var _notice_time: float = 0.0

func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return

	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS  # utilizable con el juego en pausa

	_readout = _make_label(Vector2(4, 4))
	_params = _make_label(Vector2(170, 4))
	visible = false

	# El jugador se instancia por código en el gym, así que puede no existir aún.
	await get_tree().process_frame
	_grab_references()

func _make_label(pos: Vector2) -> Label:
	var settings: LabelSettings = LabelSettings.new()
	settings.font_size = 6
	settings.font_color = Color(1, 1, 1)
	settings.outline_size = 2
	settings.outline_color = Color(0, 0, 0, 0.85)

	var label: Label = Label.new()
	label.label_settings = settings
	label.position = pos
	label.z_index = 100
	add_child(label)
	return label

func _grab_references() -> void:
	var found: Node = get_tree().get_first_node_in_group(&"player")
	if found is Player:
		_player = found as Player
		_player_stats = _player.stats

	var system: Node = get_tree().get_first_node_in_group(&"trail_system")
	if system is TrailSystem:
		_trail_system = system as TrailSystem
		_trail_stats = _trail_system.stats

	var touch: Node = get_tree().get_first_node_in_group(&"touch_controls")
	if touch is TouchControls:
		_touch_controls = touch as TouchControls

## Fuerza los controles táctiles en escritorio y hace que el ratón genere toques
## reales. Es la única forma de probar §5 sin un móvil en la mano, y en un
## proyecto móvil eso hay que poder hacerlo cien veces al día.
func _toggle_touch_preview() -> void:
	if _touch_controls == null or not is_instance_valid(_touch_controls):
		_grab_references()
	if _touch_controls == null:
		_notify("no hay TouchControls en la escena")
		return
	_touch_forced = not _touch_forced
	_touch_controls.set_forced(_touch_forced)
	Input.set_emulate_touch_from_mouse(_touch_forced)
	_notify("tactil %s" % ("FORZADO (raton = dedo)" if _touch_forced else "automatico"))

# ---------------------------------------------------------------------------
# Entrada
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key: InputEventKey = event as InputEventKey
		match key.keycode:
			KEY_F3:
				visible = not visible
			KEY_TAB:
				if visible:
					_cycle(-1 if key.shift_pressed else 1)
					get_viewport().set_input_as_handled()
			KEY_Q:
				if visible:
					_adjust(-1, key.shift_pressed)
			KEY_E:
				if visible:
					_adjust(1, key.shift_pressed)
			KEY_F4:
				_toggle_touch_preview()
			KEY_F5:
				_save_stats()
			KEY_F6:
				_reload_stats()
			KEY_R:
				GameManager.restart_level()

func _cycle(direction: int) -> void:
	_selected = wrapi(_selected + direction, 0, TUNABLE.size())

func _adjust(direction: int, big: bool) -> void:
	var entry: Dictionary = TUNABLE[_selected]
	var target: Resource = _resource_for(entry["target"])
	if target == null:
		return
	var prop: StringName = entry["prop"]
	var step: float = float(entry["step"]) * (5.0 if big else 1.0)
	var value: float = float(target.get(prop)) + step * float(direction)
	value = clampf(value, float(entry["min"]), float(entry["max"]))
	if INTEGER_PROPS.has(prop):
		target.set(prop, int(roundf(value)))
	else:
		target.set(prop, value)

func _resource_for(target: StringName) -> Resource:
	return _player_stats if target == TARGET_PLAYER else _trail_stats

# ---------------------------------------------------------------------------
# Persistencia del afinado
# ---------------------------------------------------------------------------

func _save_stats() -> void:
	# res:// solo es escribible ejecutando con el binario del editor. En un APK
	# está dentro del .pck y es de solo lectura, así que ahí se cae a user://.
	var editable: bool = OS.has_feature("editor")
	var saved: int = 0
	if _player_stats != null:
		var path: String = PLAYER_STATS_PATH if editable else "user://player_stats_tuned.tres"
		if ResourceSaver.save(_player_stats, path) == OK:
			saved += 1
	if _trail_stats != null:
		var path: String = TRAIL_STATS_PATH if editable else "user://trail_stats_tuned.tres"
		if ResourceSaver.save(_trail_stats, path) == OK:
			saved += 1
	_notify("guardados %d recursos%s" % [saved, "" if editable else " en user://"])

func _reload_stats() -> void:
	if _player != null:
		var fresh: Resource = ResourceLoader.load(PLAYER_STATS_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
		if fresh is PlayerStats:
			_player.stats = fresh as PlayerStats
			_player_stats = fresh as PlayerStats
	if _trail_system != null:
		var fresh_trail: Resource = ResourceLoader.load(TRAIL_STATS_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
		if fresh_trail is TrailStats:
			_trail_system.stats = fresh_trail as TrailStats
			_trail_stats = fresh_trail as TrailStats
	_notify("recargado del disco")

func _notify(text: String) -> void:
	_notice = text
	_notice_time = 2.5

# ---------------------------------------------------------------------------
# Dibujado del texto
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	if _player == null or _trail_system == null:
		_grab_references()
	if _notice_time > 0.0:
		_notice_time -= delta

	_readout.text = _build_readout()
	_params.text = _build_params()

func _build_readout() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("FPS %d | %s" % [Engine.get_frames_per_second(), _renderer_name()])
	lines.append("juego: %s  vidas: %d" % [
			GameManager.GameState.keys()[GameManager.state], GameManager.lives])

	if _player != null:
		var info: Dictionary = _player.get_debug_info()
		var vel: Vector2 = info["vel"]
		lines.append("")
		lines.append("estado: %s" % info["state"])
		lines.append("vel x %6.1f  y %6.1f" % [vel.x, vel.y])
		lines.append("suelo %s  sendero %s  eje %+.2f" % [
				"si" if info["on_floor"] else "no",
				"SI" if info["on_trail"] else "no",
				info["axis"]])
		lines.append("coyote %.3f buffer %.3f" % [info["coyote"], info["buffer"]])
		lines.append("pos %.0f, %.0f" % [
				_player.global_position.x, _player.global_position.y])

	if _trail_system != null:
		lines.append("")
		lines.append("-- senderos --")
		lines.append("activos %d/%d  cooldown %.2f" % [
				_trail_system.get_active_trail_count(),
				_trail_stats.max_simultaneous,
				_trail_system.get_cooldown_remaining()])
		lines.append("pool libre %d/%d" % [
				_trail_system.get_free_segment_count(),
				_trail_stats.segment_pool_size])
		lines.append("cadena %d eslabones  x%d" % [
				_trail_system.get_chain_links(),
				_trail_system.get_chain_multiplier()])

	if _touch_controls != null:
		var touch: Dictionary = _touch_controls.get_debug_info()
		lines.append("")
		lines.append("-- tactil --")
		lines.append("%s  %s  %s" % [
				"ON" if touch["active"] else "off", touch["handed"], touch["scheme"]])
		lines.append("eje %+.2f  dedo %d  derrumbar %s%s" % [
				touch["joy_value"], touch["joy_touch"],
				"SI" if touch["collapse_visible"] else "no",
				"  [MOVER]" if touch["edit"] else ""])

	lines.append("")
	lines.append("F3 cerrar Tab param Q/E valor")
	lines.append("F4 tactil F5 guardar F6 recargar")
	lines.append("R reinicio")
	if _notice_time > 0.0:
		lines.append("> %s" % _notice)
	return "\n".join(lines)

func _build_params() -> String:
	var lines: PackedStringArray = PackedStringArray()

	# Ventana deslizante centrada en la selección: la lista completa no cabe.
	var half: int = VISIBLE_ROWS / 2
	var start: int = clampi(_selected - half, 0, maxi(TUNABLE.size() - VISIBLE_ROWS, 0))
	var end: int = mini(start + VISIBLE_ROWS, TUNABLE.size())

	lines.append("-- ajustes %d-%d/%d --" % [start + 1, end, TUNABLE.size()])
	for i: int in range(start, end):
		var entry: Dictionary = TUNABLE[i]
		var target: Resource = _resource_for(entry["target"])
		var prop: StringName = entry["prop"]
		var marker: String = ">" if i == _selected else " "
		var tag: String = "P" if entry["target"] == TARGET_PLAYER else "S"
		if target == null:
			lines.append("%s%s %-20s   ---" % [marker, tag, prop])
		else:
			lines.append("%s%s %-20s %7.3f" % [marker, tag, prop, float(target.get(prop))])
	return "\n".join(lines)

func _renderer_name() -> String:
	return str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"))
