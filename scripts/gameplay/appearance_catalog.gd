class_name AppearanceCatalog
extends RefCounted
## Catálogo único de protagonistas y cosméticos.
##
## El jugador, la vista previa y el menú leen estos mismos datos. Así no puede
## ocurrir que el armario enseñe un color y durante la partida aparezca otro.
## Todo es visual: ningún elemento de este archivo contiene física o estadísticas.

const PALETTE_SHADER_PATH: String = "res://assets/shaders/avatar_palette.gdshader"

const CHARACTER_TIMY: StringName = &"timy"
const CHARACTER_NIA: StringName = &"nia"
const CHARACTER_GUARDIAN: StringName = &"forest_guardian"
const CHARACTER_YETI: StringName = &"yeti_guardian"
const CHARACTER_LAVA: StringName = &"lava_warrior"

const TUNIC_AQUA: StringName = &"aqua"
const ACCESSORY_NONE: StringName = &"none"

const CHARACTERS: Array[Dictionary] = [
	{
		"id": CHARACTER_TIMY,
		"name_key": &"CHAR_TIMY",
		"description_key": &"CHAR_TIMY_DESC",
	},
	{
		"id": CHARACTER_NIA,
		"name_key": &"CHAR_NIA",
		"description_key": &"CHAR_NIA_DESC",
	},
	{
		"id": CHARACTER_GUARDIAN,
		"name_key": &"CHAR_GUARDIAN",
		"description_key": &"CHAR_GUARDIAN_DESC",
	},
	{
		"id": CHARACTER_YETI,
		"name_key": &"CHAR_YETI",
		"description_key": &"CHAR_YETI_DESC",
	},
	{
		"id": CHARACTER_LAVA,
		"name_key": &"CHAR_LAVA",
		"description_key": &"CHAR_LAVA_DESC",
	},
]

