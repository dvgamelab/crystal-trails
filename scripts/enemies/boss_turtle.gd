class_name BossTurtle
extends Enemy
## Tortuga gigante, jefe del mundo Bosque (§6.8).
##
## Reglas del encuentro:
##   - arena de UNA pantalla, sin scroll (lo aplica el nivel, no el jefe)
##   - 12 puntos de vida repartidos en tres fases
##   - solo recibe daño con el caparazón abierto
##   - el derrumbe hace el doble de daño que formar el sendero encima
##
## La ventana vulnerable mantiene la lectura del patrón; el bonus por derrumbe premia
## dominar la mecánica central sin convertir una regla exclusiva del jefe en bloqueo.
##
## Hereda de Enemy para reutilizar animación, hitbox, muerte y reaparición, pero
## cambia `kill()` por `hit_by_trail()`: recibir un golpe no es morir.

signal phase_changed(phase: int)

## Frames del sprite: 0-1 caminar, 2 caparazón cerrado, 3 vulnerable, 4 dolor.
const FRAME_SHELL: int = 2
const FRAME_VULNERABLE: int = 3
const FRAME_HURT: int = 4

## Daño de un sendero DERRUMBADO frente a uno simplemente formado encima.
##
## El doble por el derrumbe: es la técnica que el juego quiere enseñar (§6.3) y quien
## la domina liquida al jefe en seis golpes en vez de doce. Pero formar el arco también
## cuenta, porque es lo que funciona contra todos los demás enemigos y lo que cualquiera
## intenta primero.
const COLLAPSE_DAMAGE: int = 2
const CONTACT_DAMAGE: int = 1

@export var max_health: int = 12
## Puntos de daño por fase: 12 de vida -> 3 fases de 4.
@export var hits_per_phase: int = 4
## Cuánto dura el destello de dolor.
@export var hurt_flash_time: float = 0.35

@export_group("Patrón por fase")
## Un valor por fase. El patrón es DETERMINISTA a propósito: un jefe que ordena
## sus ataques al azar no se puede aprender, y §6.9 dice que el jugador debe morir
## por su decisión. Lo que cambia entre fases es el ritmo, no la aleatoriedad.
@export var walk_time: PackedFloat32Array = PackedFloat32Array([2.4, 1.9, 1.5])
@export var shell_time: PackedFloat32Array = PackedFloat32Array([1.4, 1.1, 0.9])
## La ventana para derrumbar encima. Se acorta por fase: es la curva de dificultad.
@export var vulnerable_time: PackedFloat32Array = PackedFloat32Array([2.8, 2.3, 1.8])
## La embestida aparece a partir de la fase 2, y solo en ciclos alternos.
@export var charge_speed: float = 264.0
@export var charge_time: float = 1.1

## Ciclos completos de patrón. Decide cuándo toca embestida.
var cycle: int = 0

var health: int = 12
var phase: int = 1
## Solo se puede dañar con el caparazón abierto. Lo pone el estado Vulnerable.
var vulnerable: bool = false

var _hurt_timer: float = 0.0

## Espera mínima entre dos avisos de golpe rechazado.
##
## SIN ESTO EL COMBATE ERA INJUGABLE, y de la peor manera: parecía roto sin estarlo.
##
## El daño de un sendero está activo durante toda su FORMACIÓN (§6.2: formar el arco a
## través de un enemigo lo mata), y `TrailSegment._scan_for_targets()` sondea los
## solapes en CADA frame de física. Así que un arco formado sobre el jefe llamaba a
## `hit_by_trail` una vez por segmento solapado y por frame: seis segmentos durante los
## frames de formación son decenas de rechazos seguidos, cada uno con su sonido de
## bloqueo, su vibración y su sacudida de cámara.
##
## El jugador no veía "mi técnica no es la correcta": veía una ráfaga de golpes secos y
## la pantalla temblando, o sea el juego gritándole que no. Y como en TODOS los demás
## enemigos formar el sendero a través sí mata, la conclusión razonable era que el jefe
## estaba roto.
##
## 0,45 s: suficiente para que se lea como un golpe seco por intento y no como una
## ametralladora, y lo bastante corto para que un segundo intento legítimo responda.
const BLOCK_FEEDBACK_COOLDOWN: float = 0.45
var _block_cooldown: float = 0.0

