class_name FxPool
extends Node2D
## Efectos de respuesta del juego: polvo, destellos y fogonazos de pantalla (§6.9).
##
## Se alimenta SOLO de señales del EventBus. Ni el jugador, ni las recogidas, ni
## el jefe saben que este nodo existe: por eso se pudo añadir en H8 sin tocar una
## línea de lógica de juego, y por eso quitarlo tampoco rompería nada.
##
## Todo sale de dos pools creados al arrancar y de un ColorRect. Cero
## instanciación en caliente (§8): al aterrizar cerrando una cadena de ocho se
## disparan polvo, destellos y fogonazo en el mismo frame.
##
## El polvo de carrera NO viene de una señal, porque no existe la señal "sigo
## corriendo" y crearla solo para esto sería ensuciar el bus. Se lee el estado del
## jugador aquí, que es el único sitio donde no importa.

const DUST_TEXTURE_PATH: String = "res://assets/sprites/dust.png"
const SPARK_TEXTURE_PATH: String = "res://assets/sprites/spark.png"

## Tamaño de cada pool. 16 sobra: el máximo observado en un frame son 6 (cadena
## larga + aterrizaje + recogida simultánea), y cada entrada invisible cuesta un
## Sprite2D sin proceso.
const POOL_SIZE: int = 16
const FOOTPRINT_POOL_SIZE: int = 12

const DUST_DURATION: float = 0.30
const SPARK_DURATION: float = 0.22

## Velocidad de caída a partir de la cual un aterrizaje levanta polvo. Por debajo
## de esto son saltitos y el polvo constante sería ruido visual.
const LAND_DUST_SPEED: float = 130.0
## Velocidad de caída a la que el polvo del aterrizaje llega a su tamaño máximo.
const LAND_DUST_MAX_SPEED: float = 420.0

## Polvo de carrera: cada cuánto y desde qué velocidad horizontal.
const RUN_DUST_INTERVAL: float = 0.16
const RUN_DUST_MIN_SPEED: float = 60.0
const FOOTPRINT_INTERVAL: float = 0.28

## Cuánto se sube el polvo respecto a los pies. El disco del sprite está en la
## parte baja de su fotograma de 8x8, así que sin esto la nube sale medio enterrada
## en el borde del suelo en lugar de apoyada encima. Se vio en una captura ampliada;
## a tamaño real no se distinguía.
const DUST_LIFT: float = -3.0

const FLASH_LAYER: int = 20
const FLASH_TIME: float = 0.20

const DUST_TINT: Color = Color(1.0, 1.0, 1.0, 0.85)
const SPARK_TINT: Color = Color(1.0, 1.0, 1.0, 1.0)
## Prismático del sendero: blanco-cian-violeta (§7, arte 100% original).
const TRAIL_TINT: Color = Color(0.63, 0.97, 1.0)

class FootprintFx extends Node2D:
	var _elapsed: float = 0.0
	var _duration: float = 1.8
	var _alpha: float = 0.0

	func _ready() -> void:
		visible = false
		set_process(false)

	func play(at: Vector2, direction: float) -> void:
		global_position = at.round()
		scale.x = -1.0 if direction < 0.0 else 1.0
		_elapsed = 0.0
		_alpha = 0.34
		visible = true
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _duration:
			visible = false
			set_process(false)
			return
		_alpha = 0.34 * (1.0 - _elapsed / _duration)
		queue_redraw()

	func _draw() -> void:
		var color := Color(0.09, 0.28, 0.48, _alpha)
		draw_rect(Rect2(-3.0, -1.0, 3.0, 1.0), color)
		draw_rect(Rect2(1.0, 0.0, 2.0, 1.0), color)

var _dust: Array[FxSprite] = []
var _sparks: Array[FxSprite] = []
var _footprints: Array[FootprintFx] = []
var _dust_next: int = 0
var _spark_next: int = 0
var _footprint_next: int = 0

var _flash: ColorRect
var _flash_tween: Tween

var _player: Player
var _run_dust_timer: float = 0.0
var _footprint_timer: float = 0.0
var _biome_id: StringName = &"forest"

