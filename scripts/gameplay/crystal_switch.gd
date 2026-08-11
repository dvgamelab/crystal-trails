class_name CrystalSwitch
extends Area2D
## Cristal-interruptor: golpearlo con el sendero abre las puertas del nivel.
##
## Cuarto elemento interactivo del Bosque, y el que introduce la idea de «acción a
## distancia»: lo que tocas aquí cambia algo que está allí. Es lo que convierte un tramo
## de plataformas en un pequeño puzle sin añadir ninguna mecánica que el jugador tenga
## que aprender — ya sabe lanzar arcos.
##
## Comparte capa con los bloques rompibles (64) por el mismo motivo: la del sendero la
## mira y la hurtbox del jugador no, así que se puede golpear sin morir al rozarlo.

const CRYSTAL_OFF: Color = Color("4a7fa8")
const CRYSTAL_OFF_LIGHT: Color = Color("7fb4d6")
const CRYSTAL_ON: Color = Color("f0d060")
const CRYSTAL_ON_LIGHT: Color = Color("fff3b8")
const BASE: Color = Color("4b3a2a")
const OUTLINE: Color = Color("1d1526")

var activated: bool = false

class SwitchVisual extends Node2D:
	var lit: bool = false
	var pulse: float = 0.0

	const MOSS: Color = Color("4f7f34")
	const ROCK: Color = Color("6f6a5e")
	const ROCK_DARK: Color = Color("3d3a33")

	## Cristal brotando de una peana de PIEDRA MUSGOSA, no de un rectangulo.
	##
	## La peana era una caja de dos rectangulos y el cristal un rombo plano; al lado de
	## las rocas del terreno se leia como un icono pegado encima. Ahora la peana tiene
	## silueta irregular con musgo —el mismo verde del resto— y el cristal tres caras
	## con la luz arriba-izquierda del escenario.
	##
	## SIGUE DESTACANDO: es el unico objeto cian de la pantalla y al activarse cambia a
	## dorado y late. Un interruptor que no se distingue no es un interruptor.
	func _draw() -> void:
		var body: Color = CrystalSwitch.CRYSTAL_ON if lit else CrystalSwitch.CRYSTAL_OFF
		var light: Color = CrystalSwitch.CRYSTAL_ON_LIGHT if lit \
				else CrystalSwitch.CRYSTAL_OFF_LIGHT

		# Peana de piedra: perfil irregular columna a columna.
		for column: int in 15:
			var x: float = -7.0 + float(column)
			var edge: float = minf(float(column), 14.0 - float(column))
			var height: float = 3.0 + minf(edge, 2.0) + float(absi(column * 29) % 2)
			draw_rect(Rect2(x, -height - 1.0, 1.0, height + 1.0), CrystalSwitch.OUTLINE)
			draw_rect(Rect2(x, -height, 1.0, height), ROCK)
			if column > 10:
				draw_rect(Rect2(x, -height, 1.0, height), ROCK_DARK)
			# Musgo en el canto de la peana, como en las cornisas.
			if (column + int(absi(column * 17) % 3)) % 3 != 0:
				draw_rect(Rect2(x, -height, 1.0, 1.0), MOSS)

		# Cristal: tres caras, no un rombo plano.
		var top: float = -21.0 - (2.0 * pulse if lit else 0.0)
		var outline := PackedVector2Array([
			Vector2(0.0, top), Vector2(6.0, -12.0), Vector2(3.0, -5.0),
			Vector2(-3.0, -5.0), Vector2(-6.0, -12.0),
		])
		draw_colored_polygon(outline, body)
		# Cara izquierda iluminada y canto derecho en sombra.
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, top), Vector2(0.0, -5.0), Vector2(-3.0, -5.0),
			Vector2(-6.0, -12.0),
		]), light)
		draw_line(Vector2(6.0, -12.0), Vector2(3.0, -5.0),
				CrystalSwitch.OUTLINE, 1.0)
		var closed := outline.duplicate()
		closed.append(outline[0])
		draw_polyline(closed, CrystalSwitch.OUTLINE, 1.0)

var _visual: SwitchVisual
var _time: float = 0.0

func _ready() -> void:
	add_to_group(&"crystal_switch")
	_visual = SwitchVisual.new()
	_visual.name = "Visual"
	add_child(_visual)

func _process(delta: float) -> void:
	_time += delta
	if not activated:
		return
	_visual.pulse = 0.5 + 0.5 * sin(_time * 4.0)
	_visual.queue_redraw()

## Contrato con TrailSystem, igual que enemigos y bloques. No muere: se enciende.
func kill(_award: bool = true) -> void:
	if activated:
		return
	activated = true
	_visual.lit = true
	_visual.queue_redraw()
	set_process(true)
	AudioManager.play_sfx(&"secret_unlock", 1.1, 0.0)
	GameManager.haptic(18, 0.4)
	EventBus.switch_activated.emit(global_position)
