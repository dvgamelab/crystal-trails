extends Node
## Recordatorios para volver a jugar.
##
## QUÉ HACE Y QUÉ NO. Este nodo decide **cuándo** habría que recordarle algo al
## jugador, **qué** decirle y **cuándo callarse**. No entrega la notificación: eso lo
## hace el sistema operativo a través de `_backend`. Están separados porque la política
## —los intervalos, el silencio si acaba de jugar, el respeto al permiso— es la parte
## que hay que poder razonar y comprobar, y no debería depender de qué plataforma haya
## debajo ni de si hay complemento instalado.
##
## ESTADO EN ANDROID: Godot 4 no trae una API de notificaciones locales, por eso el
## proyecto exporta con Gradle y activa `CrystalTrailsReminders`. El complemento pide
## el permiso de Android 13+, programa alarmas del sistema y publica el aviso incluso
## con el juego cerrado. En otras plataformas `_backend` queda nulo y el servicio no
## finge recordatorios dentro del juego.
##
## POR QUÉ ES UN AUTOLOAD (§8 pide que sean mínimos): tiene que enterarse de que la
## aplicación se va a segundo plano, y eso llega como notificación del sistema al árbol
## principal; y tiene que sobrevivir al cambio de escena para no reprogramar en cada
## menú.

signal scheduled(entries: Array)

## Cuándo recordar, contando desde que se cierra el juego.
##
## LOS INTERVALOS SON EL DISEÑO ENTERO. Tres avisos repartidos en dos semanas, no uno
## diario: un juego que escribe todos los días acaba silenciado o desinstalado, y el
## segundo resultado es peor que no avisar nunca. La progresión 2 → 6 → 14 días da una
## oportunidad de volver pronto, una de acordarse y una última antes de rendirse.
##
## Después de la tercera NO se programa nada más hasta que el jugador vuelva. Un juego
## que sigue insistiendo cuando ya está claro que no vas a volver es publicidad.
const DELAYS_HOURS: Array[int] = [48, 144, 336]

## Los mismos tres avisos en minutos, para poder comprobarlos sin esperar dos días.
## Los enciende `DevTools.reminder_test_mode`; en una partida normal no se tocan.
const TEST_DELAYS_MINUTES: Array[int] = [2, 5, 10]

## Claves de los mensajes. Se eligen en ORDEN y no al azar: el primero es el más
## concreto —tienes gemas a medias— y el último el más genérico, porque a los catorce
## días lo que hay que recordar es que el juego existe, no un detalle de la partida.
const MESSAGE_KEYS: Array[StringName] = [
	&"REMINDER_GEMS", &"REMINDER_ADVENTURE", &"REMINDER_CHALLENGE",
]
const TITLE_KEY: StringName = &"REMINDER_TITLE"

## Implementación de plataforma. Contrato mínimo, tres métodos:
##   has_permission() -> bool
##   request_permission() -> void
##   schedule(id: int, title: String, body: String, delay_seconds: int) -> void
##   cancel_all() -> void
var _backend: Object = null

## Lo último que se programó, para poder comprobarlo sin sistema operativo delante.
var _pending: Array = []
var _away_session_scheduled: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_resolve_backend()
	# Arrancar el juego ES volver: se cancela lo que hubiera pendiente y se anota la
	# visita. Sin esto, quien abre la aplicación todos los días recibiría igualmente el
	# aviso de los dos días, que es la forma más rápida de que lo desactive.
	on_player_returned()


## Registra la implementación de plataforma. La llama el complemento de Android cuando
## exista; hasta entonces el servicio funciona en seco.
func set_backend(backend: Object) -> void:
	_backend = backend
	if backend != null and Settings.reminders_enabled and not has_permission():
		# Al arrancar solo se lanza una petición automática. Si el jugador la rechaza,
		# podrá volver a pedirla apagando y encendiendo el ajuste, sin que el juego le
		# enseñe el diálogo en cada inicio.
		if OS.has_feature("android") and backend.has_method(&"request_permission_once"):
			backend.call(&"request_permission_once")
		else:
			request_permission()


