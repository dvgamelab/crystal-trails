# Renovación visual del mundo de hielo

Rama de trabajo: `feature/ice-world-visual-overhaul`

Fecha de inicio: 2026-08-06

Motor: Godot 4.7 stable, GDScript, renderizador GL Compatibility

## Diagnóstico inicial

El mundo de hielo ya es funcional y no parte de cero: contiene diez niveles, un
controlador ambiental, fricción reducida, viento, frío, hielo frágil, carámbanos,
balizas térmicas, dos enemigos propios y un jefe Yeti. La escena genérica conserva
separados el terreno con colisión y tres planos de decoración sin colisión.

El problema principal es visual y de composición:

- El atlas helado de 256×448 px mantiene el contrato técnico de 8×14 tiles de
  32×32 px, pero se genera recoloreando el atlas del bosque. Solo tres filas reciben
  motivos exclusivos del hielo. En pantalla sigue leyéndose como el mismo bloque
  azul repetido en bandas.
- El fondo `world_ice_v20.png` es una ilustración única de 1672×941 px con más de
  300 000 colores. Se escala a 640×360 con un factor no entero y, al activarse,
  deshabilita las capas de parallax y las partículas ambientales. El resultado tiene
  riqueza local, pero no profundidad dinámica y compite con el plano jugable.
- Los sprites de los enemigos helados tienen entre 1 494 y 5 991 colores, frente a
  21 del jugador principal. Sus siluetas son válidas, pero la densidad cromática y
  algunos bordes no pertenecen al mismo lenguaje de pixel art.
- Nearest, pixel snap, mipmaps desactivados y compresión lossless ya están bien
  configurados. La resolución interna es 640×360 y no se cambiará.
- No existía una paleta de hielo versionada equivalente a la paleta del bosque.

La captura inicial confirma tres defectos concretos: repetición horizontal del
sustrato, ausencia de estratos geológicos legibles y fondo monolítico de contraste
alto. Las superficies transitables, el personaje y los peligros sí son legibles, por
lo que deben conservarse como invariantes.

## Estructura encontrada

- Escena inicial: `scenes/ui/title_screen.tscn`.
- Escena única de juego: `scenes/levels/level.tscn`.
- Secuencia del hielo: `resources/levels/world_ice.tres`.
- Configuraciones: `resources/levels/ice_01.tres` a `ice_10.tres`.
- TileSet: `assets/tilesets/ice_tileset.tres`, atlas de 32×32 px, source ID 0.
- Pintado/autotiling: reglas de vecindad deterministas en
  `scripts/gameplay/level.gd`; no usa Terrain Sets nativos porque el proyecto ya
  dispone de un sistema equivalente con semillas reproducibles.
- Capas: `Tiles` (colisión), `BackDecorTiles`, `DecorTiles` y
  `FrontDecorTiles` (sin colisión), más fondo, entidades y efectos.
- Jugador: `scripts/gameplay/player.gd`, `CharacterBody2D`, sprite nativo
  32×32 px dentro de una hoja de 256×64 px.
- Cámara: `scripts/gameplay/game_camera.gd`.
- Fondo: `scripts/gameplay/parallax_sky.gd`.
- Calidad: presets Low/Medium/High/Ultra en
  `scripts/core/video_settings.gd`, con recorte de partículas, luces, sombras y
  capas de parallax.
- Control ambiental: `scripts/gameplay/world2/ice_world_controller.gd`.
- Enemigos: clase base `Enemy`, `EnemyStats` y máquina de estados reutilizable.
- Controles táctiles: `scripts/ui/touch_controls.gd`, CanvasLayer 90 y mismo
  `InputMap` que teclado/mando.

## Línea base y riesgos

La sonda `tests/world2_probe.tscn` completó 86 comprobaciones con 0 fallos. Godot
informó al salir de seis instancias y tres recursos retenidos; son avisos de limpieza
ya presentes en la línea base y no errores de ejecución del nivel.

Riesgos identificados:

1. El atlas es un contrato implícito: `level.gd` depende de coordenadas concretas.
   La renovación conservará source ID, tamaño y semántica de las primeras 14 filas.
2. El arte visual nunca debe alterar los polígonos de colisión. Los nuevos adornos
   irán solo en las tres capas con `collision_enabled = false`.
