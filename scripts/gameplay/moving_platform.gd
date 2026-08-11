class_name MovingPlatform
extends StaticBody2D
## Plataforma móvil (§6.9, uno de los obstáculos que se introducen de uno en uno).
##
## Es un StaticBody2D con velocidad lineal explícita: Godot transmite esa
## velocidad al jugador apoyado encima. AnimatableBody2D podía entregar un vector
## no finito al solver al abandonar en el mismo frame una superficie one-way
## inclinada, que era la causa de que jugador y cámara desapareciesen del nivel.
##
## El recorrido es un vaivén determinista. Nada de recorridos aleatorios: en un
## juego de precisión, una plataforma que no se puede prever produce muertes que
## se sienten injustas (§6.9).

## Desplazamiento total del vaivén, en px. Lo pone el nivel según el mapa.
@export var travel: Vector2 = Vector2(96.0, 0.0)
@export var speed: float = 52.0
## Desfase inicial 0..1 para que varias plataformas no vayan sincronizadas.
@export_range(0.0, 1.0, 0.05) var phase: float = 0.0

var _origin: Vector2 = Vector2.ZERO
var _time: float = 0.0

func _ready() -> void:
	# El origen se fija una sola vez para que el vaivén no acumule error.
	_origin = position
	var length: float = maxf(travel.length(), 1.0)
	_time = phase * (length * 2.0 / maxf(speed, 1.0))

func _physics_process(delta: float) -> void:
	_time += delta
	var length: float = maxf(travel.length(), 1.0)
	# Vaivén triangular: velocidad constante y cambio de sentido en los extremos.
	var period: float = length * 2.0 / maxf(speed, 1.0)
	var t: float = fmod(_time, period) / period
	var progress: float = t * 2.0 if t < 0.5 else (1.0 - t) * 2.0
	var next_position: Vector2 = _origin + travel * progress
	constant_linear_velocity = (
			(next_position - position) / delta
			if delta > 0.0 else Vector2.ZERO)
	position = next_position

func reset() -> void:
	_time = phase * (maxf(travel.length(), 1.0) * 2.0 / maxf(speed, 1.0))
	position = _origin
	constant_linear_velocity = Vector2.ZERO
