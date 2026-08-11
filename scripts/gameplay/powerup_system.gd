class_name PowerupSystem
extends Node
## Los 4 potenciadores del MVP (§6.11): sendero más largo, sendero extra,
## velocidad y escudo de un golpe.
##
## Todos son TEMPORALES y ninguno se compra ni es permanente, que es una regla
## dura del documento. El escudo es el único que no caduca por tiempo: caduca al
## recibir el golpe, y por eso su temporizador no se dibuja.
##
## Los efectos se aplican como MODIFICADORES sobre el jugador y el sistema de
## senderos, nunca tocando los Resources. Un Resource es compartido: si un
## potenciador cambiase TrailStats, el cambio sobreviviría a la partida y hasta
## se podría guardar en disco al afinar con F3+F5.

enum Kind {
	TRAIL_LONGER,  ## +3 segmentos de arco
	TRAIL_EXTRA,   ## +2 senderos simultáneos
	SPEED,         ## velocidad de carrera x1,35
	SHIELD,        ## absorbe un golpe
}

@export var trail_longer_segments: int = 3
@export var trail_extra_simultaneous: int = 2
@export_range(1.0, 2.0, 0.05) var speed_factor: float = 1.35

@export_group("Duraciones")
@export var trail_longer_time: float = 12.0
@export var trail_extra_time: float = 12.0
@export var speed_time: float = 10.0

## Tiempo restante de cada potenciador temporal activo.
var _remaining: Dictionary[int, float] = {}
var _duration: Dictionary[int, float] = {}

var _player: Player
var _trails: TrailSystem

func _ready() -> void:
	add_to_group(&"powerup_system")
	EventBus.player_died.connect(_on_player_died)
	# ESCUDO HASTA LA META: el poder de cofre que costó cero. El escudo ya no llevaba
	# temporizador —dura hasta que te salva— así que «hasta la meta» es literalmente
	# concederlo al empezar. Se difiere porque el jugador todavía no está en el árbol.
	if GameManager.active_boon == ChestBoon.SHIELD:
		_grant_starting_shield.call_deferred()

func _grant_starting_shield() -> void:
	if GameManager.active_boon == ChestBoon.SHIELD:
		grant(Kind.SHIELD)

func _process(delta: float) -> void:
	if _remaining.is_empty():
		return
	if GameManager.state != GameManager.GameState.PLAYING:
		return

	for kind: int in _remaining.keys():
		_remaining[kind] = float(_remaining[kind]) - delta
		if float(_remaining[kind]) <= 0.0:
			_remaining.erase(kind)
			_duration.erase(kind)
			_apply(kind, false)
			EventBus.powerup_ended.emit(kind)
		else:
			EventBus.powerup_time_changed.emit(kind, float(_remaining[kind]),
					float(_duration.get(kind, 1.0)))

## Concede un potenciador. Volver a coger el mismo reinicia su tiempo en lugar de
## acumularlo: acumular permitiría guardarse cinco cápsulas y volverse invencible
## un minuto, que es justo lo que §6.11 evita al prohibir los permanentes.
func grant(kind: Kind) -> void:
	if kind == Kind.SHIELD:
		var player: Player = _get_player()
		if player != null:
			player.shield_active = true
		EventBus.powerup_started.emit(int(kind), 0.0)
		AudioManager.play_sfx(&"powerup")
		GameManager.haptic(40, 0.6)
		return

	var duration: float = _duration_for(kind)
	_remaining[int(kind)] = duration
	_duration[int(kind)] = duration
	_apply(int(kind), true)
	EventBus.powerup_started.emit(int(kind), duration)
	AudioManager.play_sfx(&"powerup")
	GameManager.haptic(40, 0.6)

func _duration_for(kind: Kind) -> float:
	match kind:
		Kind.TRAIL_LONGER:
			return trail_longer_time
		Kind.TRAIL_EXTRA:
			return trail_extra_time
		Kind.SPEED:
			return speed_time
	return 10.0

func _apply(kind: int, active: bool) -> void:
	match kind:
		Kind.TRAIL_LONGER:
			var trails: TrailSystem = _get_trails()
			if trails != null:
				trails.extra_segments = trail_longer_segments if active else 0
		Kind.TRAIL_EXTRA:
			var system: TrailSystem = _get_trails()
			if system != null:
				system.extra_simultaneous = trail_extra_simultaneous if active else 0
		Kind.SPEED:
			var player: Player = _get_player()
			if player != null:
				player.speed_multiplier = speed_factor if active else 1.0

## Morir limpia todos los potenciadores. Si sobreviviesen a la muerte, morir con
## el escudo puesto sería gratis y el riesgo dejaría de existir.
##
## LA MOCHILA EXPLORADORA ES LA EXCEPCIÓN, y respeta el motivo de la regla en vez de
## saltárselo: el ESCUDO se pierde igual que siempre. Lo que conserva son los otros
## tres, que aceleran o alargan pero no evitan morir, así que «morir con el escudo
## puesto» sigue sin ser gratis. Un accesorio que conservara el escudo convertiría
## cada muerte en un trámite.
func _on_player_died(_cause: StringName) -> void:
	var loadout: Dictionary = AppearanceCatalog.selected_loadout()
	if not bool(loadout.get("keep_powerup_on_death", false)):
		clear_all()
		return
	if _remaining.has(Kind.SHIELD):
		_apply(Kind.SHIELD, false)
		EventBus.powerup_ended.emit(Kind.SHIELD)
		_remaining.erase(Kind.SHIELD)
		_duration.erase(Kind.SHIELD)

func clear_all() -> void:
	for kind: int in _remaining.keys():
		_apply(kind, false)
		EventBus.powerup_ended.emit(kind)
	_remaining.clear()
	_duration.clear()

	var player: Player = _get_player()
	if player != null and player.shield_active:
		player.shield_active = false
		EventBus.powerup_ended.emit(int(Kind.SHIELD))

func is_active(kind: Kind) -> bool:
	if kind == Kind.SHIELD:
		var player: Player = _get_player()
		return player != null and player.shield_active
	return _remaining.has(int(kind))

func get_remaining(kind: Kind) -> float:
	return float(_remaining.get(int(kind), 0.0))

func _get_player() -> Player:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	return _player

func _get_trails() -> TrailSystem:
	if _trails == null or not is_instance_valid(_trails):
		_trails = get_tree().get_first_node_in_group(&"trail_system") as TrailSystem
	return _trails