## Avisos de rechazo que han llegado a sonar. Lo consulta la sonda: contar llamadas a
## `hit_by_trail` no sirve, porque lo que molestaba al jugador no eran las llamadas
## sino los avisos, y son cosas distintas desde que hay límite.
var blocks_signalled: int = 0

## Icono de "derrumba aquí" que aparece sobre el jefe mientras el caparazón está
## abierto y todavía no le has acertado ni una vez.
##
## POR QUÉ HACE FALTA, que es el fondo del problema reportado. El fotograma vulnerable
## dibuja un CRISTAL CIAN en mitad del caparazón — el mismo material del sendero— y eso
## se lee como «golpea aquí». Pero en este juego el único ataque es el sendero, y
## contra el jefe solo cuenta el COLAPSO (§6.8): saltarle encima no hace daño, mata.
##
## Así que el juego estaba señalando un objetivo sin enseñar con qué se golpea, y el
## jugador razonable concluía que el jefe estaba roto. Un punto débil sin la técnica al
## lado es una trampa, no una pista.
##
## Desaparece en cuanto encajas el primer golpe: a partir de ahí ya lo sabes, y dejarlo
## puesto los once golpes restantes sería ruido. Misma regla que las zonas de tutorial
## de §6.4 — se enseña donde hace falta y se calla en cuanto sobra.
var _hint_icon: Sprite2D
const HINT_ICON_PATH: String = "res://assets/ui/btn_collapse.png"

func _ready() -> void:
	super()
	health = max_health
	phase = 1
	_build_hint_icon()
	EventBus.boss_health_changed.emit(health, max_health)
	EventBus.boss_phase_changed.emit(phase)

func _build_hint_icon() -> void:
	if not ResourceLoader.exists(HINT_ICON_PATH):
		push_warning("BossTurtle: falta %s" % HINT_ICON_PATH)
		return
	_hint_icon = Sprite2D.new()
	_hint_icon.texture = load(HINT_ICON_PATH) as Texture2D
	_hint_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Por encima del jefe pero por debajo del sendero: el aviso no debe tapar
	# justamente el arco que estás intentando colocar.
	_hint_icon.z_index = 40
	_hint_icon.position = Vector2(0.0, -58.0)
	_hint_icon.visible = false
	add_child(_hint_icon)

## Se llama desde el estado Vulnerable. Solo se muestra si aún no has acertado ninguna.
func set_hint_visible(shown: bool) -> void:
	if _hint_icon == null:
		return
	_hint_icon.visible = shown and health == max_health and not dead

func _process(delta: float) -> void:
	_block_cooldown = maxf(_block_cooldown - delta, 0.0)

	# El icono late y flota. Lo estático se ignora; lo que pulsa se mira — misma razón
	# que en las zonas de tutorial. Redondeado a píxel entero para que no vibre.
	if _hint_icon != null and _hint_icon.visible:
		var t: float = float(Time.get_ticks_msec()) * 0.004
		_hint_icon.position = Vector2(0.0, roundf(-58.0 + sin(t * 2.2) * 3.0))
		var pulse: float = 1.0 + 0.1 * sin(t * 4.5)
		_hint_icon.scale = Vector2(pulse, pulse)

	if _hurt_timer <= 0.0:
		return
	_hurt_timer -= delta
	if _hurt_timer <= 0.0:
		_sprite.modulate = Color.WHITE

## Contrato con TrailSystem. Devuelve true si este golpe lo ha matado.
## §6.8: al jefe NO se le pisa. Saltarle encima mata al jugador, y esa regla no puede
## quedar a merced de una casilla marcada por error en un `.tres`.
func is_stompable() -> bool:
	return false