3. Un nodo `_process` por bloque sería demasiado costoso. Las variaciones estáticas
   se resolverán al cargar el nivel; la atmósfera usará pools pequeños.
4. Los tres cuerpos enemigos propios del hielo heredan por omisión la capa física de
   mundo. Esto puede hacer que el jugador y el sendero los traten como terreno.
5. Un release táctil puede perderse cuando se abre un modal y dejar una acción
   virtual pulsada. Se corregirá sin cambiar tamaño ni posición de controles.
6. Añadir luces por cristal multiplicaría el fill rate. La iluminación decorativa
   será horneada o agrupada y respetará el preset de calidad.
7. El fondo actual no puede convertirse directamente en parallax sin separar planos;
   se crearán capas nuevas a resolución nativa y menor contraste.

## Decisiones artísticas

- Paleta limitada de azul noche, azul glaciar, cian, blanco frío, pizarra y violeta
  raro. El violeta se reserva para cámaras profundas y puntos de interés.
- Cinco familias geológicas: nieve, hielo superficial, hielo profundo, roca congelada
  y cavidad cristalina.
- Superficie superior limpia; detalle concentrado dentro del terreno, en cavidades,
  laterales y puntos de interés.
- Vetas conectadas entre tiles, no cristales aislados distribuidos al azar.
- Ruinas y objetos atrapados con baja frecuencia y menor contraste que pickups,
  enemigos, peligros y puerta de salida.
- Bordes duros y paleta indexable; sin blur, antialiasing ni reescalado del atlas.

La referencia conceptual se generó con la herramienta integrada de imágenes y se
conserva en `assets/concepts/world2_overhaul/ice_world_visual_reference.png`. Se usa
solo para composición, materiales y jerarquía; no se integra como textura de juego.
El prompt final fue:

> Evolucionar el mundo helado existente de Crystal Trails como un corte lateral de
> pixel art con cinco estratos: nieve irregular, hielo superficial translúcido, hielo
> profundo con vetas conectadas, roca congelada y cámaras violetas raras; integrar
> cavidades, ruinas, objetos atrapados, carámbanos y mecanismos rúnicos, manteniendo
> limpia la superficie jugable, la perspectiva lateral, el módulo de 32×32 y una
> paleta nocturna limitada, sin texto, UI, blur, 3D ni bloom excesivo.

## Decisiones técnicas

- Se conserva el autotiling actual por vecindad: ya es el sistema equivalente más
  seguro y reproducible para estos mapas ASCII.
- Los recursos finales serán generados de forma determinista mediante un script
  versionado. El arte conceptual no se reescala ni se usa directamente.
- El nuevo atlas mantendrá compatibles las primeras 14 filas y añadirá filas de
  overlays sin colisión para cavidades, vetas, inclusiones, ruinas y transiciones.
- Un decorador exclusivo del bioma pintará las nuevas capas con semilla derivada del
  nivel y la celda. La geometría ASCII seguirá siendo la única fuente de colisión.
- El fondo helado se dividirá en cielo, montañas, ruinas/aguja media, hielo cercano y
  aurora. La cantidad visible dependerá del preset de calidad.
- La nieve cercana/lejana y los destellos usarán pools; calidad baja podrá apagar el
  sistema por completo.
- Las mecánicas existentes se reutilizarán y se parametrizarán antes de añadir casos
  nuevos. No se duplicarán salud, daño, respawn ni controles.

## Archivos previstos

Creación prevista:

- `assets/environments/ice_world/` con atlas, fondos, partículas y paleta.
- `scripts/gameplay/world2/ice_terrain_decorator.gd`.
- `scripts/gameplay/world2/ice_ambient_fx.gd`.
- `tools/generate_ice_world_overhaul.gd`.
- `tests/ice_world_overhaul_probe.gd` y su escena.
- capturas en `docs/screenshots/ice_world/`.

Modificación prevista:

- `assets/tilesets/ice_tileset.tres`.
- `scripts/gameplay/level.gd`.
- `scripts/gameplay/parallax_sky.gd`.
- componentes interactivos y pruebas del mundo 2 solo cuando sea necesario.

## Plan por fases

