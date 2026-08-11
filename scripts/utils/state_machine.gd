class_name StateMachine
extends Node
## Máquina de estados explícita por nodos (§8).
##
## Los estados son nodos hijos: lo que hay en la escena ES la lista de estados
## posibles, sin que haya que leer código para saberlo. Cambiar el
## comportamiento de un enemigo es añadir o quitar un hijo.
##
## No usa su propio _physics_process a propósito: lo llama el cuerpo, para que el
## orden (gravedad, estado, mover, comprobar suelo) quede escrito en un solo
## sitio y sea el mismo en todos los enemigos.

signal state_changed(from: StringName, to: StringName)

## Nombre del estado inicial. Vacío = el primer hijo.
@export var initial_state: StringName = &""

var body: Node2D
var current: StateNode
var current_name: StringName = &""

var _states: Dictionary[StringName, StateNode] = {}

func setup(target: Node2D) -> void:
	body = target
	_states.clear()
	for child: Node in get_children():
		if child is StateNode:
			var state: StateNode = child as StateNode
			state.machine = self
			state.body = target
			_states[StringName(child.name)] = state

	if _states.is_empty():
		push_error("StateMachine en %s no tiene estados" % target.name)
		return

	var first: StringName = initial_state
	if first == &"" or not _states.has(first):
		first = _states.keys()[0]
	_enter(first, &"")

func transition_to(next: StringName) -> void:
	if next == current_name:
		return
	if not _states.has(next):
		push_error("StateMachine: no existe el estado '%s' en %s" % [next, body.name])
		return
	var previous: StringName = current_name
	if current != null:
		current.exit(next)
	_enter(next, previous)
	state_changed.emit(previous, next)

## Vuelve al estado inicial SIEMPRE, aunque ya sea el actual.
##
## Hace falta porque transition_to() ignora las transiciones al mismo estado, y
## eso dejaba un enemigo reaparecido atascado: un hongo que ya había explotado
## seguía en el estado Explode con su bandera de "ya terminé" puesta, así que al
## revivir nunca volvía a explotar. Lo encontró la sonda de H4.
func restart() -> void:
	var first: StringName = initial_state
	if first == &"" or not _states.has(first):
		if _states.is_empty():
			return
		first = _states.keys()[0]
	if current != null:
		current.exit(first)
	_enter(first, current_name)

func _enter(next: StringName, previous: StringName) -> void:
	current_name = next
	current = _states[next]
	current.enter(previous)

func physics_update(delta: float) -> void:
	if current != null:
		current.physics_update(delta)

func has_state(name: StringName) -> bool:
	return _states.has(name)
