class_name SecretTracker
extends Node
## El secreto insignia del juego (§6.10): recoger los 7 cristales de color en
## ORDEN CROMÁTICO abre una sala oculta.
##
## La regla NO se explica en ningún tutorial. Es lo que el documento pide, y es
## deliberado: un secreto que el juego te cuenta no se comparte entre jugadores.
## Lo único que se muestra es el progreso —cuántos cristales seguidos van en
## orden— para que quien esté cerca note que ahí pasa algo.
##
## Se es estricto con el orden a propósito: coger uno fuera de sitio reinicia la
## cuenta, aunque el cristal ya recogido siga contando para la puntuación. Si
## perdonase el fallo, el secreto se resolvería sin querer y dejaría de ser uno.

signal unlocked

## Cuántos cristales hay que encadenar. 7 = los colores del arcoíris.
@export var required_count: int = 7

var matched: int = 0
var is_unlocked: bool = false

var _level_id: StringName = &""
var _checkpoint_matched: int = 0
var _checkpoint_unlocked: bool = false

func _ready() -> void:
	add_to_group(&"secret_tracker")
	EventBus.crystal_collected.connect(_on_crystal_collected)
	EventBus.checkpoint_reached.connect(_on_checkpoint_reached)
	EventBus.player_respawned.connect(_on_player_respawned)

func setup(level_id: StringName) -> void:
	_level_id = level_id
	matched = 0
	is_unlocked = false
	_checkpoint_matched = 0
	_checkpoint_unlocked = false

func _on_checkpoint_reached(_position: Vector2) -> void:
	_checkpoint_matched = matched
	_checkpoint_unlocked = is_unlocked

func _on_crystal_collected(color_index: int, _position: Vector2) -> void:
	if is_unlocked:
		return

	if color_index == matched:
		matched += 1
		EventBus.secret_progress.emit(matched, required_count)
		# Un tono que sube con cada acierto: la única pista de que el orden
		# importa. Quien la note, la investiga.
		AudioManager.play_sfx(&"secret_step", 1.0 + 0.07 * float(matched))
		if matched >= required_count:
			_unlock()
	else:
		if matched > 0:
			AudioManager.play_sfx(&"secret_fail")
		matched = 0
		EventBus.secret_progress.emit(matched, required_count)

func _unlock() -> void:
	is_unlocked = true
	unlocked.emit()
	EventBus.secret_unlocked.emit(_level_id)
	AudioManager.play_sfx(&"secret_unlock")
	GameManager.haptic(120, 1.0)
	GameManager.slow_motion(0.4, 0.35)

	# Queda registrado en el save: es un logro local (§9) y debe sobrevivir.
	var secrets: Dictionary = SaveSystem.get_data()["secrets"] as Dictionary
	var key: String = String(_level_id)
	var found: Array = secrets.get(key, []) as Array
	if not found.has("chromatic"):
		found.append("chromatic")
	secrets[key] = found
	SaveSystem.mark_dirty()

## Morir NO borra el secreto ya conseguido, pero sí reinicia la cuenta en curso:
## las recogidas no vuelven al reaparecer, así que la secuencia habría quedado
## imposible de completar y el jugador no sabría por qué.
func _on_player_respawned(_position: Vector2) -> void:
	matched = _checkpoint_matched
	is_unlocked = _checkpoint_unlocked
	EventBus.secret_progress.emit(matched, required_count)
