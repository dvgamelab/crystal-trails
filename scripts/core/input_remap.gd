class_name InputRemap
extends RefCounted
## Reasignación de teclas y botones de mando (Fase 14).
##
## POR QUÉ NO ES UN AUTOLOAD. Todo lo que hace es leer y escribir en `InputMap`, que ya es
## global, y en `Settings`, que ya es un autoload. Un tercer nodo global solo para eso sería
## un sitio más donde mirar sin ganar nada (§8: los autoloads se justifican o no entran).
##
## DOS DECISIONES QUE EVITAN QUE EL JUGADOR SE QUEDE ENCERRADO:
##
## 1. Reasignar NUNCA deja una acción sin tecla. Si eliges una que ya usa otra acción, las
##    dos se INTERCAMBIAN. Lo obvio sería rechazar la tecla repetida, pero entonces hay que
##    explicar por qué —y a 320x180 no hay sitio para explicar nada—, o quitársela a la otra
##    acción, y entonces te quedas sin saltar sin haber pedido quedarte sin saltar.
##
## 2. La lista de acciones reasignables está cerrada aquí. Las de depuración no entran: dejar
##    reasignar `debug_toggle` es ofrecerle al jugador que se rompa el juego a sí mismo.
##
## Las asignaciones se guardan como enteros, no como InputEvent serializados: un evento
## serializado de una versión de Godot puede no cargar en otra, y entonces el jugador
## arranca sin controles y sin saber por qué.

## Acciones que el jugador puede reasignar, en el orden en que se muestran.
const REMAPPABLE: Array[StringName] = [
	&"move_left", &"move_right", &"move_up", &"move_down",
	&"jump", &"trail", &"pause",
]

## Asignaciones de fábrica, leídas del InputMap del proyecto al arrancar. Se guardan para
## poder restaurar sin tener que duplicar aquí la tabla de project.godot, que es justo la
## clase de duplicado que se desincroniza.
static var _defaults: Dictionary = {}


## Guarda las asignaciones de fábrica. Se llama una vez al arrancar, ANTES de aplicar las
## del jugador.
static func capture_defaults() -> void:
	if not _defaults.is_empty():
		return
	for action: StringName in REMAPPABLE:
		if InputMap.has_action(action):
			_defaults[action] = InputMap.action_get_events(action).duplicate()


## Aplica al InputMap lo que el jugador tenga guardado.
static func apply_saved() -> void:
	capture_defaults()
	for action: StringName in REMAPPABLE:
		var code: int = int(Settings.key_bindings.get(String(action), -1))
		if code < 0:
			continue
		_set_key(action, code)


## Tecla asignada a una acción, o -1 si usa la de fábrica.
static func get_key(action: StringName) -> int:
	if not InputMap.has_action(action):
		return -1
	for event: InputEvent in InputMap.action_get_events(action):
		var key: InputEventKey = event as InputEventKey
		if key != null:
			return int(key.physical_keycode if key.physical_keycode != 0 else key.keycode)
	return -1


## Nombre legible de la tecla de una acción, para enseñarlo en la pantalla de opciones.
static func get_key_name(action: StringName) -> String:
	var code: int = get_key(action)
	if code <= 0:
		return "-"
	return OS.get_keycode_string(code)


## Asigna una tecla a una acción. Si la tecla ya la usaba otra, las intercambia.
##
## Devuelve el nombre de la acción con la que se ha intercambiado, o una cadena vacía si no
## hubo intercambio. Quien llama lo usa para avisar de lo que ha pasado: un intercambio
## silencioso deja al jugador preguntándose por qué ahora salta con otra tecla.
static func rebind(action: StringName, code: int) -> StringName:
	if not REMAPPABLE.has(action) or code <= 0:
		return &""

	var swapped: StringName = &""
	for other: StringName in REMAPPABLE:
		if other == action:
			continue
		if get_key(other) == code:
			# La otra acción se queda con la que soltamos, nunca sin ninguna.
			var freed: int = get_key(action)
			if freed > 0:
				_set_key(other, freed)
				Settings.key_bindings[String(other)] = freed
			swapped = other
			break

	_set_key(action, code)
	Settings.key_bindings[String(action)] = code
	Settings.commit(&"controls")
	return swapped


## Devuelve todas las acciones a como venían de fábrica.
static func reset() -> void:
	capture_defaults()
	for action: StringName in REMAPPABLE:
		if not _defaults.has(action):
			continue
		InputMap.action_erase_events(action)
		for event: InputEvent in (_defaults[action] as Array):
			InputMap.action_add_event(action, event)
	Settings.key_bindings.clear()
	Settings.commit(&"controls")


## Sustituye la tecla de una acción conservando lo demás (botones de mando, ratón).
##
## Se borra solo el evento de TECLADO: si se borrasen todos, reasignar una tecla dejaría de
## funcionar el mando para esa acción, que no es lo que nadie pide al cambiar una tecla.
static func _set_key(action: StringName, code: int) -> void:
	if not InputMap.has_action(action):
		return
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			InputMap.action_erase_event(action, event)
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = code
	InputMap.action_add_event(action, key)