## Contadores para la sonda: comprueban que las señales llegan de verdad y que
## nada se instancia fuera del pool.
var spawned_dust: int = 0
var spawned_sparks: int = 0
var flashes: int = 0

func _ready() -> void:
	add_to_group(&"fx_pool")
	_build_pools()
	_build_flash()
	_connect_events()

func _build_pools() -> void:
	var dust_texture: Texture2D = _load_texture(DUST_TEXTURE_PATH)
	var spark_texture: Texture2D = _load_texture(SPARK_TEXTURE_PATH)

	for i: int in POOL_SIZE:
		_dust.append(_make_sprite(dust_texture, 55))
		_sparks.append(_make_sprite(spark_texture, 60))
	for i: int in FOOTPRINT_POOL_SIZE:
		var footprint := FootprintFx.new()
		# Sobre el terreno, pero siempre detrás de jugador, enemigos y peligros.
		footprint.z_index = 2
		add_child(footprint)
		_footprints.append(footprint)


func configure_biome(biome_id: StringName) -> void:
	_biome_id = biome_id

func _load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		push_warning("FxPool: falta la textura %s" % path)
		return null
	return load(path) as Texture2D

func _make_sprite(texture: Texture2D, z: int) -> FxSprite:
	var sprite: FxSprite = FxSprite.new()
	sprite.texture = texture
	# Las hojas de efectos son de 4 fotogramas en horizontal.
	sprite.hframes = 4
	sprite.z_index = z
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	return sprite

## El fogonazo va en su propia capa y no en un Sprite2D del mundo: tiene que cubrir
## la pantalla entera aunque la cámara esté a mitad de un desplazamiento.
##
## Queda por debajo del HUD (capa 40) a propósito: un fogonazo que borre la barra
## de vidas y el indicador de marea deja al jugador ciego en el peor momento.
func _build_flash() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = FLASH_LAYER
	add_child(layer)

	_flash = ColorRect.new()
	_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_flash)

func _connect_events() -> void:
	EventBus.player_landed.connect(_on_player_landed)
	EventBus.player_jumped.connect(_on_player_jumped)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_respawned.connect(_on_player_respawned)
	EventBus.enemy_stomped.connect(_on_enemy_stomped)
	EventBus.fragment_collected.connect(_on_fragment_collected)
	EventBus.crystal_collected.connect(_on_crystal_collected)
	EventBus.checkpoint_reached.connect(_on_checkpoint_reached)
	EventBus.trail_created.connect(_on_trail_created)
	EventBus.trail_collapsed.connect(_on_trail_collapsed)
	EventBus.secret_unlocked.connect(_on_secret_unlocked)
	EventBus.powerup_started.connect(_on_powerup_started)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)

# ---------------------------------------------------------------------------
# Polvo de carrera
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return

	if not _player.is_on_floor() or absf(_player.velocity.x) < RUN_DUST_MIN_SPEED:
		# Se resetea al despegar para que el primer paso al aterrizar levante polvo.
		_run_dust_timer = RUN_DUST_INTERVAL
		return

	_run_dust_timer -= delta
	_footprint_timer -= delta
	if _run_dust_timer > 0.0:
		if _biome_id == &"ice" and _footprint_timer <= 0.0:
			_emit_footprint()
		return
	_run_dust_timer = RUN_DUST_INTERVAL

	# Detrás del pie, no debajo: el polvo se queda donde estabas, no donde vas.
	var behind: float = -signf(_player.velocity.x) * 4.0
	_emit_dust(_player.global_position + Vector2(behind, DUST_LIFT), 0.7)
	if _biome_id == &"ice" and _footprint_timer <= 0.0:
		_emit_footprint()

# ---------------------------------------------------------------------------
# Reacciones a señales
# ---------------------------------------------------------------------------

