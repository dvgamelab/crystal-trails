class_name AmbientFx
extends Node2D
## Capas 7 y 8 del fondo: partículas ambientales y atmósfera (Fase 5).
##
## Pájaros lejanos, hojas que caen y motas luminosas. Son lo que convierte un fondo bonito
## pero quieto en un fondo que parece vivo, y cuestan muy poco: tres pools pequeños de
## sprites, cero instanciación en caliente igual que `FxPool`.
##
## SE APAGAN EN CALIDAD BAJA. Es lo primero que se recorta y con motivo: son puro adorno,
## no comunican nada del juego, y en un móvil modesto cada sprite animado de más cuenta.
##
## NO INTERFIEREN CON LA JUGABILIDAD, y eso es una regla dura del prompt: van detrás de
## todo lo jugable (z_index negativo), son tenues, y ninguna ocupa el centro de la pantalla
## el tiempo suficiente para tapar una plataforma o un enemigo.

const BIRD_PATH: String = "res://assets/sprites/bird.png"
const LEAF_PATH: String = "res://assets/sprites/leaf.png"
const MOTE_PATH: String = "res://assets/sprites/mote.png"

## Cuántos de cada uno. Números pequeños a propósito: el efecto que se busca es
## «de vez en cuando pasa algo», no una tormenta de hojas.
const BIRD_COUNT: int = 3
const LEAF_COUNT: int = 8
const MOTE_COUNT: int = 10

## Zona donde viven, en coordenadas de viewport. Se reciclan al salir por un borde.
const AREA: Rect2 = Rect2(-40.0, -20.0, 400.0, 200.0)

class Drifter:
	var sprite: Sprite2D
	var velocity: Vector2
	var phase: float
	var sway: float
	var frame_time: float
	var fps: float

var _birds: Array[Drifter] = []
var _leaves: Array[Drifter] = []
var _motes: Array[Drifter] = []
var _enabled: bool = true
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	# Semilla fija: el fondo se ve igual en cada ejecución, así que una captura de QA es
	# comparable con la anterior. Sin esto, cada arranque coloca las hojas en otro sitio y
	# no se puede distinguir un cambio real de la aleatoriedad.
	_rng.seed = 20260726
	_build()

func _build() -> void:
	_birds = _make_pool(BIRD_PATH, 3, BIRD_COUNT, Color(1, 1, 1, 0.55))
	_leaves = _make_pool(LEAF_PATH, 4, LEAF_COUNT, Color(1, 1, 1, 0.75))
	_motes = _make_pool(MOTE_PATH, 4, MOTE_COUNT, Color(1, 1, 1, 0.85))

	for bird: Drifter in _birds:
		bird.velocity = Vector2(_rng.randf_range(14.0, 22.0), 0.0)
		bird.sway = _rng.randf_range(1.5, 3.0)
		bird.fps = 8.0
		_place(bird, true)
	for leaf: Drifter in _leaves:
		leaf.velocity = Vector2(_rng.randf_range(-9.0, -4.0), _rng.randf_range(8.0, 16.0))
		leaf.sway = _rng.randf_range(4.0, 9.0)
		leaf.fps = 6.0
		_place(leaf, true)
	for mote: Drifter in _motes:
		mote.velocity = Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-6.0, -2.0))
		mote.sway = _rng.randf_range(2.0, 5.0)
		mote.fps = 5.0
		_place(mote, true)

func _make_pool(path: String, frames: int, count: int, tint: Color) -> Array[Drifter]:
	var pool: Array[Drifter] = []
	if not ResourceLoader.exists(path):
		push_warning("AmbientFx: falta %s" % path)
		return pool
	var texture: Texture2D = load(path) as Texture2D
	for i: int in count:
		var sprite: Sprite2D = Sprite2D.new()
		sprite.texture = texture
		sprite.hframes = frames
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.modulate = tint
		add_child(sprite)
		var drifter: Drifter = Drifter.new()
		drifter.sprite = sprite
		drifter.phase = _rng.randf() * TAU
		drifter.frame_time = _rng.randf()
		pool.append(drifter)
	return pool

func set_enabled(enabled: bool) -> void:
	_enabled = enabled
	visible = enabled
	set_process(enabled)

func _process(delta: float) -> void:
	if not _enabled:
		return
	_advance(_birds, delta)
	_advance(_leaves, delta)
	_advance(_motes, delta)

func _advance(pool: Array[Drifter], delta: float) -> void:
	for d: Drifter in pool:
		d.phase += delta
		# Animación de fotogramas.
		d.frame_time += delta * d.fps
		d.sprite.frame = int(d.frame_time) % maxi(d.sprite.hframes, 1)

		# Movimiento con vaivén lateral: una hoja que cae en línea recta parece una piedra.
		var drift: Vector2 = d.velocity * delta
		drift.x += sin(d.phase * 1.7) * d.sway * delta
		# Redondeado a píxel: a esta resolución medio píxel de subida se ve como temblor.
		d.sprite.position = (d.sprite.position + drift).round()

		if not AREA.has_point(d.sprite.position):
			_place(d, false)

## Recoloca por el borde contrario al que ha salido, para que el flujo sea continuo.
func _place(d: Drifter, initial: bool) -> void:
	if initial:
		d.sprite.position = Vector2(
				_rng.randf_range(AREA.position.x, AREA.end.x),
				_rng.randf_range(AREA.position.y, AREA.end.y)).round()
		return

	if d.velocity.x > 0.0:
		d.sprite.position = Vector2(AREA.position.x,
				_rng.randf_range(AREA.position.y, AREA.position.y + 60.0)).round()
	elif d.velocity.y > 0.0:
		d.sprite.position = Vector2(
				_rng.randf_range(AREA.position.x, AREA.end.x), AREA.position.y).round()
	else:
		d.sprite.position = Vector2(
				_rng.randf_range(AREA.position.x, AREA.end.x), AREA.end.y).round()

# ---------------------------------------------------------------------------
# Consulta (sondas)
# ---------------------------------------------------------------------------

func get_drifter_count() -> int:
	return _birds.size() + _leaves.size() + _motes.size()

func is_enabled() -> bool:
	return _enabled
