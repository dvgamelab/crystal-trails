class_name SulfurVent
extends Node2D
## Fumarola de azufre: una grieta que respira gas caliente cada pocos segundos.
##
## ES EL ÚNICO PELIGRO BLANDO DEL MUNDO. Todo lo demás aquí mata al tocarlo —la lava,
## las criaturas, el vacío—, y un mundo entero de muertes instantáneas se juega de una
## sola manera: parado, esperando a que pase el peligro. El gas no mata: DISPARA EL
## MEDIDOR DE CALOR. Cruzarlo es una decisión con precio, no un error, y el precio se
## paga en el recurso que el bioma ya administra en vez de en una vida.
##
## Por eso también se resuelve como la sombra y no como la lava: sin `Area2D`. El
## controlador ya recorre `volcano_shade` cada fotograma para restar calor; recorrer
## `sulfur_vent` para sumarlo es la misma operación con el signo cambiado, y mantiene
## las dos mitades del medidor en un solo sitio donde se pueden leer juntas.
##
## El ciclo tiene TRES tiempos y no dos, y ese es el diseño entero:
##
##   dormida  → la columna no está, se puede pasar;
##   siseo    → la columna todavía no está pero la boca ya brilla y escupe chispas;
##   emisión  → la columna está.
##
## El siseo es lo que convierte el peligro en un puzle de ritmo en vez de en una
## trampa. Sin aviso, la primera vez que erupta debajo del jugador es injusto; con
## aviso, quien mira aprende el compás y quien no mira paga calor. La ventisca del
## hielo hace exactamente lo mismo con `ICE_GUST_WARNING`, así que el jugador ya
## conoce la gramática: brillo = va a pasar algo aquí.

## Segundos de cada tramo del ciclo.
const DORMANT: float = 2.6
const HISS: float = 0.8
const VENTING: float = 1.7
const CYCLE: float = DORMANT + HISS + VENTING

## Alto de la columna en píxeles. Tres celdas: suficiente para tapar un salto normal
## sin cerrar un corredor de cuatro celdas de alto.
const COLUMN_HEIGHT: float = 96.0
const COLUMN_HALF_WIDTH: float = 13.0

## Cuánto calor añade por segundo dentro de la columna, en unidades del medidor.
##
## Está medido contra `VolcanoWorldController`: la acumulación normal al sol junto a
## una colada es `heat_rate` (0,035 en los mapas calientes) por 1,0, o sea unas 28
## segundos de cero a muerte. El gas suma 0,22/s, así que aguantar dentro sube el
## medidor entero en menos de cinco segundos. Cruzarlo de un salto cuesta poco; vivir
## dentro, todo.
const HEAT_PER_SECOND: float = 0.22

enum Phase { DORMANT, HISS, VENTING }

## Desfase inicial. Dos fumarolas seguidas con el mismo compás son una sola pared que
## se abre y se cierra; desfasadas, son un camino que hay que leer.
@export var phase_offset: float = 0.0

var _time: float = 0.0
var _phase: Phase = Phase.DORMANT


func _ready() -> void:
	add_to_group(&"sulfur_vent")
	z_index = 4
	_time = phase_offset


func _process(delta: float) -> void:
	if GameManager.state != GameManager.GameState.PLAYING:
		return
	_time = fmod(_time + delta, CYCLE)
	var next: Phase = _phase_at(_time)
	# Solo se redibuja al cambiar de tramo o mientras hay algo que animar: una
	# fumarola dormida no puede costar un `queue_redraw` por fotograma.
	if next != _phase:
		_phase = next
		queue_redraw()
	elif _phase != Phase.DORMANT:
		queue_redraw()


func _phase_at(time: float) -> Phase:
	if time < DORMANT:
		return Phase.DORMANT
	if time < DORMANT + HISS:
		return Phase.HISS
	return Phase.VENTING


func is_venting() -> bool:
	return _phase == Phase.VENTING


## Rectángulo del gas en coordenadas de mundo, o uno vacío si no está emitiendo.
func get_column() -> Rect2:
	if not is_venting():
		return Rect2()
	return Rect2(global_position.x - COLUMN_HALF_WIDTH,
			global_position.y - COLUMN_HEIGHT,
			COLUMN_HALF_WIDTH * 2.0, COLUMN_HEIGHT)


func _draw() -> void:
	_draw_mouth()
	match _phase:
		Phase.HISS:
			_draw_hiss()
		Phase.VENTING:
			_draw_column()
		_:
			pass


## La boca es siempre visible: un peligro que desaparece del todo cuando está dormido
## no se puede planificar.
func _draw_mouth() -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13.0, 0.0), Vector2(-8.0, -7.0),
		Vector2(8.0, -7.0), Vector2(13.0, 0.0),
	]), Color("241c1a"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-7.0, -6.0), Vector2(-4.0, -9.0),
		Vector2(4.0, -9.0), Vector2(7.0, -6.0),
	]), Color("3a2c26"))
	# Costra de azufre alrededor: es lo que da el color al sitio aunque esté apagado.
	draw_rect(Rect2(-13.0, -2.0, 26.0, 2.0), Color("6e6a2c"))


func _draw_hiss() -> void:
	var t: float = (_time - DORMANT) / HISS
	# Late cada vez más rápido conforme se acerca la emisión.
	var pulse: float = 0.45 + 0.55 * absf(sin(t * TAU * (1.5 + 2.5 * t)))
	draw_rect(Rect2(-6.0, -10.0, 12.0, 4.0),
			Color(0.85, 0.92, 0.35, 0.30 + 0.55 * pulse))
	# Chispas cortas saliendo de la boca, siempre las mismas: es una señal, no ruido.
	for i: int in 4:
		var offset: float = -5.0 + float(i) * 3.4
		var height: float = 5.0 + 7.0 * pulse * (0.6 + 0.4 * float((i * 7) % 5) / 4.0)
		draw_line(Vector2(offset, -8.0), Vector2(offset, -8.0 - height),
				Color(0.95, 0.98, 0.55, 0.20 + 0.50 * pulse), 1.0)


func _draw_column() -> void:
	var t: float = (_time - DORMANT - HISS) / VENTING
	# Sube rápido y se retira despacio: al revés se leería como un telón bajando.
	var reach: float = COLUMN_HEIGHT * minf(1.0, t * 4.0) * (1.0 - 0.25 * t * t)
	var steps: int = 10
	for i: int in steps:
		var f: float = float(i) / float(steps - 1)
		var y: float = -reach * f
		# La columna se abre hacia arriba, como un penacho.
		var half: float = COLUMN_HALF_WIDTH * (0.42 + 0.58 * f)
		# Ondula: el gas no es un rectángulo.
		var sway: float = sin(f * 5.5 + t * 7.0) * 3.2 * f
		var alpha: float = (0.62 - 0.34 * f) * (1.0 - 0.55 * t * t)
		draw_rect(Rect2(sway - half, y - reach / float(steps), half * 2.0,
				reach / float(steps) + 1.0),
				Color(0.83, 0.90, 0.32, alpha))
	# Núcleo claro: sin él el penacho es una mancha y no se distingue del fondo.
	draw_rect(Rect2(-3.5, -reach * 0.82, 7.0, reach * 0.82),
			Color(0.97, 1.0, 0.72, 0.34 * (1.0 - t * 0.6)))
