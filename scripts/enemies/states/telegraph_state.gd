extends StateNode
## Telegrafía antes de explotar. 500 ms por defecto (§6.7).
##
## Esto no es adorno: "toda amenaza se telegrafía, ninguna muerte debe sentirse
## injusta" es una regla dura del diseño. El aviso es visual (el hongo se hincha
## y cambia de color), sonoro y háptico, y NO se cancela si el jugador se aleja:
## una amenaza que se desactiva sola enseña a ignorarla.

const FRAMES: Array = [1, 2]
const FPS: float = 12.0

var _elapsed: float = 0.0

func enter(_previous: StringName) -> void:
	var enemy: Enemy = body as Enemy
	enemy.set_animation(FRAMES, FPS)
	enemy.stop()
	_elapsed = 0.0
	AudioManager.play_sfx(&"enemy_telegraph")
	GameManager.haptic(18, 0.3)

func physics_update(delta: float) -> void:
	var enemy: Enemy = body as Enemy
	enemy.apply_gravity(delta)
	enemy.stop()

	_elapsed += delta
	# El parpadeo se acelera: comunica "queda menos" sin necesitar una barra.
	var progress: float = clampf(_elapsed / maxf(enemy.stats.telegraph_time, 0.01), 0.0, 1.0)
	set_animation_speed(enemy, lerpf(FPS, FPS * 2.5, progress))

	if _elapsed >= enemy.stats.telegraph_time:
		transition_to(&"Explode")

func set_animation_speed(enemy: Enemy, fps: float) -> void:
	enemy.set_animation(FRAMES, fps)
