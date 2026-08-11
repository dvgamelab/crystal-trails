class_name PowerupPickup
extends Area2D
## Cápsula de potenciador. Un script aparte de Pickup porque no da puntos ni
## moneda: concede un efecto, y mezclar las dos cosas en una sola clase con un
## enum de tipo la volvería un cajón de sastre.

@export var kind: PowerupSystem.Kind = PowerupSystem.Kind.TRAIL_LONGER
@export var bob_amplitude: float = 2.0
@export var bob_speed: float = 2.4

@onready var _sprite: Sprite2D = $Sprite

var collected: bool = false

var _base_y: float = 0.0
var _time: float = 0.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_base_y = position.y
	_time = fmod(absf(global_position.x) * 0.05, TAU)
	# El frame identifica el tipo: cada potenciador tiene su icono y su color, que
	# es lo mínimo para que el jugador sepa qué acaba de coger (§6.11).
	_sprite.frame = int(kind)

func _process(delta: float) -> void:
	if collected:
		return
	_time += delta
	position.y = _base_y + sin(_time * bob_speed) * bob_amplitude

func _on_body_entered(body: Node2D) -> void:
	if collected or not (body is Player):
		return
	var system: PowerupSystem = get_tree().get_first_node_in_group(&"powerup_system") as PowerupSystem
	if system == null:
		return

	collected = true
	set_deferred(&"monitoring", false)
	_sprite.visible = false
	system.grant(kind)

func restore() -> void:
	collected = false
	set_deferred(&"monitoring", true)
	_sprite.visible = true
	position.y = _base_y
