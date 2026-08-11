class_name LevelThumbnail
extends Control
## Miniatura real del layout: comprime el mapa ASCII del nivel y conserva su
## silueta, plataformas y puntos de interés.

var config: LevelConfig
var unlocked: bool = true
var selected: bool = false

func setup(level_config: LevelConfig, is_unlocked: bool) -> void:
	config = level_config
	unlocked = is_unlocked
	custom_minimum_size = Vector2(70.0, 34.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func set_selected(value: bool) -> void:
	selected = value
	queue_redraw()

func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color("091630"))
	draw_rect(Rect2(1.0, 1.0, size.x - 2.0, size.y * 0.58), Color("245a91"))

	if config != null:
		var rows: PackedStringArray = config.get_rows()
		var map_size: Vector2i = config.get_size_in_tiles()
		if map_size.x > 0 and map_size.y > 0:
			var scale_x: float = (size.x - 4.0) / float(map_size.x)
			var scale_y: float = (size.y - 4.0) / float(map_size.y)
			var scale_value: float = minf(scale_x, scale_y)
			var origin: Vector2 = Vector2(
					(size.x - float(map_size.x) * scale_value) * 0.5,
					(size.y - float(map_size.y) * scale_value) * 0.5)
			for y: int in rows.size():
				for x: int in rows[y].length():
					var symbol: String = rows[y][x]
					var color: Color = Color.TRANSPARENT
					match symbol:
						"#", "X":
							color = Color("5a9b55")
						"S":
							color = Color("9aa7bd")
						"=":
							color = Color("d49555")
						"1", "2", "3", "4", "5", "6", "7":
							color = Color("a8f6ff")
						"T":
							color = Color("ff6d6d")
						"P":
							color = Color("ffe281")
					if color.a > 0.0:
						draw_rect(Rect2(origin + Vector2(float(x), float(y)) * scale_value,
								Vector2.ONE * maxf(scale_value, 1.0)), color)

	var border: Color = Color("fff0a0") if selected else Color("67cfe5")
	if not unlocked:
		draw_rect(rect, Color(0.03, 0.04, 0.09, 0.68))
		border = Color("4a5367")
	draw_rect(rect, border, false, 1.0)