func _on_player_landed(fall_speed: float) -> void:
	if fall_speed < LAND_DUST_SPEED:
		return
	var t: float = clampf(
			(fall_speed - LAND_DUST_SPEED) / (LAND_DUST_MAX_SPEED - LAND_DUST_SPEED),
			0.0, 1.0)
	var feet: Vector2 = _player_position()
	# Dos nubes que se abren a los lados: una sola centrada parece un impacto, dos
	# parecen polvo desplazado, que es lo que hace un aterrizaje.
	var spread: float = 3.0 + 3.0 * t
	_emit_dust(feet + Vector2(-spread, DUST_LIFT), 0.8 + 0.5 * t)
	_emit_dust(feet + Vector2(spread, DUST_LIFT), 0.8 + 0.5 * t)

func _on_player_jumped(_from_coyote: bool) -> void:
	_emit_dust(_player_position() + Vector2(0.0, DUST_LIFT), 0.75)

func _on_player_died(_cause: StringName) -> void:
	var at: Vector2 = _player_position() + Vector2(0.0, -10.0)
	for i: int in 4:
		var angle: float = TAU * float(i) / 4.0 + PI * 0.25
		_emit_spark(at + Vector2.RIGHT.rotated(angle) * 6.0, Color(1.0, 0.75, 0.7))
	_flash_screen(Color(1.0, 0.35, 0.3), 0.34)

func _on_player_respawned(position: Vector2) -> void:
	_emit_spark(position + Vector2(0.0, -10.0), TRAIL_TINT, 1.4)

func _on_fragment_collected(_amount: int, position: Vector2) -> void:
	_emit_spark(position, Color(1.0, 0.93, 0.55))

func _on_crystal_collected(color_index: int, position: Vector2) -> void:
	# El tinte se deriva del índice cromático en vez de duplicar aquí la paleta de
	# los cristales: una paleta copiada es una paleta que se desincroniza.
	var tint: Color = Color.from_hsv(float(color_index) / 7.0, 0.55, 1.0)
	_emit_spark(position, tint, 1.3)
	_emit_spark(position + Vector2(-4.0, -3.0), tint, 0.8)
	_emit_spark(position + Vector2(4.0, 2.0), tint, 0.8)

func _on_checkpoint_reached(position: Vector2) -> void:
	_emit_spark(position + Vector2(0.0, -8.0), TRAIL_TINT, 1.3)
	_flash_screen(TRAIL_TINT, 0.12)

## Pisotón: polvo hacia los lados, no chispas.
##
## Las chispas son del cristal —sendero, gemas, secreto—, y usarlas aquí diría que el
## enemigo ha muerto por el arco. El polvo es de impacto y de contacto con el suelo, que
## es exactamente lo que ha pasado. Distinguir las dos muertes de un vistazo es parte del
## ticket, y aquí sale gratis reutilizando lo que ya hay.
func _on_enemy_stomped(position: Vector2) -> void:
	_emit_dust(position + Vector2(-5.0, 0.0), 1.1)
	_emit_dust(position + Vector2(5.0, 0.0), 1.1)

func _on_trail_created(origin: Vector2, direction: int, _segment_count: int) -> void:
	_emit_spark(origin + Vector2(float(direction) * 4.0, -6.0), TRAIL_TINT)

func _on_trail_collapsed(position: Vector2, segment_count: int) -> void:
	# Un derrumbe largo levanta más polvo que uno de tres segmentos: la respuesta
	# tiene que decir cuánto sendero has gastado.
	var clouds: int = clampi(1 + segment_count / 4, 1, 4)
	for i: int in clouds:
		var offset: float = (float(i) - float(clouds - 1) * 0.5) * 6.0
		_emit_dust(position + Vector2(offset, 0.0), 1.0)

func _on_secret_unlocked(_level_id: StringName) -> void:
	var at: Vector2 = _player_position() + Vector2(0.0, -10.0)
	for i: int in 7:
		var angle: float = TAU * float(i) / 7.0
		_emit_spark(at + Vector2.RIGHT.rotated(angle) * 10.0,
				Color.from_hsv(float(i) / 7.0, 0.55, 1.0), 1.2)
	_flash_screen(Color.WHITE, 0.5)

