class_name Projectile
extends Area2D
## Proyectil enemigo. Se reutiliza desde el pool de quien lo dispara: la planta
## carnívora lleva los suyos como hijos apagados, así que disparar no instancia
## nada (§8).
##
## Vive en la capa de peligros, igual que la marea o una explosión, así que la
## hurtbox del jugador ya lo detecta sin código extra.

## Cuánto avanza por segundo.
@export var speed: float = 124.0
## Se apaga solo pasado este tiempo, por si nunca choca con nada.
@export var lifetime: float = 3.0
@export var spin_fps: float = 12.0
## Caída en px/s². Con 0 el disparo va recto, que es lo que hace la planta carnívora.
##
## PARAMETRIZAR ANTES DE AÑADIR CASOS. La boca de bolas de fuego del Mundo 3 necesita
## un arco, y un `LavaBomb extends Projectile` habría duplicado el ciclo de vida, el
## pool y la comprobación de pared para añadir una línea de física. Es la misma regla
## que siguieron las criaturas volcánicas al reutilizar las máquinas del hielo.
##
## NO se llama `gravity`: `Area2D` ya tiene esa propiedad —la que altera la gravedad
## de los cuerpos que entran en el área— y redefinirla es un error de compilación que
## además tumba todo lo que dependa del script.
@export var fall_acceleration: float = 0.0
## Gira el sprite hacia donde va. Solo tiene sentido con arco: en línea recta el
## ángulo no cambia nunca y girar la textura solo estropea el pixel art.
@export var face_velocity: bool = false

@onready var _sprite: Sprite2D = $Sprite
@onready var _shape: CollisionShape2D = $Shape

var active: bool = false

var _direction: Vector2 = Vector2.RIGHT
var _elapsed: float = 0.0
## Velocidad real en px/s. Con `gravity` a 0 vale exactamente `_direction * speed`, así
## que el disparo recto se comporta igual que antes hasta el último decimal.
var _velocity: Vector2 = Vector2.ZERO

func _ready() -> void:
	# top_level: el proyectil vuela en coordenadas de mundo. Si heredase la
	# transformación de la planta, moverla o girarla arrastraría el disparo.
	top_level = true
	release()

func release() -> void:
	active = false
	visible = false
	_shape.set_deferred(&"disabled", true)
	set_deferred(&"monitorable", false)
	set_physics_process(false)
	global_position = Vector2(-10000.0, -10000.0)

func launch(from: Vector2, direction: Vector2) -> void:
	global_position = from
	_direction = direction.normalized()
	_velocity = _direction * speed
	_elapsed = 0.0
	rotation = 0.0
	active = true
	visible = true
	_shape.set_deferred(&"disabled", false)
	set_deferred(&"monitorable", true)
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	if not active:
		return

	_elapsed += delta
	if _elapsed >= lifetime:
		release()
		return

	_velocity.y += fall_acceleration * delta
	global_position += _velocity * delta
	if face_velocity and _velocity.length_squared() > 1.0:
		rotation = _velocity.angle()
	_sprite.frame = int(_elapsed * spin_fps) % maxi(_sprite.hframes, 1)

	# Un proyectil que atraviesa paredes se siente como un bug, así que se
	# comprueba la geometría del mundo en cada paso.
	if _is_inside_world():
		release()

func _is_inside_world() -> bool:
	var query: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	query.position = global_position
	query.collision_mask = 1
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()
