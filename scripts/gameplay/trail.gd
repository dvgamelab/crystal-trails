class_name Trail
extends RefCounted
## Un sendero activo: el estado de un arco de segmentos.
##
## Es RefCounted y no un Node a propósito. Los segmentos ya son nodos del pool;
## añadir un nodo contenedor por sendero significaría crear y destruir nodos
## constantemente, que es justo lo que §8 prohíbe. Aquí solo vive el estado, y
## TrailSystem lo actualiza.

enum State { FORMING, SOLID, BLINKING, COLLAPSING, DEAD }

var segments: Array[TrailSegment] = []
var state: State = State.FORMING
var age: float = 0.0
## Dirección real tras aplicar rebotes. Informativa, para depuración y FX.
var direction: int = 1

var _stats: TrailStats
var _style: TrailStyle
var _lifetime_scale: float = 1.0
var _anim_time: float = 0.0
var _collapse_order: PackedInt32Array = PackedInt32Array()
var _collapse_cursor: int = 0
var _collapse_timer: float = 0.0
var _despawn_y: float = 1.0e9

var _formation_scale: float = 1.0
var _collapse_speed_scale: float = 1.0
## Cuánto vive el rebrote respecto a esta vida, o 0 si el personaje no rebrota.
var _regrow_scale: float = 0.0
var _regrown: bool = false

## Las escalas son la habilidad del PERSONAJE activo, no propiedades del sendero: por
## eso llegan como argumentos en lugar de leerse de `TrailStats`, que es un recurso
## compartido por todos los personajes y todos los niveles. Escribirlas en el recurso
## le daría la ventaja del Guardián a Timy en cuanto alguien cambiase de personaje.
func setup(stats: TrailStats, style: TrailStyle, dir: int,
		lifetime_scale: float = 1.0, formation_scale: float = 1.0,
		collapse_speed_scale: float = 1.0, regrow_scale: float = 0.0) -> void:
	_stats = stats
	_style = style
	_lifetime_scale = maxf(lifetime_scale, 0.1)
	_formation_scale = clampf(formation_scale, 0.25, 2.0)
	_collapse_speed_scale = clampf(collapse_speed_scale, 0.5, 2.5)
	_regrow_scale = clampf(regrow_scale, 0.0, 1.0)
	_regrown = false
	direction = dir
	state = State.FORMING
	age = 0.0
	_anim_time = 0.0
	# El daño está activo durante la formación (§6.2).
	for segment: TrailSegment in segments:
		segment.set_damage_active(true)
		segment.set_alpha(0.0)

func update(delta: float) -> void:
	if state == State.DEAD:
		return

	age += delta
	_anim_time += delta

	match state:
		State.FORMING:
			_update_forming()
		State.SOLID, State.BLINKING:
			_update_alive()
		State.COLLAPSING:
			_update_collapsing(delta)

## El arco se materializa de golpe en física pero progresivamente en imagen.
## Con formation_time = 0,12 s son 7 frames: la diferencia no se puede jugar,
## pero se ve, y es lo que hace que invocar un sendero se sienta contundente.
func _update_forming() -> void:
	var progress: float = clampf(
			age / maxf(_stats.formation_time * _formation_scale, 0.001), 0.0, 1.0)
	var revealed: float = progress * float(segments.size())
	for i: int in segments.size():
		var segment: TrailSegment = segments[i]
		segment.set_frame(_style.frame_forming)
		segment.set_alpha(clampf(revealed - float(i), 0.0, 1.0))

	if progress >= 1.0:
		state = State.SOLID
		for segment: TrailSegment in segments:
			segment.set_alpha(1.0)
			segment.set_damage_active(false)   # ya es plataforma, no arma

func _update_alive() -> void:
	var remaining: float = _stats.lifetime * _lifetime_scale - age

	if remaining <= 0.0:
		if _try_regrow():
			return
		expire()
		return

	if remaining <= _stats.blink_time:
		state = State.BLINKING
		# Parpadeo acelerado: avisa de que queda poco sin necesitar HUD.
		var blink_speed: float = lerpf(6.0, 18.0, 1.0 - remaining / _stats.blink_time)
		var on: bool = fmod(_anim_time * blink_speed, 2.0) < 1.0
		for segment: TrailSegment in segments:
			segment.set_frame(_style.frame_expiring)
			segment.set_alpha(1.0 if on else 0.35)
		return

	var solid: PackedInt32Array = _style.frames_solid
	if solid.is_empty():
		return
	var index: int = int(_anim_time * _style.solid_anim_fps) % solid.size()
	for segment: TrailSegment in segments:
		segment.set_frame(solid[index])
		segment.set_alpha(1.0)

