class_name TrailSystem
extends Node2D
## Gestor de senderos: pool, geometría del arco, vida, colapso y cadenas.
##
## Es el corazón del juego (§6.2 y §6.3). Todo pasa por aquí para que exista un
## único sitio donde se decide cuántos senderos hay, dónde se pueden crear y qué
## ocurre al derrumbarlos.
##
## Cero instanciación en caliente: segmentos, ráfagas de partículas y números
## flotantes salen de pools creados al arrancar (§8).

@export var stats: TrailStats
@export var style: TrailStyle
@export var segment_scene: PackedScene
@export var floating_text_scene: PackedScene
@export var burst_scene: PackedScene
## Y a partir de la cual un segmento en caída se recicla. La pone el nivel.
@export var world_bottom: float = 4000.0

var _free_segments: Array[TrailSegment] = []
var _busy_segments: Array[TrailSegment] = []
var _trails: Array[Trail] = []

## Modificadores de los potenciadores (§6.11). No se toca TrailStats porque es un
## recurso compartido: si un potenciador lo modificase, el cambio persistiría
## entre partidas y hasta se guardaría en disco al afinar con F5.
var extra_segments: int = 0
var extra_simultaneous: int = 0

var _cooldown: float = 0.0
var _chain_links: int = 0
var _chain_multiplier: int = 1
var _chain_timer: float = 0.0

var _texts: Array[Node2D] = []
var _bursts: Array[CPUParticles2D] = []
var _text_next: int = 0
var _burst_next: int = 0

## Consulta reutilizada para el recorte del arco: crearla en cada segmento de
## cada sendero generaría basura constante.
var _block_query: PhysicsShapeQueryParameters2D
var _block_shape: RectangleShape2D

## Modificadores del personaje activo. Ver `AppearanceCatalog.ABILITIES`.
##
## Se guardan APARTE y NO se escriben sobre `stats` ni `style`. Los dos son Resources
## compartidos: escribir en ellos arrastraría la ventaja del Guardián a Timy en cuanto
## alguien cambiase de personaje, y el mismo fallo ya se documentó con los modificadores
## de nivel en el jugador. Aquí se aplican al usarlos, no al recurso.
var _lifetime_scale: float = 1.0
var _tint: Color = Color.WHITE
## Ventana de cadena extra, en segundos. Se suma, no se multiplica: es tolerancia, y
## media décima de más vale lo mismo con cualquier ritmo de juego.
var _chain_window_bonus: float = 0.0
var _formation_scale: float = 1.0
var _collapse_speed_scale: float = 1.0
## Espera entre arcos. Acotado a la mitad como suelo duro: por debajo de 0,12 s el
## sendero se puede invocar más rápido de lo que tarda en formarse, y dejarían de
## verse nacer.
var _cooldown_scale: float = 1.0
## Poderes del cofre, activos solo durante este nivel (CT-020).
var _flat_arc: bool = false
## Cuánto vive el rebrote respecto al original, o 0 si este personaje no rebrota.
var _regrow_scale: float = 0.0

## SUELO DURO DE LA VIDA DEL SENDERO, medido y no estimado.
##
## Las Tierras Volcánicas acortan el arco con el calor, y esa es la primera vez que un
## bioma toca la mecánica central en vez de al personaje. `tests/world3_heat_probe.tscn`
## midió cuánto necesita vivir un arco con las mecánicas reales:
##
##   foso de 4 celdas   0,67 s    escala 0,27
##   foso de 6 celdas   0,82 s    escala 0,33
##   foso de 8 celdas   0,99 s    escala 0,39   ← el peor caso cruzable
##   cadena de 2 arcos  0,77 s    escala 0,31
##
## El suelo MEDIDO es 0,39, pero el de diseño es más alto: `blink_time` vale 0,40 s, así
## que por debajo de 0,55 el sendero nace parpadeando y el aviso —la única señal que
## tiene el jugador— deja de significar «corre» para significar «siempre».
const MINIMUM_LIFETIME_SCALE: float = 0.55

## Factor ambiental del bioma. Vive aparte del de personaje porque se multiplican, y
## el límite se aplica al PRODUCTO: un personaje con 0,7 y un calor de 0,55 darían
## 0,385, por debajo del suelo, y ese personaje no podría terminar el mundo.
var _environment_scale: float = 1.0

