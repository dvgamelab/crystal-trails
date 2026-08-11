class_name Checkpoint
extends Area2D
## Punto de reaparición. Al tocarlo, el jugador reaparecerá aquí en lugar del
## inicio del nivel (§6.1).
##
## Se activa una sola vez y no se apaga: retroceder a un checkpoint anterior
## sería castigar al jugador por explorar, que es justo lo contrario de lo que
## pide §6.10.

@onready var _sprite: Sprite2D = $Sprite

var activated: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_sprite.frame = 0

func _on_body_entered(body: Node2D) -> void:
	if activated or not (body is Player):
		return
	activated = true
	_sprite.frame = 1

	# Los pies del jugador, no el centro del poste: reaparecer flotando medio
	# tile se ve como un error.
	GameManager.set_checkpoint(global_position)
	EventBus.checkpoint_reached.emit(global_position)
	AudioManager.play_sfx(&"checkpoint")
	GameManager.haptic(25, 0.4)
