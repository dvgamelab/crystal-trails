class_name GateDoor
extends StaticBody2D
## Puerta de raíces: bloquea el paso hasta que se golpea un cristal-interruptor.
##
## La pareja del `CrystalSwitch`. Escucha el bus en lugar de que el interruptor la
## conozca, porque en un mapa ASCII no hay forma de escribir qué interruptor abre qué
## puerta; ver la explicación en `EventBus.switch_activated`.
##
## SE QUEDA ABIERTA. No se vuelve a cerrar al morir el jugador, igual que un bloque
## rompible no se rehace: son cambios en el escenario, no enemigos. Volver a cerrarla
## obligaría a rehacer el puzle en cada muerte, que es exactamente el tipo de castigo que
## convierte un reto en una tarea.

const ROOT: Color = Color("5a4326")
const ROOT_LIGHT: Color = Color("8a6a3c")
const ROOT_DARK: Color = Color("2f2113")
const LEAF: Color = Color("4f7f34")

## Cuánto tarda en retirarse, en segundos.
const OPEN_TIME: float = 0.45

var opened: bool = false

@onready var _shape: CollisionShape2D = $Shape

class DoorVisual extends Node2D:
	var half: float = 16.0
	## 0 cerrada, 1 retirada del todo.
	var retract: float = 0.0

	func _draw() -> void:
		var s: float = half
		# La puerta se HUNDE hacia abajo al abrirse: se retira dentro del suelo en vez
		# de desvanecerse, para que se lea como un mecanismo y no como un borrado.
		var offset: float = retract * s * 2.0
		var top: float = -s * 2.0 + offset
		if retract >= 1.0:
			return
		# CELOSÍA DE RAÍCES CON HUECOS, no una losa con tres rayas.
		#
		# La versión anterior era un rectángulo relleno y se leía como un bloque de
		# otro juego. Una reja tiene que verse como reja: por los huecos se ve el
		# fondo, y eso comunica «esto se abre» mucho mejor que cualquier icono.
		#
		# Las raíces serpentean con ruido estable —dos verticales seguidas no se
		# parecen— y llevan luz a la izquierda y sombra a la derecha, como el resto.
		var height: float = s * 2.0
		for i: int in 4:
			var base: float = -s + 4.0 + float(i) * 8.0
			for row: int in int(height) - 2:
				var y: float = top + 1.0 + float(row)
				var sway: float = sin((float(row) + float(i) * 7.0) * 0.22) * 2.0
				var x: float = base + sway
				draw_rect(Rect2(x, y, 3.0, 1.0), GateDoor.ROOT)
				draw_rect(Rect2(x, y, 1.0, 1.0), GateDoor.ROOT_LIGHT)
				draw_rect(Rect2(x + 3.0, y, 1.0, 1.0), GateDoor.ROOT_DARK)

		# Travesaños que atan la celosía, a alturas irregulares.
		for band: int in 3:
			var by: float = top + 5.0 + float(band) * 9.0
			draw_rect(Rect2(-s + 2.0, by, s * 2.0 - 4.0, 2.0), GateDoor.ROOT_DARK)
			draw_rect(Rect2(-s + 2.0, by, s * 2.0 - 5.0, 1.0), GateDoor.ROOT_LIGHT)

		# Musgo en el travesaño de arriba: el mismo remate que llevan las cornisas.
		for column: int in int(s * 2.0) - 4:
			var mx: float = -s + 2.0 + float(column)
			var lip: float = 2.0 + float(absi(column * 37) % 3)
			draw_rect(Rect2(mx, top + 1.0, 1.0, lip), GateDoor.LEAF)

var _visual: DoorVisual
var _timer: float = 0.0

func _ready() -> void:
	add_to_group(&"gate_door")
	collision_layer = 1
	collision_mask = 0
	_visual = DoorVisual.new()
	_visual.name = "Visual"
	add_child(_visual)
	EventBus.switch_activated.connect(_on_switch_activated)
	set_process(false)

func _on_switch_activated(_position: Vector2) -> void:
	open()

func open() -> void:
	if opened:
		return
	opened = true
	# La colisión se quita YA, no al terminar la animación: si esperase, el jugador que
	# vaya corriendo detrás del arco chocaría contra una puerta que ve abriéndose.
	_shape.set_deferred(&"disabled", true)
	_timer = 0.0
	set_process(true)
	AudioManager.play_sfx(&"trail_collapse", 1.15, -2.0)

func _process(delta: float) -> void:
	_timer = minf(_timer + delta / OPEN_TIME, 1.0)
	_visual.retract = _timer
	_visual.queue_redraw()
	if _timer >= 1.0:
		set_process(false)
