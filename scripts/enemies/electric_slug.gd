class_name ElectricSlug
extends Enemy
## Babosa eléctrica (§6.7): patrulla lenta, se despeña por los bordes y deja un
## charco eléctrico 1 s al morir.
##
## El charco es lo que la hace interesante: matarla no es gratis, hay que mirar
## dónde cae. Existe como nodo hijo apagado desde el principio, así que no se
## instancia nada al morir (§8), y usa top_level para quedarse donde murió aunque
## la babosa vuelva a su sitio al reaparecer el jugador.

@onready var _puddle: Node2D = $Puddle
@onready var _puddle_sprite: Sprite2D = $Puddle/Sprite
@onready var _puddle_area: Area2D = $Puddle/Area
@onready var _puddle_shape: CollisionShape2D = $Puddle/Area/Shape

var _puddle_timer: float = 0.0

func _ready() -> void:
	super()
	# top_level: el charco vive en coordenadas de mundo, no de la babosa.
	_puddle.top_level = true
	_hide_puddle()

func _process(delta: float) -> void:
	if _puddle_timer <= 0.0:
		return
	_puddle_timer -= delta
	# Parpadeo final: avisa de que el charco está a punto de irse.
	if _puddle_timer < 0.35:
		_puddle_sprite.modulate.a = 0.45 if fmod(_puddle_timer, 0.12) < 0.06 else 1.0
	if _puddle_timer <= 0.0:
		_hide_puddle()

func _on_killed() -> void:
	if not stats.leaves_puddle:
		return
	_puddle.global_position = global_position
	_puddle_sprite.modulate.a = 1.0
	_puddle.visible = true
	_puddle_shape.set_deferred(&"disabled", false)
	_puddle_area.set_deferred(&"monitorable", true)
	_puddle_timer = stats.puddle_time

func _on_revived() -> void:
	_hide_puddle()

func _hide_puddle() -> void:
	_puddle_timer = 0.0
	_puddle.visible = false
	_puddle_shape.set_deferred(&"disabled", true)
	_puddle_area.set_deferred(&"monitorable", false)
