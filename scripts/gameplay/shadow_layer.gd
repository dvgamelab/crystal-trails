class_name ShadowLayer
extends Node2D
## Sombras de contacto: la mancha que cada personaje proyecta en el suelo (Fase 6).
##
## POR QUÉ HACEN FALTA. Sin ellas no se sabe DÓNDE está algo en el aire. En un plataformas
## la pregunta constante es «¿voy a caer encima de ese bicho o por delante?», y la respuesta
## sin sombra hay que adivinarla. Además, un personaje sin sombra parece pegado al fondo en
## lugar de estar de pie sobre el suelo.
##
## POR QUÉ ES UNA CAPA Y NO UN HIJO DE CADA PERSONAJE. Lo natural sería colgar un Sprite2D
## de cada uno, y así fue el primer intento. El problema es el ORDEN DE DIBUJADO: la sombra
## tiene que ir encima del terreno (z_index 0) y debajo del personaje, y con z_index
## relativos y `top_level` mezclados eso sale de una manera que hay que adivinar leyendo
## cómo Godot combina las dos cosas. Una capa propia, colocada en el árbol entre los tiles
## y las entidades, hace el orden EXPLÍCITO: no depende de ningún z_index.
##
## De paso queda una sola pasada de raycasts en un sitio, un solo pool y un solo lugar donde
## mirar el ajuste de calidad.
##
## Los personajes no saben que esto existe: se apuntan entrando en el grupo `shadow_caster`
## y se desapuntan al morir, igual que FxPool se alimenta solo de señales. Se puede borrar
## este nodo del nivel y no se rompe nada.

const TEXTURE_PATH: String = "res://assets/sprites/contact_shadow.png"

## Cuántas sombras como máximo a la vez. El nivel más poblado tiene 11 enemigos más el
## jugador; 16 deja margen y cada entrada de sobra es un Sprite2D invisible sin proceso.
const POOL_SIZE: int = 16

## Los 4 tamaños del sprite, de pegado al suelo a muy arriba.
const FRAMES: int = 4

## Hasta qué altura se busca suelo debajo. 96 px son 6 tiles: por encima de eso el personaje
## está tan alto que la sombra no informaría de nada y solo sería ruido.
const MAX_HEIGHT: float = 192.0

## Alturas, en px, donde se cambia de fotograma. Se reparten con más resolución cerca del
## suelo a propósito: la información útil está en los últimos píxeles antes de aterrizar,
## que es cuando el jugador decide si frena o sigue.
##
## Array[float] y no PackedFloat32Array: un PackedFloat32Array(...) NO es una expresión
## constante para GDScript, así que como `const` hace que el script entero deje de cargar.
## Y cuando un script no carga, el nodo se queda ahí sin comportamiento y sin quejarse
## en el juego: las sombras simplemente no salían.
const FRAME_STEPS: Array[float] = [12.0, 40.0, 96.0]

## Capa física del terreno. La misma que usa el jugador para pisar.
const TERRAIN_MASK: int = 1

## Cuánto por encima del personaje arranca el rayo. Ver _ground_below(): sin esto el
## personaje de pie no proyecta sombra, porque su origen coincide con la superficie.
const RAY_LIFT: float = 8.0

## Cuánto se hunde la sombra respecto a la superficie encontrada. Sin esto se dibuja
## exactamente en el canto del tile y se lee como una línea pegada al borde en lugar de una
## mancha apoyada encima.
const SURFACE_SINK: float = 2.0

var _pool: Array[Sprite2D] = []

## Para la sonda: cuántas sombras se dibujaron en el último fotograma.
var visible_shadows: int = 0


func _ready() -> void:
	add_to_group(&"shadow_layer")
	var texture: Texture2D = load(TEXTURE_PATH) as Texture2D
	for i: int in POOL_SIZE:
		var shadow: Sprite2D = Sprite2D.new()
		shadow.texture = texture
		shadow.hframes = FRAMES
		shadow.visible = false
		add_child(shadow)
		_pool.append(shadow)


func _process(_delta: float) -> void:
	visible_shadows = 0
	# El ajuste de calidad se lee cada fotograma en lugar de conectarse a la señal de
	# cambio: es una comparación de un bool y ahorra tener que acordarse de reconectar.
	if not VideoSettings.shadows_enabled():
		_hide_from(0)
		return

	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var used: int = 0
	for caster: Node in get_tree().get_nodes_in_group(&"shadow_caster"):
		if used >= POOL_SIZE:
			break
		var body: Node2D = caster as Node2D
		if body == null or not body.visible:
			continue
		var ground: float = _ground_below(space, body.global_position)
		if is_inf(ground):
			continue

		var height: float = ground - body.global_position.y
		var shadow: Sprite2D = _pool[used]
		shadow.global_position = Vector2(body.global_position.x, ground + SURFACE_SINK)
		shadow.frame = _frame_for(height)
		shadow.visible = true
		used += 1

	visible_shadows = used
	_hide_from(used)


## Y del suelo que hay justo debajo, o INF si no hay ninguno al alcance.
func _ground_below(space: PhysicsDirectSpaceState2D, from: Vector2) -> float:
	# El rayo arranca RAY_LIFT px POR ENCIMA del origen del personaje, y esto no es un
	# margen de cortesía: sin él el caso más normal del juego falla.
	#
	# El origen de un CharacterBody2D está en los pies, así que un personaje quieto en el
	# suelo tiene su origen exactamente en la superficie del tile. Un rayo que empieza justo
	# en el borde de una forma no la intersecta, con lo que el jugador de pie —el 90 % del
	# tiempo— no proyectaba sombra. Y encima no se veía en las pruebas: al medirlo con el
	# jugador recién soltado estaba en y = 255,9994 en lugar de 256,0, seis diezmilésimas
	# que hacían que el rayo sí acertase y que todo pareciese correcto.
	var origin: Vector2 = from - Vector2(0.0, RAY_LIFT)
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
			origin, origin + Vector2(0.0, MAX_HEIGHT + RAY_LIFT), TERRAIN_MASK)
	query.hit_from_inside = false
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return INF
	return (hit["position"] as Vector2).y


## Fotograma según la altura sobre el suelo. Cuanto más alto, más ancha y más tenue.
func _frame_for(height: float) -> int:
	for i: int in FRAME_STEPS.size():
		if height <= FRAME_STEPS[i]:
			return i
	return FRAMES - 1


func _hide_from(index: int) -> void:
	for i: int in range(index, _pool.size()):
		_pool[i].visible = false
