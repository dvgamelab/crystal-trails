extends StateNode
## Jefe: embestida de un lado a otro de la arena. Aparece desde la fase 2.
##
## Se telegrafía con una pausa antes de arrancar, igual que el resto de amenazas
## del juego: sin ese aviso, una embestida a 132 px/s en una arena de una pantalla
## sería una muerte sin respuesta posible.

const FRAMES: Array = [0, 1]
const FPS: float = 12.0
const TELEGRAPH_TIME: float = 0.45

var _elapsed: float = 0.0
var _launched: bool = false

func enter(_previous: StringName) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.set_animation(FRAMES, FPS)
	boss.vulnerable = false
	_elapsed = 0.0
	_launched = false
	boss.stop()

	# Encara al jugador ANTES de avisar: hay que poder leer hacia dónde va.
	var player: Node = boss.get_tree().get_first_node_in_group(&"player")
	if player != null:
		var offset: float = (player as Node2D).global_position.x - boss.global_position.x
		if absf(offset) > 4.0:
			boss.facing = signi(int(signf(offset)))
	AudioManager.play_sfx(&"boss_charge")

func physics_update(delta: float) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.apply_gravity(delta)
	_elapsed += delta

	if _elapsed < TELEGRAPH_TIME:
		boss.stop()
		return

	if not _launched:
		_launched = true
		GameManager.haptic(30, 0.5)

	boss.velocity.x = float(boss.facing) * boss.charge_speed
	if boss.is_on_wall():
		# Chocar contra la pared aturde: es la ventana que abre el caparazón.
		GameManager.haptic(70, 0.9)
		_shake(boss, 3.0)
		transition_to(&"Vulnerable")
		return

	if _elapsed >= TELEGRAPH_TIME + boss.charge_time:
		transition_to(&"Shell")

func _shake(boss: BossTurtle, strength: float) -> void:
	var camera: Node = boss.get_viewport().get_camera_2d()
	if camera != null and camera.has_method(&"shake"):
		camera.call(&"shake", strength)
