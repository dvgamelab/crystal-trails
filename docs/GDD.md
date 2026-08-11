# Crystal Trails — documento técnico de diseño

Este archivo no repite el documento maestro: registra las **decisiones tomadas
al implementarlo**, las **desviaciones respecto a la especificación y su motivo**,
y los contratos técnicos que el resto del código debe respetar.

Concepto: *el jugador dibuja el suelo por el que va a pisar, y ese mismo suelo es
su arma cuando lo deja caer.*

## Estado

| Hito | Contenido | Estado |
|---|---|---|
| H0 | Setup, estructura, git, APK exportado y firmado | ✅ (falta instalar en móvil real) |
| H1 | Controlador con game feel completo + gym de pruebas | ✅ verificado con sonda automática |
| H2 | Senderos: creación, one-way, vida, rebote, colapso y cadenas | ✅ verificado con sonda automática |
| H3 | Controles táctiles, personalización, mando y teclado | ✅ verificado con sonda automática |
| H4 | 3 enemigos, checkpoints, respawn, cámara y marea ascendente | ✅ verificado con sonda automática |
| H5 | Nivel 1 completo con ítems, puntuación y resultados | ✅ verificado con sonda automática |
| H6 | 8 niveles + jefe + 5 enemigos + secretos + 4 potenciadores | ✅ verificado con sonda automática |
| H7 | Flujo de UI, guardado, localización y audio definitivo | ✅ verificado con sonda automática |
| H8 | Pulido: partículas, transiciones, tutorial sin texto y contrarreloj | ✅ verificado con sonda automática |
| CT | 8 arreglos de la primera pasada de pruebas + modo desarrollador | ✅ verificado con sonda automática |
| H9 | Rendimiento, sesión larga y resistencia del guardado | 🟡 lo automatizable, hecho; **falta el móvil** |
| H10 | Ver §12 del documento maestro | pendiente, y no se ejecuta hasta orden expresa |

## Identidad visual

Referencia de **ambiente**, no de contenido: arcade de recreativa de finales de
los 80, paleta saturada, cielo azul intenso, plataformas gruesas y legibles,
decorado alegre (nubes, flores, arbustos). Eso es género y época, y no es
apropiable.

Lo que **no** se copia, por §2 y porque además es la defensa comercial del juego:
sprites concretos, tilesets, layouts de nivel, tipografías ni el arco de arcoíris
de siete franjas. Nuestro sendero es de **cristal prismático**: blanco en la cara
superior, cian en el cuerpo, violeta en el canto inferior, con un destello que se
desplaza entre frames. Es el elemento identitario del juego (§7) y no se parece a
un arcoíris.

Detalle técnico del sendero: el sprite es de **12×12 px sobre una colisión de
8×8**. Los segmentos del arco están separados 8 px, así que con 12 px de ancho se
solapan y el sendero se lee como una banda continua y gruesa en lugar de como
bloques sueltos. Es el mismo principio que la hurtbox más pequeña que el sprite:
lo que se ve y lo que colisiona no tienen por qué medir igual.

Paleta documentada en `assets/palettes/forest.gpl`. Todo el arte actual es
placeholder generado proceduralmente para este proyecto (ver
`docs/ASSET_LICENSES.md`).

## Decisiones fijadas

| Tema | Decisión | Motivo |
|---|---|---|
| Motor | Godot 4.7 stable, GDScript tipado | sin royalties, export directo a APK/AAB |
| Renderizador | `gl_compatibility` (también en móvil) | es un 2D de pixel art; OpenGL ES 3 cubre gama baja mucho mejor que Vulkan móvil |
| Resolución interna | 320×180, tiles 16×16, filtro nearest | §3.2 |
| Escalado | `viewport` + `scale_mode = integer` + `aspect = keep_height` | ver más abajo |
| Orientación | landscape con sensor (voltea en ambos sentidos) | permite jugar con el móvil girado según se prefiera |
| Package id | `com.crystaltrails.game` | neutro, no compromete el branding futuro |
| Monetización actual | AdMob: intersticial cada 2 niveles completados y vídeo bonificado voluntario para `+1` vida | solo en pausas naturales; UMP antes de inicializar el SDK; sin telemetría remota propia |
| Personajes | Timy y Nia desde el inicio; Guardián del Bosque al derrotar al jefe | misma escena, física y colisiones; diferencia exclusivamente visual |
| Cosméticos | fragmentos obtenidos jugando, desbloqueo permanente | sin moneda premium, compras ni desbloqueos por anuncio |
| Publicación | **no se publica nada** hasta orden explícita | decisión del autor |

### `aspect = keep_height`: por qué no `keep` ni `expand`

- `keep` (bandas negras a los cuatro lados) desperdicia ~20 % de la pantalla en
  un móvil 20:9. Feo sin necesidad.
- `expand` deja ver más mundo tanto en alto como en ancho: rompe la paridad de
  encuadre entre dispositivos, y con récords por nivel eso es injusto.
- `keep_height` fija los **180 px de alto para todo el mundo** —la dimensión que
  importa, porque el juego es de progresión vertical— y rellena el ancho. Ver más
  a los lados no da ninguna ventaja en un juego cuyo desafío es subir.

### Zoom-out en escalada: implementado y desactivado

§3.2 pide un zoom-out del 10-15 % en tramos de escalada. Está implementado en
`GameCamera` (`climb_zoom_enabled`) pero **viene apagado**: con escalado entero,
un zoom de 0,88 hace que cada píxel lógico ocupe 0,88 píxeles de pantalla y el
arte "hierve" mientras la cámara interpola. Es mucho coste visual por 22 px de
visión. La mitigación que sí funciona sin artefactos es el **look-ahead vertical
de 48 px** (activo) más el indicador de borde superior (H4). Actívalo y juzga
tú: es un booleano.

## Contratos técnicos

### Capas de física (`project.godot`)

| Bit | Nombre | Uso |
|---|---|---|
| 1 | `world` | tilemap sólido |
| 2 | `player` | cuerpo y hurtbox del jugador |
| 3 | `enemy` | hitboxes de enemigos (H4) |
| 4 | `trail` | senderos generados (H2) |
| 5 | `hazard` | pinchos, marea, kill zones |
| 6 | `pickup` | fragmentos y cristales |
| 7 | `one_way` | reservada para plataformas atravesables por script |
| 8 | `projectile` | proyectiles enemigos |