func _on_powerup_started(_kind: int, _duration: float) -> void:
	_emit_spark(_player_position() + Vector2(0.0, -10.0), Color(1.0, 0.95, 0.7), 1.4)

func _on_boss_phase_changed(phase: int) -> void:
	# La fase 1 se anuncia al empezar el combate; ahí un fogonazo sería gratuito.
	if phase <= 1:
		return
	_flash_screen(Color(1.0, 0.55, 0.45), 0.3)

# ---------------------------------------------------------------------------
# Pools
# ---------------------------------------------------------------------------

func _emit_dust(at: Vector2, scale_factor: float) -> void:
	if not _particles_allowed():
		return
	var sprite: FxSprite = _take(_dust, _dust_next)
	if sprite == null:
		return
	_dust_next = (_dust_next + 1) % _dust.size()
	var tint: Color = Color("d9f7ff") if _biome_id == &"ice" else DUST_TINT
	sprite.play(at, DUST_DURATION, tint, scale_factor)
	spawned_dust += 1


func _emit_footprint() -> void:
	if _footprints.is_empty() or not _particles_allowed() or _player == null:
		return
	var footprint: FootprintFx = _footprints[_footprint_next]
	_footprint_next = (_footprint_next + 1) % _footprints.size()
	var behind: float = -signf(_player.velocity.x) * 2.0
	footprint.play(_player.global_position + Vector2(behind, -1.0), _player.velocity.x)
	_footprint_timer = FOOTPRINT_INTERVAL

func _emit_spark(at: Vector2, tint: Color, scale_factor: float = 1.0) -> void:
	if not _particles_allowed():
		return
	var sprite: FxSprite = _take(_sparks, _spark_next)
	if sprite == null:
		return
	_spark_next = (_spark_next + 1) % _sparks.size()
	sprite.play(at, SPARK_DURATION, tint * SPARK_TINT, scale_factor)
	spawned_sparks += 1

## Devuelve la primera entrada libre a partir de `start`, y si no hay ninguna, la
## de `start` misma. Robar la más antigua es mejor que no dibujar nada: un efecto
## cortado no se nota, uno que falta sí.
## ¿Se puede soltar una partícula ahora?
##
## Tres filtros, y cada uno responde a algo distinto:
##   - El interruptor del modo desarrollador: apagado total, para comparar.
##   - El preset de calidad por el ajuste fino del jugador: un multiplicador.
##   - Un descarte proporcional cuando el multiplicador es menor que 1.
##
## El descarte es aleatorio en lugar de "una de cada N" a propósito: con un patrón fijo,
## bajar las partículas al 50% dejaría siempre fuera las mismas y algunos efectos
## desaparecerían por completo mientras otros quedarían intactos.
func _particles_allowed() -> bool:
	if not DevTools.particles_enabled:
		return false
	var scale: float = VideoSettings.particle_scale()
	if scale >= 1.0:
		return true
	return randf() < scale

func _take(pool: Array[FxSprite], start: int) -> FxSprite:
	if pool.is_empty():
		return null
	for i: int in pool.size():
		var candidate: FxSprite = pool[(start + i) % pool.size()]
		if not candidate.is_busy():
			return candidate
	return pool[start % pool.size()]

# ---------------------------------------------------------------------------
# Fogonazo
# ---------------------------------------------------------------------------

## Fogonazo corto. `peak` es la opacidad máxima, nunca 1.0: un blanco total tapa
## la acción y en un móvil al sol es directamente desagradable.
func _flash_screen(color: Color, peak: float) -> void:
	if _flash == null:
		return
	var intensity: float = Settings.flash_intensity
	if intensity <= 0.0:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.color = Color(color.r, color.g, color.b, minf(peak, 0.6) * intensity)
	_flash_tween = create_tween()
	# Ignora time_scale: los fogonazos coinciden con los freeze frames, y un
	# fogonazo ralentizado se queda pegado en pantalla.
	_flash_tween.set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash, "color:a", 0.0, FLASH_TIME)
	flashes += 1

func _exit_tree() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()

# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------

func _player_position() -> Vector2:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player == null:
		return global_position
	return _player.global_position
