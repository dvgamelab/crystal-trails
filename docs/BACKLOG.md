# Backlog de Crystal Trails

Última actualización: 2026-08-11

Este documento registra trabajo propuesto que todavía no forma parte del alcance
implementado. Un elemento no se considera terminado hasta que sus criterios de
aceptación estén verificados en juego, con las sondas automáticas aplicables en
verde y, cuando sea visual, con capturas a tamaño de tienda y de launcher.

## Resumen

| ID | Prioridad | Área | Elemento | Estado |
|---|---|---|---|---|
| CT-BL-001 | 🟠 Alta | Branding / UI | Rediseño del icono de la aplicación | ✅ Hecho en v12 |
| CT-BL-002 | 🟠 Alta | Monetización / Gameplay | Vidas y continuación mediante anuncio recompensado | 🟡 Continuación hecha en v40; economía temporal aparcada |
| CT-BL-003 | 🟠 Alta | Monetización / UX | Anuncios intersticiales con frecuencia equilibrada | ✅ Hecho en v40 |
| CT-BL-004 | 🟠 Alta | Personalización | Armario y cosméticos desbloqueables | ✅ Hecho en v12, sin anuncios |
| CT-BL-005 | 🔴 Alta | Niveles / Coleccionables | Garantizar que todas las gemas sean accesibles | ✅ Verificado en v12 |
| CT-BL-006 | 🟠 Alta | Personalización / Accesibilidad | Selección de protagonista masculino o femenino | ✅ Hecho en v12 |
| CT-BL-007 | 🟠 Alta | Progresión / Coleccionables | Personaje exclusivo al completar cada mundo | 🟡 Mundos 1, 2 y 3 implementados |
| CT-BL-008 | 🟠 Alta | UI / Maquetación | Barrer el resto de pantallas buscando constantes centradas sobre 320 px | ⬜ Pendiente |
| CT-014 | 🔴 Alta | Niveles / Física | Simulación física que compruebe que todas las gemas son alcanzables | ⬜ Pendiente |
| CT-015 | 🟠 Alta | UI / Menú | Menú principal sin scroll | ⬜ Pendiente |
| CT-016 | 🟠 Alta | Arte / Fondos | Fondos con elementos invertidos o sin coherencia | ❌ Descartado por el autor en v39 |
| CT-017 | 🔴 Crítica | Jefes | El jefe tortuga no recibe daño | ✅ Cerrado por el autor: ya funciona |
| CT-018 | 🔴 Alta | QA / Niveles | Validación automática de gemas antes de aprobar un nivel | ⬜ Pendiente, **duplicado de CT-014** |
| CT-BL-009 | 🔴 Alta | Gameplay / Colisiones | Permanecer y caminar sobre la curva del sendero | ✅ Hecho en v14 |
| CT-BL-010 | 🔴 Alta | Gameplay / Límites | Barreras laterales no letales | ✅ Hecho en v14 |
| CT-BL-011 | 🔴 Crítica | Estabilidad / Plataformas | Salto sendero-plataforma sin perder el nivel | ✅ Hecho en v14 |
| CT-BL-012 | 🟠 Alta | Progreso / Checkpoints | Restaurar gemas a la fotografía del checkpoint | ✅ Hecho en v14 |
| CT-BL-013 | 🟠 Alta | Objetivos | Una llave y un cofre por nivel | ✅ Hecho en v14 |
| CT-BL-014 | 🔴 Alta | Combate | Enemigos muertos dejan de dañar inmediatamente | ✅ Hecho en v14 |
| CT-BL-015 | 🔴 Crítica | Jefes | Jefes dañables y finalización garantizada | ✅ Hecho en v14 |
| CT-BL-016 | 🔴 Crítica | Respawn | Reaparición segura fuera del jefe | ✅ Hecho en v14 |
| CT-BL-017 | 🟠 Alta | UI / Presentación | Rediseño de pantalla de título | ✅ Hecho en v14 |
| CT-BL-018 | 🟠 Alta | UI / Niveles | Selector con miniaturas y selección visible | ✅ Hecho en v14 |
| CT-BL-019 | 🟠 Alta | UI / HUD | HUD de vida, escudo, llave, gemas y puntuación | ✅ Hecho en v14 |
| CT-BL-020 | 🟠 Alta | Arte / Enemigos | Más variedad y legibilidad de enemigos | 🟡 Mundo 2 amplía catálogo en v20 |
| CT-BL-021 | 🟠 Alta | Mundos / Progresión | Nueva ambientación cada 10 niveles | 🟡 Mundos 2 y 3 completos; faltan 4–10 |
| CT-019 | 🔴 Alta | Repositorio / Entrega | Commitear el trabajo pendiente y decidir qué se versiona | ✅ Resuelto; queda fusionar la rama a `main` |
| CT-020 | 🟠 Alta | Gameplay / Recompensas | El cofre da un poder, y los del arco permiten derrumbar a distancia | 🟡 Cofre hecho en v39; rampa y derrumbe a distancia sin medir |
| CT-021 | 🟠 Alta | Gameplay / Personalización | Poderes por personaje, materiales del sendero y equipo con resonancia | ✅ Hecho en v38 |
| CT-BL-022 | 🟠 Alta | Mundos / Progresión | Mundo 3 — Tierras Volcánicas | ✅ Hecho en v35 |

## CT-019 — El trabajo está sin commitear

**Estado: 147 entradas sin guardar** (73 modificadas, 74 nuevas), con la suite en verde.
No es trabajo a medias: es trabajo terminado que solo existe en el disco de una máquina.

**Qué hay dentro.** La mayor parte no son cambios de una sesión, son cuatro versiones
enteras que nunca se guardaron: el mundo 2 completo (11 recursos de nivel, tres enemigos,
el Yeti, dos temas), la reconstrucción artística del mundo 1, el sprite HD del
protagonista y el fondo del menú. Encima de eso, los arreglos de bugs y las mejoras
posteriores.

**La decisión que lo bloquea, y por eso está aquí y no simplemente hecho:**

- `assets/concepts` pesa **24,8 MB** en 16 PNG. Son los atlas de ORIGEN con los que
  `tools/gen_world1_art.ps1` compone el arte final; el juego no los carga. Meterlos en
  git deja el repositorio pesado para siempre, porque un binario no se borra del
  historial aunque se borre del árbol. La alternativa es archivarlos fuera y dejar en
  `docs/` la nota de dónde viven.
- Conviene partirlo en varios commits por tema. Tal cual, un `git log` diría «147
  ficheros» y no serviría para encontrar nada.

**Criterio de aceptación.** El árbol limpio, el historial legible por temas, y una
decisión escrita sobre dónde viven los atlas de origen.

## Resolución de estabilidad y UI — v14

- Los senderos forman una superficie tangente continua y el jugador conserva la
  velocidad sobre su curva, incluidos extremos y enlaces consecutivos.
- Dos cuerpos laterales sólidos contienen a jugador y enemigos; salir por un
  lateral ya no se trata como una muerte.
- Las plataformas móviles publican una velocidad finita mediante `StaticBody2D`,
  eliminando el estado no finito que enviaba jugador y cámara fuera del mundo.
- Cada checkpoint fotografía contadores, llave, secreto y estado individual de
  coleccionables; al morir solo reaparece lo recogido después de ese punto.
- `Level` convierte los marcadores de recompensa en exactamente una llave y un
  cofre, y el cofre no abre ni brilla antes de obtener la llave.
- Hitboxes, ataques y proyectiles se apagan al entrar en muerte. Los impactos de
  sendero resuelven el enemigo o jefe aunque la colisión sea un nodo hijo.
- El respawn prueba posiciones alternativas con suelo, límites, geometría y
  distancia a enemigos, y concede 1,2 segundos de invulnerabilidad.
- Portada, selector y HUD se verifican a 16:9, 19,5:9, 20:9, 21:9 y 4:3.

En v14, CT-BL-020 no se pudo marcar completo porque ampliar el catálogo exigía
sprites, animaciones y patrones por bioma. La v20 da el siguiente paso con dos
enemigos y un jefe exclusivos del hielo. CT-BL-021 permanece parcialmente abierto:
ya existe un bloque real de diez niveles nuevos, pero todavía faltan las regiones
3–10. Los mundos siguientes deben mantener el mismo criterio y no ser recolores.

## Mundo 2 — Montañas Heladas (v20)

