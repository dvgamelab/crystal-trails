extends Node
## Audio: buses Master/Music/SFX, musica con crossfade y SFX agrupados en pool.
##
## Object pooling obligatorio (§8): los SFX de cadena pueden disparar 7 sonidos
## en menos de un segundo; instanciar AudioStreamPlayer en caliente provoca
## picos de frame. Se reservan N reproductores al arrancar y se reutilizan.
##
## En H1 todavia no hay archivos de audio: play_sfx() con un id desconocido no
## hace nada y no ensucia la consola. Los streams se registran en _SFX_LIBRARY
## cuando existan (H7).

const SFX_POOL_SIZE: int = 14

## Efectos en WAV, no en OGG: §7 lo pide así por latencia. Un OGG hay que
## descomprimir antes de sonar, y en una cadena de 7 eslabones eso se nota.
const SFX_DIR: String = "res://assets/audio/sfx/"
## Array literal y no PackedStringArray: el constructor de un Packed* no es una
## expresion constante en GDScript, asi que no se puede usar en un const.
const _SFX_NAMES: Array = [
	"jump", "land", "death",
	"trail_create", "trail_collapse", "trail_chain",
	"checkpoint", "pickup_fragment", "pickup_crystal", "level_complete",
	"enemy_telegraph", "enemy_explode", "plant_telegraph", "plant_shoot",
	"powerup", "shield_break", "tide_warning",
	"secret_step", "secret_fail", "secret_unlock",
	"boss_hit", "boss_block", "boss_phase", "boss_shell", "boss_open",
	"boss_charge", "boss_defeat",
	"ui_move", "ui_accept", "ui_back",
]

## Contextos de música. Los pide quien sabe qué está pasando (el nivel, el menú),
## no el AudioManager: aquí no se decide nada de diseño.
const MUSIC_DIR: String = "res://assets/audio/music/"
const MUSIC_MENU: StringName = &"menu"
const MUSIC_FOREST: StringName = &"forest"
const MUSIC_BOSS: StringName = &"boss"
const MUSIC_ICE: StringName = &"ice"
const MUSIC_ICE_BOSS: StringName = &"ice_boss"
const MUSIC_VOLCANO: StringName = &"volcano"
const MUSIC_VOLCANO_BOSS: StringName = &"volcano_boss"
const _MUSIC_FILES: Dictionary = {
	MUSIC_MENU: "theme_menu.wav",
	MUSIC_FOREST: "theme_forest.wav",
	MUSIC_BOSS: "theme_boss.wav",
	MUSIC_ICE: "theme_ice.wav",
	MUSIC_ICE_BOSS: "theme_ice_boss.wav",
	MUSIC_VOLCANO: "theme_volcano.wav",
	MUSIC_VOLCANO_BOSS: "theme_volcano_boss.wav",
}
const JINGLE_VICTORY: StringName = &"victory"
const JINGLE_GAME_OVER: StringName = &"game_over"
const _JINGLE_FILES: Dictionary = {
	JINGLE_VICTORY: "jingle_victory.wav",
	JINGLE_GAME_OVER: "jingle_game_over.wav",
}

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_next: int = 0
var _music_player: AudioStreamPlayer
var _streams: Dictionary[StringName, AudioStream] = {}
var _music_context: StringName = &""
var _duck_tween: Tween
## El tween del crossfade se guarda porque su callback CAPTURA el stream nuevo.
## Si queda vivo al cerrar, mantiene esa referencia y Godot reporta el audio como
## instancia filtrada. Era una fuga intermitente: aparecía solo si se cerraba el
## juego con un cambio de música a medias.
var _music_tween: Tween

func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = &"Music"
	_music_player.name = "MusicPlayer"
	add_child(_music_player)

	for i: int in SFX_POOL_SIZE:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"SFX"
		p.name = "Sfx%d" % i
		add_child(p)
		_sfx_pool.append(p)

	_preload_library()
	apply_volumes()

## Al cerrar hay que soltar los streams a mano.
##
## Un AudioStreamPlayer que sigue sonando mantiene una referencia a su
## AudioStreamWAV y a su playback, y Godot los reporta como instancias filtradas al
## salir. §13 dice explícitamente que no debe haber fugas, y aunque esta sea
## inofensiva, dejarla convierte el aviso en ruido que tapará una fuga de verdad.
func _exit_tree() -> void:
	_kill_music_tween()
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	for player: AudioStreamPlayer in _sfx_pool:
		player.stop()
		player.stream = null
	_streams.clear()

func _preload_library() -> void:
	for name: String in _SFX_NAMES:
		var path: String = SFX_DIR + name + ".wav"
		if ResourceLoader.exists(path):
			_streams[StringName(name)] = load(path) as AudioStream
		else:
			push_warning("AudioManager: falta el efecto %s" % path)

