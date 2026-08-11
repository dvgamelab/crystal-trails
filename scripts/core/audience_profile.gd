extends Node
## Clasificacion local y neutral de audiencia para una aplicacion de publico mixto.
##
## La eleccion se solicita antes de tocar UMP o Google Mobile Ads. Solo se conserva
## una franja, nunca una fecha de nacimiento, y no sale del dispositivo. El SDK
## AdMob Next-Gen no esta autocertificado hoy para servir a menores en Google Play,
## por lo que exclusivamente una persona que declare 18 anos o mas puede activarlo.

signal choice_changed(adult: bool)

const CONFIG_PATH: String = "user://audience.cfg"
const SCHEMA_VERSION: int = 1

enum AgeBand {
	UNKNOWN,
	UNDER_13,
	AGE_13_TO_15,
	AGE_16_TO_17,
	ADULT,
}

var age_band: AgeBand = AgeBand.UNKNOWN


func _ready() -> void:
	_load_choice()


func has_choice() -> bool:
	return age_band != AgeBand.UNKNOWN


func is_adult() -> bool:
	return age_band == AgeBand.ADULT


func choose(value: AgeBand) -> bool:
	# La pantalla es de primera ejecucion. No se ofrece un interruptor para cambiar
	# de grupo y aprender que una respuesta concreta desbloquea publicidad.
	if has_choice() or value not in [
			AgeBand.UNDER_13, AgeBand.AGE_13_TO_15,
			AgeBand.AGE_16_TO_17, AgeBand.ADULT]:
		return false
	age_band = value
	_save_choice()
	choice_changed.emit(is_adult())
	return true


func _load_choice() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	var stored: int = int(cfg.get_value("audience", "age_band", AgeBand.UNKNOWN))
	if stored in [AgeBand.UNDER_13, AgeBand.AGE_13_TO_15,
			AgeBand.AGE_16_TO_17, AgeBand.ADULT]:
		age_band = stored


func _save_choice() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SCHEMA_VERSION)
	cfg.set_value("audience", "age_band", int(age_band))
	var err: int = cfg.save(CONFIG_PATH)
	if err != OK:
		push_error("AudienceProfile: no se pudo guardar la franja de edad (error %d)" % err)