# ---------------------------------------------------------------------------
# Colapso (§6.3)
# ---------------------------------------------------------------------------

## Se derrumba en cascada desde el segmento donde está el jugador hacia fuera,
## en ambos sentidos. Empezar siempre por el índice 0 se leería como un borrado
## de izquierda a derecha; salir desde donde pisas se lee como un pisotón.
func collapse(from_index: int, despawn_y: float) -> void:
	if state == State.COLLAPSING or state == State.DEAD:
		return
	state = State.COLLAPSING
	_despawn_y = despawn_y
	_collapse_order = PackedInt32Array()

	var count: int = segments.size()
	var start: int = clampi(from_index, 0, maxi(count - 1, 0))
	var forward: int = start
	var backward: int = start - 1
	while forward < count or backward >= 0:
		if forward < count:
			_collapse_order.append(forward)
			forward += 1
		if backward >= 0:
			_collapse_order.append(backward)
			backward -= 1

	_collapse_cursor = 0
	# Con el temporizador ya vencido, el primer segmento cae en este mismo frame.
	_collapse_timer = _stats.collapse_segment_delay

func _update_collapsing(delta: float) -> void:
	_collapse_timer += delta
	while _collapse_timer >= _stats.collapse_segment_delay and _collapse_cursor < _collapse_order.size():
		_collapse_timer -= _stats.collapse_segment_delay
		var index: int = _collapse_order[_collapse_cursor]
		_collapse_cursor += 1
		if index >= 0 and index < segments.size():
			segments[index].start_falling(
					_stats.collapse_fall_speed * _collapse_speed_scale, _despawn_y)

	if _collapse_cursor >= _collapse_order.size():
		# Ya no ocupa espacio ni cuenta para el máximo simultáneo. Los segmentos
		# siguen cayendo: los recicla el pool cuando salen del mundo.
		state = State.DEAD

## Fin natural por agotarse la vida: los segmentos vuelven al pool.
## REBROTE: el «doble arco» de la vegetación.
##
## Vuelve a nacer EN EL MISMO SITIO, no en otro. Es la diferencia entre un poder de
## permanencia y uno de alcance: un segundo arco desplazado sería alcance con otro
## nombre, y los 29 mapas están medidos contra el alcance que hay.
##
## Reutiliza los MISMOS segmentos: no se llama a `expire()`, así que nunca se sueltan
## al pool y no hace falta volver a pedirlos —que podría fallar si el pool está lleno y
## dejaría medio arco dibujado—. Vuelve a FORMING, con lo que el rebrote hace daño
## mientras cuaja igual que el original (§6.2): un enemigo que se paseó por encima
## mientras no estaba se lleva el golpe cuando vuelve.
##
## NO LLEVA SUELO DE VIDA, y es correcto aunque parezca un descuido. `MINIMUM_LIFETIME_SCALE`
## existe para que un arco siempre dure lo bastante para cruzar el foso más ancho; el
## rebrote es tiempo REGALADO encima de una vida que ya se consumió entera. Por corto
## que salga no puede dejar a nadie tirado, porque sin la habilidad ahí no habría nada.
func _try_regrow() -> bool:
	if _regrown or _regrow_scale <= 0.0:
		return false
	_regrown = true
	_lifetime_scale = maxf(_lifetime_scale * _regrow_scale, 0.1)
	age = 0.0
	_anim_time = 0.0
	state = State.FORMING
	for segment: TrailSegment in segments:
		segment.set_damage_active(true)
		segment.set_alpha(0.0)
	return true

## True si este sendero ya gastó su rebrote. Lo usa la sonda para no depender de
## cronometrar dos vidas seguidas en tiempo real.
func has_regrown() -> bool:
	return _regrown

func expire() -> void:
	for segment: TrailSegment in segments:
		segment.release()
	state = State.DEAD

func is_dead() -> bool:
	return state == State.DEAD

func is_standable() -> bool:
	return state == State.FORMING or state == State.SOLID or state == State.BLINKING

## ¿Hay algún segmento justo debajo de esta posición? Se usa para propagar las
## cadenas: si un enemigo muere apoyado en otro sendero, ese sendero también
## colapsa (§6.3).
func find_segment_under(position: Vector2, h_tolerance: float, v_range: float) -> int:
	for i: int in segments.size():
		var segment: TrailSegment = segments[i]
		if not segment.visible or segment.falling:
			continue
		var offset: Vector2 = segment.global_position - position
		if absf(offset.x) <= h_tolerance and offset.y >= -2.0 and offset.y <= v_range:
			return i
	return -1
