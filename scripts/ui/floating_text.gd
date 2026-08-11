extends Node2D
## Número flotante agrupado en pool: el "x8" que sale al encadenar (§6.3).
##
## No se instancia ni se libera: se reutiliza desde TrailSystem. Con cadenas de
## 16 eslabones pueden salir varios en el mismo frame, y crear nodos ahí
## provocaría un pico de frame justo en el momento de máxima intensidad.

const RISE: float = 22.0
const DURATION: float = 0.75

@onready var _label: Label = $Label

var _elapsed: float = 0.0
var _origin: Vector2 = Vector2.ZERO

func _ready() -> void:
	visible = false
	set_process(false)

func show_text(text: String, color: Color) -> void:
	_label.text = text
	if _label.label_settings != null:
		_label.label_settings.font_color = color
	# Centrado sobre el punto de impacto.
	_label.size = Vector2.ZERO
	_label.position = Vector2(-16.0, -8.0)
	_origin = global_position
	_elapsed = 0.0
	visible = true
	set_process(true)

func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = _elapsed / DURATION
	if t >= 1.0:
		visible = false
		set_process(false)
		return

	# Sube desacelerando y se desvanece al final: se lee sin tapar la acción.
	global_position = _origin + Vector2(0.0, -RISE * (1.0 - pow(1.0 - t, 2.0)))
	modulate.a = 1.0 if t < 0.6 else 1.0 - (t - 0.6) / 0.4
