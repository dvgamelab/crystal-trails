class_name TrailStats
extends Resource
## Mecánica de los senderos. Números de §6.2 y §6.3.
##
## Separado de TrailStyle a propósito: esto es COMPORTAMIENTO (igual en todos los
## mundos, modificado por potenciadores en tiempo de ejecución) y TrailStyle es
## APARIENCIA (cambia por mundo). Mezclarlos obligaría a duplicar el balance en
## cada skin.

@export_group("Geometría del arco")
## Lado de cada segmento en px. 8 da un arco suave a 320x180.
@export var segment_size: int = 8
## Número de segmentos. 6 x 8 px = 48 px = 3 tiles (§6.2).
@export var segment_count: int = 6
## Altura del vértice del arco sobre los pies del jugador.
@export var arc_rise: float = 26.0

@export_group("Vida y límites")
## Vida total del sendero (§6.2).
@export var lifetime: float = 2.5
## Tiempo de parpadeo antes de desaparecer, incluido en lifetime.
@export var blink_time: float = 0.4
## Cuánto tarda el arco en materializarse segmento a segmento. Durante este
## tiempo el sendero DAÑA lo que toca (§6.2).
@export var formation_time: float = 0.12
## Máximo simultáneo. Los potenciadores lo suben a 5 y 7 (§6.2).
@export var max_simultaneous: int = 3
## Cooldown entre invocaciones. El potenciador lo baja a 0,12 s.
@export var cooldown: float = 0.24

@export_group("Colapso y cadenas")
## Retardo entre el desprendimiento de un segmento y el siguiente: es lo que
## hace que el colapso se lea como una cascada y no como un borrado.
@export var collapse_segment_delay: float = 0.045
## Velocidad de caída de los segmentos desprendidos.
@export var collapse_fall_speed: float = 440.0
## Tiempo sin nuevos eslabones tras el cual la cadena se cierra.
@export var chain_window: float = 1.2
## Multiplicador máximo (§6.3: x2, x4, x8, x16).
@export var max_multiplier: int = 16
## A partir de cuántos eslabones se activa el slow motion.
@export var slow_motion_links: int = 4
@export_range(0.1, 1.0, 0.05) var slow_motion_scale: float = 0.35
@export var slow_motion_duration: float = 0.22

@export_group("Rendimiento")
## Segmentos preasignados. max_simultaneous(7 con potenciadores) x segment_count
## x margen para los que están cayendo. Cero instanciación en caliente (§8).
@export var segment_pool_size: int = 72
@export var fx_pool_size: int = 12
