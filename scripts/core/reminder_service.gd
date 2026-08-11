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
## ESTADO EN ANDROID, sin adornos: Godot 4 **no trae** API de notificaciones locales.
## Entregarlas de verdad exige compilar el APK con la plantilla de Gradle
## (`use_gradle_build=true`) y añadir un complemento de Android que llame a
## `NotificationManager`. Este proyecto exporta hoy con la plantilla precompilada y no
## tiene la plantilla de compilación instalada, así que `_backend` es nulo y el
## servicio programa, cancela y decide sin que salga nada en la barra de estado. En
## cuanto exista el complemento, se registra en `set_backend()` y todo lo de aquí
## empieza a entregar sin tocar una línea de esta política.
##
## POR QUÉ NO SE ENVÍA NADA MIENTRAS TANTO, en vez de simular: una notificación falsa
## que solo aparece dentro del juego no es un recordatorio, es un cartel. El objetivo
## es que el jugador vuelva cuando NO está jugando.
##
## POR QUÉ ES UN AUTOLOAD (§8 pide que sean mínimos): tiene que enterarse de que la
## aplicación se va a segundo plano, y eso llega como notificación del sistema al árbol
## principal; y tiene que sobrevivir al cambio de escena para no reprogramar en cada
## menú.

signal scheduled(entries: Array)

const CONFIG_PATH: String = "user://reminders.cfg"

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

## Silencio si acaba de jugar. Programar un aviso a dos días de una sesión que duró
## treinta segundos es hablarle a alguien que sigue en la habitación; se exige que haya
## pasado de verdad tiempo desde la última vez que se le avisó.
const MIN_HOURS_BETWEEN_REMINDERS: int = 24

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
var _last_reminder_unix: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_state()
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
	_backend = candidate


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
	if _backend != null:
		_backend.call(&"cancel_all")
	_save_state()


## El jugador se va: se programa la tanda.
##
## Devuelve las entradas programadas —id, retardo y texto— para que se puedan
## comprobar sin sistema operativo delante. Vacío significa que no se programó nada, y
## eso puede ser por tres motivos legítimos: el jugador lo desactivó, el sistema no dio
## permiso, o acaba de recibir un recordatorio hace menos de un día.
func on_player_left() -> Array:
	_pending.clear()
	if not Settings.reminders_enabled:
		_save_state()
		return []
	if not has_permission():
		# Sin permiso NO se programa y NO se vuelve a pedir aquí: insistir cada vez que
		# se cierra el juego es acoso, y en Android moderno además no funciona.
		_save_state()
		return []

	var testing: bool = DevTools.reminder_test_mode
	var now: int = int(Time.get_unix_time_from_system())
	# En modo de prueba NO se aplica la espera mínima entre tandas: si se aplicara, la
	# segunda comprobación del día no programaría nada y parecería que está roto.
	if not testing and _last_reminder_unix > 0 \
			and now - _last_reminder_unix < MIN_HOURS_BETWEEN_REMINDERS * 3600:
		_save_state()
		return []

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

	_last_reminder_unix = now
	_save_state()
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


# ---------------------------------------------------------------------------
# Persistencia
# ---------------------------------------------------------------------------
#
# Archivo APARTE de `save.json` y de `settings.cfg`, por el mismo motivo que
# `dev.cfg`: aquí solo hay una marca de tiempo de servicio. No es progreso —reiniciar
# la partida no debe reabrir la veda de avisos— y no es una preferencia del jugador
# —el interruptor sí vive en los ajustes—.

func _load_state() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	_last_reminder_unix = int(cfg.get_value("state", "last_reminder", 0))


func _save_state() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("state", "last_reminder", _last_reminder_unix)
	var err: int = cfg.save(CONFIG_PATH)
	if err != OK:
		push_warning("ReminderService: no se pudo guardar el estado (error %d)" % err)