1. Auditoría y línea base reproducible.
2. Atlas modular, estratos, transiciones y paleta.
3. Cavidades, vetas, inclusiones y ruinas en capas sin colisión.
4. Fondo multicapa, nieve, niebla ligera, aurora y calidad móvil.
5. Integración y ajuste visual de bloques, trampas y criaturas existentes.
6. Feedback de nieve, legibilidad y pulido de UI sin rediseño.
7. Pruebas funcionales, rendimiento, capturas y comparación final.

## Capturas iniciales

- `docs/screenshots/ice_world/before/ice_01_intro.png`
- `docs/screenshots/ice_world/before/ice_08_mechanics.png`
- `docs/screenshots/ice_world/before/ice_10_yeti.png`

## Lista final de cambios

### Arte, atlas y composición

- Atlas original de 8×14 sustituido en runtime por un atlas authored de **8×25
  tiles (256×800 px)**. Las primeras 14 filas conservan coordenadas y polígonos;
  las 11 filas nuevas aportan 88 piezas exclusivamente visuales y sin física.
- Paleta de producción versionada de 30 colores; el PNG final usa 29 colores
  opacos, alfa binario, compresión lossless y ningún mipmap.
- Cinco familias legibles: nieve, hielo superficial, hielo profundo, roca
  congelada y zona cristalina. Incluyen remates, esquinas, plataformas finas,
  cavidades, ruinas, inclusiones, transiciones y ventanas de hielo sólido.
- Vetas cian y violetas construidas como caminos ortogonales reproducibles. Sus
  rectas, curvas, terminales y uniones T son direccionales; una prueba de máscara
  impide reintroducir ramificaciones falsas.
- Objetos atrapados, runas, columnas, arcos, maquinaria, cristales, herramientas,
  huesos y restos de campamento se distribuyen con baja densidad dentro del
  sustrato, no sobre la línea de salto.
- Sprites de Frost Hopper, Ice Wisp y Yeti cuantizados a una paleta común de 21
  colores, conservando fotogramas, alfa, silueta y comportamiento.

### Profundidad, ambiente y feedback

- Cielo nativo de 840×360 para cubrir hasta 21:9 a escala 1:1, más cuatro planos
  repetibles: aurora, montañas, ruinas medias y agujas cercanas. Los cuatro cierran
  horizontalmente sin costura y usan factores 0,025 / 0,08 / 0,18 / 0,38.
- Presets efectivos: Low conserva 2 planos (+ cielo), Medium 3 y High/Ultra 4;
  desactivar parallax conserva un único plano esencial. Las capas genéricas se
  liberan al entrar en hielo en vez de quedar ocultas ocupando nodos.
- Pool fijo de 40 entradas para nieve lejana, rachas cercanas y destellos. Low o
  intensidad cero lo desprocesan por completo; el área se adapta hasta 21:9 y la
  simulación conserva coordenadas subpíxel aunque el render se redondee.
- Polvo de carrera teñido de nieve y pool de 12 huellas temporales, siempre detrás
  del jugador y sin instanciación durante el juego.
- La UI de frío usa SafeArea. Avisos e introducción consultan el borde real del HUD
  y se apilan debajo de sus placas y del nombre del nivel.

### Mecánicas y contratos preservados

- Hielo frágil y carámbanos admiten `enabled`, tiempos de aviso, velocidad/caída,
  reinicio y regeneración opcional desde el inspector. La regeneración queda
  desactivada por defecto para mantener el diseño actual.
- El hielo resbaladizo, viento, frío, refugios, daño, checkpoints y jefe siguen el
  sistema existente; no se alteraron salto, cámara, resolución, controles ni mapas.
- Frost Hopper, Ice Wisp y Yeti dejan de registrarse por error como geometría del
  mundo y conservan su capa de daño de enemigo.
- Abrir un modal desde controles táctiles libera todas las acciones virtuales; un
  `release` posterior sigue aceptándose para impedir ejes o pausa enganchados.
- Terreno y decoración siguen separados: solo `Tiles` tiene colisión; BackDecor,
  Decor y FrontDecor comparten atlas pero nunca registran polígonos.

### Archivos principales

Nuevos:

- `assets/environments/ice_world/`: atlas, paleta, cinco fondos y spritesheet de
  partículas, junto con sus fuentes procedurales versionadas.