La campaña dispone ya de un segundo bloque completo de diez niveles. No es un
recolor: introduce de forma escalonada inercia sobre hielo, plataformas frágiles,
ventiscas telegrafiadas, exposición al frío con refugios térmicos, carámbanos,
saltadores de escarcha y espíritus de hielo con embestida. Los niveles 18 y 19
combinan las reglas antes de la arena del Yeti. El mundo incluye fondo, tileset,
música, selector, transición, guardado por región y desbloqueo del Guardián de la
Nieve. CT-BL-021 sigue abierto únicamente porque todavía faltan los mundos 3–10.

## CT-BL-001 — Rediseño del icono de la aplicación

**Objetivo.** Aumentar el impacto visual y la capacidad de reconocimiento del
juego en la tienda y en la pantalla de inicio, manteniendo la dirección artística
retro de 16 bits.

**Alcance propuesto.**

- Crear al menos tres conceptos comparables, cada uno centrado en un único motivo:
  Timy, un gran cristal o el sendero/arco de cristal prismático.
- Usar una silueta clara, colores vivos y contraste suficiente sobre fondos claros
  y oscuros.
- Evitar texto, fondos complejos y detalle fino que desaparezca al reducir.
- Mantener el aspecto del arte que el jugador encontrará dentro del juego.
- Preparar el icono de tienda, el launcher adaptativo de Android y su variante
  monocroma.

**Criterios de aceptación.**

- Existe una comparativa de las propuestas a 512, 192, 96, 48 y 32 px.
- El motivo principal sigue siendo reconocible a 32 y 48 px.
- Se valida sobre fondos claro, oscuro y de color, y dentro de las máscaras
  habituales de launcher.
- Las zonas seguras del icono adaptativo no recortan el motivo principal.
- Los archivos finales reemplazan de forma coherente `assets/icon.png` y
  `assets/android/icon_*.png`.
- La exportación Android usa los nuevos recursos y la licencia/procedencia queda
  actualizada en `docs/ASSET_LICENSES.md`.

**Dependencias.** Conviene cerrar primero la apariencia definitiva de Timy y del
sendero de cristal si alguno de ellos protagoniza el diseño.

**Resolución v12.** Se compararon tres propuestas y el autor eligió la segunda:
Timy invocando un arco de cristales. Se generaron las variantes de tienda,
launcher, icono adaptativo y monocromo; los iconos anteriores quedan respaldados
en `assets/branding/legacy`.

## CT-BL-002 — Vidas y continuación mediante anuncio recompensado

**Objetivo.** Añadir un límite de intentos con regeneración temporal y permitir
que el jugador obtenga voluntariamente una vida para continuar desde el último
checkpoint.

**Flujo propuesto.**

- El jugador dispone de un máximo configurable de vidas.
- Un `Game Over` consume una vida; un reinicio manual o un fallo técnico no debe
  consumirla.
- Las vidas se regeneran progresivamente con tiempo real hasta alcanzar el máximo.
- Sin vidas, se muestra el tiempo restante para la siguiente recarga.
- El jugador puede solicitar voluntariamente un anuncio recompensado para obtener
  una vida y reanudar desde el último checkpoint.
- La recompensa solo se concede tras la confirmación válida del proveedor.
- Si el anuncio no está disponible, falla o se cierra antes de completarse, el
  juego continúa funcionando y explica el resultado sin bloquear el progreso.

**Criterios de aceptación.**

- El HUD y las pantallas de derrota muestran vidas restantes y tiempo de recarga.
- El estado persiste entre sesiones y no puede adelantarse de forma trivial
  cambiando el reloj local.
- La regeneración funciona con el juego cerrado, sin superar el máximo.
- Existe un límite configurable de continuaciones por sesión o nivel.
- La continuación restaura un estado seguro del último checkpoint, sin duplicar
  coleccionables ni recompensas.
- La obtención de una vida tiene una respuesta visual y sonora accesible.
- Hay pruebas para consumo, regeneración, persistencia, reloj alterado, anuncio
  completado, cancelado, fallido y no disponible.

**Decisión pendiente.** Fijar un único máximo. Esta propuesta menciona 5 o 10
vidas, mientras CT-BL-003 presupone exactamente 6.

**Bloqueo.** El GDD vigente define el MVP como pago único, sin red, anuncios ni
telemetría remota. Antes de implementar hay que aprobar el cambio de modelo,
seleccionar proveedor, determinar público/edad y países, y actualizar privacidad,
consentimiento, dependencias, permisos y pruebas offline.

**Decisión 2026-07-27.** Aparcado por el autor. Las tres vidas internas del nivel
siguen funcionando como hasta ahora, sin recarga temporal ni economía externa.

**Resolución parcial v40.** Se implementa únicamente la continuación voluntaria:
con cero vidas, un vídeo bonificado confirmado concede exactamente una vida y
restaura el último checkpoint, como máximo una vez por nivel. Cancelación, fallo
o falta de inventario no conceden nada ni bloquean la salida. La regeneración por
reloj, persistencia entre sesiones y una economía externa de vidas siguen fuera
de alcance; por eso CT-BL-002 no se marca completo.

## CT-BL-003 — Anuncios intersticiales con frecuencia equilibrada

**Objetivo.** Mostrar publicidad únicamente en pausas naturales y con límites que
eviten interrumpir o saturar al jugador.

**Reglas propuestas.**

- Candidato por derrotas: después de perder 3 de un máximo de 6 vidas.
- Candidato por progreso: después de completar los niveles 3, 6, 9, 12, etc.
- Nunca durante gameplay, jefes, cinemáticas ni transiciones.
- No mostrar durante los primeros minutos de la primera sesión.
- Si coinciden varios candidatos, mostrar como máximo un anuncio y consumir o
  reiniciar los contadores definidos por diseño.
- Aplicar un intervalo mínimo y un máximo configurable por sesión.
- Al cerrar o fallar el anuncio, continuar inmediatamente al destino previsto.

**Criterios de aceptación.**

- Una máquina de estados central decide si el momento es seguro; las escenas de
  juego no invocan anuncios directamente.
- Dos disparadores consecutivos nunca producen anuncios consecutivos.
- El proveedor lento, sin inventario o con error no bloquea menús, guardado ni
  progreso.
- Los contadores sobreviven a cambios de escena y no se incrementan dos veces.
- Existen métricas documentadas para solicitud, impresión, cierre, error, abandono
  y retención, sujetas al consentimiento y a minimización de datos.
- Hay pruebas de primera sesión, combate de jefe, transición, doble disparador,
  límite por sesión, modo offline y fallo del proveedor.

**Decisiones pendientes.**

- Alinear el máximo de vidas con CT-BL-002.
- Definir minutos sin anuncios, intervalo mínimo y máximo por sesión.
- Definir con exactitud qué contadores se consumen cuando coinciden disparadores.

**Bloqueo.** Comparte el cambio de modelo, requisitos legales y selección de
proveedor de CT-BL-002. No debe implementarse de forma aislada.

**Decisión 2026-07-27.** Aparcado por el autor. La v12 no contiene SDK,
permisos, red ni lógica publicitaria.

**Resolución v40.** El autor reactiva este alcance con una regla distinta a la
propuesta antigua: un candidato cada dos niveles completados en la sesión. Solo
se muestra al abandonar Resultados —y, en jefes, después del epílogo—; nunca en
gameplay o cinemática. Si no está precargado o falla, el destino continúa y el
candidato se consume para impedir que aparezca tarde. La lógica central vive en
`AdService`, debug usa bloques oficiales de prueba y UMP precede al SDK.

## CT-BL-004 — Armario y cosméticos desbloqueables

**Objetivo.** Permitir personalizar al protagonista mediante cosméticos puramente
visuales y persistentes, sin diferencias de físicas ni ventajas de juego.

**Alcance propuesto.**

- Añadir al menú principal una sección de armario/personalización.
- Organizar el contenido por sombreros, prendas superiores, pantalones, calzado,
  pelo y accesorios, dejando el catálogo preparado para nuevas categorías.
- Actualizar la vista previa en tiempo real y reflejar la selección durante todas
  las animaciones de juego.
- Indicar con claridad los objetos equipados, disponibles y bloqueados.
- Desbloqueo propuesto: común, 1 anuncio; poco común, 2; especial, 3.
- Una vez desbloqueado, el objeto queda disponible permanentemente.

**Criterios de aceptación.**

