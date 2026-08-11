class_name PlayerStats
extends Resource
## Todos los valores de balance del jugador. Cero numeros magicos en player.gd.
##
## Los valores iniciales son los de §6.1 del GDD. NO son sagrados: estan aqui
## precisamente para tocarlos en caliente desde el overlay de depuracion (F3) y
## quedarse con lo que se sienta bien, no con lo que este escrito.

@export_group("Movimiento horizontal")
## Velocidad punta al correr.
##
## SUELO DURO EN 100 px/s, medido: con un salto completo desde carrerilla el
## alcance horizontal es 60,5 px a 110 y 47,3 px a 86. El foso de 3 tiles del
## nivel 1 mide 48 px, asi que por debajo de ~100 px/s DEJA DE SER CRUZABLE y el
## nivel se vuelve imposible. Los valores medidos:
##
##   110 -> 60,5 px    104 -> 57,2 px    98 -> 53,9 px    92 -> 50,6 px
##
## Bajado de 110 a 104 en CT01 ("va muy rapido"): es la mayor reduccion que deja
## un margen decente (9 px) sobre el foso. El resto de la sensacion de "demasiado
## sensible" NO se arregla aqui sino con Settings.joystick_curve, que da control
## fino sin tocar el techo. Si tocas esto, pasa tests/ct_probe.tscn.
@export var move_speed: float = 104.0
## Aceleracion en suelo hasta move_speed. Bajada de 900 a 760 en CT01: hace el
## arranque menos nervioso y solo cuesta 2 px de pista para llegar al tope.
@export var acceleration: float = 760.0
## Deceleracion al soltar el eje en suelo.
@export var ground_friction: float = 1200.0
## En el aire se acelera algo menos: da peso sin quitar control.
@export var air_acceleration: float = 700.0
## Rozamiento aereo al soltar el eje. Bajo a proposito: conserva inercia.
@export var air_friction: float = 400.0
## Multiplicador de aceleracion al cambiar de sentido. >1 hace los giros
## nitidos, que es lo que espera un jugador de arcade.
@export_range(1.0, 4.0, 0.1) var turn_multiplier: float = 2.2

@export_group("Salto")
## Altura NOMINAL del salto en px: la que se alcanzaria con gravedad constante.
## La velocidad inicial se deriva de esto y de la gravedad, asi que cambiar la
## gravedad NO cambia la altura.
##
## Ojo, medido: el apex hang reduce la gravedad cerca del punto alto, y eso
## anade unos 4 px de altura real. Con los valores por defecto la altura
## EFECTIVA medida es ~44 px (el numero que pide el GDD y el que importa para
## disenar niveles), con 40 px de nominal. Si tocas apex_hang_time o
## apex_gravity_scale, vuelve a pasar tests/gamefeel_probe.tscn: los muros de
## 3 tiles (48 px) dejan de ser infranqueables si la altura efectiva se acerca
## a 48, y ahi el juego empieza a sentirse arbitrario.
@export var jump_height: float = 40.0
## Gravedad de subida.
@export var gravity: float = 1300.0
## Gravedad de bajada. Mayor que la de subida: la caida pesa mas (§6.1).
@export var fall_gravity: float = 1600.0
## Tope de velocidad de caida.
@export var max_fall_speed: float = 520.0
## Al soltar el boton durante la subida, la velocidad vertical se multiplica por
## esto. Da salto de altura variable sin necesidad de dos alturas distintas.
@export_range(0.0, 1.0, 0.05) var jump_cut_multiplier: float = 0.45

@export_group("Game feel")
## Coyote time: margen para saltar despues de salir de una plataforma.
@export_range(0.0, 0.25, 0.005) var coyote_time: float = 0.09
## Jump buffering: margen para pulsar salto antes de tocar el suelo.
@export_range(0.0, 0.30, 0.005) var jump_buffer_time: float = 0.12
## Apex hang: cerca del punto mas alto la gravedad se reduce durante un
## instante. Es lo que hace que un salto "flote" y se sienta controlable.
@export_range(0.0, 0.20, 0.005) var apex_hang_time: float = 0.06
## Umbral de velocidad vertical (px/s) por debajo del cual se considera apex.
@export var apex_threshold: float = 45.0
## Escala de gravedad durante el apex.
@export_range(0.0, 1.0, 0.05) var apex_gravity_scale: float = 0.3

@export_group("Presentacion")
## Duracion del freeze frame al aterrizar fuerte (§6.1: 60-90 ms).
@export_range(0.0, 0.2, 0.005) var land_freeze_time: float = 0.06
## Velocidad de caida a partir de la cual el aterrizaje es "fuerte".
@export var hard_land_speed: float = 300.0
## Intensidad del squash al aterrizar (1.0 = sin deformar).
@export_range(1.0, 1.6, 0.05) var land_squash: float = 1.25
## Intensidad del stretch al saltar.
@export_range(1.0, 1.6, 0.05) var jump_stretch: float = 1.15
## Cuanto tarda el sprite en recuperar su escala.
@export_range(0.02, 0.4, 0.01) var squash_recovery: float = 0.12

@export_group("Colisiones")
## Longitud del snap al suelo: evita despegarse en rampas y bordes.
@export var floor_snap_length: float = 4.0

## Velocidad inicial de salto (negativa, hacia arriba) derivada de altura y
## gravedad: v = sqrt(2 * g * h).
func get_jump_velocity() -> float:
	return -sqrt(2.0 * gravity * jump_height)
