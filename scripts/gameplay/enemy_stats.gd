class_name EnemyStats
extends Resource
## Balance de un enemigo. Cero números mágicos en los scripts (§8).
##
## Es un solo recurso con grupos para todos los tipos, no uno por tipo. Motivo:
## los 5 enemigos del MVP y los de los mundos 2-8 comparten la mayoría de campos,
## y con un recurso por tipo cada campo nuevo habría que añadirlo N veces. Un
## enemigo ignora simplemente los grupos que no le tocan.

@export_group("General")
@export var move_speed: float = 28.0
@export var gravity: float = 900.0
@export var max_fall_speed: float = 400.0
## Puntos al eliminarlo.
@export var score_value: int = 100
## Fragmentos que suelta (se abonan directamente, sin objeto que recoger).
@export var fragments: int = 1

@export_group("Patrulla")
## Si es false, camina fuera de los bordes y cae. La babosa eléctrica de §6.7 lo
## hace a propósito: es lo que la vuelve predecible y aprovechable.
@export var turn_at_ledges: bool = false
## Distancia de patrulla para los que vuelan, medida desde su posición inicial.
@export var patrol_distance: float = 56.0

@export_group("Vuelo")
## Amplitud del vuelo sinusoidal en px.
@export var fly_amplitude: float = 16.0
## Oscilaciones por segundo.
@export var fly_frequency: float = 1.1

@export_group("Explosion")
## Radio en el que detecta al jugador y empieza a telegrafiar.
@export var detect_radius: float = 46.0
## §6.7: 500 ms de telegrafía. Ninguna muerte debe sentirse injusta.
@export var telegraph_time: float = 0.5
## Radio del daño real de la explosión.
@export var explode_radius: float = 34.0
## Cuánto dura activa el área de daño.
@export var explode_active_time: float = 0.14

@export_group("Pisotón")
## Si puede derrotarse cayéndole encima.
##
## Es un DATO y no una lista de tipos en el código porque no todos deben serlo, y cuáles
## sí es una decisión de diseño que cambiará: un hongo explosivo o una planta con dientes
## no se pisan, y los jefes tampoco (§6.8 lo dice explícitamente para la tortuga). Con un
## campo aquí, revisar la regla es abrir los `.tres` en fila.
##
## AVISO DE DISEÑO: mientras no haya una señal visual que distinga a los que se pueden
## pisar, activarlo en un enemigo nuevo es pedirle al jugador que lo averigüe muriendo —y
## un golpe mata (§6.1). Va desactivado por defecto a propósito.
@export var stompable: bool = false

@export_group("Rastro al morir")
## La babosa deja un charco eléctrico 1 s (§6.7).
@export var leaves_puddle: bool = false
@export var puddle_time: float = 1.0
