class_name Pickup
extends Area2D
## Recogida: fragmento de energía (moneda), cristal de color (puntuación) o cofre.
##
## Un solo script para los tres porque casi todo lo que los diferencia son datos (§8: lo
## que la visión futura multiplica va en datos, no en ramas de código). Los cristales de
## color llevan además su índice cromático, que es la base del secreto de §6.10.
##
## El cofre es la excepción parcial y merece explicación, porque contradice esa regla a
## medias: su recompensa sigue siendo datos (`amount` y `score`, igual que un fragmento),
## pero su comportamiento no cabe en datos. Tiene estados, reacciona a la proximidad y se
## queda en el escenario después de abrirse. Mientras fue solo datos —un FRAGMENT con
## `amount = 10`— no podía hacer nada de eso, y eso es exactamente lo que estaba mal.

enum Kind {
	FRAGMENT,  ## moneda de progresión
	CRYSTAL,   ## puntuación, con color
	## Cofre. Hasta la Fase 8 era un FRAGMENT con más valor, y por eso no podía tener
	## comportamiento propio: se recogía y desaparecía como una moneda. Ahora es su propio
	## tipo para poder tener estados —cerrado, resaltado, abriéndose, luz, abierto— y
	## quedarse abierto en el escenario en lugar de esfumarse.
	##
	## La RECOMPENSA no cambia: sigue dando fragmentos y puntos exactamente igual que antes.
	## Solo cambia cómo se ve y cómo reacciona.
	BONUS,
	KEY,
}

@export var kind: Kind = Kind.FRAGMENT
## Cuántos fragmentos vale (solo FRAGMENT).
@export var amount: int = 1
## Puntos que suma.
@export var score: int = 50
## 0..6 en orden cromático: rojo, naranja, amarillo, verde, azul, índigo, violeta.
@export_range(0, 6) var color_index: int = 0
## Frames de la animación de reposo.
@export var idle_frames: PackedInt32Array = PackedInt32Array([0, 1, 2, 3])
@export var idle_fps: float = 8.0
## Amplitud del balanceo vertical, en px.
@export var bob_amplitude: float = 1.5
@export var bob_speed: float = 2.2

@onready var _sprite: Sprite2D = $Sprite
## Halo de luz. Puede no existir: los fragmentos no llevan, son demasiados y demasiado
## pequeños para que cada uno cargue con una luz 2D.
@onready var _glow: GlowLight = get_node_or_null("Glow") as GlowLight

## Estados del cofre (Fase 8). El índice ES el fotograma del sprite.
##
## Antes el cofre mostraba SIEMPRE el fotograma 0 y no reaccionaba a nada: se recogía como
## un fragmento cualquiera y desaparecía. Un cofre que no se abre no es un cofre.
enum ChestState { CLOSED, HIGHLIGHT, OPENING, GLOWING, OPEN }
## Distancia a la que el cofre se resalta. Generosa a propósito: la señal tiene que llegar
## antes de tocarlo, o no sirve de aviso.
const CHEST_HIGHLIGHT_DISTANCE: float = 160.0
## Cuánto dura la apertura antes de quedarse abierto.
const CHEST_OPEN_TIME: float = 0.42

var collected: bool = false

var _base_y: float = 0.0
var _time: float = 0.0
var _chest_state: ChestState = ChestState.CLOSED
var _chest_timer: float = 0.0
var _player: Player

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_base_y = position.y
	# Desfase por posición: si todas las recogidas oscilasen a la vez, la línea
	# de fragmentos se leería como un patrón y no como objetos sueltos.
	_time = fmod(absf(global_position.x) * 0.05, TAU)
	if kind == Kind.CRYSTAL:
		_sprite.frame = color_index
		# El halo tiene que ser del color del cristal, o los siete iluminan igual y el
		# orden cromático de §6.10 deja de leerse de un vistazo. El tono se DERIVA del
		# índice con la misma fórmula que usa FxPool para las chispas: una paleta copiada
		# en dos sitios es una paleta que se desincroniza.
		if _glow != null:
			_glow.set_glow_color(Color.from_hsv(float(color_index) / 7.0, 0.55, 1.0))
	elif kind == Kind.BONUS and _glow != null:
		# Un cofre cerrado no brilla. La luz aparece al abrirlo, y así el halo forma parte
		# del premio en lugar de anunciarlo desde lejos.
		_glow.set_active(false)

func _process(delta: float) -> void:
	if kind == Kind.BONUS:
		_process_chest(delta)
		return
	if collected:
		return
	_time += delta
	position.y = _base_y + sin(_time * bob_speed) * bob_amplitude
	if kind == Kind.FRAGMENT and idle_frames.size() > 1:
		_sprite.frame = idle_frames[int(_time * idle_fps) % idle_frames.size()]

