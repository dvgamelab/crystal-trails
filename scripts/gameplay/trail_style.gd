class_name TrailStyle
extends Resource
## Apariencia de un sendero: textura, frames, color y sonidos.
##
## §6.5 exige que añadir una apariencia nueva (hielo, raíces, nubes, luz) sea un
## ARCHIVO y no código. Todo lo que distingue un sendero de otro vive aquí.

@export_group("Gráficos")
@export var texture: Texture2D
## Frames del strip: 0 formándose, 1-2 sólido (alterna), 3 expirando.
@export var hframes: int = 4
@export var frame_forming: int = 0
@export var frames_solid: PackedInt32Array = PackedInt32Array([1, 2])
@export var frame_expiring: int = 3
## Velocidad de la animación del brillo cuando el sendero está sólido.
@export var solid_anim_fps: float = 6.0
@export var modulate_color: Color = Color.WHITE
## Color de las partículas de colapso y de los números flotantes.
@export var particle_color: Color = Color(0.63, 0.97, 1.0)

@export_group("Sonido")
@export var sfx_create: StringName = &"trail_create"
@export var sfx_collapse: StringName = &"trail_collapse"
@export var sfx_chain: StringName = &"trail_chain"
## Paso de tono por eslabón de cadena: 7 variaciones ascendentes (§6.3).
@export var chain_pitch_step: float = 0.09
@export var chain_pitch_max_steps: int = 7
