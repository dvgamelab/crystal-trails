class_name TrailSegment
extends StaticBody2D
## Un bloque del sendero. Se reutiliza desde un pool: nunca se instancia ni se
## libera durante el juego (§8).
##
## Es StaticBody2D con colisión one-way para que el jugador lo atraviese desde
## abajo y se apoye encima (§6.2). Lleva un Area2D aparte para el daño, activo
## solo en dos momentos: mientras el sendero se forma y mientras el segmento
## cae tras un colapso. Si el daño estuviese siempre activo, un enemigo que
## caminase contra un sendero moriría solo, y el sendero es una plataforma, no
## una trampa pasiva.

## Emitida cuando un segmento en caída alcanza algo destruible.
signal target_hit(target: Node2D, segment: TrailSegment)

## Qué mira el área de daño, en `trail_segment.tscn`: `collision_mask = 68`.
##
## Son 4 (enemigos) + 64 (destructibles). Vive documentado aquí y no junto al número
## porque un `.tscn` NO admite comentarios: son el formato propio de Godot y una línea
## con `#` dentro de un bloque de nodo rompe la propiedad siguiente. Se intentó, y dejó
## el sendero sin máscara: dejó de matar enemigos, de encadenar y de derrumbar nada.
##
## Los bloques rompibles no pueden compartir capa con los enemigos: la hurtbox del
## jugador vigila esa capa y tocar uno lo mataría.

## Índice dentro del sendero, para la cascada del colapso.
var index: int = 0
## Sendero al que pertenece. Sin tipo para no crear dependencia circular.
var owner_trail: RefCounted = null
var falling: bool = false

var _fall_speed: float = 0.0
var _despawn_y: float = 1.0e9
var _damage_active: bool = false

@onready var _shape: CollisionShape2D = $Shape
@onready var _sprite: Sprite2D = $Sprite
@onready var _damage: Area2D = $Damage
@onready var _damage_shape: CollisionShape2D = $Damage/Shape

## Altura de la caja de daño, en píxeles locales.
##
## 12 y no 6 —la altura de la viga sólida— porque son cosas distintas: sobre el sendero
## se APOYA una caja de 6, pero lo que se VE es el cristal de 12×12 del sprite. El ticket
## pide que la zona de impacto coincida con la representación visual, así que la referencia
## es el sprite, no la plataforma.
const DAMAGE_THICKNESS: float = 12.0

func _ready() -> void:
	# Cada eslabón ajusta la longitud de su puente a la distancia real con el
	# siguiente. La forma debe ser propia o modificar uno alteraría todo el pool.
	#
	# LAS DOS FORMAS, y esto era el fallo: en el .tscn los dos CollisionShape2D
	# apuntan al MISMO sub-recurso, y los sub-recursos se comparten entre instancias
	# de una PackedScene. Se duplicaba solo la sólida, así que la de daño seguía
	# siendo el rectángulo original de 12×6 compartido por todo el pool — y por eso
	# nadie podía redimensionarla sin romper a los demás.
	if _shape.shape != null:
		_shape.shape = _shape.shape.duplicate()
	if _damage_shape.shape != null:
		_damage_shape.shape = _damage_shape.shape.duplicate()
	_damage.area_entered.connect(_on_damage_area_entered)
	release()

## Devuelve el segmento al pool: invisible, sin colisión y sin física.
func release() -> void:
	visible = false
	falling = false
	owner_trail = null
	_shape.set_deferred(&"disabled", true)
	_damage_shape.set_deferred(&"disabled", true)
	_damage.set_deferred(&"monitoring", false)
	set_physics_process(false)
	global_position = Vector2(-10000.0, -10000.0)

## `tint` es el color del personaje activo. Multiplica al del estilo en lugar de
## sustituirlo, para que un sendero de hielo teñido de esmeralda siga leyéndose como
## hielo y no pierda su identidad de bioma.
func spawn(at: Vector2, style: TrailStyle, segment_index: int, trail: RefCounted,
		tint: Color = Color.WHITE) -> void:
	global_position = at
	index = segment_index
	owner_trail = trail
	falling = false
	rotation = 0.0
	_shape.position = Vector2.ZERO
	_shape.rotation = 0.0
	_damage_shape.position = Vector2.ZERO
	_damage_shape.rotation = 0.0
	_sprite.rotation = 0.0
	visible = true
	_sprite.texture = style.texture
	_sprite.hframes = style.hframes
	_sprite.frame = style.frame_forming
	_sprite.modulate = style.modulate_color * tint
	_shape.set_deferred(&"disabled", false)
	set_physics_process(false)

