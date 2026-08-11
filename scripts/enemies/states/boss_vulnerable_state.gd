extends StateNode
## Jefe: abre el caparazón y expone el núcleo. LA ventana para derrumbar encima.
##
## Es el único estado en que un sendero en caída le hace daño (§6.8). Se anuncia
## con un parpadeo del núcleo y se acorta fase a fase: ahí está toda la curva de
## dificultad del combate.

const FRAMES: Array = [BossTurtle.FRAME_VULNERABLE]
const FPS: float = 1.0

var _elapsed: float = 0.0

func enter(_previous: StringName) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.set_animation(FRAMES, FPS)
	boss.vulnerable = true
	boss.stop()
	_elapsed = 0.0
	AudioManager.play_sfx(&"boss_open")
	# El caparazón abierto enseña un cristal que parece decir "golpea aquí", pero el
	# único ataque que cuenta es el colapso. Aquí es donde hay que decirlo.
	boss.set_hint_visible(true)

func exit(_next: StringName) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.vulnerable = false
	boss.set_hint_visible(false)

func physics_update(delta: float) -> void:
	var boss: BossTurtle = body as BossTurtle
	boss.apply_gravity(delta)
	boss.stop()

	# El núcleo late: comunica "aquí y ahora" sin necesidad de texto ni flechas.
	var pulse: float = 0.65 + 0.35 * sin(_elapsed * 14.0)
	boss.modulate = Color(1.0, pulse, pulse * 0.9)

	_elapsed += delta
	if _elapsed >= boss.phase_value(boss.vulnerable_time, 2.4):
		boss.modulate = Color.WHITE
		boss.cycle += 1
		transition_to(&"Walk")