- `assets/enemies/ice_world/`: tres hojas de criaturas cuantizadas.
- `scripts/gameplay/world2/ice_terrain_decorator.gd`.
- `scripts/gameplay/world2/ice_ambient_fx.gd`.
- `tools/generate_ice_world_overhaul.gd`,
  `tools/generate_ice_world_backgrounds.gd` y
  `tools/quantize_ice_enemies.gd`.
- `tests/ice_world_overhaul_probe.*` y `tests/ice_world_perf_probe.*`.
- seis capturas comparables en `docs/screenshots/ice_world/{before,after}/`.

Modificados:

- `assets/tilesets/ice_tileset.tres`, `scripts/gameplay/level.gd`,
  `scripts/gameplay/parallax_sky.gd` y `scripts/gameplay/fx_pool.gd`.
- `scripts/gameplay/world2/{fragile_ice_platform,falling_icicle,ice_world_controller}.gd`.
- `scenes/enemies/{frost_hopper,ice_wisp}.tscn` y
  `scenes/bosses/boss_yeti.tscn`.
- `scripts/ui/{touch_controls,hud}.gd` y sus sondas de regresión.

## Resultados de pruebas

| Momento | Prueba | Resultado |
|---|---|---|
| Inicial | `tests/world2_probe.tscn` | 86/86 correctas |
| Inicial | Suite completa | 1050/1050 correctas |
| Inicial | Captura con ventana/OpenGL | 3 capturas guardadas |
| Inicial | Errores de consola de juego | 0 |
| Inicial | Avisos al cerrar la sonda | 6 objetos y 3 recursos retenidos, preexistentes |
| Final | `tests/ice_world_overhaul_probe.tscn` | 70/70 correctas |
| Final | `tests/world2_probe.tscn` | 101/101 correctas |
| Final | `tests/gamefeel_probe.tscn` | 83/83 correctas |
| Final | `tests/ice_world_perf_probe.tscn` con ventana | 25/25 correctas |
| Final | `tests/perf_probe.tscn` con ventana y soak de 90 s | 23/23 correctas |
| Final | `tests/layout_probe.tscn` (16:9 a 21:9 y 4:3) | 145/145 correctas |
| Final | `tests/run_probes.ps1` | **1166/1166, 0 fallos** |
| Final | Captura OpenGL con perfil Ultra fijo | 3 capturas 1920×1080 |
| Final | Errores nuevos durante gameplay/captura | 0 |

La sonda final dedicada al hielo, ejecutada con OpenGL 3.3 Compatibility, perfil
Ultra y límite de 60 FPS, midió:

| Nivel | Carga | FPS | ms/frame | Pico | Draw calls | Objetos | Nodos | Memoria estática |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `ice_01` | 99,8 ms | 60,7 | 16,49 | 16,93 ms | 55 | 351 | 817 | 56,91 MB |
| `ice_08` | 92,6 ms | 61,0 | 16,39 | 17,30 ms | 59 | 362 | 814 | 75,01 MB |
| `ice_10` | 84,9 ms | 60,7 | 16,48 | 16,96 ms | 53 | 242 | 793 | 74,82 MB |

El máximo de 817 nodos coincide con la línea base histórica documentada para
`level_01`; no hay crecimiento estructural. La sonda general mantuvo la memoria
en **55,65 → 55,69 MB** durante 90 s, los nodos bajaron de 905 a 899, creó 113
senderos, ejecutó 112 derrumbes y registró cero huérfanos.

No existe una captura de contadores GPU del hielo anterior con el mismo harness,
por lo que no se presenta un delta engañoso de draw calls. La línea base general
ya mantenía 60 FPS y cargas de 108,2–238,5 ms; la versión final mantiene el mismo
objetivo y todas las cargas heladas medidas quedan por debajo de 100 ms. La
certificación real en Android sigue requiriendo hardware físico.

Los avisos de cierre headless sobre 6–7 reproducciones/recursos de audio son el
teardown conocido de la línea base. No aparecen en las ejecuciones con ventana ni
corresponden a errores de script. `perf_probe` provoca además errores de JSON de
forma deliberada para comprobar recuperación de guardados corruptos.

## Comparación visual