## Habilidad pasiva de los personajes que se desbloquean al cerrar un mundo.
##
## Timy y Nia NO aparecen aquí a propósito: son los protagonistas de base y su ausencia
## es lo que hace que la recompensa de un mundo se note.
##
## LO QUE NINGUNA HABILIDAD PUEDE TOCAR es la geometría del salto ni el alcance del arco.
## El ticket propone «salta más alto» para el personaje del bosque, y es justo el
## modificador que no se puede dar: los niveles están medidos contra una altura efectiva
## de 72 px y un desnivel de 2 celdas se supera por 8 px. Un personaje que salte más
## llegaría a sitios que el diseño da por inalcanzables, y `reach_probe` dejaría de
## decir la verdad sobre las gemas. Se premia con permanencia, no con alcance.
##
## Timy y Nia SÍ aparecen aquí desde la v38, pero con matices de tacto y no con poder:
## una ventana de cadena más ancha y una formación más rápida. Ninguno de los dos
## alcanza un sitio al que el otro no llegue, así que elegir por gusto no es elegir mal
## y las recompensas siguen siendo lo que se nota.
## CADA RANURA GOBIERNA UN EJE, Y NINGUNO ES EL ALCANCE.
##
## Con cuatro personajes, cuatro túnicas y cuatro accesorios hay 64 combinaciones. Se
## vuelven predecibles —y equilibrables— porque cada cosa toca una palanca distinta:
## el personaje decide QUÉ HACE tu sendero, y nada de lo que decide es hasta dónde
## llega. `jump_height`, `arc_rise` y `segment_count` quedan fuera del alcance de todo
## lo que se pueda elegir, y por eso los 29 mapas siguen midiendo lo mismo.
##
## `trail_style` es la lectura del poder. §6.5 exige que una apariencia nueva sea un
## ARCHIVO y no código, y `TrailStyle` estaba escrito para eso desde el principio; lo
## único que faltaba era rellenarlo. La silueta del segmento NO cambia entre
## materiales: es la superficie que se pisa, así que su altura es información de juego.
## Si la vegetación fuese más alta que la roca, el mismo salto se sentiría distinto
## según el personaje y habría que reaprender a medir.
const ABILITIES: Dictionary = {
	## Los dos protagonistas de base SÍ se diferencian, pero en TACTO y no en potencia:
	## ninguno alcanza un sitio al que el otro no llegue. Es lo que permite elegir por
	## gusto sin elegir mal, y deja el poder de verdad para las recompensas.
	CHARACTER_TIMY: {
		"description_key": &"ABILITY_TIMY",
		## Ventana de cadena más ancha: perdona el eslabón que se escapa por poco.
		"chain_window_bonus": 0.25,
	},
	CHARACTER_NIA: {
		"description_key": &"ABILITY_NIA",
		## El arco cuaja antes. Se siente más responsivo y no llega más lejos.
		"formation_time_scale": 0.75,
	},
	CHARACTER_GUARDIAN: {
		"description_key": &"ABILITY_GUARDIAN",
		## Sus senderos echan raíces: duran una cuarta parte más. Ayuda a encadenar y a
		## recolocarse sin cambiar ni un píxel de hasta dónde llega un arco.
		"trail_lifetime_scale": 1.25,
		"trail_tint": Color(0.62, 1.0, 0.72),
		"trail_style": "res://resources/trail_style_vegetation.tres",
		## REBROTE. Al desvanecerse, el sendero vuelve una vez más con la vida reducida.
		## Es «el doble arco» de la vegetación, y vive en el eje de PERMANENCIA: no
		## aparece en otro sitio, aparece otra vez en el mismo. Un doble arco que
		## apareciera desplazado sería alcance con otro nombre.
		"regrow_scale": 0.5,
	},
	CHARACTER_LAVA: {
		"description_key": &"ABILITY_LAVA",
		## Cuerpo de magma enfriado: el aire del volcán le calienta un tercio menos.
		##
		## NO LLEVA `trail_lifetime_scale` A PROPÓSITO, y no por prudencia sino por dos
		## razones concretas. Una: la permanencia del sendero ya es la identidad del
		## Guardián del Bosque, y dos personajes con la misma habilidad y distinto número
		## no son dos recompensas, son una recompensa y su versión mejor. Dos: en el
		## volcán ese factor se multiplica por el ambiental, así que un valor por debajo
		## de 1 podría hundir el arco bajo el suelo medido de `TrailSystem`.
		##
		## Tocar la tasa de calor no roza la geometría del salto ni el alcance del arco
		## —el suelo duro de vida del sendero sigue siendo el mismo—, así que `reach_probe`
		## y los diez mapas siguen diciendo la verdad. Y no le hace inmune: la lava le
		## mata igual al tocarla; solo compra segundos antes de tener que buscar sombra.
		"heat_rate_scale": 0.66,
		"trail_tint": Color(1.0, 0.72, 0.42),
		"trail_style": "res://resources/trail_style_fire.tres",
	},
	## EL YETI DEJA DE ESTAR VACÍO.
	##
	## Era el único personaje-recompensa sin habilidad, y el comentario de arriba decía
	## que cambiarlo invalidaría los tiempos hechos con él. Sigue siendo cierto, y se
	## acepta: llevaba desde la v30 siendo un cambio de color, y «alud» es lo único que
	## le pega. Además cae del lado que premia jugar bien —alimenta cadena y
	## puntuación— en vez del que facilita el camino.
	CHARACTER_YETI: {
		"description_key": &"ABILITY_YETI",
		"trail_style": "res://resources/trail_style_rock.tres",
		## Su derrumbe pesa más y cae más rápido.
		"collapse_speed_scale": 1.32,
	},
}


## Ruta del material del sendero para este personaje, o vacío para el cristal de base.
static func trail_style_of(character_id: StringName) -> String:
	return String(ability_of(character_id).get("trail_style", ""))

## LA TÚNICA GOBIERNA EL RITMO: cada cuánto puedes construir.
##
## Ninguna toca el alcance ni la vida del sendero. Eso es del personaje, y mezclarlo
## haría que dos ranuras compitieran por la misma palanca: el jugador dejaría de poder
## razonar qué le aporta cada cosa y quedaría un único equipo óptimo.
const TUNIC_EFFECTS: Dictionary = {
	&"ember": {"cooldown_scale": 0.79},          ## 0,24 → 0,19 s
	&"amethyst": {"chain_window_bonus": 0.40},
	&"moon": {"formation_time_scale": 0.58},     ## 0,12 → 0,07 s
}

