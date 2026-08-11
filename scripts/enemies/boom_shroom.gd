class_name BoomShroom
extends Enemy
## Hongo explosivo (§6.7): estático, explota en radio con 500 ms de telegrafía.
##
## La telegrafía no se cancela si el jugador se aleja. Una amenaza que se
## desactiva sola enseña a ignorarla, y §6.9 dice que el jugador debe morir por su
## decisión, nunca por su ignorancia: el aviso es claro y las consecuencias
## también.

## Frames del sprite de explosión y duración total de su animación.
const BLAST_FRAMES: int = 4

@onready var _blast: Area2D = $Blast
@onready var _blast_shape: CollisionShape2D = $Blast/Shape
@onready var _blast_sprite: Sprite2D = $Blast/Sprite

var _blast_time: float = -1.0

func _ready() -> void:
	super()
	# El radio sale de EnemyStats, no del editor: cero números mágicos. Se
	# duplica la forma para no modificar la que comparten todas las instancias.
	var circle: CircleShape2D = (_blast_shape.shape as CircleShape2D).duplicate() as CircleShape2D
	circle.radius = stats.explode_radius
	_blast_shape.shape = circle
	# El arte de la explosión mide 24 px: se escala al radio real.
	var diameter: float = stats.explode_radius * 2.0
	_blast_sprite.scale = Vector2(diameter / 24.0, diameter / 24.0)
	_hide_blast()

func _process(delta: float) -> void:
	if _blast_time < 0.0:
		return
	_blast_time += delta
	var duration: float = maxf(stats.explode_active_time, 0.01)
	var progress: float = clampf(_blast_time / duration, 0.0, 1.0)
	_blast_sprite.frame = mini(int(progress * float(BLAST_FRAMES)), BLAST_FRAMES - 1)
	if progress >= 1.0:
		_hide_blast()

## Llamado por el estado Explode.
func trigger_explosion() -> void:
	_blast.visible = true
	_blast_sprite.frame = 0
	_blast_time = 0.0
	_blast_shape.set_deferred(&"disabled", false)
	_blast.set_deferred(&"monitorable", true)

	AudioManager.play_sfx(&"enemy_explode")
	GameManager.haptic(60, 0.9)
	GameManager.freeze_frame(0.05)
	_shake_camera(3.0)

## Llamado por el estado Explode cuando el área de daño ya ha cumplido.
func finish_explosion() -> void:
	_blast_shape.set_deferred(&"disabled", true)
	_blast.set_deferred(&"monitorable", false)
	# award = false: se ha autodestruido, no lo ha matado el jugador.
	kill(false)

func _on_killed() -> void:
	_hide_blast()

func _on_revived() -> void:
	_hide_blast()

func _hide_blast() -> void:
	_blast_time = -1.0
	_blast.visible = false
	_blast_shape.set_deferred(&"disabled", true)
	_blast.set_deferred(&"monitorable", false)

func _shake_camera(strength: float) -> void:
	var camera: Node = get_viewport().get_camera_2d()
	if camera != null and camera.has_method(&"shake"):
		camera.call(&"shake", strength)
