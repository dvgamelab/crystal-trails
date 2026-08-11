class_name FxSprite
extends Sprite2D
## Sprite de efecto de un solo uso: recorre sus fotogramas una vez y se apaga.
##
## No se instancia ni se libera en caliente: lo crea y lo reutiliza FxPool. Al
## aterrizar tras una cadena larga pueden dispararse cinco o seis en el mismo
## frame, y crear nodos justo ahí es exactamente donde se nota un pico.
##
## Se apaga poniendo `visible = false` y parando el proceso, no con queue_free:
## un nodo invisible sin _process no cuesta nada y sigue en el pool.

var _duration: float = 0.2
var _elapsed: float = 0.0

func _ready() -> void:
	visible = false
	set_process(false)

## Lanza el efecto. `at` es posición global; se redondea a píxel entero porque a
## 320x180 con escalado entero una posición fraccionaria hace vibrar el sprite.
func play(at: Vector2, duration: float, tint: Color, scale_factor: float = 1.0) -> void:
	global_position = at.round()
	_duration = maxf(duration, 0.01)
	_elapsed = 0.0
	modulate = tint
	scale = Vector2(scale_factor, scale_factor)
	frame = 0
	visible = true
	set_process(true)

func is_busy() -> bool:
	return visible

func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = _elapsed / _duration
	if t >= 1.0:
		visible = false
		set_process(false)
		return
	frame = mini(int(t * float(hframes)), hframes - 1)
