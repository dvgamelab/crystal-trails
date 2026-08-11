class_name GlowLight
extends PointLight2D
## Halo de luz para lo que brilla: cristales, cofres, potenciadores y la salida (Fase 6).
##
## POR QUÉ ES SU PROPIO SCRIPT y no un PointLight2D configurado en cada escena. Porque hay
## que hacer tres cosas en todos ellos y ninguna cabe en el inspector:
##
##   1. Escalar la energía con el ajuste de calidad, y APAGARSE del todo en calidad baja.
##      Hasta ahora `VideoSettings.lighting_scale()` existía y NADIE la llamaba: la opción
##      «intensidad de iluminación» estaba en el menú y no hacía absolutamente nada. Un
##      control que no controla nada es peor que no tenerlo.
##   2. Latir. Una luz fija se lee como parte del decorado; una que respira dice «esto es
##      un objeto, cógelo».
##   3. Recolorearse. El halo de un cristal tiene que ser del color del cristal, y eso solo
##      se sabe en tiempo de ejecución.
##
## En calidad baja no se queda encendida con energía baja: se DESACTIVA. Una luz apagada no
## cuesta nada; una luz con energía 0,1 cuesta lo mismo que una al máximo.

## Energía con la calidad al 100 %. La escala del ajuste multiplica a esto.
@export var base_energy: float = 0.9
## Amplitud del latido, como fracción de la energía. 0 lo deja fijo.
@export_range(0.0, 1.0) var pulse_amount: float = 0.25
## Latidos por segundo.
@export var pulse_speed: float = 1.6
## Desfase inicial del latido, en radianes. Sin esto todos los cristales de una fila
## respiran al unísono y la línea entera parpadea como un semáforo.
@export var pulse_offset: float = 0.0

var _time: float = 0.0
var _scale: float = 1.0

## Radio que declara la escena, guardado al arrancar.
##
## Hace falta guardarlo porque la primera versión usaba `texture_scale` DIRECTAMENTE como
## perilla de calidad, y así pisaba el radio de cada objeto: con calidad alta lo ponía a 1,0,
## o sea el halo entero de 160 px, que a 320x180 es media pantalla. El resultado es que un
## cristal lavaba las montañas del fondo. Ahora la calidad MULTIPLICA a este valor en lugar
## de sustituirlo.
var _base_texture_scale: float = 1.0

## Si el objeto QUIERE brillar ahora mismo. Es distinto de `enabled`, que además depende de
## la calidad. Hacen falta las dos: sin este flag, apagar la luz de un cofre cerrado se
## desharía sola en cuanto el jugador tocase el ajuste de iluminación, porque _apply_quality
## la volvería a encender.
var _active: bool = true


func _ready() -> void:
	add_to_group(&"glow_light")
	# Aditiva: sobre un nivel bien iluminado una luz normal no se nota, y esto tiene que
	# funcionar tanto en los niveles claros como en los oscuros de §6.
	blend_mode = Light2D.BLEND_MODE_ADD
	_base_texture_scale = texture_scale
	_time = pulse_offset
	# Desfase también por posición, para los que no lo declaren a mano. Es el mismo truco
	# que usa Pickup con el balanceo, y por el mismo motivo.
	if is_zero_approx(pulse_offset):
		_time = fmod(absf(global_position.x + global_position.y) * 0.07, TAU)
	_apply_quality()
	EventBus.settings_changed.connect(_on_settings_changed)


func _process(delta: float) -> void:
	if not enabled:
		return
	_time += delta
	var pulse: float = 1.0 + sin(_time * pulse_speed * TAU) * pulse_amount
	energy = base_energy * _scale * pulse


## Enciende o apaga el halo por decisión del objeto: un cofre cerrado no brilla, y una
## recogida ya cogida no debe dejar una luz flotando donde ya no hay nada.
func set_active(value: bool) -> void:
	_active = value
	_apply_quality()


func is_active() -> bool:
	return _active


## Recolorea el halo. Lo usan los cristales para que su luz sea de su color.
func set_glow_color(value: Color) -> void:
	# La textura del halo es blanco cálido (255,250,225) y la luz la multiplica, así que un
	# color poco saturado sale casi blanco. La primera versión bajaba la saturación a la
	# mitad «para no teñir el suelo» y el resultado fue que el halo de un cristal verde se
	# veía blanco: perdía justo lo que tenía que comunicar, que es de qué color es.
	#
	# Se sube la saturación en lugar de bajarla, con un techo para que no quede un tinte
	# plano de un solo tono.
	color = Color.from_hsv(value.h, minf(value.s * 1.35, 0.80), 1.0)


func _on_settings_changed(section: StringName) -> void:
	if section == &"video" or section == &"":
		_apply_quality()


func _apply_quality() -> void:
	_scale = VideoSettings.lighting_scale()
	# Umbral y no `== 0`: un ajuste al 4 % no se ve y cuesta lo mismo que al 100 %.
	enabled = _active and _scale > 0.05
	if not enabled:
		return
	energy = base_energy * _scale
	# El radio también se recorta en calidad baja: el coste de una luz 2D está más en los
	# píxeles que cubre que en el número de luces. Pero MULTIPLICANDO el radio de la escena,
	# nunca sustituyéndolo.
	texture_scale = _base_texture_scale * (1.0 if _scale >= 0.75 else 0.7)
