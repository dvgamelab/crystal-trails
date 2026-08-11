class_name AirCurrent
extends Area2D
## Corriente ascendente: dentro de ella el jugador sube o planea.
##
## Tercer elemento interactivo del Bosque. A diferencia de la seta —un impulso puntual—
## esto es una zona sostenida: se entra, se sube y se decide dónde salir. Sirve para
## cruzar huecos anchos y para subir por chimeneas sin gastar arcos, que es la variedad
## que pide el ticket sin quitarle protagonismo al sendero.
##
## Una celda `w` del mapa es UNA corriente. Para hacer una columna alta se apilan varias
## en el mapa, y así la forma de la corriente se dibuja en el propio ASCII en lugar de
## configurarse con números.

## Aceleración hacia arriba, en px/s². Por encima de la gravedad (2500) para que dentro
## se suba de verdad; si fuese menor solo frenaría la caída.
const LIFT: float = 3400.0
## Tope de velocidad de ascenso. Sin él, una columna de cinco celdas escupe al jugador
## fuera del nivel.
const MAX_RISE: float = 190.0

const GUST_PALE: Color = Color(0.78, 0.95, 1.0, 0.30)
const GUST_SOFT: Color = Color(0.62, 0.88, 1.0, 0.18)

var _time: float = 0.0
var _visual: GustVisual

## Rachas que suben: tres galones desplazándose hacia arriba y desapareciendo al llegar
## al borde. Es lo que comunica que la zona empuja, y hacia dónde.
class GustVisual extends Node2D:
	var phase: float = 0.0
	var extent: Vector2 = Vector2(32.0, 32.0)

	func _draw() -> void:
		for i: int in 3:
			var t: float = fmod(phase + float(i) / 3.0, 1.0)
			var y: float = extent.y * 0.5 - t * extent.y
			# Se desvanece al nacer y al morir, para que no aparezca de golpe.
			var fade: float = sin(t * PI)
			var color: Color = AirCurrent.GUST_PALE
			color.a *= fade
			var half: float = extent.x * 0.28
			draw_line(Vector2(-half, y + 3.0), Vector2(0.0, y), color, 1.0)
			draw_line(Vector2(0.0, y), Vector2(half, y + 3.0), color, 1.0)

func _ready() -> void:
	add_to_group(&"air_current")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_visual = GustVisual.new()
	_visual.name = "Visual"
	var shape: CollisionShape2D = get_node_or_null("Shape") as CollisionShape2D
	var rectangle: RectangleShape2D = null
	if shape != null:
		rectangle = shape.shape as RectangleShape2D
	if rectangle != null:
		_visual.extent = rectangle.size
		_visual.position = shape.position
	add_child(_visual)

func _process(delta: float) -> void:
	_time += delta
	_visual.phase = fmod(_time * 0.8, 1.0)
	_visual.queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	var player: Player = body as Player
	if player == null:
		return
	player.lift_force = LIFT
	player.lift_max_rise = MAX_RISE

func _on_body_exited(body: Node2D) -> void:
	var player: Player = body as Player
	if player == null:
		return
	# Solo se apaga si NO queda dentro de otra corriente. Con columnas apiladas, salir
	# de una celda entra en la siguiente en el mismo frame, y sin esta comprobación el
	# orden de las señales podía dejar el empuje apagado en mitad de la subida.
	for other: Node in get_tree().get_nodes_in_group(&"air_current"):
		if other == self:
			continue
		var area: Area2D = other as Area2D
		if area != null and area.overlaps_body(player):
			return
	player.lift_force = 0.0
	player.lift_max_rise = 0.0
