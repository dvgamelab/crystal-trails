# Requisitos de assets

Clasificación de los 47 PNG actuales y lista de lo que hace falta. Fecha: 2026-07-26.

Estados: **DEF** definitivo · **MEJ** mejorable · **PROV** provisional · **INC**
incompatible con la rejilla objetivo · **NUEVO** hay que crearlo.

## Regla de sustitución

Todo asset nuevo **conserva la ruta y el nombre** del que sustituye. Así se puede cambiar
el arte sin tocar una línea de código ni un `.tscn`. La única excepción es
`player_placeholder.png`, cuyo nombre miente y pasará a `player.png` cuando exista el
definitivo — ese cambio sí toca `player.tscn`, y está anotado aquí para no olvidarlo.

## Personaje

| Asset | Ruta | Actual | Objetivo | Frames | Pivote | Estado | Acción |
|---|---|---|---|---|---|---|---|
| Jugador | `sprites/player_hd.png` | 768×48 (24×32×48), alta densidad | 32×48 | 24 | pies, centro-abajo | ✅ **HECHO v19** | Redibujado moderno manteniendo secuencia, tamaño físico y colisiones |

Animaciones requeridas (Fase 7): idle, idle alternativo, caminar, correr, inicio de salto,
ascenso, ápice, caída, aterrizaje, invocar sendero, derrumbar, daño, invulnerable, muerte,
victoria, interacción, abrir cofre, recoger, mirar arriba.

> El personaje actual tiene **12 colores**. A 32×48 hay sitio para 16–20: tres valores por
> material más el especular. Es la diferencia entre «monigote» y «personaje».

## Enemigos

| Asset | Actual | Objetivo | Estado | Acción |
|---|---|---|---|---|
| `sprites/slug.png` | 64×12, 4f | 32×24 | ✅ **HECHO v22** | Silueta ahusada de corteza y musgo, con vena eléctrica cian; frames y colisión conservados |
| `sprites/bat.png` | 64×12, 4f | 32×24 | ✅ **HECHO v22** | Alas-hoja y cuerpo oscuro forestal; aleteo y colisión conservados |
| `sprites/shroom.png` | 48×16, 3f | 32×32 | ✅ **HECHO v22** | Hongo terroso y musgoso con tres expansiones de telegrafiado |
| `sprites/climber.png` | 64×12, 4f, 4 col | 32×24 | ✅ **HECHO v6** | Regenerar con $S=2 |
| `sprites/plant.png` | 48×20, 3f, 9 col | 32×40 | ✅ **HECHO v6** | Cabeza violeta sobre tallo verde: la amenaza se ve antes de atacar |
| `sprites/boss_turtle.png` | 320×48, 5f, 18 col | 320×48, 5f | **OK** | Guardián forestal procedural: piedra, tierra, musgo, raíces, núcleo vulnerable y daño; cinco estados de juego conservados |

**Los fotogramas de cada enemigo NO son libres.** Cada estado declara los índices que pide
(`patrol_state` pide [0, 1], `climb_surface_state` pide [0, 1, 2, 3]), así que el número de
fotogramas de un PNG es un requisito de sus estados. Si se redibuja un enemigo con menos
fotogramas, el estado seguirá pidiendo el índice 3: Godot lo acepta, muestra el fotograma
equivocado y el bicho anima cualquier cosa, sin error y con pinta de fallo de diseño. Por eso
la Fase 8 conservó el recuento exacto de todos, y por eso `ct_probe` recorre las máquinas de
estados reales comprobando que ningún índice se salga.

**Y ninguno puede camuflarse en el terreno.** Los tres suelos por los que se anda son hierba
`96,178,56`, tierra `150,104,68` y piedra `138,152,168`. Un enemigo tiene que
separarse de los tres por claridad **o** por tono.
Esto salió de dos fallos que solo se ven mirando los sprites sobre el suelo, no sueltos:

- La babosa era `108,184,84` y la hierba `92,186,68`. El mismo color.
- La planta era verde entera, y solo se distinguía con la boca abierta: era invisible hasta
  el momento en que ya te estaba atacando. No puedes esquivar lo que no ves.
- El murciélago era violeta grisáceo sobre piedra azul grisácea: el 41 % de su cuerpo se
  fundía con el suelo en los niveles de piedra.

Cada uno necesita: idle, movimiento, aviso previo al ataque, ataque, daño, muerte.

## Escenario — el bloque más grande

| Asset | Actual | Objetivo | Estado | Acción |
|---|---|---|---|---|
| `tilesets/forest_tiles.png` | 128×96 = **48 tiles** de 16×16 | 48 tiles de 32×32 | ✅ **HECHO v4** | Regenerar con $S=2 al subir la resolucion |
| `tilesets/secret_wall.png` | 16×16, 1 tile | 32×32, 4 variantes | **MEJ** | Redibujar 2× |