## EL ACCESORIO GOBIERNA EL PERDÓN: qué te deja pasar el mundo.
##
## Los tres son red de seguridad, no potencia. Es el eje que puede subir de precio sin
## desequilibrar nada, porque perdonar un error no te lleva a ningún sitio nuevo.
const ACCESSORY_EFFECTS: Dictionary = {
	&"scarf": {"coyote_time_bonus": 0.06},
	## Hoy morir apaga el potenciador activo. Con la mochila sobrevive al respawn.
	&"explorer_pack": {"keep_powerup_on_death": true},
	## La PRIMERA muerte de cada nivel no gasta vida. Una por nivel y no una por
	## partida: si fuese por partida se gastaría en el primer descuido y el accesorio
	## más caro del catálogo no volvería a notarse nunca.
	&"prism_crown": {"free_first_death": true},
}

## RESONANCIA: la túnica que pega con tu personaje sube SU PROPIA habilidad un escalón.
##
## No es un cuarto poder apilado encima. Es el suyo, más fuerte, y por eso la tabla
## repite la misma clave que el personaje ya tiene en `ABILITIES` con un valor mejor en
## vez de sumar una clave nueva.
##
## Y resuelve de paso un problema medido que documenta CT-020: todo el catálogo de
## personalización cuesta 195 fragmentos, solo el Bosque reparte ~126 y a mitad de
## campaña la moneda ya no tiene dónde gastarse. Con resonancia los fragmentos dejan de
## ser decorativos sin dejar de ganarse jugando: aquí no hay pago real.
##
## La aguamarina es gratis y resuena con los dos personajes de base, así que la
## mecánica se descubre sin pagar nada.
const RESONANCE: Dictionary = {
	CHARACTER_TIMY: {"tunic": TUNIC_AQUA, "chain_window_bonus": 0.38},
	CHARACTER_NIA: {"tunic": TUNIC_AQUA, "formation_time_scale": 0.62},
	CHARACTER_GUARDIAN: {"tunic": &"amethyst", "trail_lifetime_scale": 1.45},
	CHARACTER_YETI: {"tunic": &"moon", "collapse_speed_scale": 1.55},
	CHARACTER_LAVA: {"tunic": &"ember", "heat_rate_scale": 0.50},
}

## Habilidad de un personaje, o un diccionario vacío si no tiene.
static func ability_of(character_id: StringName) -> Dictionary:
	return ABILITIES.get(character_id, {}) as Dictionary

static func selected_ability() -> Dictionary:
	return ability_of(selected_character())

## Con qué túnica resuena este personaje.
static func resonant_tunic(character_id: StringName) -> StringName:
	return (RESONANCE.get(character_id, {}) as Dictionary).get("tunic", &"") as StringName

static func is_resonating(character_id: StringName, tunic_id: StringName) -> bool:
	return tunic_id != &"" and resonant_tunic(character_id) == tunic_id


## TODO lo que lleva puesto el jugador, resuelto en un solo diccionario.
##
## Existe para que nadie tenga que acordarse de sumar tres sitios. Antes de esto, el
## sistema de senderos leía solo la habilidad del personaje; añadir la túnica habría
## significado repetir la mezcla en cada consumidor —senderos, jugador, potenciadores,
## controlador del volcán— y bastaba con que uno se olvidara para que una pieza no
## hiciera nada sin dar ningún error.
##
## CÓMO SE COMBINAN, y no es lo mismo para todas: las claves que acaban en `_bonus` se
## SUMAN porque son tolerancia —un cuarto de segundo de más vale lo mismo con cualquier
## ritmo—, y las que acaban en `_scale` se MULTIPLICAN porque son proporciones. Sumar
## proporciones daría números sin sentido en cuanto hubiera tres piezas.
static func loadout_of(character_id: StringName, tunic_id: StringName,
		accessory_id: StringName) -> Dictionary:
	var result: Dictionary = {}
	_merge_effects(result, ability_of(character_id))
	_merge_effects(result, TUNIC_EFFECTS.get(tunic_id, {}) as Dictionary)
	_merge_effects(result, ACCESSORY_EFFECTS.get(accessory_id, {}) as Dictionary)

	# La resonancia va LA ÚLTIMA y SUSTITUYE, no acumula: es el mismo poder subido de
	# escalón. Acumulando, el Guardián con amatista sumaría su 1,25, el escalón y la
	# ventana de cadena de la túnica, y el número dejaría de poder explicarse.
	if is_resonating(character_id, tunic_id):
		var boost: Dictionary = RESONANCE[character_id] as Dictionary
		for key: String in boost:
			if key == "tunic":
				continue
			result[key] = boost[key]
	return result