- Equipar o retirar una pieza actualiza inmediatamente la vista previa y el sprite
  jugable.
- El atuendo persiste entre reinicios, niveles y actualizaciones de guardado.
- Las capas respetan el orden visual en todas las animaciones y no alteran
  hitboxes, hurtboxes ni lectura del personaje.
- Cada objeto declara categoría, rareza, personajes compatibles, recurso visual y
  progreso de desbloqueo en datos, no en lógica de interfaz.
- Se prueban combinaciones incompatibles, recursos ausentes y migración de saves.
- El desbloqueo tiene confirmación visual/sonora y nunca se concede dos veces por
  el mismo evento.

**Dependencias.**

- Crear primero un sistema común de apariencia/avatar que también usen CT-BL-006
  y CT-BL-007.
- Los sprites definitivos y todas sus animaciones deben estar cerrados antes de
  producir un catálogo grande.
- El desbloqueo mediante anuncios depende de la decisión de monetización de
  CT-BL-002. El armario puede desarrollarse antes con contenido desbloqueado por
  progreso o pruebas.

**Resolución v12.** Implementado el sistema común de apariencia con cuatro
túnicas y cuatro opciones de accesorio. Los cosméticos se desbloquean de forma
permanente con fragmentos obtenidos jugando; no se usan anuncios.

## CT-BL-005 — Garantizar que todas las gemas sean accesibles

**Objetivo.** Asegurar que el 100 % de los coleccionables de cada nivel pueda
obtenerse usando solo las mecánicas normales, sin exploits, daño inevitable ni
saltos fuera de las capacidades previstas.

**Trabajo propuesto.**

- Inventariar cada gema por nivel y reproducir los casos reportados.
- Revisar especialmente paredes, techos, precipicios, plataformas móviles,
  límites del mapa y espacios afectados por el tamaño del sendero de cristal.
- Corregir gemas dentro de colisiones, fuera del área jugable o sin una ruta
  válida.
- Repetir la verificación cuando cambien físicas, hitbox, plataformas o senderos.

**Criterios de aceptación.**

- Cada gema tiene al menos una ruta reproducible desde un punto de entrada o
  checkpoint usando movimiento, salto, senderos y elementos previstos del nivel.
- Ninguna intersecta bloques sólidos ni queda fuera de límites.
- La ruta no exige daño inevitable, precisión imposible ni comportamiento no
  documentado.
- Todos los niveles pueden alcanzar el 100 % de colección y completar cualquier
  objetivo que dependa de ello.
- Una sonda estructural detecta gemas dentro/fuera de geometría y una prueba
  jugable o ruta automatizada valida los casos de alcance no triviales.
- QA conserva una matriz por nivel con resultado y evidencia.

**Información pendiente.** El reporte no identifica niveles ni coordenadas
concretas. Deben anotarse al reproducirlos para evitar correcciones a ciegas.

**Resolución v12.** Los ocho niveles con gemas pasan una validación completa de
cantidad, espacio físico y conexión con la zona jugable. La comprobación queda
automatizada para detectar regresiones cuando cambien mapas o físicas.

## CT-BL-006 — Selección de protagonista masculino o femenino

**Objetivo.** Permitir elegir entre Timy y una protagonista femenina con el mismo
nivel de calidad y exactamente las mismas capacidades de juego.

**Alcance propuesto.**

- Ofrecer la selección al iniciar una nueva partida y desde opciones o
  personalización.
- Mostrar una vista previa animada de ambos personajes.
- Cambiar sprite, animaciones, retratos e ilustraciones sin cambiar progreso.
- Guardar la selección y mantenerla entre sesiones.
- Hacer compatibles los cosméticos del armario con ambos personajes.

**Criterios de aceptación.**

- Ambos personajes incluyen todas las animaciones requeridas: reposo, caminar,
  saltar, caer, crear y derrumbar senderos, daño, derrota y victoria.
- Comparten las mismas dimensiones lógicas, físicas, velocidad, salto, hitbox y
  hurtbox; una sonda compara estos contratos automáticamente.
- Cambiar de personaje no reinicia ni altera campaña, récords o coleccionables.
- Guardado y migración conservan una elección válida incluso si falta un recurso.
- Menús, retratos y gameplay reflejan siempre la misma selección.
- Los dos diseños mantienen legibilidad y calidad equivalentes a tamaño móvil.

**Decisiones pendientes.** Nombre, diseño, paleta, retrato y breve trasfondo de la
nueva protagonista.

**Dependencia.** Sistema común de apariencia/avatar compartido con CT-BL-004 y
CT-BL-007.

**Resolución v12.** Timy y Nia están disponibles desde el inicio y comparten
escena, estadísticas, cuerpo 8×20 y hurtbox 6×16. La introducción intercambia
quién rescata a quién según el protagonista elegido.

## CT-BL-007 — Personaje exclusivo al completar cada mundo

**Objetivo.** Recompensar la finalización de cada mundo con un personaje jugable
permanente, temático y puramente cosmético.

**Catálogo conceptual.**

| Mundo | Personaje propuesto |
|---|---|
| Isla Esmeralda | Guardabosques o Espíritu del Bosque |
| Montañas Heladas | Yeti |
| Tierras Volcánicas | Guerrero de Lava o Gólem de Magma |
| Cuevas de Cristal | Guardián de Cristal |
| Desierto Perdido | Momia Exploradora o Genio del Desierto |
| Islas Celestiales | Ángel Guardián o Aventurero Alado |
| Bosque Encantado Nocturno | Hada Nocturna o Brujo del Bosque |
| Ruinas Mecánicas | Autómata o Robot Antiguo |
| Costa Coralina | Pirata, Sirena o Capitán Corsario |
| Pantano Maldito | Fantasma, Drácula o Caballero Maldito |

**Alcance propuesto.**

- Desbloquear un personaje al derrotar al jefe que cierra cada mundo de 10
  niveles.
- Añadir galería con personajes disponibles y siluetas de los bloqueados.
- Mostrar una celebración especial al desbloquear.
- Incluir sprite, set completo de animaciones, retrato y breve historia para cada
  personaje.

**Criterios de aceptación.**

- El desbloqueo se concede una sola vez, se guarda de forma permanente y resiste
  migraciones.
- La galería comunica origen, estado y condición de desbloqueo de cada personaje.
- Todos comparten exactamente los contratos físicos y mecánicos de Timy.
- Cada silueta es reconocible en móvil sin perjudicar la lectura de animaciones.
- Derrotar de nuevo al jefe no duplica recompensas ni rompe la celebración.
- Añadir futuros mundos o personajes requiere datos y recursos, no cambios en la
  lógica base.

**Bloqueo de alcance.** El proyecto actual documenta 8 niveles más un jefe, no
diez mundos de 10 niveles. Hay que aprobar y planificar primero la nueva
estructura de campaña, el número de mundos y qué evento exacto los completa.

**Dependencias.** Sistema común de apariencia/avatar y galería compartido con
CT-BL-004 y CT-BL-006; arte y animaciones definitivas del protagonista como
plantilla de producción.

**Resolución v12.** Sin inventar nueve mundos que todavía no existen, el mundo
actual concede al Guardián del Bosque al derrotar a la Cáscara Antigua. El
catálogo queda preparado para añadir una recompensa por cada mundo futuro.

**Estado v34: tres de diez, y el coste real medido.** Guardián del Bosque, Guardián
de la Nieve y Guerrero de Lava. Un personaje **no** cuesta una hoja de animaciones:
`avatar_adornment.gd` existe precisamente para no duplicar las 24 animaciones, así
que todos comparten cuerpo, colisión y hoja, y lo que cambia son seis colores de
paleta —vía `avatar_palette.gdshader`— y tres rectángulos de silueta. El punto 4 del
alcance propuesto («sprite y set completo de animaciones por personaje») es, medido,
la forma cara de resolver un problema que el shader ya resuelve; queda descartado.

Qué falta del alcance original: la galería sigue siendo una lista de texto, sin
siluetas de los bloqueados, y el desbloqueo se anuncia con una fila en el panel de
resultados, no con una celebración. Lo que sí se cumple: los tres comparten los
contratos físicos de Timy —`ct_probe` lo comprueba—, el desbloqueo es idempotente y
añadir el cuarto es una fila en `CHARACTERS`, otra en `BOSS_REWARDS` y dos claves.