El jugador: `collision_layer = 2`, `collision_mask = 9` (world + trail).
Su `Hurtbox`: `collision_layer = 2`, `collision_mask = 148` (enemy + hazard +
projectile). La hurtbox (6×16) es más pequeña que el cuerpo (8×20), que a su vez
es más pequeño que el sprite HD (32×48, renderizado a escala 0,5), como exige §6.1.

### Acciones de entrada

`move_left`, `move_right`, `move_up`, `move_down`, `jump`, `trail`, `pause`
(+ `debug_toggle`, `debug_reset`). Teclado y mando desde el día uno.

**Los controles táctiles del H3 no tocarán el código de gameplay**: el joystick
virtual llamará a `Input.action_press("move_left", strength)`, y `Player` seguirá
leyendo `Input.get_axis()`. La deadzone del 8 % de §5.1 vive en
`Settings.joystick_deadzone` (las acciones de mando usan 0,2, que es lo sano para
un stick físico).

### Autoloads

Orden obligatorio: `EventBus` → `SaveSystem` → `Settings` → `AudioManager` →
`GameManager`. `Settings` llama a `AudioManager` y `SaveSystem` se lee al
arrancar.

Comunicación **solo por señales de `EventBus`**. Prohibido `get_node("/root/...")`.

### Máquinas de estados

- `Player`: enum explícito en un archivo. La física horizontal, la gravedad, el
  coyote y el buffer son idénticos en todos los estados; el estado solo decide
  animación y un par de transiciones. Separarlo en nodos duplicaría código.
- `GameManager`: enum explícito con transiciones legales documentadas.
- **Enemigos y jefes (H4+): máquina por nodos**, porque ahí cada estado sí tiene
  comportamiento propio y se comparte entre 5 tipos.

### Datos, no ramas de código

Todo lo que la visión futura multiplica va en Resources: `PlayerStats` (ya),
`TrailStyle` (H2), `EnemyStats` (H4), `LevelConfig`/`WorldTheme` (H5). Añadir el
mundo 2 debe ser contenido, no reescritura.

## Números de game feel medidos (no supuestos)

`resources/player_stats_default.tres`, verificados por
`tests/gamefeel_probe.tscn`:

| Parámetro | Valor | Nota |
|---|---|---|
| Velocidad horizontal | 110 px/s | medida exacta |
| Aceleración / fricción suelo | 900 / 1200 px/s² | |
| Aceleración / fricción aire | 700 / 400 px/s² | fricción aérea baja: conserva inercia |
| Multiplicador de giro | 2,2 | giros nítidos, sabor arcade |
| Gravedad subida / bajada | 1300 / 1600 px/s² | la caída pesa más |
| Velocidad máx. de caída | 520 px/s | |
| `jump_height` nominal | **40 px** | ⚠️ no 44 |
| Altura de salto **efectiva** | **43,85 px** | el apex hang añade ~4 px |
| Corte de salto | ×0,45 → 22 px | altura variable |
| Coyote time | 90 ms | verificado, y verificado que caduca |
| Jump buffering | 120 ms | |
| Apex hang | 60 ms a ×0,3 de gravedad | |

**Regla de diseño de niveles derivada de esto:** 1 y 2 tiles de altura (16 y
32 px) son alcanzables de un salto; **3 tiles (48 px) no lo son nunca**. Ese
margen de 4 px es el que obliga a usar senderos, y es la razón de que
`jump_height` esté en 40 y no en 44. Si se toca el apex hang, hay que volver a
pasar la sonda: si la altura efectiva se acerca a 48, agarrarse a los muros de 3
tiles se vuelve aleatorio y el juego se siente arbitrario.

## Senderos (H2) — la mecánica central

`resources/trail_stats_default.tres` (comportamiento) y
`resources/trail_style_crystal.tres` (apariencia). Están separados a propósito:
el balance es igual en todos los mundos y lo modifican los potenciadores en
tiempo de ejecución; la apariencia cambia por mundo. Añadir el sendero de hielo o
de raíces (§6.5) es crear un `.tres`, no tocar código.

| Parámetro | Valor | Verificado |
|---|---|---|
| Segmentos por arco | 6 × 8 px = 48 px (3 tiles) | sí |
| Altura del vértice | 26 px nominal → **25 px medidos** sobre los pies | sí |
| Vértice alcanzable de un salto | 29 px < 44 px | sí |
| Vida | 2,5 s, con 0,4 s de parpadeo acelerado | sí |
| Formación | 0,12 s, daña lo que toca durante ese tiempo | sí |
| Máximo simultáneo | 3 (ampliable a 5 y 7 con potenciadores) | sí |
| Cooldown | 240 ms | sí |
| Cascada del colapso | 45 ms entre segmentos, caída a 440 px/s | sí |
| Multiplicador | x1, x2, x4, x8, x16 | sí |
| Slow motion | a partir de 4 eslabones, ×0,35 durante 0,22 s | sí |

### Decisiones de implementación

**El arco es una media onda seno**, no un semicírculo: sube hasta el vértice y
vuelve a bajar sin llegar al nivel de partida. Así el vértice queda 25 px por
encima de los pies y encadenar senderos en el aire gana altura, que es la técnica
avanzada y el techo de habilidad del juego (§6.2).

**El rebote y el recorte son lo mismo.** Si un segmento fuese a caer dentro de
geometría sólida, se invierte la dirección horizontal y el arco continúa hacia el
otro lado conservando su perfil vertical. Si tampoco cabe, el arco se corta ahí.
Nunca se genera un segmento dentro de una pared ni al otro lado de ella, y con
una sola regla se cumplen §6.2 (recorte) y §6.4 (rebote).

**El daño solo está activo en dos momentos:** mientras el sendero se forma y
mientras un segmento cae tras un colapso. Si estuviese siempre activo, un enemigo
que caminase contra un sendero moriría solo, y el sendero es una plataforma, no
una trampa pasiva.

**Superar el máximo simultáneo expulsa el sendero más antiguo** en lugar de negar
la invocación. Negarla haría que el botón pareciese no responder, y eso se siente
como un bug aunque sea intencionado.