func _ready() -> void:
	add_to_group(&"trail_system")

	if stats == null:
		push_error("TrailSystem: falta TrailStats")
		return
	if style == null:
		push_error("TrailSystem: falta TrailStyle")
		return

	# El EQUIPO COMPLETO, no solo el personaje: la túnica también manda aquí. Leer solo
	# la habilidad dejaría la mitad del catálogo sin efecto y sin dar ningún error.
	var ability: Dictionary = AppearanceCatalog.selected_loadout()
	_lifetime_scale = float(ability.get("trail_lifetime_scale", 1.0))
	_tint = ability.get("trail_tint", Color.WHITE) as Color
	_chain_window_bonus = float(ability.get("chain_window_bonus", 0.0))
	_formation_scale = float(ability.get("formation_time_scale", 1.0))
	_collapse_speed_scale = float(ability.get("collapse_speed_scale", 1.0))
	_regrow_scale = float(ability.get("regrow_scale", 0.0))
	_cooldown_scale = clampf(float(ability.get("cooldown_scale", 1.0)), 0.5, 2.0)

	# Poder del cofre. Se aplica ENCIMA del equipo, no en su lugar: la túnica Brasa y
	# la cadencia doble se acumulan, y por eso el suelo del 0,5 vive en `_apply_cooldown`
	# y no en cada sumando.
	_flat_arc = GameManager.active_boon == ChestBoon.BRIDGE
	if GameManager.active_boon == ChestBoon.CADENCE:
		_cooldown_scale *= ChestBoon.CADENCE_SCALE

	# EL MATERIAL SUSTITUYE EL RECURSO, NO LO EDITA. `style` es un Resource compartido
	# por todo el que lo cargue: escribirle la textura de la vegetación se la pondría
	# también al sendero de Timy en cuanto alguien cambiase de personaje. Es el mismo
	# fallo que ya está documentado cuatro líneas más arriba para `stats`.
	var style_path: String = AppearanceCatalog.trail_style_of(
			AppearanceCatalog.selected_character())
	if not style_path.is_empty() and ResourceLoader.exists(style_path):
		var material_style: TrailStyle = load(style_path) as TrailStyle
		if material_style != null:
			style = material_style

	_build_pools()
	_build_block_query()

func _build_pools() -> void:
	for i: int in stats.segment_pool_size:
		var segment: TrailSegment = segment_scene.instantiate() as TrailSegment
		add_child(segment)
		segment.target_hit.connect(_on_target_hit)
		_free_segments.append(segment)

	if floating_text_scene != null:
		for i: int in stats.fx_pool_size:
			var text: Node2D = floating_text_scene.instantiate() as Node2D
			add_child(text)
			_texts.append(text)

	if burst_scene != null:
		for i: int in stats.fx_pool_size:
			var burst: CPUParticles2D = burst_scene.instantiate() as CPUParticles2D
			add_child(burst)
			_bursts.append(burst)

func _build_block_query() -> void:
	_block_shape = RectangleShape2D.new()
	# Algo más pequeño que el segmento: si fuese exacto, un sendero pegado a una
	# pared se consideraría bloqueado por el propio contacto.
	var side: float = maxf(float(stats.segment_size) - 3.0, 2.0)
	_block_shape.size = Vector2(side, side)

	_block_query = PhysicsShapeQueryParameters2D.new()
	_block_query.shape = _block_shape
	_block_query.collision_mask = 1        # solo geometría del mundo
	_block_query.collide_with_bodies = true
	_block_query.collide_with_areas = false

## Vida efectiva del arco: habilidad de personaje por factor de bioma, con el suelo
## aplicado al producto. Los senderos YA CREADOS no cambian: un arco que se acortase
## bajo los pies al entrar en una zona caliente sería una muerte que el jugador no
## puede prever, y §6.2 promete que un sendero dura lo que anuncia su parpadeo.
func get_effective_lifetime_scale() -> float:
	return maxf(_lifetime_scale * _environment_scale, MINIMUM_LIFETIME_SCALE)


## La fija el controlador del bioma. 1,0 es «sin efecto».
func set_environment_lifetime_scale(scale: float) -> void:
	_environment_scale = clampf(scale, 0.05, 1.0)


func get_environment_lifetime_scale() -> float:
	return _environment_scale


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)

	for trail: Trail in _trails:
		trail.update(delta)

	for i: int in range(_trails.size() - 1, -1, -1):
		if _trails[i].is_dead():
			_trails.remove_at(i)

	_update_chain(delta)
	_recycle_segments()