**Y la habilidad no es libre.** Ninguna puede tocar la geometría del salto ni el
alcance del arco, o los diez mapas de cada mundo dejan de estar medidos. El Guardián
de la Nieve se queda **sin** habilidad a propósito: cambiárselo ahora invalidaría los
tiempos que alguien ya haya hecho con él.

## CT-BL-008 — Barrer el resto de pantallas buscando constantes de 320 px

**Origen.** En la v13 apareció que el título, el subtítulo y el logotipo de la
pantalla de título se colocaban con constantes calculadas sobre 320 px de ancho.
Con `keep_height`, un móvil 20:9 da 400 px lógicos, así que toda la marca salía
40 px a la izquierda del centro. Está corregido y `layout_probe` lo vigila.

**Qué falta.** La sonda cubre la marca del título, los paneles de menú y el HUD.
**No** cubre todavía:

- La pantalla de historia (`story_screen.gd`).
- El diálogo de confirmación (`ConfirmDialog`).
- La pantalla de personalización y la vista previa del avatar.
- El panel de resultados y el de fin de partida.
- Los controles táctiles: se colocan respecto al área segura, así que en principio
  se adaptan, pero eso está supuesto, no medido.
- Los avisos que salen durante la partida (los de la v9).

**Por qué merece la pena y no es paranoia.** Este fallo es de los que se escapan a
todo lo demás:

- **No se sale de la pantalla**, así que cualquier comprobación de «está dentro del
  viewport» lo aprueba. Simplemente está donde no toca.
- **Todas las capturas de QA se toman a 16:9**, que es justo la única relación en la
  que no se manifiesta.
- Y **16:9 es hoy la pantalla rara**: casi ningún móvil actual lo es.

Así que puede haber más casos escondidos exactamente igual que este, y ninguna de
las 719 comprobaciones actuales los vería.

**Cómo hacerlo.** Extender `tests/layout_probe.gd` con un bloque por pantalla, y
verificar cada bloque **rompiendo el juego a propósito** antes de darlo por bueno,
como se hizo con la marca del título: un test que pasa no demuestra que detecte
nada. Un `grep` de literales 320 y 160 en `scripts/ui/` es el punto de partida, pero
no basta: la constante puede estar calculada (por ejemplo 112, que es
`(320 - 96) / 2`) y entonces no aparece en la búsqueda.

**Criterio de aceptación.** Todas las pantallas del juego comprobadas a 16:9,
19,5:9, 20:9, 21:9 y 4:3, con la sonda verificada por mutación en cada bloque.

## CT-014 y CT-018 — Validar que todas las gemas son alcanzables

**Son el mismo trabajo.** CT-014 pide la simulación y CT-018 pide que sea obligatoria
antes de aprobar un nivel; lo segundo es la política y lo primero la herramienta. Se
tratan como uno.

**Lo incómodo que hay que decir:** ya existe una validación, de la v12 (CT-BL-005), y
el reporte dice que siguen apareciendo gemas imposibles. **Eso significa que la
validación actual no comprueba lo que dice comprobar.** Antes de escribir otra hay que
entender por qué la que hay da verde.

La sospecha, a falta de mirarlo: la comprobación existente valida **espacio y
conexión** —que la celda no esté tapiada y que comunique con la zona jugable— pero
**no simula el movimiento**. Una gema puede estar en una celda abierta y conectada y
aun así quedar 20 px por encima del alcance real de un salto más un arco.

**Qué haría falta de verdad.** Una búsqueda de alcanzabilidad con las físicas reales,
no una comprobación geométrica:

- Altura efectiva del salto (medida, no nominal: el apex hang añade píxeles).
- Alcance horizontal a velocidad punta.
- Dónde se puede invocar un arco y hasta dónde llega, incluyendo el rebote en pared.
- Encadenar varios arcos consecutivos.
- Plataformas móviles, con su recorrido y su fase.
- Y el orden: si una gema exige la llave, la ruta tiene que existir **después** de
  cogerla.

**Y la parte que se olvida siempre:** hay que volver a pasarla tras cualquier cambio de
física, de tamaño de arco o de colisiones. Todos esos números cambiaron en la
migración a 640×360, así que el resultado de la v12 **ya no es válido aunque entonces
lo fuera**.

**Criterio de aceptación.** Cada gema de los 9 niveles clasificada en alcanzable,
alcanzable solo por una ruta concreta, o imposible; y la sonda verificada por mutación
—mover una gema a un sitio imposible a propósito y comprobar que salta.

## CT-015 — Menú principal sin scroll

El título tiene hoy siete filas y un `ScrollContainer`. En la captura de la v13 se ve
la séptima cortada por la mitad, que funciona como indicador de que hay más, pero en
un arcade de móvil el menú debería caber entero.

**El conflicto que hay que resolver primero:** caben ~5 filas de 13 px en el panel
actual, y hay 7 destinos (Continuar, Niveles, Opciones, Personalización, Récords,
Historia, Créditos) más el logo. Sin scroll, o el panel crece —y se come el logo y el
personaje que el propio reporte quiere destacar— o **algunas opciones bajan a un
submenú**. Es una decisión de diseño, no de maquetación.

Propuesta: dejar arriba Jugar/Continuar, Niveles y Personalización, y agrupar
Opciones, Récords, Historia y Créditos bajo una entrada secundaria.

## CT-016 — Fondos incoherentes

Coincide con lo que ya está anotado: el fondo nunca se migró a 2× y sigue siendo
bandas planas. Hubo un intento de rehacerlo que salió **peor** y está revertido, con el
análisis en `tools/gen_background.ps1.intento-fallido`.

Lo aprendido allí condiciona este ticket: **una montaña no es ruido sumado**, es una
silueta compuesta con intención. El siguiente intento tiene que componer por formas y
usar el ruido solo para romper bordes y añadir grano.

## CT-017 — El jefe tortuga no recibe daño

**Estado: parcialmente resuelto en la v16.** Se corrigió que el rechazo del sendero
avisaba en ráfaga —decenas de sonidos de bloqueo, vibraciones y sacudidas por segundo—
lo que hacía que el combate pareciese roto sin estarlo.

**Pero el reporte trae un dato nuevo que apunta a algo más**, y hay que investigarlo:

> «Aunque aparece el punto azul en su caparazón indicando la zona vulnerable, los
> golpes del jugador no reducen su vida.»

Eso sugiere que el jugador está atacando de una forma que el juego no reconoce. En
Crystal Trails **el único ataque es el sendero**, y contra el jefe solo cuenta el
COLAPSO con el caparazón abierto (§6.8). No hay pisotón: saltar sobre él no hace daño,
mata al jugador.

Si el sprite del caparazón abierto muestra un punto que se lee como «golpea aquí»,
está invitando a un ataque que no existe. Eso no es un bug de daño: es el juego
señalando un objetivo sin enseñar con qué se golpea.

**Qué comprobar:** qué dibuja exactamente el fotograma vulnerable, si el jugador puede
llegar a ese punto sin morir, y si hace falta un aviso —del tipo `HintZone`, que ya
existe— que enseñe el derrumbe en la arena del jefe.

**Medido antes de tocar nada, y sigue siendo cierto:** la mecánica de daño funciona
(12 golpes, muerta en 18 s) y el caparazón se abre el 28 % del tiempo.

## CT-021 — Poderes por personaje, materiales del sendero y equipo con resonancia

**Estado: ✅ completo en v38.** Personajes, materiales, túnicas, accesorios y
resonancia.

### La regla que lo hace posible

Hay tres valores que **ningún objeto elegible puede tocar**: `jump_height`, `arc_rise`
y `segment_count`. Son la geometría contra la que están medidos los 29 niveles y contra
la que `reach_probe` dice la verdad sobre las gemas. Todo lo demás se puede repartir.

Con 4 personajes × 4 túnicas × 4 accesorios hay **64 combinaciones**. Se vuelven
equilibrables porque **cada ranura gobierna un eje distinto**:

| Ranura | Eje | Verbo |
|---|---|---|
| Personaje | qué hace tu sendero | *aguanta* |
| Túnica | cada cuánto puedes construir | *rápido* |
| Accesorio | qué te perdona el mundo | *sobrevive* |

### Fase 1 — hecha en v38