func _resolve_backend() -> void:
	# Los complementos de Android se exponen como singletons del motor. Se busca por
	# nombre y se acepta solo si cumple el contrato: un singleton con ese nombre y otra
	# interfaz reventaría en la primera llamada, y sería en segundo plano.
	if not OS.has_feature("android"):
		return
	if not Engine.has_singleton("CrystalTrailsReminders"):
		return
	var candidate: Object = Engine.get_singleton("CrystalTrailsReminders")
	for method: String in ["has_permission", "request_permission", "schedule",
			"cancel_all"]:
		if not candidate.has_method(method):
			push_warning("ReminderService: el complemento no implementa %s()" % method)
			return
	# Pasar SIEMPRE por el mismo punto de entrada. Asignarlo directamente dejaba el
	# complemento conectado pero se saltaba la solicitud de POST_NOTIFICATIONS; en una
	# instalación nueva de Android 13+ eso bloquea todos los avisos.
	set_backend(candidate)


func has_backend() -> bool:
	return _backend != null


## El sistema manda. Sin complemento se responde `false` y no se programa nada, que es
## exactamente lo que hay que hacer cuando no se puede entregar.
func has_permission() -> bool:
	if _backend == null:
		return false
	return bool(_backend.call(&"has_permission"))


func request_permission() -> void:
	if _backend == null:
		return
	_backend.call(&"request_permission")


# ---------------------------------------------------------------------------
# Política
# ---------------------------------------------------------------------------

## El jugador está aquí: se cancela todo lo pendiente.
##
## Es la mitad silenciosa del requisito «no enviar una nueva notificación si el jugador
## ha vuelto recientemente». No se resuelve al programar, se resuelve al volver: en
## cuanto abre el juego, cualquier recordatorio en cola deja de tener sentido y se
## retira. Si se dejaran vivos, alguien que juega a diario recibiría el aviso de los
## dos días igualmente.
func on_player_returned() -> void:
	_pending.clear()
	_away_session_scheduled = false
	if _backend != null:
		_backend.call(&"cancel_all")


## El jugador se va: se programa la tanda.
##
## Devuelve las entradas programadas —id, retardo y texto— para que se puedan
## comprobar sin sistema operativo delante. Vacío significa que el jugador lo
## desactivó o que el sistema no concedió permiso.
func on_player_left() -> Array:
	# Android puede notificar PAUSED y después CLOSE para la misma salida. Los IDs del
	# sistema ya evitan duplicados, pero conservar esta guardia impide mover los tres
	# plazos hacia delante unos segundos y mantiene la cola observable coherente.
	if _away_session_scheduled:
		return _pending.duplicate(true)
	_pending.clear()
	if not Settings.reminders_enabled:
		return []
	if not has_permission():
		# Sin permiso NO se programa y NO se vuelve a pedir aquí: insistir cada vez que
		# se cierra el juego es acoso, y en Android moderno además no funciona.
		return []

	var testing: bool = DevTools.reminder_test_mode
	var delays: Array[int] = TEST_DELAYS_MINUTES if testing else DELAYS_HOURS
	var unit: int = 60 if testing else 3600
	for i: int in delays.size():
		var delay: int = delays[i] * unit
		var entry: Dictionary = {
			"id": i + 1,
			"delay_seconds": delay,
			"title": tr(TITLE_KEY),
			"body": tr(MESSAGE_KEYS[mini(i, MESSAGE_KEYS.size() - 1)]),
			"testing": testing,
		}
		_pending.append(entry)
		if _backend != null:
			_backend.call(&"schedule", entry["id"], entry["title"], entry["body"], delay)

	_away_session_scheduled = true
	scheduled.emit(_pending.duplicate(true))
	return _pending.duplicate(true)


## Lo que hay en cola ahora mismo.
func get_pending() -> Array:
	return _pending.duplicate(true)


## Encender o apagar los recordatorios. Apagarlos retira lo que hubiera en cola en el
## acto: dejar avisos vivos después de desactivarlos convierte el interruptor en un
## adorno y es la clase de cosa por la que una tienda retira una aplicación.
func set_enabled(enabled: bool) -> void:
	Settings.reminders_enabled = enabled
	Settings.save_settings()
	if not enabled:
		on_player_returned()
	elif not has_permission():
		request_permission()


# ---------------------------------------------------------------------------
# Ciclo de vida de la aplicación
# ---------------------------------------------------------------------------

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			on_player_left()
		NOTIFICATION_APPLICATION_RESUMED:
			on_player_returned()