**El colapso cascadea desde el segmento que pisas hacia fuera**, en ambos
sentidos. Empezar siempre por el índice 0 se leería como un borrado de izquierda
a derecha; salir desde donde pisas se lee como un pisotón.

**`Trail` es `RefCounted`, no `Node`.** Los segmentos ya son nodos del pool;
añadir un nodo contenedor por sendero significaría crear y destruir nodos
constantemente, justo lo que §8 prohíbe. El pool preasigna 72 segmentos
(7 senderos × 6 segmentos + margen para los que caen) y se recicla por
visibilidad, sin instanciación en caliente.

### Muñecos de prueba

`scenes/enemies/training_dummy.tscn` **no es un enemigo**: es un blanco estático
sin IA que existe porque §6.3 dice que el hito no está cerrado hasta que
derrumbar sea placentero, y eso no se puede juzgar sin algo que romper. Los 5
enemigos reales llegan en H4 con máquina de estados por nodos. Está en la capa
`enemy` y por tanto también mata al jugador al tocarlo, lo cual verifica de paso
que la hurtbox funciona.

## Controles táctiles (H3)

La regla que hace que todo lo demás funcione: **en `TouchControls` no hay lógica
de juego**. Los toques se traducen a acciones del InputMap con
`Input.action_press()`, así que el jugador, los enemigos y los senderos no saben
si el input viene de un dedo, de un teclado o de un mando. Cambiar los controles
nunca puede romper el gameplay, y por eso H3 no ha tocado ni una línea de
`player.gd`.

| Elemento | Decisión |
|---|---|
| Joystick | flotante, aparece donde toca el pulgar, **solo eje horizontal** |
| Deadzone | 8 %, con la fuerza reescalada fuera de ella para que no salte de 0 a 0,08 |
| Respuesta | lineal, sin aceleración artificial |
| Botones | radio 16 px de viewport ≈ 190 px reales a 1080p, muy por encima de los 56 dp exigidos |
| Zona táctil | 7 px mayor que el gráfico: se acierta sin mirar |
| Disposición | movimiento a la izquierda por defecto; el conmutador intercambia **los dos lados enteros** |
| Área segura | obligatoria, calculada solo en móvil (en escritorio `get_display_safe_area()` devuelve la pantalla, no la ventana) |
| Borde inferior | 5 px reservados: en Android son gestos del sistema (§5.5) |

### Tres detalles que no son obvios

**La pausa se consulta por polling en `GameManager`, no con `_unhandled_input` en
el nivel.** `Input.action_press()` NO genera un `InputEvent`: solo cambia el
estado de la acción. Un `_unhandled_input` jamás vería el botón de pausa de la
pantalla. Consultando la acción, teclado, mando y táctil funcionan con un solo
camino de código.

**La liberación de las acciones se aplaza un frame.** Un toque puede empezar y
acabar entre dos frames de física; si se soltase la acción de inmediato,
`is_action_just_pressed()` podría no verla nunca y el jugador percibiría que "el
botón no responde a veces". Ese es exactamente el tipo de fallo que hunde las
reseñas, y es invisible en el escritorio.

**Al perder el foco se suelta todo.** Volver de una llamada entrante con el
movimiento enganchado deja al personaje corriendo solo contra una pared (§13).

### Derrumbar en táctil: botón contextual

§6.3 pide abajo + acción. En táctil no hay "abajo", porque el joystick es solo
horizontal por diseño. Se resuelve con un **botón que aparece solo cuando estás de
pie sobre tu propio sendero**: descubrible, sin conflictos, y enseña la mecánica al
aparecer. Teclado y mando conservan abajo + acción.

## Enemigos (H4)

Aquí sí se usa **máquina de estados por nodos** (`StateNode` + `StateMachine`),
al contrario que en el jugador. El motivo es concreto: cada estado de un enemigo
tiene comportamiento propio y los estados **se reparten entre tipos**. `Patrol` y
`Fall` los comparten los terrestres; `Telegraph` lo compartirán el hongo y el
jefe. Con un enum por enemigo eso serían copias.

Se llama `StateNode` y no `State` porque `State` colisiona con los `enum State`
que ya usan `Player` y `Trail`, y una clase global gana a un enum local.

| Enemigo | Estados | Comportamiento |
|---|---|---|
| Babosa eléctrica | Patrol, Fall | patrulla lenta, **se despeña por los bordes a propósito**, deja un charco eléctrico 1 s al morir |
| Murciélago mecánico | Fly | vuelo sinusoidal determinista, ignora el suelo por completo |
| Hongo explosivo | Watch, Telegraph, Explode | estático; 500 ms de telegrafía y explosión en radio |

### Decisiones que importan

**Los enemigos no se instancian ni se liberan.** Al morir se oculta el sprite y
se desactiva la hitbox; al reaparecer el jugador vuelven todos a su sitio, como
en cualquier arcade clásico. Si no volviesen, morir dejaría el nivel vacío y
trivial. Cero instanciación en caliente (§8).

**El radio de aviso (46 px) es mayor que el de daño (34 px).** No es casual:
quedarse en el borde de la detección avisa pero no mata. Es lo que §6.9 exige, que
el jugador muera por su decisión y no por su ignorancia.

**La telegrafía no se cancela si el jugador se aleja.** Una amenaza que se
desactiva sola enseña a ignorarla. Y como el hongo se consume al explotar,
provocar la explosión desde lejos es una forma legítima de abrir el paso.

**El vuelo del murciélago se impone, no se integra:** la `y` se calcula desde su
altura de partida en lugar de acumular velocidad, así la trayectoria no deriva y
se puede aprender de memoria. Un volador impredecible en un plataformas de
precisión produce muertes que se sienten injustas.

## Marea ascendente (§6.6)

6 px/s, +25 % en el último tercio, mata al contacto, e **indicador permanente en
el borde inferior del HUD** incluso cuando la marea está fuera de cámara.

Va **desactivada** en el nivel 1, y eso es deliberado: §6.6 dice que no debe
existir en los tramos de exploración horizontal, para que el ritmo alterne
tensión y respiro. Un juego que va siempre con prisa cansa en diez minutos. Se
activará en los niveles de escalada de H6.

