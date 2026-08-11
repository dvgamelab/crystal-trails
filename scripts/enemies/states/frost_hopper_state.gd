extends StateNode
## Enemigo de lectura por ritmo: espera, comprime el cuerpo y salta hacia donde
## estaba el jugador. Se puede esquivar porque nunca corrige el salto en el aire.

var _clock := 0.0
var _airborne := false

func enter(_previous: StringName) -> void:
	_clock = 0.7
	_airborne = false
	(body as Enemy).set_animation([0], 1.0)

func physics_update(delta: float) -> void:
	var enemy := body as Enemy
	enemy.apply_gravity(delta)
	if _airborne:
		enemy.set_animation([2], 1.0)
		if enemy.is_on_floor() and enemy.velocity.y >= 0.0:
			_airborne = false
			_clock = 1.0
			enemy.velocity.x = 0.0
			enemy.set_animation([3], 1.0)
		return
	_clock -= delta
	if _clock > 0.28:
		enemy.velocity.x = move_toward(enemy.velocity.x, 0.0, 300.0 * delta)
		return
	if _clock > 0.0:
		enemy.set_animation([1], 1.0)
		return
	var target := enemy.get_tree().get_first_node_in_group(&"player") as Node2D
	if target != null:
		enemy.facing = signi(target.global_position.x - enemy.global_position.x)
	enemy.velocity = Vector2(enemy.facing * 128.0 * enemy.speed_multiplier, -245.0)
	_airborne = true