| Escena | Antes | Después |
|---|---|---|
| Introducción | `docs/screenshots/ice_world/before/ice_01_intro.png` | `docs/screenshots/ice_world/after/ice_01_intro.png` |
| Mecánicas | `docs/screenshots/ice_world/before/ice_08_mechanics.png` | `docs/screenshots/ice_world/after/ice_08_mechanics.png` |
| Jefe Yeti | `docs/screenshots/ice_world/before/ice_10_yeti.png` | `docs/screenshots/ice_world/after/ice_10_yeti.png` |

Las capturas finales fijan Ultra, parallax activo, partículas al 100 % y CRT/
scanlines desactivados, y restauran los ajustes en memoria al terminar. El fondo
fotográfico monolítico deja paso a siluetas de menor contraste; la nieve superior
permanece limpia y la riqueza se concentra dentro del hielo y los fosos.

---

# Segunda pasada: ilustración horneada por mapa

Fecha: 2026-08-07

La primera pasada dejó el mundo coherente pero todavía tileado. Esta segunda
sustituye el dibujo del TileMap por **dos ilustraciones horneadas por nivel**
—terreno y primer plano— siguiendo el mismo contrato que ya usaba el Bosque. La
rejilla ASCII conserva toda la autoridad de colisión: `authored_collision_from_alpha`
queda en `false` en los diez mapas, así que el alfa del dibujo no talla ni un
polígono.

## Qué se encontró a medias

El horneado inicial cubría **cuatro de los diez mapas** (1, 4, 7 y 10) y tenía tres
defectos que se ven a simple vista en las capturas de `rework_before/`:

1. **Relleno plano.** El material se resolvía con un color por celda según su
   profundidad, más unas líneas de estrato y granos sueltos. Donde no caía una
   macroforma del atlas —o sea, en la mayor parte de la superficie— quedaba una losa
   de dos tonos. En `ice_10` la arena entera del Yeti eran dos bandas azules con dos
   calcos encima.
2. **Plataformas sin arte.** `Select-DistantAsset` devolvía `null` cuando ninguna
   variante respetaba los 768 px de separación, y el llamante simplemente no pintaba.
   En el mapa vertical `ice_07`, con once tramos de `=` agrupados, eso dejó **todas**
   las plataformas reducidas a la barra procedural de 7 px: listones planos flotando
   en el cielo.
3. **Seis mapas sin tocar.** `ice_02`, `03`, `05`, `06`, `08` y `09` seguían con el
   tileset. El mundo se leía de dos calidades distintas, que es peor que una sola
   calidad baja.

Además, el cambio a panorama pintado había **apagado los cuatro planos de parallax**
del bioma. La ilustración de fondo es rica, pero vive en una `CanvasLayer` fija a la
pantalla: sin planos, el mundo helado se quedó sin un solo píxel de movimiento de
fondo, y tres comprobaciones de `ice_world_overhaul_probe` pasaron a fallar.

## Material continuo

El material dejó de ser relleno y pasó a ser **síntesis por píxel en coordenadas
globales**, en `tools/ice_raster.cs`:

- **Bloques de hielo** por Voronoi de rejilla desplazada (13 px en hielo, 19 en roca).
  La frontera entre bloques dibuja la veta clara del arte de referencia; en roca
  congelada, una grieta oscura. Dentro de cada bloque, la mitad superior izquierda
  recibe la luz de 45°.
- **Bandas geológicas y grano** con dos octavas de ruido de valor, que cruzan celdas
  y niveles de terreno sin reiniciarse cada 32 px.
- **Gemas incrustadas** por celda, no por píxel, y raras. Son las únicas que la
  graduación de profundidad protege; el resto del dibujo se apaga con la distancia a
  la superficie de forma continua.
- **Manto de nieve** con dos frecuencias —banco y festones— y una cola de tramado
  ordenado donde el hielo asoma. El blanco puro se reserva para las dos primeras
  filas, que son la línea que se pisa.

El orden importa y está documentado en el generador: nieve **antes** de las
macroformas para que las cornisas del atlas se apoyen en ella, y un labio de tres
píxeles **después** para que ningún calco entierre la superficie transitable. Es la
misma lección que el generador del Bosque documenta en `Save-TopSkin`.

## Silueta y plataformas

