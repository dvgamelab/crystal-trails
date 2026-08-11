class_name FireSpout
extends Node2D
## Boca de bolas de fuego: una grieta que escupe una bomba de lava en arco.
##
## NO ES UN ENEMIGO Y NO SE PUEDE MATAR. Es terreno que se mueve, como la marea del
## mundo 1: el jugador no negocia con ella, la lee y la cruza. Por eso no hereda de
## `Enemy` —no tiene vida, ni aplastado, ni reaparición— y por eso su ciclo es fijo y
## no reacciona al jugador. Un peligro que persigue obliga a huir; uno con compás
## obliga a esperar el hueco, que es exactamente lo que pide un mundo cuyo castigo es
## quedarse quieto: aquí esperar el hueco cuesta calor.
##
## LA BOLA REUTILIZA `Projectile`. Solo hizo falta darle `gravity` y `face_velocity`,
## que es la regla que este mundo ya venía siguiendo con las criaturas: parametrizar
## antes de añadir un tipo nuevo. El ciclo de vida, el pool, la capa física y la
## comprobación de pared son literalmente los mismos que los de la planta carnívora,
## así que la hurtbox del jugador ya la detecta sin una línea extra.
##
## Los proyectiles vienen en la escena y se apagan al arrancar: disparar no instancia
## nada (§8), igual que la planta, la babosa y el hongo.

## Cuántas bombas puede haber en vuelo. Tres bastan: con el intervalo mínimo y el
## tiempo de vuelo más largo nunca hay más de dos, y la tercera es el margen.
const POOL: int = 3

## Segundos entre disparos.
@export var interval: float = 2.4
## Desfase inicial, para que dos bocas seguidas no disparen a la vez.
@export var phase_offset: float = 0.0
## Cuánto se inclina el disparo. 0 es vertical; positivo lo tumba hacia la derecha.
@export_range(-0.8, 0.8, 0.05) var lean: float = 0.0
## Velocidad de salida en px/s.
@export var launch_speed: float = 250.0

var _time: float = 0.0
var _projectiles: Array[Projectile] = []


func _ready() -> void:
	add_to_group(&"fire_spout")
	z_index = 4
	_time = phase_offset
	for child: Node in get_children():
		if child is Projectile:
			var bomb := child as Projectile
			bomb.release()
			_projectiles.append(bomb)


func _process(delta: float) -> void:
	if GameManager.state != GameManager.GameState.PLAYING:
		return
	var before: float = _time
	_time += delta
	if _time >= interval:
		_time = fmod(_time, interval)
		_fire()
	# El brillo de la boca crece hasta el disparo: es el aviso, y sin él la bomba
	# sale de un agujero negro sin previo aviso.
	if before != _time or _time > interval * 0.55:
		queue_redraw()


func _fire() -> void:
	var bomb: Projectile = _free_projectile()
	if bomb == null:
		return
	# `launch` NORMALIZA la dirección y saca el módulo de `speed`, así que la rapidez
	# se pone en el proyectil y no escalando el vector: multiplicarlo no haría nada y
	# el fallo sería mudo —una bomba que sale a la velocidad por defecto de la espina—.
	bomb.speed = launch_speed
	# Siempre la misma parábola: es lo que se puede aprender. Un disparo dirigido al
	# jugador convertiría un obstáculo de ritmo en una persecución.
	bomb.launch(global_position + Vector2(0.0, -10.0), Vector2(lean, -1.0).normalized())
	AudioManager.play_sfx(&"plant_shoot")


func _free_projectile() -> Projectile:
	for bomb: Projectile in _projectiles:
		if not bomb.active:
			return bomb
	return null


## Cuánto falta para el próximo disparo, de 0 a 1. Lo usa la sonda para comprobar el
## compás sin tener que esperar en tiempo real.
func get_charge() -> float:
	return clampf(_time / maxf(interval, 0.001), 0.0, 1.0)


func _draw() -> void:
	# Boca de piedra: la misma paleta de basalto que el terreno.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14.0, 0.0), Vector2(-9.0, -9.0),
		Vector2(9.0, -9.0), Vector2(14.0, 0.0),
	]), Color("2a2122"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8.0, -8.0), Vector2(-5.0, -12.0),
		Vector2(5.0, -12.0), Vector2(8.0, -8.0),
	]), Color("181213"))
	var charge: float = get_charge()
	# Solo brilla en el último 45 %: encendida todo el rato no avisaría de nada.
	var heat: float = clampf((charge - 0.55) / 0.45, 0.0, 1.0)
	if heat <= 0.0:
		return
	draw_rect(Rect2(-5.0, -12.0, 10.0, 4.0),
			Color(1.0, 0.45 + 0.4 * heat, 0.12, 0.35 + 0.65 * heat))
	if heat > 0.55:
		draw_rect(Rect2(-3.0, -14.0, 6.0, 3.0),
				Color(1.0, 0.92, 0.62, (heat - 0.55) / 0.45))