| Personaje | Habilidad | Palanca | Material |
|---|---|---|---|
| Timy | Buen oído | `chain_window` +0,25 s | cristal |
| Nia | Mano rápida | `formation_time` ×0,75 | cristal |
| Guardián del Bosque | Raíces + **rebrote** | `lifetime` ×1,25, rebrote ×0,5 | 🌿 vegetación |
| Guardián de la Nieve | Alud | `collapse_fall_speed` ×1,32 | 🪨 roca |
| Guerrero de Lava | Piel de basalto | `heat_rate` ×0,66 | 🔥 fuego |

**Timy y Nia dejan de ser idénticos, pero en TACTO y no en potencia:** ninguno alcanza
un sitio al que el otro no llegue. Elegir por gusto no puede ser elegir mal.

**El Yeti deja de estar vacío.** Era el único personaje-recompensa sin habilidad. Se
aceptó el coste documentado —invalida los tiempos hechos con él— porque llevaba desde
la v30 siendo un cambio de color.

**«El doble arco» es el rebrote, y vuelve EN EL MISMO SITIO.** Un segundo arco
desplazado sería alcance con otro nombre. El rebrote reutiliza los mismos segmentos, no
los suelta al pool, y vuelve a FORMING, así que hace daño mientras cuaja igual que el
original. No lleva suelo de vida a propósito: es tiempo regalado sobre una vida ya
consumida, así que por corto que salga no puede dejar a nadie tirado.

**El material no cambia la caja.** La silueta del segmento es la superficie que se pisa:
si la vegetación fuese más alta que la roca, el mismo salto se sentiría distinto según
el personaje. Cambia el material; la altura no. Lo vigila `revision_probe`.

### Fase 2 — túnicas y accesorios

| Túnica | Precio | Qué da |
|---|---|---|
| Aguamarina | 0 | base |
| Brasa | 15 | `cooldown` 0,24 → 0,19 s |
| Amatista | 25 | `chain_window` +0,4 s |
| Luz lunar | 40 | `formation_time` 0,12 → 0,07 s |

| Accesorio | Precio | Qué da |
|---|---|---|
| Sin accesorio | 0 | base |
| Bufanda dorada | 20 | `coyote_time` +0,06 s |
| Mochila exploradora | 35 | conservas el potenciador activo al morir |
| Corona prismática | 60 | la primera muerte del nivel no gasta vida |

### Fase 3 — resonancia

Llevar una pieza que resuena con tu personaje **sube su propia habilidad un escalón**.
No es un poder añadido: es el suyo, más fuerte.

| Personaje | Resuena con | Pasa a |
|---|---|---|
| Timy / Nia | Aguamarina | su matiz ×1,5 |
| Guardián del Bosque | Amatista | `lifetime` ×1,45 |
| Guardián de la Nieve | Luz lunar | derrumbe ×1,55 + radio |
| Guerrero de Lava | Brasa | `heat_rate` ×0,50 |

**Resuelve de paso la saturación de moneda que documenta CT-020:** todo el catálogo
cuesta 195 fragmentos y solo el Bosque reparte ~126. Con resonancia los fragmentos
dejan de ser decorativos.

**Cómo se combinan las tres ranuras**, resuelto en `AppearanceCatalog.loadout_of()`:
las claves `_bonus` se **suman** —son tolerancia, y un cuarto de segundo vale lo mismo
con cualquier ritmo— y las `_scale` se **multiplican**, porque son proporciones. La
resonancia va la última y **sustituye**: es el mismo poder subido de escalón, no una
suma. Acumulando, el Guardián con amatista llevaría su 1,25, el escalón y la ventana de
cadena de la túnica, y el número dejaría de poder explicarse.

Vive en un solo sitio para que nadie tenga que acordarse de sumar tres tablas: antes de
esto el sistema de senderos leía solo la habilidad del personaje, y habría bastado con
que un consumidor se olvidara para que media pieza no hiciera nada sin dar error.

**La mochila conserva los potenciadores menos el ESCUDO.** Respeta el motivo de la
regla en vez de saltárselo: «morir con el escudo puesto sería gratis» sigue siendo
cierto. Lo que sobrevive son los tres que aceleran o alargan, no el que evita morir.

**La corona perdona una muerte por NIVEL, no por partida.** Por partida se gastaría en
el primer descuido del nivel 1 y el accesorio más caro del catálogo no volvería a
notarse en toda la campaña. Y perdona la vida, no la muerte: sigues volviendo al punto
de control.

### Lo que hay que medir si algún día el fuego quema

1. **El fuego contra los jefes**, si algún día quema al contacto. A la tortuga se la
   mata derrumbándole senderos encima; uno que queme podría matarla construyendo al
   lado, sin derrumbe.
2. **Dos arcos simultáneos y el pool.** `segment_pool_size = 72` con 3 simultáneos de 6
   segmentos. Duplicarlos roza el techo y el segundo arco saldría mutilado.
3. **La roca de dos capas y la cadena**, si se implementa: un derrumbe en dos tiempos
   toca `chain_window` y el multiplicador.

### Lo que NO se hace

Ningún objeto toca el salto ni el alcance. Ni segunda moneda. Ni pago real.

## CT-020 — El cofre da un poder, y los del arco derrumban a distancia

### Lo que da hoy, medido

`amount = 10` fragmentos y `score = 2500` en `scenes/pickups/bonus.tscn`. Exige la llave
y hay **uno por nivel**. El propio `pickup.gd` lo dice: «la recompensa no cambia, sigue
dando fragmentos y puntos exactamente igual que antes». Es decir, **una moneda grande**:
al abrirlo no ocurre nada que se note jugando.

Y la moneda se satura. Todo el catálogo de personalización cuesta **195 fragmentos**;
solo el Bosque reparte ~126 y **los cofres son ~63 % de ese ingreso**. Con el Mundo 2
detrás, a mitad de campaña el cofre paga en moneda que ya no tiene dónde gastarse.

### La regla que lo condiciona

§6.11 es dura y está escrita en `powerup_system.gd`: **los potenciadores son temporales,
ninguno se compra ni es permanente.** Un poder permanente del cofre la rompe. Se puede
cambiar la regla, pero como decisión explícita y no de rebote.

### Por qué el poder se activa en el NIVEL SIGUIENTE

El cofre está deliberadamente lejos del inicio —mínimo 12 celdas, y se elige el marcador
más lejano—, así que **se abre al final del nivel**. Un poder «para el resto del nivel»
duraría medio minuto: un premio que llega cuando ya no hace falta.

Se activa por tanto en el nivel siguiente y dura ese nivel entero. Sigue siendo temporal
—no toca §6.11— y convierte el cofre en «esto me prepara para lo que viene».

### Los poderes, y qué palanca toca cada uno

El sistema de senderos solo acepta hoy dos modificadores en caliente, `extra_segments` y
`extra_simultaneous`. El resto son valores de `TrailStats` que ningún potenciador toca:

| Poder | Palanca | Estado |
|---|---|---|
| **Cadencia doble** | `cooldown` 0,24 → 0,12 | `TrailStats` ya documenta «el potenciador lo baja a 0,12 s». **Ese potenciador nunca se implementó.** |
| **Arco más alto** | `arc_rise` 26 → 40 | Abre rutas. Peligroso como permanente: los nueve mapas asumen el alcance actual. |
| **Sendero que no caduca** | `lifetime` 2,5 → ∞ hasta derrumbarlo | El más espectacular y el más arriesgado: llegas donde nadie pensó. Reservar para un nivel concreto. |
| **Colapso con más alcance** | radio del derrumbe | Premia jugar bien: alimenta cadena, multiplicador y récords. |
| **Escudo hasta la meta** | ya implementado | Coste cero. |

**Y lo que hace que un cofre sea un cofre: que elijas.** Una cápsula te da lo que le
toca; el cofre ofrece dos y decides. No necesita HUD nuevo, cabe en el panel de
resultados que ya se muestra entre niveles.

### Derrumbe a distancia

Los poderes del arco llevan además **derrumbe a distancia**: poder tirar un sendero sobre
el que NO estás.

Hoy `collapse_under()` exige estar apoyado en uno propio, y el sendero solo hace daño
mientras se forma o cuando cae contigo encima. Quitar esa restricción no añade un verbo
nuevo: **levanta un límite del que ya existe**, que es la forma más barata de que un poder
se sienta poderoso. Pasas de «construyo para subir» a «construyo encima de algo y lo dejo
caer», que es la misma mecánica leída como arma.

Tres cosas hay que resolver al implementarlo, y ninguna es opcional:

