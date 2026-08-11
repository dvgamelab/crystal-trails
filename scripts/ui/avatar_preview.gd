class_name AvatarPreview
extends Control
## Vista previa animada que comparte paleta y adornos con el Player real.

const FRAME_SIZE: Vector2 = Vector2(32.0, 48.0)
const PREVIEW_SCALE: float = 1.0
const ADORNMENT_SCALE: float = 2.0
const IDLE_FRAMES: int = 4
const IDLE_FPS: float = 3.0

var character_id: StringName = AppearanceCatalog.CHARACTER_TIMY
var tunic_id: StringName = AppearanceCatalog.TUNIC_AQUA
var accessory_id: StringName = AppearanceCatalog.ACCESSORY_NONE
var _texture: Texture2D
var _time: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(0.0, 52.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texture = load("res://assets/sprites/player_hd.png") as Texture2D
	material = AppearanceCatalog.make_material(character_id, tunic_id)
	set_process(true)

func configure(next_character: StringName, next_tunic: StringName,
		next_accessory: StringName) -> void:
	character_id = next_character
	tunic_id = next_tunic
	accessory_id = next_accessory
	if material is ShaderMaterial:
		AppearanceCatalog.apply_palette(material as ShaderMaterial, character_id, tunic_id)
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	if _texture == null:
		return
	var frame: int = int(_time * IDLE_FPS) % IDLE_FRAMES
	var size_px: Vector2 = FRAME_SIZE * PREVIEW_SCALE
	var top_left: Vector2 = Vector2(
			round((size.x - size_px.x) * 0.5),
			round((size.y - size_px.y) * 0.5))
	draw_texture_rect_region(_texture, Rect2(top_left, size_px),
			Rect2(Vector2(float(frame) * FRAME_SIZE.x, 0.0), FRAME_SIZE))

	var center: Vector2 = top_left + size_px * 0.5
	for item: Dictionary in AppearanceCatalog.adornment_rects(character_id, accessory_id):
		var source: Rect2 = item["rect"] as Rect2
		var target: Rect2 = Rect2(
				center + source.position * ADORNMENT_SCALE,
				source.size * ADORNMENT_SCALE)
		draw_rect(target, item["color"] as Color)
