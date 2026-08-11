extends StateNode
## Espíritu que alterna flotación, aviso y embestida en línea recta.

var _phase := 0
var _clock := 1.25
var _origin_y := 0.0
var _time := 0.0
var _dash := Vector2.ZERO

func enter(_previous: StringName) -> void:
	var enemy := body as Enemy
	enemy.uses_move_and_slide = true
	_origin_y = enemy.global_position.y
	_phase = 0
	_clock = 1.25
	_time = 0.0
	enemy.set_animation([0], 1.0)

func physics_update(delta: float) -> void:
	var enemy := body as Enemy
	_time += delta
	_clock -= delta
	match _phase:
		0:
			enemy.set_animation([0], 1.0)
			var desired_y := _origin_y + sin(_time * 2.4) * 8.0
			enemy.velocity = Vector2(0.0, (desired_y - enemy.global_position.y) * 5.0)
			if _clock <= 0.0 and enemy.distance_to_player() < 250.0:
				_phase = 1
				_clock = 0.55
				enemy.velocity = Vector2.ZERO
				enemy.set_animation([1], 1.0)
				AudioManager.play_sfx(&"enemy_telegraph", 1.3, -4.0)
		1:
			enemy.velocity = Vector2.ZERO
			if _clock <= 0.0:
				var target := enemy.get_tree().get_first_node_in_group(&"player") as Node2D
				_dash = Vector2(enemy.facing * 1.0, 0.0)
				if target != null:
					_dash = enemy.global_position.direction_to(target.global_position)
					enemy.facing = signi(_dash.x)
				_phase = 2
				_clock = 0.62
				enemy.set_animation([2], 1.0)
		2:
			enemy.velocity = _dash * 210.0 * enemy.speed_multiplier
			if _clock <= 0.0:
				_phase = 3
				_clock = 0.65
				enemy.velocity = Vector2.ZERO
				enemy.set_animation([3], 1.0)
		3:
			enemy.velocity = enemy.velocity.move_toward(Vector2.ZERO, 350.0 * delta)
			if _clock <= 0.0:
				_phase = 0
				_clock = 1.3
				_origin_y = enemy.global_position.y