## Niveles como datos (H5)

Hay **una** escena `Level` y **N** configuraciones `LevelConfig`. El mapa es
texto ASCII dentro del recurso, y el pintor lo vuelca en un `TileMapLayer` real,
así que la colisión y el rendimiento son los del motor.

Puede parecer poco sofisticado al lado de pintar tiles en el editor, pero para
este proyecto gana por tres razones concretas: un nivel se revisa de un vistazo,
cabe en un diff de git legible, y los 8 niveles de H6 son 8 archivos de texto en
lugar de 8 escenas que mantener. Añadir el nivel 2 es escribir un `.tres`.

```
.  vacío      #  tierra (la superficie se vuelve hierba sola)   S  piedra
=  one-way    P  jugador    C  checkpoint    G  meta    f  fragmento
1-7 cristales de color en orden cromático    s babosa   b murciélago   m hongo
```

Las entidades que se apoyan en el suelo se colocan con los **pies** en el borde
inferior de su celda; las que flotan, **centradas**. Así el mapa se lee igual que
se juega.

**El mapa del nivel 1 no se escribió a mano.** Contar columnas en una rejilla de
86×20 es una fuente segura de errores, así que se genera desde una especificación
de "columna: contenido" que además valida que nada se pise, que haya exactamente
un spawn y una meta, y que estén los 7 cristales. El script vive en el
scratchpad; el resultado versionado es el `.tres`.

## HUD: disciplina, no pereza

§7 es explícito: vidas, fragmentos, multiplicador de cadena e indicador de marea.
**Nada más.** Se respeta al pie de la letra y cuesta: la tentación de añadir
puntuación y cronómetro es enorme. Pero la pantalla mide 320x180 y cada elemento
se come terreno de juego. La puntuación y el tiempo salen en la pantalla de
resultados, que es donde el jugador de verdad los mira.

## El mundo Bosque (H6)

8 niveles más la arena del jefe. Un modificador nuevo por nivel y **nunca dos a
la vez**, como exige §6.9 — y hay una comprobación automática que lo vigila:

| Nivel | Nombre | Introduce |
|---|---|---|
| 1 | Claro del bosque | nada nuevo: saltar y descubrir el sendero |
| 2 | Sendas de viento | viento lateral (70 px/s²) |
| 3 | Rocío helado | hielo (fricción ×0,25) |
| 4 | Copas ligeras | gravedad reducida (×0,62) |
| 5 | Marea de savia | marea ascendente (nivel de escalada) |
| 6 | Bosque profundo | oscuridad + luz propia |
| 7 | Puentes vivos | plataformas móviles |
| 8 | Guarida del claro | enemigos rápidos (×1,5) |
| 9 | El caparazón antiguo | arena del jefe, sin scroll |

Cada nivel de recorrido lleva los **7 cristales de color**, una **sala oculta**
con bonus, y al menos un coleccionable colocado donde solo se llega invocando un
sendero.

### Los mapas no se escriben a mano

Los 9 mapas se generan desde una especificación de "columna: contenido" que
valida antes de escribir: que nada se pise, que haya exactamente una aparición y
una meta, que estén los 7 cristales, que la sala secreta tenga muro y bonus, y
que **ninguna entidad que se apoya en el suelo haya quedado flotando**. Esa última
comprobación cazó tres checkpoints colocados sobre un hueco.

La sala oculta usa un patrón fijo: techo de 5 tiles, muro secreto de 2 de alto,
bonus dentro y pared al otro lado. El hueco mide 2 tiles porque es lo mínimo en
lo que cabe el jugador (20 px), y está sellado por arriba para que no se pueda
saltar por encima. Solo se entra cuando los 7 cristales en orden cromático
apagan la capa de muros secretos.

## Los 5 enemigos del MVP

| Enemigo | Estados | Lo que aporta |
|---|---|---|
| Babosa eléctrica | Patrol, Fall | se despeña por los bordes; charco eléctrico 1 s |
| Murciélago mecánico | Fly | vuelo sinusoidal determinista, ignora el suelo |
| Hongo explosivo | Watch, Telegraph, Explode | 500 ms de aviso; se consume al explotar |
| Insecto trepador | Climb | repta por suelo, paredes y techos |
| Planta carnívora | Watch, Aim, Shoot | proyectil telegrafiado desde posición fija |

El trepador es el único que **no** usa `move_and_slide`: calcula su posición a
mano con un seguidor de pared de cuatro orientaciones cardinales. Con gravedad y
suelo se despegaría en la primera esquina, y con ángulos libres el sprite de pixel
art quedaría hecho papilla.

La planta lleva sus 3 proyectiles como hijos apagados. Es el mismo patrón que el
charco de la babosa y la explosión del hongo, repetido a propósito: **ningún
enemigo instancia nada durante la partida**, y cada uno lleva encima lo que
necesita, así que se puede soltar en un nivel sin depender de ningún sistema
global.

## El jefe (§6.8)

Tortuga gigante, arena de una pantalla sin scroll, 12 impactos, 3 fases.

Lo que la convierte en un jefe y no en un saco de vida: **solo la daña un
segmento de sendero que esté CAYENDO, y solo con el caparazón abierto**. Formar
arcos encima no hace nada. Así el jefe obliga a usar el colapso, que es la
mecánica central del juego llevada al extremo.

Para no ensuciar el sistema de senderos con casos especiales, el contrato se
amplió con un segundo método: quien reciba el impacto puede exponer
`hit_by_trail(segment) -> bool` en lugar de `kill()`, y decide él si el golpe
cuenta. `TrailSystem` sigue sin saber qué es un jefe.

El patrón es **determinista**: Caminar → (Embestida en ciclos alternos desde la
fase 2) → Caparazón → Vulnerable. Lo que cambia por fase es el ritmo, no el
orden. Un jefe que ordena sus ataques al azar no se puede aprender, y §6.9 dice
que el jugador debe morir por su decisión.

## Los 4 potenciadores (§6.11)

Sendero más largo (+3 segmentos), sendero extra (+2 simultáneos), velocidad
(×1,35) y escudo de un golpe. Todos temporales, ninguno comprable, ninguno
permanente.

