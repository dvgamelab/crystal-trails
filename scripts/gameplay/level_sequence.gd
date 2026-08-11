class_name LevelSequence
extends Resource
## Orden de los niveles de un mundo.
##
## Está aparte de LevelConfig a propósito: si cada nivel apuntase al siguiente, el
## orden viviría repartido en ocho archivos y reordenar el mundo obligaría a
## editarlos todos. Aquí el orden es una sola lista.
##
## Cuando lleguen los mundos 2-8 [POST], cada uno tendrá su propia secuencia y el
## selector de nivel de H7 solo tendrá que elegir cuál cargar.

@export var world_id: StringName = &"forest"
@export var name_key: StringName = &"WORLD_01_NAME"
@export var levels: Array[LevelConfig] = []

func size() -> int:
	return levels.size()

func get_level(index: int) -> LevelConfig:
	if index < 0 or index >= levels.size():
		return null
	return levels[index]

## Índice de un nivel dentro de la secuencia, o -1 si no está.
func index_of(level_id: StringName) -> int:
	for i: int in levels.size():
		if levels[i] != null and levels[i].level_id == level_id:
			return i
	return -1

func get_next(level_id: StringName) -> LevelConfig:
	var index: int = index_of(level_id)
	if index < 0:
		return null
	return get_level(index + 1)