### Los 47 tiles que hacen falta

| Grupo | Cantidad | Detalle |
|---|---|---|
| Superficie con césped | 3 | izquierda, centro, derecha |
| Variantes de césped | 3 | con flores, con hierba alta, erosionado |
| Tierra | 4 | centro y 3 variantes (grietas, piedras, raíces) |
| Bordes laterales | 2 | izquierdo, derecho |
| Esquinas exteriores | 4 | las cuatro orientaciones |
| Esquinas interiores | 4 | las cuatro orientaciones |
| Tierra profunda | 3 | más oscura, para dar profundidad al subsuelo |
| Plataforma flotante | 3 | izquierda, centro, derecha |
| Madera | 4 | plataforma one-way, con variantes |
| Piedra | 4 | muro de torre, con variantes |
| Muro secreto | 4 | ladrillo, con variantes |
| Decoración suelta | 6 | flor, matojo, piedra, seta, raíz, hueso |
| Sombra de contacto | 3 | bajo plataforma, izquierda, derecha |

Los decorados van en **capa aparte de la colisión**, para poder variarlos sin tocar el
mapa jugable.

## Fondo — no existe nada

| Asset | Estado | Objetivo |
|---|---|---|
| `backgrounds/sky_gradient.png` | ✅ **HECHO v3** | 8×180, degradado vertical estirado a pantalla |
| `backgrounds/clouds_far.png` | ✅ **HECHO v3** | 320×64, tres bandas tenues |
| `backgrounds/mountains.png` | ✅ **HECHO v3** | 320×80, dos crestas con nieve |
| `backgrounds/hills.png` | ✅ **HECHO v3** | 320×56, dos tonos |
| `backgrounds/forest_silhouette.png` | ✅ **HECHO v3** | 320×48, 13 arboles |
| `backgrounds/foliage_near.png` | ✅ **HECHO v3** | 320×40, copa que enmarca |
| `sprites/cloud_big.png` | **MEJ** | 80×32, más volumen (hoy 2 colores) |
| `sprites/cloud_small.png` | **MEJ** | 48×20 |
| `sprites/bird.png` | ✅ **HECHO v3** | 24×8, 3f |
| `sprites/leaf.png` | ✅ **HECHO v3** | 32×8, 4f |
| `sprites/mote.png` | ✅ **HECHO v3** | 16×4, 4f |

## Interfaz

| Asset | Actual | Objetivo | Estado |
|---|---|---|---|
| `ui/hud_life.png` | **8×8** | 16×16, corazón o cristal con volumen | **INC** |
| `ui/hud_clock.png` | **8×8** | 16×16 | **INC** |
| `ui/hud_powerup.png` | 32×8 (4×8×8) | 64×16 (4×16×16) | **INC** |
| `ui/btn_jump.png` | 32×32 | — | ✅ **HECHO (fase 5)** |
| `ui/btn_trail.png` | 32×32 | — | ✅ **HECHO (fase 5)** |
| `ui/btn_collapse.png` | 32×32 | — | ✅ **HECHO (fase 5)** |
| `ui/btn_gear.png` | 20×20 | — | ✅ **HECHO (fase 5)** |
| `ui/btn_pause.png` | 20×20 | — | ✅ **HECHO (fase 5)** |
| `ui/joy_base.png` | 40×40 | — | ✅ **HECHO (fase 5)** |
| `ui/joy_knob.png` | 20×20 | — | ✅ **HECHO (fase 5)** |
| `ui/panel_frame.png` | — | 48×48, marco 9-slice | **NUEVO** |
| `ui/icon_keyboard.png` | — | 16×16 × N teclas | **NUEVO** |
| `ui/icon_gamepad_xbox.png` | — | 16×16 × N botones | **NUEVO** |
| `ui/icon_gamepad_ps.png` | — | 16×16 × N botones | **NUEVO** |
| `ui/medal.png` | — | 32×32, 4 rangos | **NUEVO** |
| `ui/story_scene.png` | 320×116, 2439 col | 640×232 | **MEJ** |

**Los siete controles táctiles se redibujaron en la fase 5** con la receta de `HudFrame`
—placa octogonal, canto tallado, veta de cristal— desde
`tools/gen_touch_controls.ps1`. Los objetivos de 2× que había aquí escritos **se
descartan a propósito, y conviene saber por qué antes de volver a proponerlos**: el
`CanvasLayer` del HUD y el de los controles se escalan los dos por `UiTheme.UI_SCALE`, y
el marco del HUD se dibuja por código en unidades lógicas. Doblar la densidad de los
botones los dejaría más finos que la placa que tienen justo encima, o sea cambiar una
discontinuidad visual por otra. Si algún día sube la densidad, sube la de los dos a la
vez.