Se aplican como **modificadores** sobre el jugador y el sistema de senderos,
nunca escribiendo en sus Resources. Un Resource es compartido: si un potenciador
modificase `TrailStats`, el cambio sobreviviría a la partida y hasta se guardaría
en disco al afinar con F3+F5.

El escudo da 0,9 s de invulnerabilidad al consumirse. Sin esa gracia, el mismo
peligro volvería a golpear en el frame siguiente y el potenciador no habría
servido para nada.

## Interfaz (H7)

**Dos escenas de nivel superior en todo el juego**: título y nivel. Todo lo demás
—selección de nivel, opciones, récords, créditos, pausa y resultados— son capas
que se muestran y se ocultan. Navegar entre menús no recarga nada, y eso importa
en un móvil de gama baja donde cada `change_scene` cuesta.

| Pantalla | Dónde vive | Notas |
|---|---|---|
| Título | escena propia | hospeda las cuatro pantallas del menú |
| Selección de nivel | capa del título | desbloqueo por orden, leído del save |
| Opciones | capa del título Y del nivel | **una sola implementación** para los dos caminos |
| Récords | capa del título | tiempo, cadena, puntos y secreto por nivel |
| Créditos | capa del título | aviso MIT de Godot, obligatorio |
| Pausa | capa del nivel | |
| Resultados | capa del nivel | |

`MenuScreen` es la base de las siete: cada pantalla solo declara sus filas, y el
marco, el tema, el sonido, el foco inicial y el botón de volver los pone la base.
Antes de H7 cada panel se construía su propio `Theme` y sus propios `StyleBox`:
con siete pantallas eso serían siete sitios donde olvidar un cambio de color.

**La navegación con mando y teclado sale gratis.** Se apoya en el foco nativo de
Godot: botones dentro de un `VBoxContainer` resuelven solos sus vecinos, así que
arriba/abajo y el stick funcionan sin escribir gestión de foco. Lo único que hay
que poner de nuestra parte es un `focus` StyleBox visible —sin marca de foco esa
navegación es inservible— y dar el foco al primer botón al abrir.

### Tres decisiones de UI

**Sin sliders.** Un slider de 8 px de alto es imposible de usar con el pulgar. Los
valores se ajustan con dos botones grandes, que además son exactos.

**Las opciones están paginadas** (Audio / Controles / Accesibilidad / Idioma).
A 320x180 no caben veinte filas, y dividir es mejor que hacer scroll con el pulgar
sobre filas de 13 px.

**No hay botón de salir en móvil.** En Android se sale con el gesto del sistema, y
una app que se cierra sola desde un menú es motivo de rechazo en la revisión.

## Audio (H7)

30 efectos, 3 temas y 2 jingles, todos sintetizados por script. Ni un sample de
terceros (§2).

- **Efectos en WAV**, como pide §7: un OGG hay que descomprimir antes de sonar, y
  en una cadena de 7 eslabones eso se nota.
- **Un solo archivo para la cadena.** Los 7 tonos ascendentes de §6.3 se consiguen
  con `pitch_scale`, no con 7 archivos.
- **El bucle de la música se activa en tiempo de ejecución**, no editando tres
  `.import` a mano.
- **Ducking en el jefe** (§7): cada impacto baja la música un instante para que el
  golpe se oiga por encima del tema.
- **La música la pide quien sabe qué pasa** —el nivel, el título—, no el
  AudioManager. Aquí no se decide nada de diseño.

La música va en WAV y no en OGG por falta de codificador en el pipeline actual;
está anotado en `docs/ASSET_LICENSES.md` como deuda a pagar con la música
definitiva.

## Pulido (H8)

Cuatro cosas, y las cuatro comparten una propiedad incómoda: **cuando fallan no dan
error, solo hacen que el juego parezca roto**. Un efecto que no sale, un aviso que
aparece cuando no debe, un fundido que se queda a medias en negro. Por eso H8 tiene
su propia sonda de 84 comprobaciones y no se dio por bueno mirando la pantalla.

### Efectos: un pool alimentado solo por señales

`FxPool` (`scripts/gameplay/fx_pool.gd`) es un nodo del nivel que escucha **doce
señales del EventBus** y no expone ninguna API a nadie. Ni el jugador, ni las
recogidas, ni el jefe saben que existe.

Eso no es elegancia gratuita, es lo que permitió añadir todo el pulido de H8 **sin
tocar una línea de lógica de juego**, y lo que permitiría quitarlo sin romper nada.
La prueba está en el diff: `player.gd`, `trail_system.gd` y los enemigos no cambian.

- **Dos pools de 16** `FxSprite` cada uno (polvo y destellos), creados al arrancar.
  La sonda dispara 200 efectos seguidos —muchos más de los que caben— y comprueba
  que el nodo **no gana ni un hijo**. Cuando el pool se agota se roba la entrada más
  antigua: un efecto cortado no se nota, uno que falta sí.
- **El polvo de carrera no viene de una señal.** No existe la señal «sigo
  corriendo», y crearla solo para esto sería ensuciar el bus; se lee el estado del
  jugador dentro de `FxPool._process`, que es el único sitio donde da igual.
- **El polvo del aterrizaje tiene umbral** (130 px/s) y escala con la velocidad de
  caída hasta 420 px/s. Sin umbral, cada saltito levantaría polvo y en dos minutos
  sería ruido de fondo que ya no comunica nada.
- **Dos nubes, no una.** Una sola nube centrada parece un impacto; dos abriéndose a
  los lados parecen polvo desplazado, que es lo que hace un aterrizaje de verdad.
- **El tinte de los cristales se deriva del índice cromático** con
  `Color.from_hsv(i / 7)`, no de una copia de la paleta. Una paleta duplicada es una
  paleta que se desincroniza.
- **`DUST_LIFT = -3`**: el disco del sprite está en la parte baja de su fotograma de
  8×8, así que sin ese ajuste la nube sale medio enterrada en el borde del suelo. No
  se veía a tamaño real; se vio ampliando una captura ×6.

### Fogonazos: ajuste de accesibilidad propio, separado del temblor

`Settings.flash_intensity` es un ajuste **independiente** de `screen_shake`. Es
tentador juntarlos en un solo «reducir efectos», pero el mareo por movimiento y la
fotosensibilidad son problemas distintos: quien necesita apagar uno no tiene por qué
perder la respuesta visual del otro.