## El cofre no flota ni gira: está apoyado en el suelo. Lo que hace es reaccionar a que te
## acerques y, al abrirlo, pasar por sus fotogramas en lugar de desaparecer de golpe.
func _process_chest(delta: float) -> void:
	match _chest_state:
		ChestState.CLOSED, ChestState.HIGHLIGHT:
			# Resaltado por proximidad: es lo que convierte «un objeto más» en «puedo
			# interactuar con esto».
			var near: bool = _player_distance() <= CHEST_HIGHLIGHT_DISTANCE
			_chest_state = ChestState.HIGHLIGHT if near else ChestState.CLOSED
			_sprite.frame = int(_chest_state)
		ChestState.OPENING:
			_chest_timer += delta
			# Primera mitad abriéndose, segunda con la luz dentro.
			_sprite.frame = int(ChestState.OPENING if _chest_timer < CHEST_OPEN_TIME * 0.35
					else ChestState.GLOWING)
			if _chest_timer >= CHEST_OPEN_TIME:
				_chest_state = ChestState.OPEN
				_sprite.frame = int(ChestState.OPEN)
				# Abierto ya no vuelve a cambiar: se deja de procesar. Son pocos cofres,
				# pero un _process que no hace nada se paga igual que uno que hace algo.
				set_process(false)
		_:
			pass

func _player_distance() -> float:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null:
		return INF
	return global_position.distance_to(_player.global_position)

func _on_body_entered(body: Node2D) -> void:
	if collected or not (body is Player):
		return
	if kind == Kind.BONUS and not GameManager.has_level_key():
		_chest_state = ChestState.HIGHLIGHT
		_sprite.frame = int(_chest_state)
		AudioManager.play_sfx(&"boss_block")
		GameManager.haptic(18, 0.3)
		return
	collected = true
	set_deferred(&"monitoring", false)
	# El cofre NO se oculta: se queda abierto en el escenario. Un cofre que desaparece al
	# tocarlo no se distingue de una moneda, y además borra la prueba de que ya lo abriste.
	if kind == Kind.BONUS:
		GameManager.consume_level_key()
		# El poder NO se concede aquí: se anota que hay una elección pendiente y se
		# ofrece al terminar el nivel. El cofre está a doce celdas del inicio como
		# mínimo, así que aquí ya casi no queda nivel donde gastarlo.
		GameManager.open_chest()
		_chest_state = ChestState.OPENING
		_chest_timer = 0.0
		AudioManager.play_sfx(&"secret_unlock")
		if _glow != null:
			_glow.set_active(true)
	else:
		_hide_visuals()

	GameManager.add_score(score)
	match kind:
		Kind.FRAGMENT, Kind.BONUS:
			# El cofre recompensa igual que un fragmento: se cambió su aspecto y su
			# comportamiento, no su valor.
			GameManager.add_fragments(amount)
			EventBus.fragment_collected.emit(amount, global_position)
			AudioManager.play_sfx(&"pickup_fragment")
		Kind.CRYSTAL:
			EventBus.crystal_collected.emit(color_index, global_position)
			AudioManager.play_sfx(&"pickup_crystal")
		Kind.KEY:
			GameManager.collect_level_key(global_position)
			AudioManager.play_sfx(&"checkpoint")
	GameManager.haptic(10, 0.2)

## A diferencia de los enemigos, las recogidas NO vuelven al reaparecer: si
## volviesen, morir a propósito sería una fábrica de puntos. Solo se restauran al
## reiniciar el nivel entero, y esta función existe para eso.
func restore() -> void:
	collected = false
	set_deferred(&"monitoring", true)
	_sprite.visible = kind != Kind.KEY
	var visual: CanvasItem = get_node_or_null("Visual") as CanvasItem
	if visual != null:
		visual.visible = true
	position.y = _base_y
	_chest_state = ChestState.CLOSED
	_chest_timer = 0.0
	if kind == Kind.BONUS:
		_sprite.frame = int(ChestState.CLOSED)
		# Al reiniciar el nivel el cofre vuelve a estar cerrado, así que vuelve a necesitar
		# el _process que se apagó al abrirse.
		set_process(true)
	if _glow != null:
		# Cerrado no brilla; el resto sí, porque vuelven a estar ahí para ser recogidos.
		_glow.set_active(kind != Kind.BONUS)

func set_collected_state(value: bool) -> void:
	if not value:
		restore()
		return
	collected = true
	set_deferred(&"monitoring", false)
	if kind == Kind.BONUS:
		_chest_state = ChestState.OPEN
		_chest_timer = CHEST_OPEN_TIME
		_sprite.visible = true
		_sprite.frame = int(ChestState.OPEN)
		set_process(false)
		if _glow != null:
			_glow.set_active(true)
	else:
		_hide_visuals()

## Oculta TODO lo que se ve de una recogida.
##
## EXISTE POR UN FALLO CONCRETO: la llave se quedaba en el escenario después de
## recogerla. No dibuja su sprite —nace con `Sprite.visible = false` y lo que se ve es
## el nodo `Visual`, que pinta por código en KeyVisual—, así que apagar solo `_sprite`
## no quitaba nada de la pantalla. El jugador ya tenía la llave, el HUD lo decía, y la
## llave seguía ahí invitando a volver a por ella.
##
## Lo delator es que `set_collected_state` SÍ ocultaba `Visual`: morir y reaparecer la
## hacía desaparecer, pero recogerla no. Dos rutas para lo mismo, y solo una completa.
## Por eso esto es una función y no dos bloques parecidos.
func _hide_visuals() -> void:
	_sprite.visible = false
	var visual: CanvasItem = get_node_or_null("Visual") as CanvasItem
	if visual != null:
		visual.visible = false
	# El halo se apaga con el sprite: una luz que se queda donde ya no hay nada le dice
	# al jugador que siga buscando ahí.
	if _glow != null:
		_glow.set_active(false)

## Estado del cofre, para las sondas.
func get_chest_state() -> int:
	return int(_chest_state)