# ---------------------------------------------------------------------------
# Creación
# ---------------------------------------------------------------------------

## Invoca un sendero desde `origin` (los pies del jugador) hacia `direction`
## (+1 derecha, -1 izquierda). Devuelve false si el cooldown está activo o si no
## cabe ni un solo segmento.
func create_trail(origin: Vector2, direction: int) -> bool:
	if stats == null or style == null:
		return false
	if _cooldown > 0.0:
		return false

	var positions: PackedVector2Array = _compute_arc(origin, direction)
	if positions.is_empty():
		return false

	_ensure_capacity(positions.size())

	var trail: Trail = Trail.new()
	for i: int in positions.size():
		var segment: TrailSegment = _acquire_segment()
		if segment == null:
			break
		segment.spawn(positions[i], style, i, trail, _tint)
		trail.segments.append(segment)

	for i: int in trail.segments.size():
		var before: Vector2 = positions[maxi(i - 1, 0)]
		var current: Vector2 = positions[i]
		var after: Vector2 = positions[mini(i + 1, positions.size() - 1)]
		trail.segments[i].configure_surface(before, current, after)

	if trail.segments.is_empty():
		return false

	trail.setup(stats, style, direction, get_effective_lifetime_scale(),
			_formation_scale, _collapse_speed_scale, _regrow_scale)
	_trails.append(trail)
	# SUELO DURO DE 0,12 s. Por debajo, el sendero se puede invocar más rápido de lo que
	# tarda en formarse (`formation_time` = 0,12) y dejarían de verse nacer: el jugador
	# perdería la única señal de que un arco todavía no se pisa.
	_cooldown = maxf(stats.cooldown * _cooldown_scale, 0.12)

	AudioManager.play_sfx(style.sfx_create)
	GameManager.haptic(15, 0.3)
	EventBus.trail_created.emit(origin, direction, trail.segments.size())
	return true

## Geometría del arco con recorte y rebote (§6.2 y §6.4).
##
## El perfil vertical es una media onda seno: sube hasta arc_rise y vuelve a
## bajar, así que el vértice queda por encima de los pies del jugador y permite
## ganar altura encadenando senderos en el aire, que es la técnica avanzada del
## juego.
##
## Si un segmento cayese dentro de geometría sólida, la dirección horizontal se
## invierte y el arco continúa hacia el otro lado: eso es el rebote en paredes.
## Si tampoco cabe hacia el otro lado, el arco se corta ahí. Nunca se genera un
## segmento dentro de una pared ni al otro lado de ella.
func _compute_arc(origin: Vector2, direction: int) -> PackedVector2Array:
	var positions: PackedVector2Array = PackedVector2Array()
	var count: int = get_segment_count()
	var step: float = float(stats.segment_size)
	var dir: int = signi(direction) if direction != 0 else 1
	var cursor_x: float = origin.x

	# EL PUENTE ES EL ARCO CON LA JOROBA A CERO, y por eso no puede romper ningún mapa.
	#
	# El perfil normal es media onda seno: `sin(PI·t)` vale 0 en los dos extremos y
	# `arc_rise` en el centro. Poniendo la subida a cero, los EXTREMOS NO SE MUEVEN —ya
	# estaban a la altura del origen— y lo único que baja es el vértice. Un poder que
	# solo puede llegar más BAJO que el arco de siempre no alcanza nada nuevo, así que
	# `reach_probe` sigue diciendo la verdad sobre las gemas sin volver a medir nada.
	#
	# Lo que cambia no es dónde llegas: es que al cruzar un foso ancho ya no caes en el
	# hueco y tienes que salir escalando. Cruzas a la altura a la que ibas.
	var rise: float = 0.0 if _flat_arc else stats.arc_rise
	for i: int in count:
		var t: float = float(i + 1) / float(count + 1)
		var y: float = origin.y - rise * sin(PI * t)

		var candidate: Vector2 = Vector2(cursor_x + float(dir) * step, y)
		if _is_blocked(candidate):
			dir = -dir
			candidate = Vector2(cursor_x + float(dir) * step, y)
			if _is_blocked(candidate):
				break

		positions.append(candidate.round())
		cursor_x = candidate.x

	return positions

func _is_blocked(position: Vector2) -> bool:
	if _block_query == null:
		return false
	_block_query.transform = Transform2D(0.0, position)
	var hits: Array[Dictionary] = get_world_2d().direct_space_state.intersect_shape(_block_query, 1)
	return not hits.is_empty()