El fogonazo va en su propia `CanvasLayer` en la capa **20**, por debajo del HUD
(capa 80) a propósito: un fogonazo que borre las vidas y el indicador de marea deja
al jugador ciego justo en el momento más intenso. Y nunca pasa de **0,6 de alfa**:
un blanco total tapa la acción y en un móvil al sol es desagradable.

### Transiciones: el fundido vive en GameManager

`change_scene_faded()` está en `GameManager` y no en un autoload nuevo porque tiene
que **sobrevivir al cambio de escena**, y §8 pide autoloads mínimos y justificados.
Este nodo ya es el dueño del flujo de juego.

- El tween usa `set_ignore_time_scale(true)`. Sin eso, un fundido disparado durante
  un *slow motion* o con el árbol pausado se quedaría a medias en negro, y el juego
  parecería colgado. Es el fallo más caro de esta milestone porque **se confunde con
  un cuelgue de verdad**.
- **Guarda de reentrada** (`_changing_scene`): dos toques rápidos en «reintentar»
  encadenaban dos cambios de escena, y el segundo cargaba sobre una escena a medio
  construir.
- 0,26 s. Más de 0,4 s en un móvil se percibe como que la app se ha quedado pensando.

### Reiniciar recarga la escena, y por eso hay que recordar QUÉ nivel era

Antes de H8, `Level._restart()` restauraba a mano cada recogida, cada plataforma y
el jefe. Ahora recarga la escena: es más corto, más fiable y no deja estado viejo
escondido en ningún rincón.

Pero eso abrió un agujero real: la escena `Level` carga su configuración **por
defecto** (nivel 1) si nadie le dice otra cosa, así que reiniciar el nivel 5 te
habría dejado en el 1. `GameManager.get_current_level_config()` existe como función
aparte precisamente para poder comprobarlo desde la sonda sin provocar un cambio de
escena, y hay una comprobación dedicada a ese fallo.

El gym no está en la secuencia: allí el reinicio recarga la escena actual.

### Tutorial integrado (§6.4): sin una sola palabra

`HintZone` es un `Area2D` que muestra el icono del botón que hay que pulsar,
flotando y latiendo, y **desaparece para siempre** en cuanto haces la mecánica una
vez. El progreso vive en `save.json` bajo `tutorial`, así que cerrar la app no
resucita el aviso.

Sin texto a propósito, y no por ahorrar traducciones: un cartel con instrucciones
tapa la pantalla, hay que leerlo con el pulgar encima, y no funciona con quien no
lee. El icono del botón dice lo mismo en todos los idiomas.

- **El latido es lo que distingue un aviso de un adorno.** Lo estático se ignora; lo
  que pulsa se mira. Y el icono se redondea a píxel entero, porque a 320×180 con
  escalado entero medio píxel de desplazamiento se ve como un temblor.
- **Se aprende con la primera vez, esté donde esté.** La zona no comprueba que hayas
  hecho la mecánica dentro de ella: si la descubriste por tu cuenta antes de llegar,
  el aviso ya no tiene nada que enseñarte.
- **Si ya está aprendida, la zona ni se procesa**: se libera en su propio `_ready`.
  Nueve niveles con zonas inertes gastando un `_process` cada frame no tiene sentido.

Dónde se colocan, y por qué exactamente ahí (§6.4: *donde no puedes morir*):

| Símbolo | Sitio en el nivel 1 | Motivo |
|---|---|---|
| `h` (sendero) | En el suelo antes del muro de 3 tiles de c24-c25, celda **(22, 15)** | Suelo firme, cero enemigos en la zona, y el muro es **la altura que el salto no alcanza por diseño**: la mecánica no es opcional, es la única salida. **Estuvo en (10,15) y era un error:** esa celda está dentro de la habitación secreta, sellada hasta resolver el secreto cromático, así que el aviso que enseña la mecánica central era invisible hasta el final de la partida |
| `H` (derrumbe) | Sobre la hendidura de la babosa, celda (48, 15) | La babosa está **por debajo** de la superficie por la que caminas, así que puedes quedarte arriba mirándola sin que te toque |

La sonda comprueba las dos cosas leyendo el mapa: que la zona del sendero **no
tiene ningún enemigo** en 3 celdas a la redonda y sí un muro de 3 tiles al lado, y
que la del derrumbe **sí tiene** un enemigo cerca —sin enemigo no hay nada que
enseñar— y se llega a ella por suelo firme.

### Contrarreloj (§9)

Es el mismo mapa jugado con el reloj a la vista. No cambia el nivel: cambia el HUD y
los resultados.

- **El reloj es la única excepción a la disciplina del HUD**, y es su confirmación,
  no una grieta: en ese modo el reloj no es información de apoyo, es el objetivo del
  que juega, y esconderlo haría el modo injugable. Fuera del contrarreloj ni se
  muestra ni se actualiza.
- **Interruptor de pantalla, no ajuste persistente.** Si se guardase, alguien lo
  activaría una vez y meses después no entendería por qué le sale un reloj.
- **Se crea al final de la lista y se mueve arriba** con `move_child(row, 0)`: hay
  que verlo *antes* de elegir el nivel, pero el foco inicial tiene que quedarse en el
  primer nivel, que es lo que el jugador viene a pulsar.
- **Pasado el objetivo el reloj se tiñe de ámbar**, no hay cuenta atrás. Una cuenta
  atrás mentiría: el nivel no termina al llegar a cero, solo se pierde el récord.
- Un único `UiTheme.format_time()` para todo el juego. Hasta H8 había **dos**
  implementaciones del mismo formato, que es como se acaba comparando récords que no
  coinciden con lo que marcaba el reloj.

## Tanda CT — los ocho arreglos de la primera pasada de pruebas

Lista tal como llegó, con lo que resultó ser cada cosa. Dos de los ocho no eran lo
que parecían, y eso es lo interesante.

### CT01 — «el personaje va muy rápido, ¿sensibilidad muy alta?»

Lo primero fue **medir**, y la medición cambió el arreglo. Alcance horizontal de un
salto completo con carrerilla, en el gym:

