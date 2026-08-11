extends StateNode
## Jefe derrotado: se desploma y deja de amenazar.
##
## No desaparece de golpe. Un jefe que se borra en un frame le roba al jugador el
## momento que se ha ganado; queda en pantalla hundiéndose mientras el nivel abre
## la salida.

const FRAMES: Array = [BossTurtle.FRAME_HURT]
const FPS: float = 1.0
const SINK_TIME: float = 1.4

var _elapsed: float = 0.0

func enter(_previous: StringName) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.set_animation(FRAMES, FPS)
	boss.vulnerable = false
	boss.stop()
	_elapsed = 0.0
	AudioManager.play_sfx(&"boss_defeat")

func physics_update(delta: float) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.apply_gravity(delta)
	boss.stop()

	_elapsed += delta
	var progress: float = clampf(_elapsed / SINK_TIME, 0.0, 1.0)
	# Se hunde y se apaga a la vez.
	boss.modulate = Color(1.0, 1.0, 1.0, 1.0 - progress * 0.85)
	boss.scale = Vector2(1.0, 1.0 - progress * 0.35)
