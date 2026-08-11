class_name IceAmbientFx
extends Node2D
## Nieve y brillos ambientales del mundo helado, contenidos en pools fijos.
##
## Vive en un Parallax2D con scroll cero detrás del juego, así que sus coordenadas son
## de viewport y no necesita perseguir a la cámara. Las entradas lejanas quedan tras
## las montañas por z relativo y las cercanas delante del fondo, nunca del gameplay.
## Calidad baja lo apaga por completo; los demás presets recortan el pool visible.

const TEXTURE_PATH: String = \
		"res://assets/environments/ice_world/particles/ice_particles.png"
const AREA_PADDING: Vector2 = Vector2(24.0, 16.0)
const FAR_COUNT: int = 20
const NEAR_COUNT: int = 12
const GLINT_COUNT: int = 8

class Drifter:
	var sprite: Sprite2D
	## Posición subpíxel de simulación. El Sprite se redondea al dibujarse, pero
	## conservar esta fracción evita que una partícula lenta quede inmóvil.
	var position: Vector2 = Vector2.ZERO
	var velocity: Vector2 = Vector2.ZERO
	var phase: float = 0.0
	var sway: float = 0.0
	var base_alpha: float = 1.0
	var glint: bool = false

var _far: Array[Drifter] = []
var _near: Array[Drifter] = []
var _glints: Array[Drifter] = []
var _rng := RandomNumberGenerator.new()
var _requested_enabled: bool = true
var _area: Rect2


func _ready() -> void:
	_rng.seed = 20260806
	_update_area()
	_build_pool()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	EventBus.settings_changed.connect(_on_settings_changed)
	_apply_quality()


func _build_pool() -> void:
	if not ResourceLoader.exists(TEXTURE_PATH):
		push_warning("IceAmbientFx: falta %s" % TEXTURE_PATH)
		return
	var texture: Texture2D = load(TEXTURE_PATH) as Texture2D
	_far = _make_pool(texture, FAR_COUNT, 0, Color(0.70, 0.86, 1.0, 0.32),
			Vector2(14.0, 13.0), 1.5, false, -38)
	_near = _make_pool(texture, NEAR_COUNT, 2, Color(0.86, 0.96, 1.0, 0.58),
			Vector2(31.0, 22.0), 3.5, false, 0)
	_glints = _make_pool(texture, GLINT_COUNT, 3, Color(0.55, 0.90, 1.0, 0.44),
			Vector2(2.0, -2.5), 2.0, true, -2)


func _make_pool(texture: Texture2D, count: int, frame: int, tint: Color,
		velocity: Vector2, sway: float, glint: bool, depth_z: int) -> Array[Drifter]:
	var pool: Array[Drifter] = []
	for i: int in count:
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.hframes = 4
		sprite.frame = frame
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.modulate = tint
		sprite.z_index = depth_z
		var start_position := Vector2(
				_rng.randf_range(_area.position.x, _area.end.x),
				_rng.randf_range(_area.position.y, _area.end.y))
		sprite.position = start_position.round()
		add_child(sprite)

		var drifter := Drifter.new()
		drifter.sprite = sprite
		drifter.position = start_position
		drifter.velocity = velocity * _rng.randf_range(0.78, 1.22)
		drifter.phase = _rng.randf_range(0.0, TAU)
		drifter.sway = sway * _rng.randf_range(0.65, 1.25)
		drifter.base_alpha = tint.a
		drifter.glint = glint
		pool.append(drifter)
	return pool


func set_enabled(enabled: bool) -> void:
	_requested_enabled = enabled
	_apply_quality()


func _on_settings_changed(section: StringName) -> void:
	if section == &"video" or section == &"all" or section == &"":
		_apply_quality()


func _on_viewport_size_changed() -> void:
	_update_area()
	for pool: Array[Drifter] in [_far, _near, _glints]:
		for drifter: Drifter in pool:
			if not _area.has_point(drifter.position):
				_recycle(drifter)


func _update_area() -> void:
	var visible: Rect2 = get_viewport().get_visible_rect()
	_area = Rect2(visible.position - AREA_PADDING,
			visible.size + AREA_PADDING * 2.0)


func _apply_quality() -> void:
	var intensity: float = clampf(VideoSettings.particle_scale(), 0.0, 1.4)
	var enabled: bool = _requested_enabled and VideoSettings.ambient_fx_enabled() \
			and intensity > 0.01
	visible = enabled
	set_process(enabled)
	if not enabled:
		return

	var far_visible: int = mini(FAR_COUNT, maxi(4, roundi(14.0 * intensity)))
	var near_visible: int = mini(NEAR_COUNT, maxi(2, roundi(7.0 * intensity)))
	var glint_visible: int = mini(GLINT_COUNT, maxi(1, roundi(4.0 * intensity)))
	_set_pool_visible(_far, far_visible)
	_set_pool_visible(_near, near_visible)
	_set_pool_visible(_glints, glint_visible)


func _set_pool_visible(pool: Array[Drifter], count: int) -> void:
	for i: int in pool.size():
		pool[i].sprite.visible = i < count


func _process(delta: float) -> void:
	_advance(_far, delta)
	_advance(_near, delta)
	_advance(_glints, delta)


func _advance(pool: Array[Drifter], delta: float) -> void:
	for drifter: Drifter in pool:
		if not drifter.sprite.visible:
			continue
		drifter.phase += delta
		var drift: Vector2 = drifter.velocity * delta
		drift.y += sin(drifter.phase * 1.7) * drifter.sway * delta
		drifter.position += drift
		drifter.sprite.position = drifter.position.round()
		if drifter.glint:
			var pulse: float = 0.32 + 0.68 * maxf(0.0, sin(drifter.phase * 1.9))
			var tint: Color = drifter.sprite.modulate
			tint.a = drifter.base_alpha * pulse
			drifter.sprite.modulate = tint
		if not _area.has_point(drifter.position):
			_recycle(drifter)


func _recycle(drifter: Drifter) -> void:
	if drifter.glint:
		drifter.position = Vector2(
				_rng.randf_range(_area.position.x, _area.end.x), _area.end.y)
	else:
		drifter.position = Vector2(_area.position.x,
				_rng.randf_range(_area.position.y, _area.end.y))
	drifter.sprite.position = drifter.position.round()


func get_visible_particle_count() -> int:
	var count: int = 0
	for pool: Array[Drifter] in [_far, _near, _glints]:
		for drifter: Drifter in pool:
			if drifter.sprite.visible:
				count += 1
	return count


func get_pool_size() -> int:
	return _far.size() + _near.size() + _glints.size()


func get_first_far_position() -> Vector2:
	return _far[0].position if not _far.is_empty() else Vector2.ZERO


func get_effect_area() -> Rect2:
	return _area