1. **Qué sendero cae.** Con tres simultáneos —cinco o siete con potenciador— hay que
   elegir: el más cercano al jugador, el último invocado o el que se apunte. El más
   cercano es el único que no necesita interfaz nueva.
2. **El botón táctil.** `_update_collapse_button()` solo muestra el botón de derrumbar
   cuando el jugador está de pie sobre su sendero. Con el poder activo esa regla deja de
   valer o el poder es inusable en móvil, que es la plataforma principal.
3. **El jefe.** La tortuga se mata derrumbándole senderos encima. A distancia se puede
   hacer desde fuera de su alcance, así que hay que medir el combate con el poder activo
   antes de darlo por bueno.

### Lo que NO se hace

Subir los fragmentos del cofre —es más de lo que ya sobra— ni añadir una segunda moneda.

### Orden propuesto

Cadencia doble y escudo primero: son los dos que no tocan el diseño de los niveles. El
arco más alto y el derrumbe a distancia después, con la comprobación del jefe delante.

### Hecho en v39 — las tres cartas seguras

El cofre ofrece **dos y eliges una**, en el panel de resultados que ya se mostraba entre
niveles. Se activa en el nivel siguiente y dura ese nivel entero: sigue siendo temporal,
así que §6.11 no se toca.

| Carta | Qué hace |
|---|---|
| **Puente** | los arcos salen PLANOS |
| **Escudo** | empiezas el nivel con escudo |
| **Cadencia doble** | la espera entre arcos, a la mitad |

**El puente es el hallazgo, y es seguro por construcción.** El perfil del arco es
`sin(PI·t)`, que vale **cero en los dos extremos**: poner la subida a cero deja los
extremos exactamente donde estaban y solo baja el vértice. Un arco que solo puede quedar
MÁS BAJO que el de siempre no alcanza nada nuevo, así que `reach_probe` sigue diciendo
la verdad sin volver a medir un solo mapa. Lo que cambia no es dónde llegas: es que al
cruzar un foso ancho ya no caes en el hueco y tienes que salir escalando.

**La cadencia lleva suelo de 0,12 s.** Por debajo, un arco se puede invocar más rápido
de lo que tarda en formarse y dejarían de verse nacer: el jugador perdería la única
señal de que todavía no se pisa. Se acumula con la túnica Brasa, y por eso el suelo vive
en el punto donde se aplica y no en cada sumando.

**El sorteo es DETERMINISTA**, derivado del identificador del nivel. Con azar de verdad,
reintentar un nivel daría cartas distintas y el jugador aprendería a repetir hasta que
salga la que quiere: eso convierte el cofre en una tragaperras.

**Falta la rampa** —arco inclinado que sube y no vuelve a bajar— y el derrumbe a
distancia. Con tres senderos simultáneos una rampa da **78 px de subida gratis** y los
mapas están medidos contra una altura efectiva de **72**: se puede escalar por encima de
todo lo que el diseño da por cerrado. Entra cuando `reach_probe` haya medido qué gemas
se vuelven alcanzables y se haya jugado el combate del jefe con el poder puesto.

## CT-BL-022 — Mundo 3: Tierras Volcánicas

**Estado: diseño cerrado en lo que se pudo medir; sin construir.** Es el siguiente
bloque de diez niveles según el catálogo de CT-BL-007, y el que mantiene abierto
CT-BL-021.

### La tesis

Cada mundo ataca un instinto distinto. El hielo resbala: castiga **frenar**. El
volcán agarra igual que el bosque —fricción 1,0— y aun así castiga **quedarse
quieto**. La segunda vuelta de tuerca es que el sendero es energía y el calor la
disipa: por primera vez la mecánica central está bajo presión, no solo el personaje.

### Lo que ya está medido

**Fase 1 — paleta.** Cuatro variantes generadas y comparadas por separación de tono
contra los colores de juego. Gana **basalto índigo-violeta (272°)**, con la lava como
único color caliente de la pantalla.

| Variante | Tono | vs lava | vs vida | vs moneda | vs camiseta | vs hielo | peor caso |
|---|---:|---:|---:|---:|---:|---:|---:|
| pardo «de volcán» | 20° | 5 | 20 | 27 | 157 | 180 | **5** ❌ |
| índigo | 272° | 113 | 88 | 135 | 95 | 72 | **72** ✅ |

Dos lecciones que costaron una iteración cada una: medir contraste WCAG de
luminancia **no sirve** para esto, porque el fallo es de tono y no de claridad; y el
derrame de resplandor tiñe la roca entera si se pasa de 0,25, arrastrando el tono
medio hasta el magenta y comiéndose la vida roja del HUD.

Regla dura que sale de aquí: **si algo es naranja, mata.**

**Fase 3 — el sendero bajo calor.** Medido con las mecánicas reales en
`tests/world3_heat_probe.tscn`:

| Maniobra | Vida necesaria | Escala mínima |
|---|---:|---:|
| Foso 4 celdas (64 px) | 0,67 s | 0,27 |
| Foso 6 celdas (96 px) | 0,82 s | 0,33 |
| Foso 8 celdas (128 px) | 0,99 s | 0,39 |
| Cadena de 2 arcos (trepar) | 0,77 s | 0,31 |

El suelo **medido** es 0,39, pero el suelo **de diseño** es más alto: `blink_time`
vale 0,40 s, así que por debajo de ×0,55 el sendero nace parpadeando y el aviso deja
de significar nada. Queda fijado:

> El calor puede recortar el sendero **hasta ×0,55, nunca menos**. Con calor al
> máximo, los fosos no pasan de 6 celdas; los de 8 se reservan a zonas frescas.

⚠️ **El límite se aplica al PRODUCTO, no al factor de calor.** `Trail.setup()` ya
recibe un `lifetime_scale` que hoy usa la habilidad de personaje (el Guardián del
Bosque lleva 1,25). Un personaje futuro con 0,7 multiplicado por 0,55 daría 0,385 y
no podría terminar el mundo. Hay que escribir el `clamp` el primer día.

Lo bueno: como el enganche ya existe, el calor **no toca** `Trail` ni `TrailStats`.
Solo `TrailSystem` multiplica un factor ambiental.

**Fase 4 — lava animada.** `Level._configure_authored_art()` oculta `BackDecorTiles`,
`DecorTiles` y `FrontDecorTiles`: son tres TileMapLayer ya presentes en la escena y
ya contados en el presupuesto de nodos, sin dibujar nada. La lava vive en
`BackDecorTiles` (z=-10) con tiles animados nativos del TileSet, y asoma exactamente
por los huecos donde la ilustración del terreno es transparente.

Medido en `tests/world3_lava_probe.tscn`, capa de 64×15 celdas con 8 fotogramas:
**+1 draw call, sin coste de FPS, cero nodos nuevos, cero shaders.**

Dos avisos: pintar solo las celdas con lava y no el mapa entero (el barrido completo
añade ~480 objetos de render), y una celda de 32 px **repite de forma visible** al
mosaicarse — hacen falta 2–4 variantes o una celda de 64 px.

### Lo que falta

| Fase | Qué resuelve | Estado |
|---|---|---|
| 2 | Símbolo de lava y validador de gemas | ✅ hecho |
| 5 | Seis hojas de atlas del bioma | ✅ hecho (autoradas en código) |
| 5b | Panorama y planos de parallax volcánicos | ✅ hecho |
| 6a | Generador de terreno volcánico y primer mapa horneado | ✅ hecho |
| 6b | Pintar la lava en `Level`: capa animada, daño y símbolo `L` operativo | ✅ hecho |
| 6c | Los diez mapas con su progresión de modificadores | ✅ hecho |
| 6d | El calor: medidor, sombras y presión sobre el sendero | ✅ hecho |
| 7 | Tres criaturas y jefe Gólem de Magma | ✅ hecho |
| 7b | Desbloqueo del Guerrero de Lava (CT-BL-007) | ✅ hecho en v34 |
| 7c | Enchufar el mundo al juego y cerrar la campaña | ✅ hecho en v34 |

**El mundo está completo.** Diez mapas con su progresión —un modificador nuevo cada
vez, según §6.9—, secuencia `world_volcano.tres`, tres criaturas propias, el Gólem de
Magma, el medidor de calor y el Guerrero de Lava.

**El calor es la inversión del frío, no su copia.** En el hielo el medidor sube
siempre y baja junto a una baliza: buscas puntos. Aquí sube cerca de la colada y baja
en las zonas de sombra `z`: huyes de focos. Misma pieza de UI, ruta opuesta.

