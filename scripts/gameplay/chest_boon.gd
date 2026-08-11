class_name ChestBoon
extends RefCounted
## Los poderes del cofre (CT-020).
##
## QUÉ PROBLEMA RESUELVE. El cofre daba 10 fragmentos y 2.500 puntos: una moneda
## grande. Al abrirlo no ocurría nada que se notase jugando, y encima la moneda está
## saturada —todo el catálogo cuesta 195 fragmentos, solo el Bosque reparte ~126 y los
## cofres son el 63 % de ese ingreso—. Pagaba en algo que ya sobra.
##
## POR QUÉ SE ACTIVA EN EL NIVEL SIGUIENTE. El cofre está deliberadamente lejos del
## inicio —mínimo 12 celdas, y se elige el marcador más lejano—, así que se abre casi al
## final. Un poder «para el resto del nivel» duraría treinta segundos: un premio que
## llega cuando ya no hace falta. Se activa en el siguiente y dura ese nivel entero, con
## lo que sigue siendo temporal —§6.11 no se toca— y el cofre pasa a significar «esto me
## prepara para lo que viene».
##
## Y LO QUE HACE QUE UN COFRE SEA UN COFRE: QUE ELIJAS. Una cápsula te da lo que le
## toca. Aquí se ofrecen dos y decides. No necesita interfaz nueva: cabe en el panel de
## resultados que ya se muestra entre niveles.
##
## NINGÚN NIVEL PUEDE REQUERIR UN PODER DE COFRE. Son ventaja opcional, nunca llave. El
## día que un mapa asuma uno, quien no lo eligió se queda encerrado.

const NONE: StringName = &""
## Arco PLANO: un puente en vez de una joroba.
const BRIDGE: StringName = &"bridge"
## Escudo hasta la meta.
const SHIELD: StringName = &"shield"
## Cadencia doble: la espera entre arcos a la mitad.
const CADENCE: StringName = &"cadence"

## La baraja. Son los TRES que no tocan el diseño de los niveles.
##
## La rampa —arco inclinado, que sube y no vuelve a bajar— y el derrumbe a distancia se
## quedan fuera a propósito, y no por prudencia genérica: con tres senderos simultáneos
## una rampa da 78 px de subida gratis y los mapas están medidos contra una altura
## efectiva de 72, así que se puede escalar por encima de todo lo que el diseño da por
## cerrado. Entran cuando `reach_probe` haya medido qué gemas se vuelven alcanzables y
## se haya jugado el combate del jefe con el poder puesto.
const DECK: Array[StringName] = [BRIDGE, SHIELD, CADENCE]

## Cuántas cartas se ofrecen.
const OFFER_SIZE: int = 2

## Cadencia con el poder puesto. `TrailStats` ya documentaba «el potenciador lo baja a
## 0,12 s» y ese potenciador nunca se implementó; este es.
const CADENCE_SCALE: float = 0.5


static func name_key(boon: StringName) -> StringName:
	match boon:
		BRIDGE: return &"BOON_BRIDGE"
		SHIELD: return &"BOON_SHIELD"
		CADENCE: return &"BOON_CADENCE"
		_: return &""


static func description_key(boon: StringName) -> StringName:
	match boon:
		BRIDGE: return &"BOON_BRIDGE_DESC"
		SHIELD: return &"BOON_SHIELD_DESC"
		CADENCE: return &"BOON_CADENCE_DESC"
		_: return &""


static func is_valid(boon: StringName) -> bool:
	return DECK.has(boon)


## Las dos cartas que se ofrecen al cerrar `level_id`.
##
## EL SORTEO ES DETERMINISTA, derivado del identificador del nivel. Con azar de verdad,
## repetir el mismo nivel daría cartas distintas y el jugador aprendería a reintentar
## hasta que salga la que quiere: eso convierte el cofre en una tragaperras. Derivado
## del nivel, cada cofre ofrece SIEMPRE lo mismo y la decisión es sobre el nivel que
## viene, que es donde tiene que estar.
static func offer_for(level_id: StringName) -> Array[StringName]:
	var seed_value: int = 0
	for i: int in String(level_id).length():
		seed_value = (seed_value * 131 + String(level_id).unicode_at(i)) & 0x7FFFFFFF
	var pool: Array[StringName] = DECK.duplicate()
	var offer: Array[StringName] = []
	for i: int in mini(OFFER_SIZE, pool.size()):
		var index: int = seed_value % pool.size()
		offer.append(pool[index])
		pool.remove_at(index)
		seed_value = (seed_value / 7 + 977) & 0x7FFFFFFF
	return offer
