extends Node
## Guardado con escritura ATOMICA y version de esquema.
##
## Por que tanto cuidado: un save corrupto por cerrar la app a mitad de la
## escritura es una resena de una estrella garantizada. El procedimiento es:
##   1. escribir en save.json.tmp y cerrar el archivo (flush real a disco)
##   2. rotar el save actual a save.json.bak
##   3. renombrar el .tmp a save.json
## En cualquier punto en que la app muera queda al menos un archivo completo:
## nunca se sobreescribe el save bueno hasta que el nuevo esta cerrado en disco.
## Al cargar se intenta save.json y, si falla o esta corrupto, save.json.bak.

const SAVE_PATH: String = "user://save.json"
const TMP_PATH: String = "user://save.json.tmp"
const BAK_PATH: String = "user://save.json.bak"

## Subir SOLO cuando cambie el formato, y anadir la migracion en _migrate().
const SCHEMA_VERSION: int = 3

var _data: Dictionary = {}
var _dirty: bool = false

func _ready() -> void:
	_data = load_game()

## Estructura por defecto de una partida nueva.
func _default_data() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"progress": {
			"unlocked_levels": 1,
			"unlocked_worlds": ["forest"],
			"unlocked_levels_by_world": {"forest": 1, "ice": 0},
			"selected_world": "forest",
			"completed_levels": [],
			# La intro se cuenta una vez (CT08). Si esto no se guardase, volveria a
			# salir en cada arranque y seria lo primero que el jugador aprende a odiar.
			"story_seen": false,
		},
		"currency": {
			"fragments": 0,
		},
		"records": {},          # id_nivel -> {"time": float, "chain": int, "score": int}
		"secrets": {},          # id_nivel -> [flags]
		# Mecanicas ya aprendidas: nombre de accion -> true. El tutorial integrado
		# (§6.4) deja de mostrarse en cuanto la has hecho una vez, y eso tiene que
		# sobrevivir al cierre de la app o el aviso reaparece en cada arranque.
		"tutorial": {},
		"appearance": {
			"selected_character": "timy",
			"selected_tunic": "aqua",
			"selected_accessory": "none",
			# Timy y Nia están disponibles desde el inicio. El Guardián se añade
			# al derrotar al jefe final.
			"unlocked_characters": ["timy", "nia"],
			"unlocked_cosmetics": ["tunic:aqua", "accessory:none"],
		},
		"stats": {
			"deaths": 0,
			"play_time": 0.0,
			"best_chain": 0,
		},
		"consents": {
			"telemetry": false, # opt-in explicito, nunca por defecto
		},
	}

# ---------------------------------------------------------------------------
# API publica
# ---------------------------------------------------------------------------

func get_data() -> Dictionary:
	return _data

## Marca el save como pendiente de escritura sin tocar el disco todavia.
func mark_dirty() -> void:
	_dirty = true

## Autoguardado: se llama al terminar nivel y al cambiar ajustes (§9).
func save_game() -> bool:
	_data["schema_version"] = SCHEMA_VERSION

	var json: String = JSON.stringify(_data, "\t")

	var tmp: FileAccess = FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if tmp == null:
		push_error("SaveSystem: no se pudo abrir %s (error %d)" % [TMP_PATH, FileAccess.get_open_error()])
		return false
	tmp.store_string(json)
	tmp.flush()
	tmp.close()   # cerrar ANTES de renombrar: el contenido ya esta en disco

	# Verificacion de integridad antes de sustituir el save bueno.
	if not _is_valid_json_file(TMP_PATH):
		push_error("SaveSystem: el temporal no es JSON valido, se aborta el guardado")
		return false

	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BAK_PATH):
			DirAccess.remove_absolute(BAK_PATH)
		DirAccess.rename_absolute(SAVE_PATH, BAK_PATH)

	var err: int = DirAccess.rename_absolute(TMP_PATH, SAVE_PATH)
	if err != OK:
		push_error("SaveSystem: fallo el rename final (error %d)" % err)
		return false

	_dirty = false
	return true

func save_if_dirty() -> void:
	if _dirty:
		save_game()

func load_game() -> Dictionary:
	var loaded: Dictionary = _read_json(SAVE_PATH)
	if loaded.is_empty():
		loaded = _read_json(BAK_PATH)
		if not loaded.is_empty():
			push_warning("SaveSystem: save principal ilegible, recuperado desde .bak")
	if loaded.is_empty():
		return _default_data()
	return _migrate(loaded)

func reset_save() -> void:
	_data = _default_data()
	save_game()

# ---------------------------------------------------------------------------
# Interno
# ---------------------------------------------------------------------------

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

func _is_valid_json_file(path: String) -> bool:
	return not _read_json(path).is_empty()

## Migracion hacia adelante: rellena lo que falte sin destruir lo que haya.
func _migrate(data: Dictionary) -> Dictionary:
	var version: int = int(data.get("schema_version", 0))

	# v2 añade apariencia. La unión profunda de abajo rellena el bloque entero y
	# conserva intacto el progreso de los saves v1, por lo que no requiere una
	# transformación destructiva.
	if version < 2:
		version = 2
	if version < 3:
		var legacy_progress: Dictionary = data.get("progress", {}) as Dictionary
		var legacy_unlocked: int = maxi(int(legacy_progress.get("unlocked_levels", 1)), 1)
		legacy_progress["unlocked_worlds"] = ["forest"]
		legacy_progress["unlocked_levels_by_world"] = {
			"forest": legacy_unlocked,
			"ice": 0,
		}
		legacy_progress["selected_world"] = "forest"
		data["progress"] = legacy_progress
		version = 3

	if version > SCHEMA_VERSION:
		push_warning("SaveSystem: save de version %d mas nueva que la app (%d)" % [version, SCHEMA_VERSION])

	# Union con los valores por defecto: cualquier clave nueva aparece
	# con su valor inicial y las existentes se conservan.
	var result: Dictionary = _default_data()
	_deep_merge(result, data)
	result["schema_version"] = SCHEMA_VERSION
	return result

func _deep_merge(base: Dictionary, overlay: Dictionary) -> void:
	for key: Variant in overlay:
		var value: Variant = overlay[key]
		if value is Dictionary and base.get(key) is Dictionary:
			_deep_merge(base[key] as Dictionary, value as Dictionary)
		else:
			base[key] = value

func _notification(what: int) -> void:
	# Guardar al perder el foco o al cerrar: en Android el proceso puede morir
	# sin previo aviso (§13).
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED:
			save_if_dirty()
