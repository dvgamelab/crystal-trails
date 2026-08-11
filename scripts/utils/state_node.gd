class_name StateNode
extends Node
## Un estado de una máquina de estados por nodos.
##
## Se llama StateNode y no State a propósito: `State` colisiona con los
## `enum State` que ya usan Player y Trail para sus máquinas por enum, y una
## clase global gana a un enum local. Nombrar bien evita ese tipo de choque.
##
## Aquí sí compensa la máquina por nodos, al contrario que en el jugador (ver el
## comentario de player.gd): cada estado de un enemigo tiene comportamiento
## propio y los estados se REPARTEN entre tipos distintos. La babosa y el hongo
## comparten "caer", el hongo y el jefe compartirán "telegrafiar". Con un enum en
## cada enemigo eso serían copias.

## La máquina a la que pertenece. La asigna StateMachine.setup().
var machine: StateMachine
## El cuerpo que controla el estado. Se guarda aquí para no escribir
## machine.body en cada línea.
var body: Node2D

## Se llama al entrar. `previous` permite decidir cosas como "si vengo de caer,
## aterriza con un golpe".
func enter(_previous: StringName) -> void:
	pass

func exit(_next: StringName) -> void:
	pass

## Lógica del estado. Se llama desde el _physics_process del cuerpo, no desde el
## de este nodo: así el cuerpo controla el orden (gravedad antes de mover).
func physics_update(_delta: float) -> void:
	pass

## Atajo para cambiar de estado desde dentro del propio estado.
func transition_to(next: StringName) -> void:
	machine.transition_to(next)