| `move_speed` | Alcance | Foso de 3 tiles (48 px) |
|---|---|---|
| 110 (original) | 60,5 px | 12,5 px de margen |
| 104 | 57,2 px | 9,2 px |
| 98 | 53,9 px | 5,9 px — justo |
| 92 | 50,6 px | 2,6 px — un error de 2 frames y caes |
| 86 | 47,3 px | **no cruza** |

O sea: **la geometría ya diseñada consume casi toda la velocidad**. Por debajo de
~100 px/s el foso del nivel 1 deja de ser cruzable y el nivel se vuelve imposible,
sin que nada avise. Así que bajar la velocidad no era la vía.

Lo que se hizo:
- `move_speed` 110 → **104** (la mayor bajada que deja margen decente) y
  `acceleration` 900 → **760** (arranque menos nervioso, cuesta 2 px de pista).
- **Y lo que de verdad arregla la sensación:** `Settings.joystick_curve`, exponente
  1,7 sobre la fuerza del joystick. A media inclinación pide un 26 % de velocidad en
  vez del 50 %, así que se puede caminar despacio hasta un borde; y al final del
  recorrido sigue dando el 100 %, así que el techo no baja. Con 1,0 se recupera la
  respuesta lineal que pedía §5.1.
- `joystick_travel` configurable: cuánto dedo hay que recorrer para llegar al tope.

La sonda no comprueba que la velocidad valga 104. Comprueba que **con la velocidad
que haya se siga cruzando el foso**. Fijar el número habría dejado pasar el fallo de
verdad.

### CT02 — el escudo salvaba de caerse al vacío y bloqueaba al personaje

El fallo, entero: el vacío bajo el nivel y la marea están en la **misma capa de
física** que los peligros de los enemigos, porque para la hurtbox del jugador son lo
mismo, un área que mata. Así que el escudo se comía la muerte por caída, el rebote de
140 px/s no bastaba para volver al nivel, y a partir de ahí la invulnerabilidad de
0,9 s hacía que `die()` saliera sin hacer nada en cada frame. **El jugador se quedaba
vivo, cayendo para siempre, sin control.**

Arreglo: las zonas letales se marcan con el grupo `lethal_zone` (y la del vacío
además con `kill_zone`), que es lo único que las distingue de un enemigo. Con eso,
`die()` reconoce dos causas —`pit` y `tide`— de las que **no protege nada**: ni el
escudo, ni la invulnerabilidad, ni el modo desarrollador. No son un golpe que puedas
encajar, son una posición de la que no hay vuelta.

La comprobación que importa no llama a `die()` a mano: **tira al jugador de verdad
por debajo del nivel con escudo puesto**. Las que llamaban a `die()` directamente
pasaban incluso con los grupos mal escritos en la escena, y el bug seguía ahí.

### CT04 — el texto de los menús salía borroso

No era la fuente: era `window/stretch/mode = "viewport"`. En ese modo **todo el
fotograma, texto incluido, se rasteriza a 320x180 y se amplía ×6**, así que las
letras salían como manchas grises por muchas fuentes que se probaran.

Cambiado a **`canvas_items`**: el pixel art se sigue escalando por entero (el
`scale_mode` sigue siendo `integer`, así que no tiembla) pero los `Control` se dibujan
a la resolución real del dispositivo. Un cambio de una línea.

Lo que hace que no rompa nada: `get_visible_rect()` **sigue devolviendo 320x180**, así
que toda la maquetación del HUD y de los menús está intacta. El efecto secundario
útil es que las capturas de QA pasan a salir a 1280x720, y por fin se puede juzgar la
tipografía en una imagen.

### CT05 — no poder pasar de nivel sin todos los cristales

Implementado, y con un interruptor en el modo desarrollador, porque endurece bastante
la curva y merece compararse jugando en lugar de decidirse a ciegas.

Dos cosas que no son opcionales para que esto sea una regla y no un bug aparente:

1. **La salida comunica que está cerrada.** Apagada, azulada, con un latido lento; al
   tocarla suena el rechazo y la cámara sacude. Un portal que no reacciona parece
   roto.
2. **El HUD dice cuántos faltan.** Es la segunda excepción a la disciplina del HUD y
   por el mismo motivo que el reloj del contrarreloj: cuando una cifra pasa de ser
   información de apoyo a ser **el requisito para terminar el nivel**, esconderla
   convierte una regla en un misterio. Con la regla apagada, el contador desaparece.

Y una salvaguarda: la regla solo aplica **si el nivel tiene cristales**. La arena del
jefe no tiene ninguno, y sin esa condición su salida quedaría cerrada para siempre y
el juego sería imposible de terminar.

### CT06 — un pulgar mueve, el otro toca

Tercer esquema, `JOY_AND_TAPS`: joystick flotante en el lado del movimiento, y en el
otro lado gestos sin botones —toque = sendero, doble toque o swipe arriba = salto,
swipe abajo = derrumbar—.

> **Marcha atrás, y merece explicarse.** Se puso como esquema **por defecto**, y eso
> fue un error: quitaba de la pantalla los botones de salto y de sendero, así que al
> arrancar no había **nada visible que pulsar** y las dos acciones principales del
> juego pasaban a depender de gestos que hay que descubrir. Quien abre el juego y no
> ve controles asume que está roto.
>
> El valor por defecto vuelve a ser **dos pulgares con botones**, y el esquema de
> gestos se queda a un toque en **Opciones → Controles**, con un selector de tres
> posiciones. Antes había un interruptor binario que dejaba el tercer esquema
> accesible solo desde el modo desarrollador, que no es donde nadie lo busca.
>
> Lección: **añadir una opción y cambiar el valor por defecto son dos decisiones
> distintas.** La primera no cuesta nada; la segunda cambia lo que ve todo el mundo en
> el primer segundo.

El reconocedor de gestos es el mismo que el del esquema de una mano; la única
diferencia es si además mueve el eje. En `JOY_AND_TAPS` no lo toca, porque de eso se
ocupa el joystick del otro pulgar.

Se mantiene el aviso honesto del doble toque: como el toque simple dispara el sendero
al levantar el dedo, un doble toque dispara **sendero y después salto**. La
alternativa sería esperar los 280 ms de la ventana antes de cada sendero, y meterle
280 ms de latencia a la acción más repetida del juego es peor. Por eso existe el
swipe arriba, que es instantáneo, y es la forma recomendada de saltar en este esquema.