**Tipografía:** ninguna elegida. Hace falta una pixel font con licencia clara —CC0 u
OFL— para título y cuerpo. **Debe anotarse en `ASSET_LICENSES.md` con fuente, autor y
licencia** antes de usarla (§2).

## Coleccionables y objetos

| Asset | Actual | Objetivo | Estado |
|---|---|---|---|
| `sprites/crystal.png` | 70×10 (7×10×10), visual 20×20 | 140×20 (7×20×20) | ✅ **HECHO v22** |
| `sprites/fragment.png` | 40×10, 4f | 80×20 | ✅ **HECHO v22** |
| `sprites/bonus.png` (cofre) | **80×16, 5 estados**, 8 col | 160×32 | ✅ **HECHO v6** |
| `sprites/powerup.png` | 56×14, 4 tipos, 7 col | 112×28 | ✅ **HECHO v6** |
| `sprites/checkpoint.png` | 32×32, 2f | 64×64 | ✅ **HECHO v22** |
| `sprites/goal.png` | 32×32 | 64×64, con luz | **MEJ** |

**El cofre ya tiene sus cinco estados** (cerrado, resaltado al acercarse, apertura, luz
interior, abierto) y son de verdad, no solo dibujo: `Pickup` es ahora un tipo propio
`BONUS` con su máquina de estados, se resalta a 40 px de distancia y **se queda abierto en
el escenario** en lugar de desaparecer.

Antes era un `FRAGMENT` con `amount = 10`, y por eso no podía comportarse como un cofre:
mostraba siempre el fotograma 0 y al tocarlo se esfumaba igual que una moneda. Un cofre que
desaparece no se lee como cofre, y además borra la prueba de que ya lo habías abierto. La
recompensa no ha cambiado —siguen siendo 10 fragmentos y 2500 puntos—; lo que cambió es
cómo se ve y cómo reacciona.

## Efectos

| Asset | Actual | Objetivo | Estado |
|---|---|---|---|
| `sprites/dust.png` | 32×8, 4f | 64×16, 6f | **MEJ** |
| `sprites/spark.png` | 28×7, 4f | 56×14, 6f | **MEJ** |
| `sprites/explosion.png` | 96×24, 4f | 192×48, 8f | **MEJ** |
| `sprites/shard.png` | — | 32×8, 4f, fragmento | **NUEVO** |
| `sprites/shockwave.png` | — | 128×32, 4f, onda | **NUEVO** |
| `sprites/glow_ring.png` | — | 64×64, 4f, resplandor | **NUEVO** |
| `sprites/trail_segment.png` | 48×12, 4f | 96×24, 6f | **MEJ** |

## Sin tocar

| Asset | Motivo |
|---|---|
| `icon.png`, `android/icon_*.png` | Iconos de la app, resolución correcta |
| `sprites/white_1px.png` | Utilidad para partículas, 1×1 es lo que debe medir |
| `sprites/light_glow.png` | Halo radial, funciona; se reutilizará para iluminación 2D |
| Todo `audio/` | 30 efectos + 3 temas + 2 jingles, completos y funcionando |

## Duplicados y no usados

Buscados y **no hay ninguno**: los 47 PNG están referenciados. `dummy.png` lo usa el
muñeco de pruebas del gym, `thorn.png` y `puddle.png` los peligros, `bush.png` y
`flower.png` la decoración del mapa.

## Estructura de carpetas

La actual funciona pero mezcla todo en `sprites/`. Propuesta, para cuando llegue el arte
nuevo:

```
assets/
  characters/     player, y sus animaciones
  enemies/        los 5 + el jefe
  environment/    decoración suelta, peligros
  tilesets/       tiles y sus .tres
  backgrounds/    las 8 capas de parallax
  collectibles/   cristales, fragmentos, cofres, potenciadores
  effects/        partículas y efectos
  ui/             botones, iconos, marcos
  fonts/          tipografías con su licencia
  palettes/       .gpl por mundo
  audio/          music, sfx, ambience
```

**No se reorganiza todavía.** Mover 47 archivos rompe 30+ referencias en `.tscn` y `.tres`
y no aporta nada visual. Se hará **junto con** la llegada del arte nuevo, cuando las rutas
tengan que cambiar de todas formas.

## Resumen

| Estado | Cantidad |
|---|---|
| **DEF** definitivo | 4 |
| **MEJ** mejorable (redibujar a 2×) | 26 |
| **PROV** provisional | 0 |
| **INC** incompatible con la rejilla | 5 |
| **NUEVO** por crear | 8 (9 hechos en v3) |

**Total de trabajo de arte: 49 assets, 9 hechos en v3 (las 6 capas de fondo y las 3 particulas ambientales).** Es la mayor parte del esfuerzo de esta
modernización, y es la razón por la que el cambio de resolución va al final y no al
principio: hasta que el arte esté a 2×, subir la resolución solo hace que todo se vea a
mitad de tamaño.