## Libera el sendero más antiguo si se supera el máximo simultáneo o si no
## quedan segmentos en el pool. Expulsar el más antiguo se siente mejor que
## negar la invocación: el jugador nunca percibe que el botón "no responde".
func _ensure_capacity(needed: int) -> void:
	while _standable_count() >= get_max_simultaneous():
		if not _expire_oldest():
			break
	while _free_segments.size() < needed:
		if not _expire_oldest():
			break

func _standable_count() -> int:
	var total: int = 0
	for trail: Trail in _trails:
		if trail.is_standable():
			total += 1
	return total

func _expire_oldest() -> bool:
	var oldest: Trail = null
	for trail: Trail in _trails:
		if not trail.is_standable():
			continue
		if oldest == null or trail.age > oldest.age:
			oldest = trail
	if oldest == null:
		return false
	oldest.expire()
	_recycle_segments()
	return true

# ---------------------------------------------------------------------------
# Colapso y cadenas
# ---------------------------------------------------------------------------

## Derrumba el sendero sobre el que está el jugador. Devuelve false si no está
## apoyado en uno propio.
func collapse_under(segment: TrailSegment) -> bool:
	if segment == null or segment.owner_trail == null:
		return false
	var trail: Trail = segment.owner_trail as Trail
	if trail == null or not trail.is_standable():
		return false

	trail.collapse(segment.index, world_bottom)

	# El colapso abre la ventana de cadena aunque todavía no haya matado nada.
	_chain_timer = stats.chain_window + _chain_window_bonus

	AudioManager.play_sfx(style.sfx_collapse)
	GameManager.haptic(35, 0.7)
	_shake_camera(2.0)
	EventBus.trail_collapsed.emit(segment.global_position, trail.segments.size())
	return true

## Dos contratos posibles para lo que recibe el impacto:
##
##   hit_by_trail(segment) -> bool   lo usa el jefe: decide él si el golpe cuenta
##                                   (§6.8 exige que solo dañe el COLAPSO) y
##                                   devuelve si ha muerto
##   kill()                          todo lo demás: muere de un golpe
##
## Así el sistema de senderos no sabe qué es un jefe ni qué es un enemigo, y
## añadir un jefe nuevo no le obliga a cambiar.
func _on_target_hit(target: Node2D, segment: TrailSegment) -> void:
	if target == null or not is_instance_valid(target):
		return
	if target.get(&"dead") == true:
		return

	var position: Vector2 = target.global_position

	if target.has_method(&"hit_by_trail"):
		var killed: bool = bool(target.call(&"hit_by_trail", segment))
		if not killed:
			# Golpe encajado pero sin muerte: se nota, pero no encadena.
			_spawn_burst(position)
			_shake_camera(1.5)
			return
	elif target.has_method(&"kill"):
		target.call(&"kill")
	else:
		return

	_advance_chain(position)
	_propagate_chain(target, segment)

## Cada eslabón dobla el multiplicador: x1, x2, x4, x8, x16 (§6.3).
func _advance_chain(at: Vector2) -> void:
	_chain_links += 1
	_chain_multiplier = mini(1 << maxi(_chain_links - 1, 0), stats.max_multiplier)
	_chain_timer = stats.chain_window + _chain_window_bonus

	# 7 variaciones de tono ascendente sin necesitar 7 archivos de audio.
	var steps: int = mini(_chain_links, style.chain_pitch_max_steps)
	AudioManager.play_sfx(style.sfx_chain, 1.0 + style.chain_pitch_step * float(steps))

	_spawn_burst(at)
	_spawn_text(at, "x%d" % _chain_multiplier)
	_shake_camera(1.0 + 0.4 * float(steps))
	GameManager.haptic(20 + 6 * steps, 0.5)

	if _chain_links >= stats.slow_motion_links:
		GameManager.slow_motion(stats.slow_motion_scale, stats.slow_motion_duration)

	EventBus.chain_advanced.emit(_chain_links, _chain_multiplier, at)

## Si el enemigo eliminado estaba apoyado en OTRO sendero, ese sendero también
## se derrumba: así una sola pulsación puede encadenar todo un nivel, que es la
## fantasía de la mecánica.
func _propagate_chain(target: Node2D, from_segment: TrailSegment) -> void:
	var source: Trail = from_segment.owner_trail as Trail
	var tolerance: float = float(stats.segment_size)
	for trail: Trail in _trails:
		if trail == source or not trail.is_standable():
			continue
		var index: int = trail.find_segment_under(target.global_position, tolerance, 48.0)
		if index >= 0:
			trail.collapse(index, world_bottom)