Cambiar un valor por defecto **no basta**: `load_settings()` lee el valor viejo del
disco y lo pisa, así que el esquema nuevo solo habría aparecido en instalaciones
nuevas. De ahí `Settings.SCHEMA_VERSION` y una migración v1 → v2 que adopta el
esquema nuevo **solo si el guardado tenía el antiguo valor por defecto**: quien
tuviera elegido «una mano» lo conserva.

### CT07 — la caja de los menús salía a la izquierda

El panel se colocaba con `left = (320 - ancho) / 2`. Eso solo está centrado en 16:9.
Con `keep_height` la altura siempre es 180 pero **el ancho depende del móvil**: en un
20:9 la vista mide unos 400 px y el panel se quedaba ~40 px a la izquierda del centro
real. En el PC no se veía nunca, porque la ventana de desarrollo es 16:9 exacto.

Arreglado con **anclas al 0,5 y offsets simétricos**, que están centrados a cualquier
anchura y sin recalcular nada al rotar. La sonda no mide la posición a 320 de ancho
—eso pasaba *antes* del arreglo— sino que las anclas estén centradas, que es lo que lo
hace correcto en cualquier pantalla.

### CT08 — la historia de Timy

Una intro de 4 páginas con ilustración fija de 320x116, generada por script como el
resto del arte (§2: cero assets de terceros).

La historia se apoya en cosas que **ya existen en el juego** para que explique la
mecánica en lugar de ser un adorno pegado por delante: los siete cristales son los
siete fragmentos del Prisma (§6.10), la marea negra es la de §6.6, y la Cáscara
Antigua es la tortuga del nivel 9. Y el poder de Timy es literalmente la mecánica
central: cantarle a la luz hasta volverla sólida, subir por ella y dejarla caer.

Se muestra una vez al empezar partida nueva, con la marca en el save, y queda como
fila del título para volver a verla. **Saltable desde la primera página**: una intro
obligatoria es la forma más rápida de que alguien desinstale.

Aquí se rellenó por fin `[[NOMBRE_PROTA]]`: el protagonista es **Timy**, y a quien
hay que rescatar es a su hermana **Nia**.

## Modo desarrollador

Documentado aparte, en **[DEV_MODE.md](DEV_MODE.md)**, incluido el código de acceso.

Lo que importa para la arquitectura:

- Es un **autoload** (`DevTools`) y §8 pide que sean mínimos, así que la
  justificación: los overrides tienen que sobrevivir a los cambios de escena, se
  aplican sobre los recursos de balance compartidos antes de que exista el primer
  nivel, y el estado de desbloqueo no puede vivir en una pantalla que se destruye.
- **Edita los MISMOS recursos** que usa el juego (`load()` de la misma ruta devuelve
  la instancia cacheada), así que un cambio se nota en el frame siguiente sin
  reiniciar. La sonda comprueba justo eso: que `player.stats == DevTools.player_stats`.
- **La pantalla se genera desde una tabla** (`PLAYER_FIELDS`, `TRAIL_FIELDS`). Añadir
  un valor calibrable es añadir una línea a la tabla, no tocar la interfaz: es lo que
  evita que las dos listas se desincronicen.
- Guarda en **`user://dev.cfg`**, aparte, porque en Android `res://` es de solo
  lectura y no se puede escribir sobre los `.tres`.
- El código es un **pestillo, no una cerradura**, y está dicho así en el propio
  archivo. Solo evita entradas accidentales; detrás no hay nada sensible.

## Cofres: dos por nivel, y por qué

Cada nivel jugable tiene **dos** cofres (`B` en el mapa), y la diferencia entre ellos es
deliberada:

| Cofre | Dónde | Cuándo se abre |
|---|---|---|
| **Del secreto** | Dentro de la habitación oculta, tras un muro `X` | Solo al resolver el secreto cromático (§6.10) |
| **Accesible** | En el camino normal, apoyado en suelo firme y lejos del inicio | Siempre |

Hasta la tanda CT solo existía el primero, en los ocho niveles. Y eso hacía que **el
tipo de recogida «cofre» no existiera en una partida normal**: los ves detrás de un muro
desde el primer nivel y nunca puedes abrir ninguno, porque para eso hay que resolver el
secreto entero. El muro secreto se distingue a la vista —ladrillo rojizo frente al suelo
naranja—, así que la promesa está bien planteada; lo que faltaba era que hubiera cofres
que sí se pudieran abrir mientras juegas.

Los sitios del cofre accesible no se eligieron a ojo: salen del mismo análisis de
accesibilidad que la comprobación, exigiendo región conectada al punto de aparición,
suelo sólido debajo, hueco libre encima, ningún enemigo a 3 celdas y al menos 12 celdas
de distancia del inicio, para que sea algo que se encuentra y no algo que se tropieza.

### La comprobación que faltaba desde el principio

Ninguna sonda medía **si se puede llegar** a las cosas. Se medía que estuvieran en suelo
firme, que no tuvieran enemigos al lado, que hubiera los siete cristales, que los mapas
tuvieran filas uniformes… todo cierto y todo compatible con estar dentro de una caja
cerrada. Ahora hay un relleno por inundación desde el punto de aparición, en dos
pasadas: con los muros secretos sólidos y con ellos abiertos. La primera distingue
«secreto» de «sellado»; la segunda no admite excusas — si algo no se alcanza con los
secretos abiertos, no se alcanza nunca.

## Separación MVP / POST

**MVP:** 1 mundo (Bosque), 8 niveles, 1 jefe, 5 enemigos, 4 potenciadores, 1
personaje, controles táctiles excelentes, guardado atómico, audio, ES/EN,
récords locales, contrarreloj.

**POST (diseñado, no programado):** mundos 4-8, jefes 4-8, mascotas, pase
de temporada, desafíos diarios/semanales, ranking mundial, backend, portales y
curvatura de senderos, doble salto, congelación e imán. La publicidad básica ya
forma parte de v40; ampliar formatos o frecuencia requiere una decisión nueva.

Si aparece la tentación de adelantar algo de POST antes de cerrar el H9, la
respuesta es no. La arquitectura ya está preparada para que quepa después.