## Los WAV se importan sin bucle, así que el bucle se activa aquí en lugar de
## editar 3 archivos .import a mano. Modificar el recurso cargado afecta a la
## copia en caché, que es justo lo que interesa: se hace una sola vez.
func _make_looping(stream: AudioStream) -> AudioStream:
	var wav: AudioStreamWAV = stream as AudioStreamWAV
	if wav == null or wav.loop_mode == AudioStreamWAV.LOOP_FORWARD:
		return stream
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	# 16 bits mono: 2 bytes por frame.
	wav.loop_end = wav.data.size() / 2
	return wav

## Música de un contexto. Si ya está sonando esa, no hace nada: reiniciar el tema
## en cada cambio de escena se nota como un tirón.
func play_music_context(context: StringName, fade_time: float = 0.6) -> void:
	if not _MUSIC_FILES.has(context):
		return
	if _music_context == context and _music_player.playing:
		return
	var path: String = MUSIC_DIR + String(_MUSIC_FILES[context])
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: falta la música %s" % path)
		return
	_music_context = context
	play_music(_make_looping(load(path) as AudioStream), fade_time)

## Jingle corto que interrumpe la música y no vuelve solo: quien lo lanza decide
## qué suena después.
func play_jingle(id: StringName) -> void:
	if not _JINGLE_FILES.has(id):
		return
	var path: String = MUSIC_DIR + String(_JINGLE_FILES[id])
	if not ResourceLoader.exists(path):
		return
	_music_context = &""
	_music_player.stream = load(path) as AudioStream
	_music_player.volume_db = 0.0
	_music_player.play()

## Baja la música un instante (§7: ducking en el jefe). Se usa en los golpes
## fuertes para que el impacto se oiga por encima del tema.
func duck(amount_db: float = -9.0, hold: float = 0.12, recover: float = 0.35) -> void:
	var index: int = AudioServer.get_bus_index(&"Music")
	if index < 0:
		return
	var base: float = linear_to_db(maxf(Settings.music_volume, 0.0001))
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	AudioServer.set_bus_volume_db(index, base + amount_db)
	_duck_tween = create_tween()
	_duck_tween.tween_interval(hold)
	_duck_tween.tween_method(
		func(value: float) -> void: AudioServer.set_bus_volume_db(index, value),
		base + amount_db, base, recover)

# ---------------------------------------------------------------------------
# SFX
# ---------------------------------------------------------------------------

## pitch_scale permite los 7 tonos ascendentes de las cadenas (§6.3) sin
## necesitar 7 archivos distintos durante el prototipo.
func play_sfx(id: StringName, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _streams.get(id, null) as AudioStream
	if stream == null:
		return
	var player: AudioStreamPlayer = _next_free_player()
	player.stream = stream
	player.pitch_scale = pitch_scale
	player.volume_db = volume_db
	player.play()

## Consulta para las pruebas: un efecto que no se ha cargado no suena y no avisa.
func has_sfx(id: StringName) -> bool:
	return _streams.has(id)

func get_music_stream() -> AudioStream:
	return _music_player.stream

func _next_free_player() -> AudioStreamPlayer:
	# Primero uno libre; si todos suenan, se roba el mas antiguo (round-robin).
	for i: int in _sfx_pool.size():
		var idx: int = (_sfx_next + i) % _sfx_pool.size()
		if not _sfx_pool[idx].playing:
			_sfx_next = (idx + 1) % _sfx_pool.size()
			return _sfx_pool[idx]
	var stolen: AudioStreamPlayer = _sfx_pool[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_pool.size()
	return stolen

# ---------------------------------------------------------------------------
# Musica
# ---------------------------------------------------------------------------

func play_music(stream: AudioStream, fade_time: float = 0.5) -> void:
	if stream == null or _music_player.stream == stream:
		return
	_kill_music_tween()
	if _music_player.playing and fade_time > 0.0:
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", -40.0, fade_time)
		_music_tween.tween_callback(func() -> void:
			_music_player.stream = stream
			_music_player.volume_db = 0.0
			_music_player.play()
		)
	else:
		_music_player.stream = stream
		_music_player.volume_db = 0.0
		_music_player.play()

func stop_music(fade_time: float = 0.3) -> void:
	_music_context = &""
	_kill_music_tween()
	if not _music_player.playing:
		return
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", -40.0, fade_time)
	_music_tween.tween_callback(_music_player.stop)

func _kill_music_tween() -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = null

# ---------------------------------------------------------------------------
# Volumenes
# ---------------------------------------------------------------------------

func apply_volumes() -> void:
	_set_bus_volume(&"Master", Settings.master_volume)
	_set_bus_volume(&"Music", Settings.music_volume)
	_set_bus_volume(&"SFX", Settings.sfx_volume)

func _set_bus_volume(bus_name: StringName, linear: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		push_warning("AudioManager: no existe el bus '%s'" % bus_name)
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
