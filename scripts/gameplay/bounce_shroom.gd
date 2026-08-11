class_name BounceShroom
extends Area2D
## Seta elástica: al caerle encima impulsa al jugador más alto de lo que salta.
##
## Es el elemento interactivo propio del Bosque. Está pensado como la pieza que rompe la
## monotonía de «plataforma, arco, enemigo» sin competir con el arco de cristales: no da
## alcance horizontal ni se puede invocar, solo devuelve hacia arriba lo que le cae
## encima. El arco sigue siendo la herramienta; esto es escenario que reacciona.
##
## POR QUÉ MULTIPLICA EL SALTO EN LUGAR DE TENER UNA VELOCIDAD FIJA. El mundo 1 está
## medido contra una altura efectiva de 72 px, y ese número ya cambió una vez esta
## semana. Con una constante propia, retocar la física del personaje dejaría la seta
## descuadrada en silencio; derivándola del salto, sube y baja con él y la relación
## «esto llega más alto que un salto» se mantiene sola.
const BOUNCE_SCALE: float = 1.6
## Margen bajo el que un contacto cuenta como pisar la seta y no rozarla de lado.
const TOP_TOLERANCE: float = 12.0
## Cuánto dura el aplastado del sombrero.
const SQUASH_TIME: float = 0.22

## El dibujo vive en un hijo propio para poder APLASTARLO sin deformar la forma de
## colisión: una seta que encoge su hitbox al rebotar se comería el segundo rebote.
class ShroomVisual extends Node2D:
	const CAP: Color = Color("d4483f")
	const CAP_LIGHT: Color = Color("f07a5c")
	const CAP_DARK: Color = Color("8c2a28")
	const SPOT: Color = Color("ffeecb")
	const STALK: Color = Color("efe3c4")
	const STALK_DARK: Color = Color("b9a887")
	const OUTLINE: Color = Color("2a1a2e")

	const MOSS: Color = Color("4f7f34")
	const MOSS_DARK: Color = Color("2f5220")

	## Sombrero con perfil REDONDEADO y pie que se ensancha al apoyarse.
	##
	## La version anterior eran tres rectangulos planos, y al lado de las macroformas
	## del terreno se leia como una pieza de otro juego. El sombrero se dibuja ahora
	## columna a columna con un perfil curvo, asi que la silueta deja de tener esquinas
	## rectas, y lleva la luz arriba-izquierda del resto del arte.
	##
	## SIGUE SIENDO MUY ROJO A PROPOSITO. Es un elemento con el que se interactua y
	## tiene que distinguirse del fondo de un vistazo: la continuidad no puede
	## esconderlo.
	func _draw() -> void:
		# Musgo en la base: ata la seta al suelo en lugar de dejarla apoyada encima.
		draw_rect(Rect2(-6.0, -2.0, 12.0, 2.0), MOSS_DARK)
		draw_rect(Rect2(-5.0, -3.0, 10.0, 1.0), MOSS)

		# Pie: mas ancho abajo, con la cara izquierda iluminada.
		for row: int in 7:
			var y: float = -7.0 + float(row)
			var half: float = 2.5 + float(row) * 0.32
			draw_rect(Rect2(-half - 1.0, y, half * 2.0 + 2.0, 1.0), OUTLINE)
			draw_rect(Rect2(-half, y, half * 2.0, 1.0), STALK)
			draw_rect(Rect2(half - 1.0, y, 1.0, 1.0), STALK_DARK)

		# Sombrero: perfil de cupula, no un rectangulo.
		for row: int in 9:
			var y: float = -15.0 + float(row)
			var t: float = float(row) / 8.0
			var half: float = 4.0 + sqrt(maxf(0.0, 1.0 - (1.0 - t) * (1.0 - t))) * 6.5
			draw_rect(Rect2(-half - 1.0, y, half * 2.0 + 2.0, 1.0), OUTLINE)
			var tone: Color = CAP
			if row <= 1:
				tone = CAP_LIGHT
			elif row >= 7:
				tone = CAP_DARK
			draw_rect(Rect2(-half, y, half * 2.0, 1.0), tone)
			# Canto derecho en sombra, coherente con la luz del escenario.
			draw_rect(Rect2(half - 1.0, y, 1.0, 1.0), CAP_DARK)

		# Motas con una sombra propia de un pixel: sin ella flotan sobre el sombrero.
		for spot: Vector2 in [Vector2(-6.0, -12.0), Vector2(-1.0, -13.0),
				Vector2(4.0, -11.0)]:
			draw_rect(Rect2(spot.x, spot.y, 2.0, 2.0), SPOT)
			draw_rect(Rect2(spot.x + 2.0, spot.y + 1.0, 1.0, 1.0), CAP_DARK)

var _squash: float = 0.0
var _visual: ShroomVisual

func _ready() -> void:
	add_to_group(&"bounce_shroom")
	body_entered.connect(_on_body_entered)
	_visual = ShroomVisual.new()
	_visual.name = "Visual"
	add_child(_visual)
	set_process(false)

func _process(delta: float) -> void:
	_squash = maxf(_squash - delta / SQUASH_TIME, 0.0)
	# Aplasta y recupera: el sombrero se hunde y vuelve, que es lo que comunica que el
	# impulso ha salido de la seta y no del jugador.
	var amount: float = sin(_squash * PI) * 0.45
	_visual.scale = Vector2(1.0 + amount * 0.6, 1.0 - amount)
	if _squash <= 0.0:
		_visual.scale = Vector2.ONE
		set_process(false)

func _on_body_entered(body: Node2D) -> void:
	var player: Player = body as Player
	if player == null:
		return
	# Solo desde arriba y cayendo, igual que el pisotón: entrar de lado y salir
	# disparado hacia el techo se leería como un fallo, no como un trampolín.
	if player.velocity.y <= 0.0:
		return
	if player.global_position.y > global_position.y + TOP_TOLERANCE:
		return

	player.bounce(player.stats.get_jump_velocity() * BOUNCE_SCALE)
	_squash = 1.0
	set_process(true)
	# El salto, pero grave: se reconoce como impulso y no se confunde con saltar.
	AudioManager.play_sfx(&"jump", 0.72, 2.0)
	GameManager.haptic(12, 0.3)
