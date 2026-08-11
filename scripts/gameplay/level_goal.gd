class_name LevelGoal
extends Area2D
## Portal de salida del nivel.
##
## CT05: puede estar CERRADO hasta tener todos los cristales del nivel. Quien decide
## si lo está es el nivel, que es el único que sabe cuántos cristales hay y cuántos
## quedan; aquí solo se obedece y se comunica.
##
## Comunicar es la mitad del trabajo: un portal que no reacciona al entrar parece un
## bug, no una regla. Cerrado se ve apagado y frío, y al tocarlo suena el rechazo y
## sacude un poco. El cuántos faltan lo dice el HUD, no esto.

const FRAMES: int = 2
const FPS: float = 5.0
## Color del portal cerrado: apagado y azulado, se lee como "aún no".
const LOCKED_TINT: Color = Color(0.45, 0.5, 0.62)
## Para no encadenar sonidos de rechazo mientras el jugador se apoya en el portal.
const REFUSAL_COOLDOWN: float = 0.8

@onready var _sprite: Sprite2D = $Sprite

var _reached: bool = false
var _locked: bool = false
var _time: float = 0.0
var _refusal_timer: float = 0.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	_time += delta
	_refusal_timer = maxf(_refusal_timer - delta, 0.0)
	_sprite.frame = int(_time * FPS) % FRAMES

	# Cerrado también late, más despacio: un sprite quieto parece roto.
	if _locked:
		_sprite.modulate = LOCKED_TINT.lerp(Color.WHITE, 0.15 + 0.15 * sin(_time * 2.4))

func set_locked(locked: bool) -> void:
	if _locked == locked:
		return
	_locked = locked
	if not locked:
		_sprite.modulate = Color.WHITE
		# Se ha abierto ahora mismo: merece anunciarse, aunque el jugador esté al otro
		# lado del nivel. Es la recompensa de haber recogido el último cristal.
		AudioManager.play_sfx(&"secret_unlock")

func is_locked() -> bool:
	return _locked

func _on_body_entered(body: Node2D) -> void:
	if _reached or not (body is Player):
		return

	if _locked:
		if _refusal_timer <= 0.0:
			_refusal_timer = REFUSAL_COOLDOWN
			AudioManager.play_sfx(&"secret_fail")
			GameManager.haptic(40, 0.5)
			_shake()
		return

	_reached = true
	AudioManager.play_sfx(&"level_complete")
	GameManager.haptic(60, 0.7)
	GameManager.complete_level()

func _shake() -> void:
	# Se pide por la cámara activa del viewport, igual que TrailSystem: no hay que
	# suponer dónde está el nodo ni a qué grupo pertenece.
	var camera: Node = get_viewport().get_camera_2d()
	if camera != null and camera.has_method(&"shake"):
		camera.call(&"shake", 1.0)