func hit_by_trail(segment: TrailSegment) -> bool:
	if dead:
		return false

	if segment == null:
		return false

	# LO ÚNICO INNEGOCIABLE: el caparazón tiene que estar abierto. Ahí está el combate
	# —leer el patrón y atacar en su ventana— y eso no se toca.
	if not vulnerable:
		_bounce_off()
		return false

	# EL SENDERO FORMADO TAMBIÉN DAÑA, y esto es un cambio de diseño deliberado.
	#
	# §6.8 pedía que SOLO contase el colapso, para forzar a aprender la mecánica de
	# §6.3. Sobre el papel es elegante; en la práctica el jugador lanzaba el arco sobre
	# la tortuga, no pasaba nada, y concluía que el jefe estaba roto. Reportado tal
	# cual: «tiro el arco de cristales y no le baja la vida por ningún lado».
	#
	# Y tenía toda la razón en esperar que funcionase: en los otros cinco enemigos
	# formar el sendero a través SÍ mata. Que el jefe sea la única excepción, sin
	# decirlo en ninguna parte, no es dificultad — es una regla oculta.
	#
	# El colapso sigue siendo mejor, que era el fondo de la idea original: hace el
	# DOBLE de daño. Quien aprenda la técnica tumba al jefe en seis golpes en vez de
	# doce, y quien no, avanza igual. La habilidad se premia; la ignorancia no bloquea.
	var damage: int = COLLAPSE_DAMAGE if segment.falling else CONTACT_DAMAGE
	health = maxi(health - damage, 0)
	_hurt_timer = hurt_flash_time
	_sprite.modulate = Color(1.0, 0.55, 0.55)
	_sprite.frame = FRAME_HURT

	AudioManager.play_sfx(&"boss_hit", 1.0 + 0.04 * float(max_health - health))
	# §7: ducking en el jefe. La música baja un instante para que el impacto se
	# oiga por encima del tema, que en el combate es lo único que importa.
	AudioManager.duck()
	GameManager.haptic(60, 0.85)
	GameManager.freeze_frame(0.07)
	_shake_camera(2.5)
	EventBus.boss_health_changed.emit(health, max_health)

	if health <= 0:
		_defeat()
		return true

	_update_phase()
	# Encajar un golpe cierra el caparazón: hay que volver a abrirlo para el
	# siguiente. Si no, un solo colapso largo se lo llevaría entero.
	vulnerable = false
	_machine.transition_to(&"Shell")
	return false

## Golpe que no cuenta: se nota que ha pasado algo, pero no baja la vida. Sin este
## aviso el jugador no sabría por qué su ataque no funciona.
func _bounce_off() -> void:
	if _block_cooldown > 0.0:
		return
	_block_cooldown = BLOCK_FEEDBACK_COOLDOWN
	blocks_signalled += 1
	AudioManager.play_sfx(&"boss_block")
	GameManager.haptic(18, 0.3)
	_shake_camera(1.0)

func _update_phase() -> void:
	var hits_taken: int = max_health - health
	var next_phase: int = mini(hits_taken / hits_per_phase + 1, 3)
	if next_phase == phase:
		return
	phase = next_phase
	phase_changed.emit(phase)
	EventBus.boss_phase_changed.emit(phase)
	AudioManager.play_sfx(&"boss_phase")

func _defeat() -> void:
	dead = true
	vulnerable = false
	_hitbox.collision_layer = 0
	_hitbox_shape.set_deferred(&"disabled", true)
	_hitbox.set_deferred(&"monitorable", false)
	_machine.transition_to(&"Defeated")

	GameManager.add_score(stats.score_value)
	GameManager.slow_motion(0.35, 0.6)
	GameManager.haptic(200, 1.0)
	EventBus.boss_defeated.emit()

## El jefe NO revive al reaparecer el jugador: perder una vida no debe devolverle
## los 12 impactos. Solo se reinicia al reiniciar el nivel entero.
func _on_player_respawned(_position: Vector2) -> void:
	pass

func reset_boss() -> void:
	health = max_health
	phase = 1
	dead = false
	vulnerable = false
	_hurt_timer = 0.0
	_sprite.modulate = Color.WHITE
	revive()
	EventBus.boss_health_changed.emit(health, max_health)
	EventBus.boss_phase_changed.emit(phase)

## Valor de la fase actual dentro de un array por fases.
func phase_value(values: PackedFloat32Array, fallback: float) -> float:
	if values.is_empty():
		return fallback
	return values[clampi(phase - 1, 0, values.size() - 1)]

## Tras caminar: embestida en ciclos impares desde la fase 2, si no, caparazón.
func next_after_walk() -> StringName:
	if phase >= 2 and cycle % 2 == 1:
		return &"Charge"
	return &"Shell"

func _shake_camera(strength: float) -> void:
	var camera: Node = get_viewport().get_camera_2d()
	if camera != null and camera.has_method(&"shake"):
		camera.call(&"shake", strength)