Y hace algo que ningún bioma anterior hacía: **tocar la mecánica central**. El sendero
es energía y el calor la disipa, así que el arco vive menos cuanto más caliente está
el aire. El límite duro es `TrailSystem.MINIMUM_LIFETIME_SCALE = 0,55`, y se aplica al
**producto** con la habilidad del personaje —un futuro personaje con 0,7 por un calor
de 0,55 daría 0,385, por debajo del suelo medido, y no podría terminar el mundo—.

**Ninguna criatura estrena IA.** La salamandra reutiliza la máquina del saltador de
escarcha, el ascua la del espíritu de hielo, el gólem el andar base y el jefe el guion
de la tortuga —que es exactamente como el Yeti se hizo—. Lo que cambia son la hoja y
los números, que es la regla que el propio documento del Mundo 2 fija: parametrizar
antes de añadir casos nuevos.

### v34 — el mundo estaba construido y cerrado con llave

En la v33 se dio por terminado y **no se podía jugar**. `world_volcano.tres` no
estaba en `GameManager.WORLD_PATHS` y ningún jefe llamaba a `_unlock_world(&"volcano")`,
así que el mundo no aparecía en el selector de regiones ni había forma de llegar a él
desde el hielo. `world3_probe` seguía en verde porque cargaba la secuencia **por ruta
directa**: comprobaba el recurso, no lo que el jugador alcanza. Es la lección que deja
la fase: *una sonda que carga por ruta no demuestra que el contenido esté enchufado.*
Ahora `_test_world_is_reachable` mira `GameManager.worlds`.

El reparto de premios era un ternario cuyo `else` mandaba **cualquier** bioma que no
fuera hielo al Guardián del Bosque: el Gólem de Magma habría regalado la recompensa
del mundo 1. Sustituido por la tabla `BOSS_REWARDS`, donde un mundo nuevo es una fila.

**Y el Guerrero de Lava no costaba lo que dije que costaba.** En la v33 anoté que un
personaje jugable pide hoja completa de animaciones, y era falso: `avatar_adornment.gd`
lo dice en su primera línea —los protagonistas son un cambio de paleta por shader sobre
el mismo cuerpo, más tres rectángulos de silueta, «sin duplicar las 24 animaciones»—.
Cuesta una fila de tabla, seis colores, tres rectángulos y dos claves. Fue una
estimación a ojo presentada como un límite técnico.

**Su habilidad es la única que este bioma podía dar.** Piel de basalto: absorbe el
calor a 0,66. No lleva `trail_lifetime_scale` por dos razones concretas —la permanencia
del sendero ya es la identidad del Guardián del Bosque, y en el volcán ese factor se
multiplica por el ambiental, así que un valor menor que 1 hundiría el arco bajo el
suelo medido—. La resistencia multiplica **solo lo que entra**: puesta sobre
`config.heat_rate` frenaría también la recuperación en sombra y el premio sería, a
medias, un castigo. La sonda lo mide contra el controlador real, no contra la tabla.

**La campaña se cerraba en seco.** El bosque tenía epílogo desde la v12; el hielo nunca
lo tuvo. Al encadenar hielo → volcán, vencer al guardián de la ventisca abría un mundo
nuevo sin decir una palabra. Añadidos los dos epílogos que faltaban; `pages_nia` pasa a
ser opcional porque solo el bosque cambia según quién rescata a quién.

### v35 — el mundo de fuego se veía como el de hielo

Revisión visual sobre capturas reales, no sobre comprobaciones. **Todas las sondas
estaban en verde y el mundo era azul.** Lo que fallaba, por orden de gravedad:

| Qué se veía | Por qué |
|---|---|
| Roca lavanda con remate gris claro | La paleta era «basalto índigo a 272°». Defendible sobre el papel —el basalto real tira a frío—, en pantalla amatista coronada de nieve. Ahora hue ~20, de casi negro a gris cálido, y la ceniza por **debajo** de la roca en valor: es hollín, no manto. |
| Cielo estrellado | Las pavesas se sembraban un píxel cada mil con probabilidad **igual en todo el plano**. Puntos sueltos repartidos uniformemente sobre un cielo oscuro son la definición de un campo de estrellas. Ahora suben en trazos desde el horizonte, en corrientes estrechas, y no llegan arriba. |
| Ojos cian en el Gólem de Magma | La rampa de las criaturas seguía siendo la violeta y el ojo era `150 240 255`. El ojo es lo primero que se mira de un bicho. |
| Dos carámbanos de hielo colgando | El símbolo `q` se reutilizó por la mecánica —algo que cae cuando pasas debajo— y con ella se heredó el **dibujo**. Ahora `FallingIcicle` tiene `biome_id`: goterón de basalto con la punta caliente. |
| Lava como un circuito impreso | Ruido plegado a una sola escala dibuja bucles cerrados de grosor constante. Ahora son placas de costra con juntas encendidas —la misma estructura del basalto, invertida—. |
| Un tablón sobre cada volcán del fondo | La boca del cono era un rectángulo macizo del tono más claro. Ahora es un resplandor tramado. |
| Setas azules en la arena del jefe | Los refugios de sombra conservaban el violeta de cuando la roca era violeta. |
| Música del hielo en los diez niveles | `music_context = &"ice"`. Campanas en modo mayor a 118 sobre una colada. Escritos `theme_volcano` y `theme_volcano_boss`: frigio sobre re, una octava abajo y con retumbo en vez de viento. |
| `ice_tileset.tres` en los diez niveles | Invisible bajo las capas horneadas, pero es el plan de emergencia: si un PNG falta, `_configure_authored_art` se rinde y deja el TileMap a la vista. El plan de emergencia del mundo de fuego era el mundo de hielo. Recoloreado a `volcano_tileset.tres`, que conserva rejilla y colisiones. |

**Y dos fallos de bulto que la revisión destapó de paso.**

`M` era plataforma móvil horizontal desde el mundo 1 y en la v33 se le dio también al
Gólem de Magma. En un `match` de GDScript gana la primera rama, así que `level_07`
—el único mapa con plataformas móviles del juego— **generaba tres jefes volcánicos en
mitad del bosque**. El nivel cargaba sin un aviso. El jefe pasa a `W`, existe
`Level.SYMBOL_TABLE` como lista única, y dos comprobaciones nuevas vigilan que ningún
mapa use una letra que el código ignore y que `level_07` monte sus plataformas.

`scoria_golem.tscn` **no tenía máquina de estados**. `Enemy._ready` llamaba a
`setup()` sobre `null`: el gólem no se movía y escupía un error de script por
fotograma, todo por stderr, donde nadie mira. Ninguna comprobación bajaba. Ahora
lleva `Patrol` + `Fall` y una sonda exige que las cinco criaturas del bioma tengan
cerebro.

### v35 — contenido nuevo

Tres piezas, cada una resolviendo algo que al mundo le faltaba.

**Fumarolas de azufre (`^`).** El único peligro **blando**. Todo lo demás aquí mata al
tocarlo, y un mundo entero de muertes instantáneas se juega parado esperando. El gas
no mata: dispara el medidor de calor a 0,22/s, así que cruzarlo es una decisión con
precio y el precio se paga en el recurso que el bioma ya administra. Manda sobre la
sombra —un refugio lleno de azufre no es un refugio— y tiene tres tiempos, no dos:
dormida, siseo y emisión. El siseo es lo que lo convierte en un puzle de ritmo en vez
de en una trampa, igual que el aviso de la ventisca del hielo.

**Bocas de bolas de fuego (`F`).** Terreno que se mueve, como la marea: no se puede
matar y su compás es fijo, así que se lee y se cruza. La bomba **reutiliza**
`Projectile` —solo hicieron falta `fall_acceleration` y `face_velocity`—, con lo que
hereda pool, capa física y comprobación de pared. Escora hacia el lado libre según lo
que haya en la celda de al lado.

**Ave de ceniza (`A`).** La criatura mitológica, y la única que no sale de la
geología. No reutiliza `ice_wisp_state` a propósito: el espíritu embiste en línea
recta hacia el jugador y se esquiva moviéndose; el ave apunta a un **punto del suelo**
elegido en el aviso y se esquiva quedándose quieto y apartándose al final. Es la única
criatura del bioma que premia esperar, que es justo el reflejo que el resto castiga.