static func _merge_effects(into: Dictionary, source: Dictionary) -> void:
	for key: String in source:
		if key == "description_key" or key == "trail_style" or key == "trail_tint":
			into[key] = source[key]
			continue
		if not into.has(key):
			into[key] = source[key]
			continue
		if key.ends_with("_bonus"):
			into[key] = float(into[key]) + float(source[key])
		elif key.ends_with("_scale"):
			into[key] = float(into[key]) * float(source[key])
		else:
			into[key] = source[key]


static func selected_loadout() -> Dictionary:
	return loadout_of(selected_character(), selected_tunic(), selected_accessory())

## Los precios son fragmentos obtenidos jugando. No hay anuncios ni moneda
## premium: el catálogo premia explorar sin cambiar el equilibrio.
const TUNICS: Array[Dictionary] = [
	{"id": TUNIC_AQUA, "name_key": &"TUNIC_AQUA", "price": 0,
		"light": Color("74f0e8"), "mid": Color("40ccc6"), "dark": Color("1e9094")},
	{"id": &"ember", "name_key": &"TUNIC_EMBER", "price": 15,
		"light": Color("ffbd70"), "mid": Color("e56b44"), "dark": Color("913346")},
	{"id": &"amethyst", "name_key": &"TUNIC_AMETHYST", "price": 25,
		"light": Color("d9a6ff"), "mid": Color("8b5fd3"), "dark": Color("49377e")},
	{"id": &"moon", "name_key": &"TUNIC_MOON", "price": 40,
		"light": Color("ecfcff"), "mid": Color("96cce8"), "dark": Color("405d87")},
]

const ACCESSORIES: Array[Dictionary] = [
	{"id": ACCESSORY_NONE, "name_key": &"ACCESSORY_NONE", "price": 0},
	{"id": &"scarf", "name_key": &"ACCESSORY_SCARF", "price": 20},
	{"id": &"explorer_pack", "name_key": &"ACCESSORY_PACK", "price": 35},
	{"id": &"prism_crown", "name_key": &"ACCESSORY_CROWN", "price": 60},
]

static func get_character(id: StringName) -> Dictionary:
	for item: Dictionary in CHARACTERS:
		if StringName(item["id"]) == id:
			return item
	return CHARACTERS[0]

static func get_tunic(id: StringName) -> Dictionary:
	for item: Dictionary in TUNICS:
		if StringName(item["id"]) == id:
			return item
	return TUNICS[0]

static func get_accessory(id: StringName) -> Dictionary:
	for item: Dictionary in ACCESSORIES:
		if StringName(item["id"]) == id:
			return item
	return ACCESSORIES[0]

static func get_data() -> Dictionary:
	var root: Dictionary = SaveSystem.get_data()
	var appearance: Variant = root.get("appearance", {})
	if not appearance is Dictionary:
		root["appearance"] = {}
	var data: Dictionary = root["appearance"] as Dictionary

	# Defensa para saves editados a mano o anteriores al catálogo.
	if not data.has("selected_character"):
		data["selected_character"] = String(CHARACTER_TIMY)
	if not data.has("selected_tunic"):
		data["selected_tunic"] = String(TUNIC_AQUA)
	if not data.has("selected_accessory"):
		data["selected_accessory"] = String(ACCESSORY_NONE)
	if not data.get("unlocked_characters") is Array:
		data["unlocked_characters"] = [String(CHARACTER_TIMY), String(CHARACTER_NIA)]
	if not data.get("unlocked_cosmetics") is Array:
		data["unlocked_cosmetics"] = [
			_tunic_key(TUNIC_AQUA), _accessory_key(ACCESSORY_NONE),
		]
	return data

static func selected_character() -> StringName:
	var id: StringName = StringName(str(get_data()["selected_character"]))
	return id if is_character_unlocked(id) else CHARACTER_TIMY

static func selected_tunic() -> StringName:
	var id: StringName = StringName(str(get_data()["selected_tunic"]))
	return id if is_tunic_unlocked(id) else TUNIC_AQUA

static func selected_accessory() -> StringName:
	var id: StringName = StringName(str(get_data()["selected_accessory"]))
	return id if is_accessory_unlocked(id) else ACCESSORY_NONE