func _update_chain(delta: float) -> void:
	if _chain_timer <= 0.0:
		return
	_chain_timer -= delta
	if _chain_timer > 0.0:
		return
	if _chain_links > 0:
		EventBus.chain_ended.emit(_chain_links, _chain_multiplier)
		var best: int = int(SaveSystem.get_data()["stats"]["best_chain"])
		if _chain_links > best:
			SaveSystem.get_data()["stats"]["best_chain"] = _chain_links
			SaveSystem.mark_dirty()
	_chain_links = 0
	_chain_multiplier = 1

# ---------------------------------------------------------------------------
# Pool
# ---------------------------------------------------------------------------

func _acquire_segment() -> TrailSegment:
	if _free_segments.is_empty():
		return null
	var segment: TrailSegment = _free_segments.pop_back()
	_busy_segments.append(segment)
	return segment

## Los segmentos se marcan libres poniéndose invisibles (al expirar o al salir
## del mundo cayendo). Recorrer 72 elementos por frame es más barato y más
## robusto que encadenar señales de liberación.
func _recycle_segments() -> void:
	for i: int in range(_busy_segments.size() - 1, -1, -1):
		var segment: TrailSegment = _busy_segments[i]
		if not segment.visible:
			_busy_segments.remove_at(i)
			_free_segments.append(segment)

# ---------------------------------------------------------------------------
# Efectos
# ---------------------------------------------------------------------------

func _spawn_burst(at: Vector2) -> void:
	if _bursts.is_empty():
		return
	var burst: CPUParticles2D = _bursts[_burst_next]
	_burst_next = (_burst_next + 1) % _bursts.size()
	burst.global_position = at
	burst.color = style.particle_color
	burst.restart()
	burst.emitting = true

func _spawn_text(at: Vector2, text: String) -> void:
	if _texts.is_empty():
		return
	var node: Node2D = _texts[_text_next]
	_text_next = (_text_next + 1) % _texts.size()
	node.global_position = at
	if node.has_method(&"show_text"):
		node.call(&"show_text", text, style.particle_color)

func _shake_camera(strength: float) -> void:
	var camera: Node = get_viewport().get_camera_2d()
	if camera != null and camera.has_method(&"shake"):
		camera.call(&"shake", strength)

# ---------------------------------------------------------------------------
# Consulta (HUD, depuración y pruebas)
# ---------------------------------------------------------------------------

## Valores efectivos = los de TrailStats más lo que aporten los potenciadores.
func get_segment_count() -> int:
	return maxi(stats.segment_count + extra_segments, 1)

## Cuántos senderos pisables pueden coexistir. El modo desarrollador puede quitar el
## límite para recorrer un nivel entero escalando y ver la geometría con calma; el
## tope es el tamaño del pool, no infinito, porque pasarse de ahí sí rompería cosas.
func get_max_simultaneous() -> int:
	if DevTools.infinite_trails:
		return maxi(stats.segment_pool_size / maxi(stats.segment_count, 1), 1)
	return maxi(stats.max_simultaneous + extra_simultaneous, 1)

func get_active_trail_count() -> int:
	return _standable_count()

func get_total_trail_count() -> int:
	return _trails.size()

func get_chain_links() -> int:
	return _chain_links

func get_chain_multiplier() -> int:
	return _chain_multiplier

func get_cooldown_remaining() -> float:
	return _cooldown

func get_free_segment_count() -> int:
	return _free_segments.size()

func get_trails() -> Array[Trail]:
	return _trails

## Público a propósito: lo usan las pruebas y lo necesitarán las mecánicas de
## §6.4 (interruptores y obstáculos frágiles) para saber qué hay en un punto.
func is_position_blocked(position: Vector2) -> bool:
	return _is_blocked(position)

## Solo para pruebas: vacía el estado sin esperar a que expire nada.
func clear_all() -> void:
	for trail: Trail in _trails:
		trail.expire()
	for segment: TrailSegment in _busy_segments:
		segment.release()
	_trails.clear()
	_recycle_segments()
	_cooldown = 0.0
	_chain_links = 0
	_chain_multiplier = 1
	_chain_timer = 0.0