Se dibujó primero simétrica, con un ala a cada lado: eso es un ave vista **desde
arriba**, y este es un juego de perfil. Ampliada, era un borrón con palos.

### Símbolos nuevos del mapa

`L` lava · `z` sombra · `a` salamandra · `e` ascua alada · `g` gólem de escoria ·
`^` fumarola de azufre · `F` boca de bolas de fuego · `A` ave de ceniza ·
`W` Gólem de Magma. La sombra estuvo a punto de ser `h`, que ya era la zona de
tutorial del sendero: el caso nuevo la tapaba y `h8_probe` lo cazó en el acto.

El jefe fue `M` durante dos versiones, y `M` ya era plataforma móvil. Ese no lo cazó
nadie porque las dos letras existían: gana la primera rama del `match` y el nivel
carga tan contento. La lista completa vive ahora en `Level.SYMBOL_TABLE`, y hay una
comprobación que la contrasta con los mapas de los tres mundos. **Antes de gastar una
letra, mirarla ahí.**

**El horneado de terreno ya funciona de punta a punta.** `tools/gen_world3_art.ps1`
más `tools/world3_raster.cs` producen las dos capas de un mapa volcánico con el mismo
contrato que el hielo, y `resources/levels/volcano_01.tres` es el primero. El material
está invertido respecto al hielo en lo que importa: columnas en vez de adoquines,
juntas oscuras en vez de vetas claras, y la profundidad **enciende** las grietas en
vez de apagar el dibujo, que es lo que hace leer «el magma sube desde abajo». La roca
que da a una colada se calienta, de modo que una isla de basalto no se lee recortada
y pegada encima.

**Ya se ve y ya mata.** `scripts/gameplay/world3/lava_field.gd` monta la capa de tiles
animados y las áreas letales, y `Level` la construye **solo si el mapa usa `L`**: un
mapa sin lava no crea ni un nodo. La muerte reutiliza el grupo `lethal_zone`, el mismo
que el vacío y la marea, para no inventar un peligro que el jugador tenga que
reaprender; y no toca `kill_zone`, que es lo que distingue al vacío y decide el motivo
de muerte. Las celdas se agrupan por tramo horizontal: en `volcano_01`, 18 celdas
salen en 6 áreas y no en 18. Cubierto por `tests/world3_probe.tscn`, ya en la suite.

**El fondo ya es suyo.** Panorama de caldera nocturna con tres conos y el resplandor
pegado al horizonte, más dos planos cercanos de ruinas y coladas. El volcán reutiliza
toda la maquinaria de planos del hielo —construcción, recorte por calidad y consultas
de sonda— porque la diferencia entre los dos biomas es qué texturas usan, no cómo se
comportan; pero **no** su nieve ambiental, que sobre una colada era de otro mundo
literalmente.

Solo dos planos, y a propósito: el panorama ya resuelve cielo, resplandor y cordillera,
así que un plano lejano dibujaría un segundo horizonte a distinta altura. Es el fallo
que ya hubo que corregir en el hielo.

**Las seis hojas están hechas, y por otro camino.** Las del Mundo 2 se encargaron a
un generador de imágenes; aquí no había uno disponible. En vez de bajar el listón se
autoraron **en código**, que es como este proyecto ya hace casi todo su arte: la
forma con polígonos sobre una máscara (`tools/gen_world3_atlas.ps1`) y el material
con un núcleo raster (`tools/world3_atlas.cs`). Salen deterministas, se versionan en
texto y una pieza se corrige sin rehacer la hoja entera. Las seis pasan el importador
real del pipeline y se regeneran en 9 s. Detalle en
`assets/concepts/world3_atlases/AUTORIA.md`.

### Riesgos abiertos

✅ **El validador de gemas ya entiende el terreno letal.** *(Resuelto; la primera
versión de esta ficha lo diagnosticó mal y se deja escrito por qué.)*

Se culpó a `LevelConfig._is_open_cell()` de dar por transitable una celda de lava.
Es permisivo, sí, pero **a propósito**: su propia documentación dice que con
senderos encadenables cualquier aire conectado con la aparición es alcanzable en
principio, y eso sigue siendo cierto sobre una colada —el arco es suelo por sí mismo
y se encadena, así que cruzar un lago por encima es una ruta legítima—.

El agujero estaba en la simulación física de `reach_probe`, que es la que responde a
la pregunta correcta. Dos fallos concretos: al caer desde un borde se buscaba la
primera celda apoyada de abajo y la colada no contaba, de modo que **se atravesaba
un lago para aterrizar en la roca del fondo**; y una celda de lava apoyada en roca
cumplía la definición de «apoyada», así que el simulador **la daba por pisable**.

Corregido con la constante `LETHAL` y tres reglas: el terreno letal corta la caída
como la roca, no sostiene, y el arco no puede materializarse dentro. Ninguna afecta
a los mapas actuales porque ninguno usa el símbolo; una regresión con dos mapas
gemelos —uno con el pozo tapado por lava y otro sin ella— demuestra que la
diferencia la hace la lava y no otra restricción del modelo.

⚠️ El símbolo `L` queda **reservado y sin pintar**: `Level` todavía no le da
representación ni daño, así que usarlo hoy en un mapa deja un hueco de aire
inofensivo y en silencio. Está anotado en la leyenda de `LevelConfig`.

🟠 **Ceniza y lava se pelean.** `darkness` apaga el nivel para que el jugador lleve su
luz; una colada incandescente debajo lo contradice. O la ceniza no usa `darkness`, o
los niveles con ceniza no tienen lava a la vista.

🟠 **Herencia del mundo 2.** El volcán debe nacer con
`authored_collision_from_alpha = false` y con los peligros configurables desde el
inspector. Las dos cosas costaron trabajo en el hielo; no hay que redescubrirlas.

### Reutilización

Casi directo: `rising_tide.gd` (la lava ascendente ya está implementada),
`air_current.gd`, `projectile.gd`, `wall_climber.gd`, `fragile_ice_platform.gd`,
`falling_icicle.gd`, `warmth_beacon.gd` (invertido: se huye del foco en vez de
buscarlo) y el patrón entero de `ice_world_controller.gd`.

Reparametrizable: `tools/ice_raster.cs` sintetiza el material contra una rampa de 9
tonos y una rejilla Voronoi; el basalto columnar es otra rampa, pesar la distancia
vertical al 0,40 e **invertir el signo** de la graduación por profundidad —donde el
hielo apaga, el basalto enciende, y eso es lo que hace leer «el magma sube desde
abajo»—. `tools/world2_atlas.ps1` y `tools/gen_world2_backgrounds.ps1` sirven tal
cual cambiando hojas y rampa.

### Sondas exploratorias

No están en `tests/run_probes.ps1`: miden un mundo que no existe todavía. Se
conservan porque son el registro de las decisiones, y cuando el mundo se construya
`world3_heat_probe` pasa a ser la regresión que protege el suelo de ×0,55.

```powershell
& $godot --headless --path . "res://tests/world3_heat_probe.tscn"
& $godot --path . --rendering-driver opengl3 "res://tests/world3_lava_probe.tscn"
```

## Decisiones transversales pendientes

| ID | Decisión |
|---|---|
| DEC-001 | Sustituido en v40: AdMob aprobado para intersticial cada dos niveles y vídeo bonificado voluntario. |
| DEC-002 | Resuelto para v40: frecuencia por niveles completados; no hay candidato por derrota ni anuncio tardío. |
| DEC-003 | Resuelto parcialmente: `+1` vida bonificada una vez por nivel; regeneración temporal y economía externa siguen aparcadas. |
| DEC-004 | Resuelto: una escena física, paletas por shader y adornos de silueta compartidos. |
| DEC-005 | Resuelto para v12: no se amplía la campaña; se implementa la recompensa del mundo existente. |
| DEC-006 | Resuelto para v12: se conserva el nombre canónico “Crystal Trails”. |

## Orden recomendado

1. Reproducir y corregir CT-BL-005, por afectar al completado del contenido actual.
2. Cerrar dirección artística y comparar propuestas de CT-BL-001.
3. Diseñar el sistema común de avatar antes de CT-BL-004, CT-BL-006 y CT-BL-007.
4. Resolver DEC-001 y DEC-002 antes de integrar cualquier SDK publicitario.
5. Resolver la ampliación de campaña antes de producir los personajes de
   CT-BL-007.
