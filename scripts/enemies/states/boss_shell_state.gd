extends StateNode
## Jefe: se mete en el caparazón. Invulnerable y quieto.
##
## Es el aviso de que la ventana de ataque está a punto de abrirse. Sin esta
## pausa, el jugador no tendría tiempo de montar el sendero encima antes de que
## el caparazón se abra.

const FRAMES: Array = [BossTurtle.FRAME_SHELL]
const FPS: float = 1.0

var _elapsed: float = 0.0

func enter(_previous: StringName) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.set_animation(FRAMES, FPS)
	boss.vulnerable = false
	boss.stop()
	_elapsed = 0.0
	AudioManager.play_sfx(&"boss_shell")

func physics_update(delta: float) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.apply_gravity(delta)
	boss.stop()

	_elapsed += delta
	if _elapsed >= boss.phase_value(boss.shell_time, 1.2):
		transition_to(&"Vulnerable")
