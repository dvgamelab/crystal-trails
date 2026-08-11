class_name ShadeZone
extends Node2D
## Refugio de sombra del Mundo 3: baja el medidor de calor mientras el jugador esté
## cerca.
##
## Es el reverso exacto de la baliza térmica del hielo. Allí el mundo te enfría siempre
## y la baliza es un punto al que ACERCARSE; aquí el mundo te calienta cerca de la lava
## y la sombra es un punto en el que RESPIRAR. La consecuencia de diseño es la que
## importa: en el hielo la ruta óptima encadena balizas, y aquí encadena sombras
## mientras esquiva coladas, así que los dos medidores producen recorridos distintos
## con la misma pieza de interfaz.
##
## No tiene área de física: `VolcanoWorldController` mide distancia contra el grupo.
## Un `Area2D` por refugio sería una comprobación por frame para responder a algo que
## ya se sabe con una resta.

const PILLAR_HEIGHT: float = 34.0

func _ready() -> void:
	add_to_group(&"volcano_shade")
	z_index = -2
	queue_redraw()


## Se dibuja con la paleta de basalto del bioma, no con la suya.
##
## La primera versión era violeta (`3a2a5e` y `6a5aa0`) porque ese era el color de la
## roca cuando se escribió. Al corregir el terreno a basalto oscuro, los refugios se
## quedaron con el color viejo y aparecían como dos setas azules brillantes clavadas
## en mitad de la arena del jefe: lo más saturado de la pantalla era el escenario. Una
## visera de piedra tiene que ser piedra; lo que la señala es la SOMBRA que proyecta,
## que es la única parte que puede permitirse llamar la atención.
func _draw() -> void:
	# Un saliente de basalto que proyecta sombra: la lectura tiene que ser «aquí no
	# te da el calor», no «aquí hay un objeto».
	var slab := PackedVector2Array([
		Vector2(-22.0, -PILLAR_HEIGHT),
		Vector2(20.0, -PILLAR_HEIGHT - 4.0),
		Vector2(24.0, -PILLAR_HEIGHT + 9.0),
		Vector2(-19.0, -PILLAR_HEIGHT + 12.0),
	])
	draw_colored_polygon(slab, Color("2c2223"))
	draw_line(Vector2(-22.0, -PILLAR_HEIGHT + 1.0),
			Vector2(20.0, -PILLAR_HEIGHT - 3.0), Color("5c4a44"), 2.0)
	# Pie estrecho: deja ver que la sombra la da la visera, no el pilar.
	draw_rect(Rect2(-6.0, -PILLAR_HEIGHT + 10.0, 12.0, PILLAR_HEIGHT - 10.0),
			Color("1f1819"))
	draw_line(Vector2(-6.0, -PILLAR_HEIGHT + 10.0), Vector2(-6.0, -1.0),
			Color("453734"), 1.0)
	# Mancha de sombra. Tira a frío a propósito —en un mundo que va todo al naranja, el
	# refugio se lee por contraste de temperatura y ésa es justo su información—, pero
	# OSCURA Y TRANSPARENTE: con el azul subido era una barra marina flotando en mitad
	# de la pantalla, y muchos refugios cuelgan en el aire, así que la mancha no tiene
	# suelo donde apoyarse y se veía entera.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-30.0, -2.0), Vector2(28.0, -2.0),
		Vector2(22.0, 3.0), Vector2(-25.0, 3.0),
	]), Color(0.07, 0.08, 0.11, 0.42))