- Cada tramo de `=` recibe siempre una repisa authored completa, sobre un cuerpo
  procedural que garantiza que ninguna plataforma pueda quedarse sin dibujo. Un
  último trozo corto se ancla al final del tramo en vez de comprimir la pieza.
- `Select-DistantAsset` recupera la reserva del Bosque: si los 768 px no dejan
  ninguna variante legal, se repite la más lejana. Repetir una pieza a media pantalla
  es mucho mejor que dejar un tramo pelado.
- La colisión sigue siendo la celda entera, pero su dibujo ya no termina en una
  arista recta: banco de nieve por encima de la línea, costra de hielo pegada a las
  paredes verticales y carámbanos bajo cada saliente y cada plataforma.
- La capa delantera conserva **seis píxeles** dentro de la celda de un marcador
  cuando debajo hay suelo. Vaciar la celda entera abría un hueco de 32 px en el banco
  de nieve por cada moneda, y la superficie volvía a enseñar la rejilla.
- Los pilares de `climb_wood` salen de las paredes de hielo: su núcleo es madera
  marrón y, incrustados en un glaciar, se leían como un tronco dentro del hielo.
  Siguen usándose donde su material tiene sentido: repisas one-way y ruinas de fondo.

## Profundidad de fondo recuperada

El panorama pintado se queda —es mucho mejor arte que las siluetas procedurales— y
recupera movimiento con los **dos planos cercanos**, que cruzan por delante sin
repetir el horizonte ya dibujado. Los dos lejanos (aurora y montañas) permanecen
apagados mientras haya panorama: encenderlos deja dos cordilleras a distinta altura.
Escalera efectiva con panorama: High/Ultra 2 planos, Low/Medium 1, parallax
desactivado 0 —ahí el plano esencial es la propia ilustración—. Sin panorama, la
escalera original de 4/3/2/1 sigue intacta.

Los dos planos cercanos se **rehornearon desde los mismos seis atlas**
(`tools/gen_world2_backgrounds.ps1`). Los originales eran formas vectoriales planas
—una sierra de triángulos y seis palos con un arco— que pasaban desapercibidas
mientras el suelo era un tileset y se convirtieron en lo peor de la pantalla en
cuanto el suelo dejó de serlo.

## Por qué hay C# en un proyecto de PowerShell

`tools/ice_raster.cs` y `tools/world2_backdrop.cs` se compilan en memoria con
`Add-Type`. El generador del Bosque pinta desde PowerShell y le basta, porque su
material se resuelve con líneas y rectángulos de GDI+. El hielo necesita evaluar un
material en **cada píxel**, y medido en esta máquina un bucle PowerShell de un millón
de iteraciones triviales no termina en cinco minutos; el mismo bucle en C# tarda
centésimas. Sin ese cambio, o el material es pobre o el horneado de los diez mapas
dura horas. El contrato no cambia: mismas semillas, aritmética entera y resultado
idéntico en cada ejecución. Los diez mapas se hornean en **9,8 s**.

## Correcciones de contrato

- `project.godot` declaraba `config/version="29"` mientras `export_presets.cfg` ya
  iba por 30. Las tres cifras vuelven a coincidir y `ct_probe` recupera el verde.
- La comprobación de costura de los planos de parallax exigía que las columnas 0 y
  `width - 1` fuesen **idénticas**, y eso no es lo que significa que una textura
  cierre: una capa periódica muestrea `f(width - 1)` y `f(0) = f(width)` en dos
  píxeles consecutivos, luego sus valores son vecinos, no iguales. La regla sólo la
  pasaban los planos vectoriales planos. Ahora se mide el **escalón**: la silueta no
  puede cortarse a media pieza y el color no puede saltar más que un paso de la
  rampa. El generador aplica el mismo criterio antes de publicar.

## Resultados de la segunda pasada

| Prueba | Resultado |
|---|---|
| `tests/ice_world_authored_art_probe.tscn` (10 mapas) | 186/186 correctas |
| `tests/ice_world_overhaul_probe.tscn` | 71/71 correctas |
| `tests/world2_probe.tscn` | 101/101 correctas |
| `tests/ct_probe.tscn` | 334/334 correctas |
| `tests/run_probes.ps1` | **1353/1353, 0 fallos** |
| Validación píxel a píxel dentro del generador | 10/10 mapas |
| Capturas OpenGL con perfil Ultra | 7 capturas 1920×1080 |

