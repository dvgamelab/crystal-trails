class_name TrainingDummy
extends Node2D
## Blanco de pruebas del gym. NO es un enemigo.
##
## Existe por una razón concreta: §6.3 dice que el hito del colapso no está
## cerrado hasta que derrumbar un sendero sea placentero por sí mismo, y eso no
## se puede juzgar sin algo que romper. Es estático, sin IA y sin máquina de
## estados; los 5 enemigos reales llegan en H4 y son escenas propias.
##
## Está en la capa `enemy`, así que también mata al jugador al tocarlo, igual que
## un enemigo de verdad. Es deliberado: así el gym verifica de paso que la
## hurtbox del jugador funciona.

## Tiempo hasta reaparecer, para poder repetir la prueba sin reiniciar el nivel.
@export var respawn_time: float = 2.5

var dead: bool = false

@onready var _sprite: Sprite2D = $Sprite
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/Shape

var _base_position: Vector2 = Vector2.ZERO

func _ready() -> void:
	_base_position = position

func kill() -> void:
	if dead:
		return
	dead = true
	_hitbox_shape.set_deferred(&"disabled", true)
	_hitbox.set_deferred(&"monitorable", false)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_sprite, "scale", Vector2(1.6, 0.3), 0.12)
	tween.tween_property(_sprite, "modulate:a", 0.0, 0.16)
	tween.chain().tween_interval(respawn_time)
	tween.chain().tween_callback(_revive)

func _revive() -> void:
	_sprite.scale = Vector2.ONE
	_sprite.modulate.a = 1.0
	position = _base_position
	dead = false
	_hitbox_shape.set_deferred(&"disabled", false)
	_hitbox.set_deferred(&"monitorable", true)