static func is_character_unlocked(id: StringName) -> bool:
	var unlocked: Array = get_data()["unlocked_characters"] as Array
	return unlocked.has(String(id))

static func is_tunic_unlocked(id: StringName) -> bool:
	return _is_cosmetic_unlocked(_tunic_key(id))

static func is_accessory_unlocked(id: StringName) -> bool:
	return _is_cosmetic_unlocked(_accessory_key(id))

static func select_character(id: StringName) -> bool:
	if not is_character_unlocked(id):
		return false
	get_data()["selected_character"] = String(id)
	SaveSystem.mark_dirty()
	return true

static func select_tunic(id: StringName) -> bool:
	if not is_tunic_unlocked(id):
		return false
	get_data()["selected_tunic"] = String(id)
	SaveSystem.mark_dirty()
	return true

static func select_accessory(id: StringName) -> bool:
	if not is_accessory_unlocked(id):
		return false
	get_data()["selected_accessory"] = String(id)
	SaveSystem.mark_dirty()
	return true

## Devuelve true solo la primera vez. El llamador decide cuándo guardar para
## poder agrupar el desbloqueo con el fin de nivel en una sola escritura.
static func unlock_character(id: StringName) -> bool:
	var data: Dictionary = get_data()
	var unlocked: Array = data["unlocked_characters"] as Array
	if unlocked.has(String(id)):
		return false
	unlocked.append(String(id))
	SaveSystem.mark_dirty()
	return true

static func buy_and_select_tunic(id: StringName) -> bool:
	var item: Dictionary = get_tunic(id)
	if not is_tunic_unlocked(id) and not _buy_cosmetic(_tunic_key(id), int(item["price"])):
		return false
	return select_tunic(id)

static func buy_and_select_accessory(id: StringName) -> bool:
	var item: Dictionary = get_accessory(id)
	if not is_accessory_unlocked(id) \
			and not _buy_cosmetic(_accessory_key(id), int(item["price"])):
		return false
	return select_accessory(id)

static func fragment_balance() -> int:
	return int((SaveSystem.get_data()["currency"] as Dictionary).get("fragments", 0))

static func make_material(character_id: StringName, tunic_id: StringName) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(PALETTE_SHADER_PATH) as Shader
	apply_palette(material, character_id, tunic_id)
	return material

static func apply_palette(material: ShaderMaterial, character_id: StringName,
		tunic_id: StringName) -> void:
	if material == null:
		return
	var character_palette: Dictionary = _character_palette(character_id)
	var tunic: Dictionary = get_tunic(tunic_id)
	for key: StringName in [
			&"hair_dark", &"hair_mid", &"hair_light",
			&"skin_light", &"skin_mid", &"skin_blush",
	]:
		material.set_shader_parameter(key, character_palette[key])
	material.set_shader_parameter(&"tunic_light", tunic["light"])
	material.set_shader_parameter(&"tunic_mid", tunic["mid"])
	material.set_shader_parameter(&"tunic_dark", tunic["dark"])