## Orienta el cristal según la tangente del arco. Los rectángulos horizontales
## dejaban escalones y pequeños huecos en las zonas de mayor curvatura; una
## cadena solapada y tangente forma una superficie continua de verdad.
func configure_surface(previous: Vector2, current: Vector2, next: Vector2) -> void:
	var link: Vector2 = next - current
	if link.length_squared() <= 0.001:
		link = current - previous
		# El último eslabón conecta hacia atrás.
		next = previous
	if link.length_squared() <= 0.001:
		_shape.position = Vector2.ZERO
		_shape.rotation = 0.0
		_damage_shape.position = Vector2.ZERO
		_damage_shape.rotation = 0.0
		_sprite.rotation = 0.0
		return
	var direction: Vector2 = link.normalized()
	# Un rectángulo se ve igual tras 180°, pero una colisión one-way no: se
	# normaliza hacia la derecha para que la cara sólida siempre mire arriba.
	if direction.x < 0.0:
		direction = -direction
	var angle: float = clampf(direction.angle(), deg_to_rad(-55.0), deg_to_rad(55.0))
	_sprite.rotation = angle

	# El cuerpo del segmento vive bajo TrailSystem escalado a 2x. Se convierte
	# el vector de mundo a coordenadas locales y se coloca una viga continua
	# entre centros; así no existen paredes verticales invisibles en las juntas.
	var inherited_scale: float = maxf(global_scale.x, 0.001)
	var local_link: Vector2 = (next - current) / inherited_scale
	_shape.position = local_link * 0.5
	_shape.rotation = angle
	var rectangle: RectangleShape2D = _shape.shape as RectangleShape2D
	if rectangle != null:
		rectangle.size = Vector2(link.length() / inherited_scale + 2.0, 6.0)

	# LA CAJA DE DAÑO SIGUE AL ARCO, igual que la sólida.
	#
	# Antes no la tocaba nadie: se quedaba en 12×6, sin girar y centrada en el origen del
	# segmento, mientras la viga que se ve va estirada hasta el siguiente eslabón y girada
	# con la tangente. En la parte curva del arco eso deja la mayoría del cristal dibujado
	# SIN zona de impacto, y de ahí el «hay que darle con la punta»: lo único que seguía
	# coincidiendo con el dibujo eran los extremos, donde el arco es casi horizontal.
	var damage_rectangle: RectangleShape2D = _damage_shape.shape as RectangleShape2D
	if damage_rectangle != null:
		damage_rectangle.size = Vector2(
				link.length() / inherited_scale + 2.0, DAMAGE_THICKNESS)
	_damage_shape.position = _shape.position
	_damage_shape.rotation = angle

func set_frame(frame: int) -> void:
	_sprite.frame = frame

func set_alpha(alpha: float) -> void:
	_sprite.modulate.a = alpha

## Daño activo solo durante la formación y la caída.
##
## Mientras está activo se CONSULTA el solape cada frame en lugar de esperar la
## señal area_entered. Motivo, encontrado por la sonda de H4: un segmento puede
## aparecer YA solapado con un enemigo (el sendero se forma justo encima de él),
## y en ese caso no existe ningún evento de entrada que capturar. Consultar es
## determinista y cuesta una llamada por frame en los pocos frames en que el
## segmento hace daño.
func set_damage_active(active: bool) -> void:
	_damage_active = active
	_damage_shape.set_deferred(&"disabled", not active)
	_damage.set_deferred(&"monitoring", active)
	set_physics_process(active or falling)

## El segmento se desprende: deja de ser plataforma y cae destruyendo lo que
## encuentre debajo (§6.3).
func start_falling(speed: float, despawn_y: float) -> void:
	falling = true
	_fall_speed = speed
	_despawn_y = despawn_y
	set_physics_process(true)
	# Deja de sostener al jugador de inmediato: si siguiera siendo sólido,
	# el jugador bajaría montado en el segmento en lugar de caer.
	_shape.set_deferred(&"disabled", true)
	set_damage_active(true)
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	if _damage_active:
		_scan_for_targets()

	if not falling:
		return
	global_position.y += _fall_speed * delta
	if global_position.y > _despawn_y:
		release()

func _scan_for_targets() -> void:
	if not _damage.monitoring:
		return
	for area: Area2D in _damage.get_overlapping_areas():
		_report_hit(area)

func _on_damage_area_entered(area: Area2D) -> void:
	_report_hit(area)

func _report_hit(area: Area2D) -> void:
	# `owner` no es fiable en instancias creadas por código: puede ser null o
	# apuntar a la escena editada, no al enemigo que vive en el nivel. Se sube
	# desde el área hasta encontrar el contrato real de daño.
	var target: Node = area
	while target != null and not target.has_method(&"hit_by_trail") \
			and not target.has_method(&"kill"):
		target = target.get_parent()
	if target is Node2D:
		target_hit.emit(target as Node2D, self)
