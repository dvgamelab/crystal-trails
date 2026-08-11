class_name StompMarker
extends Node2D
## Señal de «a este se le puede caer encima», dibujada por código.
##
## EL PROBLEMA. Con el pisotón, unos enemigos se pueden pisar y otros matan al tocarlos.
## Un golpe mata (§6.1), así que equivocarse cuesta una vida: sin una señal, la única
## forma de aprender qué enemigo admite qué es muriendo, y eso no es dificultad, es una
## regla oculta —el mismo defecto que ya tuvo el jefe cuando solo aceptaba el derrumbe—.
##
## POR QUÉ APARECE SOLO A VECES. Un distintivo permanente sobre cada enemigo pisable
## sería un adorno de interfaz clavado en el escenario, y con varios enemigos en pantalla
## se convierte en ruido. Aparece cuando la información hace falta: el jugador está
## ENCIMA y CAYENDO, es decir, justo cuando el pisotón está a punto de ocurrir o de
## fallar. Así enseña la mecánica la primera vez y desaparece cuando ya se sabe.
##
## Se dibuja con `_draw` y no con una textura por lo mismo que la llave: son doce píxeles
## y un bitmap diminuto se vería borroso a cualquier escala que no sea la suya.

## Ancho de la banda, en píxeles de mundo, dentro de la cual se considera que el jugador
## viene «encima». Generoso: la señal avisa, no premia la puntería.
const BAND_HALF_WIDTH: float = 26.0
## Altura máxima sobre el enemigo a la que aún se avisa.
const BAND_HEIGHT: float = 120.0

const MARK_LIGHT: Color = Color("e8f7a0")
const MARK_MID: Color = Color("9fd45a")
const MARK_DARK: Color = Color("2f4a1e")

var _enemy: Enemy
var _player: Node2D
var _time: float = 0.0
var _shown: bool = false

func setup(enemy: Enemy) -> void:
	_enemy = enemy
	# Sobre la cabeza, no sobre los pies: `position` es local y el origen del enemigo
	# está en el suelo.
	position = Vector2(0.0, -22.0)
	visible = false
	z_index = 6

func _process(delta: float) -> void:
	if _enemy == null or _enemy.dead:
		visible = false
		return
	_time += delta

	var should_show: bool = _player_is_above()
	if should_show != _shown:
		_shown = should_show
		visible = should_show
	if not visible:
		return
	# Latido corto: un icono quieto se confunde con parte del sprite del enemigo.
	position.y = -22.0 - roundf(sin(_time * 6.0))
	queue_redraw()

func _player_is_above() -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node2D
	if _player == null:
		return false
	# Cayendo. Si sube o va en horizontal no hay pisotón posible y el aviso sobraría.
	if not (_player is Player) or (_player as Player).velocity.y <= 0.0:
		return false
	var offset: Vector2 = _player.global_position - _enemy.global_position
	return absf(offset.x) <= BAND_HALF_WIDTH and offset.y < 0.0 \
			and offset.y > -BAND_HEIGHT

## Un galón apuntando hacia abajo: la dirección desde la que hay que llegar.
func _draw() -> void:
	var rows: Array[Vector2i] = [
		Vector2i(-3, -3), Vector2i(3, -3),
		Vector2i(-2, -2), Vector2i(2, -2),
		Vector2i(-1, -1), Vector2i(1, -1),
		Vector2i(0, 0),
	]
	# Contorno oscuro primero: sobre vegetación clara un galón verde sin borde
	# desaparece, y este aviso tiene que leerse sobre cualquier fondo.
	for cell: Vector2i in rows:
		draw_rect(Rect2(float(cell.x) - 1.0, float(cell.y) - 1.0, 3.0, 3.0), MARK_DARK)
	for i: int in rows.size():
		var cell: Vector2i = rows[i]
		draw_rect(Rect2(float(cell.x), float(cell.y), 1.0, 1.0),
				MARK_LIGHT if i < 2 else MARK_MID)
