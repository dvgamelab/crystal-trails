class_name CarnivorousPlant
extends Enemy
## Planta carnívora (§6.7): lanza un proyectil telegrafiado desde posición fija.
##
## Lleva sus propios proyectiles como hijos apagados, igual que el charco de la
## babosa o la explosión del hongo. Es el mismo patrón repetido tres veces, y es
## deliberado: ningún enemigo instancia nada durante la partida (§8), y cada uno
## lleva encima lo que necesita, así que se puede soltar en un nivel sin
## depender de ningún sistema global.

## Cuántos proyectiles puede tener en vuelo a la vez.
const PROJECTILE_POOL: int = 3

@onready var _muzzle: Marker2D = $Muzzle
@onready var _projectiles: Node = $Projectiles

func _ready() -> void:
	super()
	# Los proyectiles ya vienen en la escena: no se crean al disparar.
	for child: Node in _projectiles.get_children():
		if child is Projectile:
			(child as Projectile).release()

## Llamado por el estado Shoot. Dispara hacia el jugador si lo hay, y si no hacia
## donde mira.
func shoot() -> void:
	var projectile: Projectile = _free_projectile()
	if projectile == null:
		return

	var direction: Vector2 = Vector2(float(facing), 0.0)
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player != null:
		var target: Vector2 = (player as Node2D).global_position + Vector2(0.0, -10.0)
		direction = (target - _muzzle.global_position).normalized()

	projectile.launch(_muzzle.global_position, direction)
	AudioManager.play_sfx(&"plant_shoot")
	GameManager.haptic(14, 0.25)

func _free_projectile() -> Projectile:
	for child: Node in _projectiles.get_children():
		if child is Projectile and not (child as Projectile).active:
			return child as Projectile
	return null

func _on_killed() -> void:
	_recall_projectiles()

func _on_revived() -> void:
	_recall_projectiles()

## Al morir o reaparecer, los disparos en vuelo desaparecen: dejar un proyectil
## huérfano de un enemigo que ya no existe produce muertes incomprensibles.
func _recall_projectiles() -> void:
	for child: Node in _projectiles.get_children():
		if child is Projectile:
			(child as Projectile).release()
