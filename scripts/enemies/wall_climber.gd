class_name WallClimber
extends Enemy
## Insecto trepador (§6.7): se adhiere a paredes y techos.
##
## Es el único enemigo que NO usa move_and_slide: su estado calcula la posición
## a mano para poder pegarse a cualquier superficie. Mover un cuerpo cinemático
## con gravedad y suelo lo despegaría de las paredes en la primera esquina.

func _ready() -> void:
	uses_move_and_slide = false
	super()

func _on_revived() -> void:
	rotation = 0.0
