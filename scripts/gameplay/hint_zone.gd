class_name HintZone
extends Area2D
## Tutorial integrado sin texto (§6.4): un icono que aparece donde hace falta la
## mecánica y desaparece para siempre en cuanto la haces una vez.
##
## Sin texto a propósito. Un cartel con instrucciones hay que traducirlo, tapa la
## pantalla, hay que leerlo con el pulgar encima y encima no funciona con quien no
## lee. El icono del botón que hay que pulsar dice lo mismo en todos los idiomas y
## en un móvil se entiende a la primera.
##
## Se coloca SOLO donde no puedes morir: el mapa del nivel 1 pone la del sendero
## sobre suelo firme sin enemigos, y la del derrumbe justo encima de un enemigo
## lento al que puedes mirar sin prisa.
##
## La zona no comprueba que la acción se haya hecho DENTRO de ella: se aprende con
## la primera vez, esté donde esté. Si has descubierto la mecánica por tu cuenta
## antes de llegar aquí, el aviso ya no tiene nada que enseñarte.

enum Action { TRAIL, COLLAPSE }

const ICON_TRAIL_PATH: String = "res://assets/ui/btn_trail.png"
const ICON_COLLAPSE_PATH: String = "res://assets/ui/btn_collapse.png"

const FADE_SPEED: float = 4.0
const BOB_AMPLITUDE: float = 2.0
const BOB_SPEED: float = 3.2
const PULSE_SPEED: float = 5.0
## Nunca llega a opaco: es una ayuda, no parte del escenario.
const MAX_ALPHA: float = 0.85

@export var action: Action = Action.TRAIL
## Tamaño de la zona en celdas. Lo pone el nivel al colocarla.
@export var size_in_tiles: Vector2i = Vector2i(5, 4)
@export var tile_size: int = 16
## Altura del icono sobre el borde superior de la zona, en píxeles.
@export var icon_lift: float = 12.0

var _icon: Sprite2D
var _inside: bool = false
var _learned: bool = false
var _alpha: float = 0.0
var _elapsed: float = 0.0
var _icon_origin: Vector2 = Vector2.ZERO

func _ready() -> void:
	add_to_group(&"hint_zone")
	# Solo el jugador: un enemigo que pase por delante no debe enseñar nada.
	collision_layer = 0
	collision_mask = 2
	monitoring = true

	_build_shape()
	_build_icon()

	_learned = is_learned(action)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	match action:
		Action.TRAIL:
			EventBus.trail_created.connect(_on_trail_created)
		Action.COLLAPSE:
			EventBus.trail_collapsed.connect(_on_trail_collapsed)

	# Si ya está aprendida no se procesa nada: el nodo se queda inerte en el nivel
	# en vez de gastar un _process por cada zona en cada frame.
	set_process(not _learned)
	if _learned:
		queue_free()

func _build_shape() -> void:
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(size_in_tiles) * float(tile_size)
	var collider: CollisionShape2D = CollisionShape2D.new()
	collider.shape = shape
	add_child(collider)

func _build_icon() -> void:
	var path: String = ICON_TRAIL_PATH if action == Action.TRAIL else ICON_COLLAPSE_PATH
	if not ResourceLoader.exists(path):
		push_warning("HintZone: falta el icono %s" % path)
		return
	_icon = Sprite2D.new()
	_icon.texture = load(path) as Texture2D
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Por encima del escenario pero por debajo del sendero: el aviso no debe tapar
	# justamente lo que estás aprendiendo a crear.
	_icon.z_index = 40
	_icon.modulate.a = 0.0
	_icon_origin = Vector2(0.0, -Vector2(size_in_tiles).y * float(tile_size) * 0.5 - icon_lift)
	_icon.position = _icon_origin
	add_child(_icon)

# ---------------------------------------------------------------------------
# Presencia y aprendizaje
# ---------------------------------------------------------------------------

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_inside = true

func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		_inside = false

func _on_trail_created(_origin: Vector2, _direction: int, _segment_count: int) -> void:
	_mark_learned()

func _on_trail_collapsed(_position: Vector2, _segment_count: int) -> void:
	_mark_learned()

func _mark_learned() -> void:
	if _learned:
		return
	_learned = true
	set_learned(action)

## Clave en el save. Se escribe el nombre y no el valor del enum: si algún día se
## reordenan las acciones, un número guardado señalaría a otra mecánica y el
## tutorial del derrumbe desaparecería sin haberlo enseñado nunca.
func save_key(which: Action) -> String:
	return "collapse" if which == Action.COLLAPSE else "trail"

## Consulta y escritura del progreso. Son métodos de instancia y no estáticos
## porque el save es un autoload y un método estático que dependa de un singleton
## es una trampa esperando a que alguien lo llame antes de que exista.
func is_learned(which: Action) -> bool:
	var tutorial: Dictionary = SaveSystem.get_data().get("tutorial", {}) as Dictionary
	return bool(tutorial.get(save_key(which), false))

func set_learned(which: Action) -> void:
	var data: Dictionary = SaveSystem.get_data()
	var tutorial: Dictionary = data.get("tutorial", {}) as Dictionary
	tutorial[save_key(which)] = true
	data["tutorial"] = tutorial
	# Escritura inmediata: si el jugador cierra la app justo después de aprender,
	# no debería volver a ver el aviso al abrirla.
	SaveSystem.save_game()

# ---------------------------------------------------------------------------
# Animación
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _icon == null:
		set_process(false)
		return

	_elapsed += delta
	var target: float = MAX_ALPHA if (_inside and not _learned) else 0.0
	_alpha = move_toward(_alpha, target, FADE_SPEED * delta)
	_icon.modulate.a = _alpha

	if _alpha <= 0.001:
		_icon.visible = false
		# Ya aprendida y ya desvanecida: el nodo no tiene nada más que hacer.
		if _learned:
			queue_free()
		return

	_icon.visible = true
	# Sube y baja, y late. El latido es lo que distingue un aviso de un adorno del
	# escenario: lo estático se ignora, lo que pulsa se mira.
	# Redondeado a píxel entero: a 320x180 con escalado entero, medio píxel de
	# desplazamiento se ve como un temblor, no como un balanceo.
	_icon.position = (_icon_origin
			+ Vector2(0.0, sin(_elapsed * BOB_SPEED) * BOB_AMPLITUDE)).round()
	var pulse: float = 1.0 + 0.08 * sin(_elapsed * PULSE_SPEED)
	_icon.scale = Vector2(pulse, pulse)