## Rectángulos en coordenadas del fotograma de 16×24, con origen en su centro.
## Son píxeles deliberadamente grandes: tienen que sobrevivir a 320×180.
static func adornment_rects(character_id: StringName, accessory_id: StringName) -> Array[Dictionary]:
	var rects: Array[Dictionary] = []
	if character_id == CHARACTER_NIA:
		rects.append({"rect": Rect2(4, -7, 3, 4), "color": Color("76294f")})
		rects.append({"rect": Rect2(6, -6, 2, 2), "color": Color("d65b91")})
		rects.append({"rect": Rect2(3, -8, 2, 2), "color": Color("ff8fbd")})
	elif character_id == CHARACTER_GUARDIAN:
		rects.append({"rect": Rect2(-1, -12, 2, 4), "color": Color("75d65a")})
		rects.append({"rect": Rect2(-4, -11, 3, 2), "color": Color("3d9347")})
		rects.append({"rect": Rect2(1, -11, 3, 2), "color": Color("a9ec70")})
	elif character_id == CHARACTER_YETI:
		rects.append({"rect": Rect2(-5, -11, 3, 4), "color": Color("dffaff")})
		rects.append({"rect": Rect2(2, -11, 3, 4), "color": Color("92dcf5")})
		rects.append({"rect": Rect2(-2, -13, 4, 3), "color": Color("55bce8")})
	elif character_id == CHARACTER_LAVA:
		# Cresta de brasa peinada hacia atrás. Es la única silueta ASIMÉTRICA del
		# reparto: el Guardián lleva un brote centrado y el Yeti dos cuernos iguales,
		# así que a 320×180, donde el color ya casi no se lee, la diagonal descendente
		# sigue distinguiéndolo aunque el jugador le ponga la túnica de brasa encima.
		rects.append({"rect": Rect2(2, -14, 3, 4), "color": Color("ffc24e")})
		rects.append({"rect": Rect2(-1, -12, 3, 3), "color": Color("e2571c")})
		rects.append({"rect": Rect2(-5, -10, 4, 2), "color": Color("7a1e10")})

	match accessory_id:
		&"scarf":
			rects.append({"rect": Rect2(-5, -1, 10, 2), "color": Color("ffd660")})
			rects.append({"rect": Rect2(3, 1, 2, 5), "color": Color("c69830")})
		&"explorer_pack":
			rects.append({"rect": Rect2(-8, 0, 3, 7), "color": Color("6a4226")})
			rects.append({"rect": Rect2(-7, 1, 2, 3), "color": Color("c69830")})
		&"prism_crown":
			rects.append({"rect": Rect2(-5, -11, 3, 3), "color": Color("8b5fd3")})
			rects.append({"rect": Rect2(-1, -13, 3, 5), "color": Color("74f0e8")})
			rects.append({"rect": Rect2(3, -11, 3, 3), "color": Color("d9a6ff")})
	return rects

static func _character_palette(id: StringName) -> Dictionary:
	match id:
		CHARACTER_NIA:
			return {
				"hair_dark": Color("3d1d3e"),
				"hair_mid": Color("76294f"),
				"hair_light": Color("c45278"),
				"skin_light": Color("f2cea6"),
				"skin_mid": Color("c69c78"),
				"skin_blush": Color("ec9696"),
			}
		CHARACTER_GUARDIAN:
			return {
				"hair_dark": Color("173d38"),
				"hair_mid": Color("28644a"),
				"hair_light": Color("4fa65c"),
				"skin_light": Color("c8e6a0"),
				"skin_mid": Color("81b878"),
				"skin_blush": Color("e0a477"),
			}
		CHARACTER_YETI:
			return {
				"hair_dark": Color("17385d"),
				"hair_mid": Color("74bde8"),
				"hair_light": Color("e8fbff"),
				"skin_light": Color("8ed8ef"),
				"skin_mid": Color("3978a8"),
				"skin_blush": Color("b9efff"),
			}
		CHARACTER_LAVA:
			# Piel de basalto enfriado y pelo incandescente. Lo que le separa de Timy no
			# es el tono del pelo —los dos caen del lado naranja— sino la PIEL: la de
			# Timy es melocotón y la suya es roca oscura. Invertir ahí el contraste es
			# lo que hace que no parezca Timy con otro peinado.
			return {
				"hair_dark": Color("7a1e10"),
				"hair_mid": Color("e2571c"),
				"hair_light": Color("ffc24e"),
				"skin_light": Color("9c7a76"),
				"skin_mid": Color("4e3230"),
				"skin_blush": Color("ff8a3d"),
			}
		_:
			return {
				"hair_dark": Color("442818"),
				"hair_mid": Color("6a4226"),
				"hair_light": Color("946038"),
				"skin_light": Color("f2cea6"),
				"skin_mid": Color("c69c78"),
				"skin_blush": Color("ec9696"),
			}

static func _buy_cosmetic(key: String, price: int) -> bool:
	var data: Dictionary = SaveSystem.get_data()
	var currency: Dictionary = data["currency"] as Dictionary
	var balance: int = int(currency.get("fragments", 0))
	if price < 0 or balance < price:
		return false
	currency["fragments"] = balance - price
	var unlocked: Array = get_data()["unlocked_cosmetics"] as Array
	if not unlocked.has(key):
		unlocked.append(key)
	SaveSystem.mark_dirty()
	return true

static func _is_cosmetic_unlocked(key: String) -> bool:
	var unlocked: Array = get_data()["unlocked_cosmetics"] as Array
	return unlocked.has(key)

static func _tunic_key(id: StringName) -> String:
	return "tunic:%s" % String(id)

static func _accessory_key(id: StringName) -> String:
	return "accessory:%s" % String(id)