Rendimiento con ventana, OpenGL 3.3 Compatibility, perfil Ultra y tope de 60 FPS:

| Nivel | Carga | FPS | ms/frame | Pico | Draw calls | Nodos | Memoria |
|---|---:|---:|---:|---:|---:|---:|---:|
| `ice_01` | 156,5 ms | 60,7 | 16,49 | 17,02 ms | 54 | 817 | 56,94 MB |
| `ice_08` | 133,4 ms | 60,7 | 16,48 | 16,96 ms | 57 | 814 | 75,04 MB |
| `ice_10` | 132,4 ms | 60,7 | 16,49 | 17,00 ms | 52 | 793 | 74,87 MB |

Los nodos y la memoria no se mueven respecto a la primera pasada: el nivel sigue
dibujando dos sprites, no más geometría. La carga sube de ~100 ms a 132–157 ms porque
las texturas horneadas pesan más (6,35 MB los veinte PNG), y sigue muy por debajo del
presupuesto de 400 ms.

## Alcance pendiente tras la segunda pasada

- Sigue sin validarse en Android físico. Es el único punto de la lista original que
  ninguna sonda puede cubrir desde escritorio.
- `ice_10` es una arena de dos filas de terreno: recibe material y remate, pero no da
  sitio a macroformas interiores. Si se quiere más profundidad ahí, hay que tocar el
  mapa, no el generador.
- Los planos lejanos (`ice_aurora`, `ice_mountains_far`) siguen siendo procedurales.
  No se rehornearon porque con panorama pintado no se encienden nunca; si algún nivel
  helado llegara a prescindir del panorama, merecen el mismo tratamiento que los dos
  cercanos.

## Alcance pendiente y recomendaciones

- Validar 60 FPS, temperatura y memoria durante 20 minutos en al menos un Android
  modesto; el preset Medium es el punto de partida móvil y Low queda como rescate.
- Crear variantes específicamente heladas de puerta/interruptor rúnico, cristal
  destructible e hielo transparente interactivo antes de colocarlos en los mapas.
  Las versiones genéricas actuales son de raíces/musgo y reutilizarlas habría roto
  la coherencia artística; se priorizaron hielo frágil, carámbanos y deslizamiento ya
  integrados y probados.
- Añadir, en pases posteriores, slime de nieve, murciélago, escarabajo y guardián
  rúnico. Esta fase consolida Frost Hopper, Ice Wisp y Yeti sin duplicar IA o daño.
- Prototipar niebla baja y pulsos de iluminación en una escena aislada. Se evitó
  introducir luces dinámicas globales sin una medición en móvil.
- Una futura sonda de recorrido puede completar automáticamente los diez mapas. La
  actual valida sus diez configuraciones, siluetas distintas, coleccionables
  alcanzables, entidades, inicio, muerte, respawn, checkpoint, táctil y bloques.

## Commits de la rama

1. `425e62c` — `docs(ice-world): audit visuals and capture baseline`
2. `0fa7db8` — `fix(ice-world): preserve enemy and touch input contracts`
3. `4058b82` — `feat(ice-world): make frozen hazards configurable`
4. `6e82d1d` — `feat(ice-world): unify creature pixel palettes`
5. `30a8483` — `feat(ice-world): add layered geological tiles`
6. `e8fd2fd` — `feat(ice-world): add atmospheric parallax and snowfall`
7. `8960d0f` — `feat(ice-world): add snow feedback and safe UI`
8. `d3bb45f` — `test(ice-world): verify visuals and performance`

## Deshacer y fusionar

Mientras la rama no se haya fusionado, volver al estado anterior no elimina nada:

```powershell
git switch feature/visual-continuity-jungle-level
```

Para integrar el trabajo completo:

```powershell
git switch feature/visual-continuity-jungle-level
git merge --no-ff feature/ice-world-visual-overhaul
```

Después de fusionar, la vía más segura para deshacerlo es revertir el commit de
merge (`git revert -m 1 <hash-del-merge>`). Antes de fusionar, cada fase también
puede retirarse individualmente con `git revert <hash>` siguiendo el orden inverso
de la lista anterior.
