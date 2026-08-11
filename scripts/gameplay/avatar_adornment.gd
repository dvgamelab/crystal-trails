class_name AvatarAdornment
extends Node2D
## Detalles de silueta que distinguen protagonistas y accesorios sin duplicar
## las 24 animaciones ni tocar la colisión.

var character_id: StringName = AppearanceCatalog.CHARACTER_TIMY
var accessory_id: StringName = AppearanceCatalog.ACCESSORY_NONE

func configure(next_character: StringName, next_accessory: StringName) -> void:
	character_id = next_character
	accessory_id = next_accessory
	queue_redraw()

func _draw() -> void:
	for item: Dictionary in AppearanceCatalog.adornment_rects(character_id, accessory_id):
		draw_rect(item["rect"] as Rect2, item["color"] as Color)
