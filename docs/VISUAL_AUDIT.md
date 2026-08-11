# Auditoría visual

Estado medido del apartado gráfico antes de la modernización. Todos los números salen
de inspeccionar los archivos, no de mirar la pantalla.

Fecha: 2026-07-26 · Versión auditada: **v1**

## Resumen en una frase

El juego no tiene un problema de estilo: tiene un problema de **cantidad de arte**. La
dirección artística es coherente y la configuración técnica es correcta, pero hay
**4 tiles para un mundo entero**, el personaje se llama literalmente
`player_placeholder`, y el fondo son dos nubes sobre un color plano.

## Configuración técnica actual

| Ajuste | Valor | Veredicto |
|---|---|---|
| Resolución interna | 320 × 180 | ⚠️ a 1080p cada píxel de arte ocupa **6 × 6** de pantalla: muy basto |
| Modo de estirado | `canvas_items` | ✅ correcto (se arregló en CT04) |
| Escalado | `integer` | ✅ pixel-perfect, sin deformación |
| Aspecto | `keep_height` | ✅ 16:9 nativo, se ensancha en pantallas más anchas |
| Filtro de textura | `0` (nearest) | ✅ correcto para pixel art |
| Snap 2D de transformadas | `true` | ✅ |
| Snap 2D de vértices | `true` | ✅ |
| MSAA 2D | `0` | ✅ correcto: suavizar bordes destruiría el pixel art |
| Renderizador | `gl_compatibility` | ✅ correcto para móvil de gama baja |
| Tamaño de tile | 16 × 16 | ⚠️ el prompt pide 32 o 48 |

**Conclusión técnica:** no hay errores de escalado, deformación ni filtrado. Lo que hay
es **poca densidad de píxel**: 320 × 180 es resolución de consola de 8 bits, no de 16/32
bits. Eso es exactamente lo que se percibe como «calidad demasiado básica».

## Inventario de arte

47 PNG. La columna **Colores** es la que delata el problema: un sprite de 16 bits usa
entre 8 y 32 colores; aquí la mayoría usa **2 a 6**.

### Personaje y enemigos

| Archivo | Tamaño | Frames | Colores | Estado |
|---|---|---|---|---|
| `player_placeholder.png` | 192×24 | 12 de 16×24 | **12** | 🔴 **PROVISIONAL — lo dice el nombre** |
| `slug.png` | 64×12 | 4 de 16×12 | 5 | 🟠 mejorable |
| `bat.png` | 64×12 | 4 de 16×12 | 6 | 🟠 mejorable |
| `shroom.png` | 48×16 | 3 de 16×16 | 5 | 🟠 mejorable |
| `climber.png` | 48×12 | 3 de 16×12 | 5 | 🟠 mejorable |
| `plant.png` | 48×20 | 3 de 16×20 | 6 | 🟠 mejorable |
| `boss_turtle.png` | 240×40 | 6 de 40×40 | 9 | 🟠 mejorable |

**Problema de escala:** el personaje mide 16 × 24 px sobre una pantalla de 320 × 180.
Ocupa el **13 % de la altura**. El prompt pide un personaje de 48 × 48 o 64 × 64, que en
proporción es lo mismo pero con **9 a 16 veces más píxeles de detalle**.

### Escenario

| Archivo | Tamaño | Contenido | Veredicto |
|---|---|---|---|
| `forest_tiles.png` | 64×16 | **4 tiles** de 16×16 | 🔴 **la causa de «tiles repetitivos»** |
| `secret_wall.png` | 16×16 | 1 tile | ✅ cumple su función (se distingue) |

Cuatro tiles para un mundo entero: hierba, tierra, madera y piedra. **No hay** esquinas,
bordes, variantes, grietas, raíces, piedras, hierba alta ni ningún decorado. El terreno
no puede sino parecer una textura repetida, porque literalmente lo es.

Lo que el prompt pide y **no existe**: tiles superiores, laterales, esquinas interiores,
esquinas exteriores, bordes, variantes de tierra, piedras, grietas, raíces, plantas
pequeñas, flores en el tile, hierba alta, bordes erosionados, variantes claras y oscuras,
decorados aleatorios.

### Fondo

| Archivo | Tamaño | Colores |
|---|---|---|
| `cloud_big.png` | 40×16 | **2** |
| `cloud_small.png` | 24×10 | **2** |

Eso es **todo** el fondo, más un `ColorRect` azul plano. Hay dos capas de `Parallax2D`
(factores 0,25 y 0,5) y **las dos son nubes**.

Lo que el prompt pide y **no existe**: degradado de cielo, montañas lejanas, colinas
intermedias, bosques o siluetas, vegetación cercana, partículas ambientales, pájaros,
hojas, motas luminosas, niebla.

### Iluminación

> **Estado tras la v7 (Fase 6): hecho.** Lo que sigue era el diagnóstico original.

**No hay iluminación 2D.** Cero `PointLight2D`, cero `DirectionalLight2D`, cero
`LightOccluder2D`, cero sombras. El único `CanvasModulate` del proyecto sirve para
oscurecer los niveles nocturnos, no para iluminar.

`light_glow.png` (160×160, 1 color con alfa) existe pero se usa como sprite de halo del
jugador en los niveles oscuros, no como luz real.

#### Lo que hay ahora

**Sombras de contacto** (`scripts/gameplay/shadow_layer.gd`). Una capa con pool de 16, entre
los tiles y las entidades. Cada personaje del grupo `shadow_caster` recibe una mancha
proyectada en el suelo que encuentra un rayo hacia abajo, con **cuatro tamaños discretos**
según la altura: pegada y oscura en el suelo, ancha y tenue en el aire.

Son cuatro fotogramas y no un sprite escalado porque a 320×180 con escalado entero un sprite
a escala 1,37 tiembla —sus píxeles no caen en la rejilla y el borde parpadea al moverse—.
Cuatro tamaños fijos se quedan siempre en la rejilla.

Sirven para algo concreto: en un plataformas la pregunta constante es «¿voy a caer encima de
ese bicho o por delante?», y sin sombra hay que adivinarlo.

**Halos de luz** (`scripts/gameplay/glow_light.gd`) en cristales, cofres, potenciadores,
salida y punto de control. Mezcla aditiva, con latido desfasado por posición para que una
fila de cristales no parpadee al unísono como un semáforo. El halo de cada cristal es **de su
color**, derivado del índice cromático con la misma fórmula que usa `FxPool` para las
chispas.

`LightOccluder2D` se descartó a propósito: a 320×180 las sombras proyectadas por oclusores
salen del tamaño de un tile y se leen como manchas geométricas, no como sombra. Las sombras
de contacto dan la información que hace falta —la altura sobre el suelo— por mucho menos.

#### Y la opción que no hacía nada

`VideoSettings.lighting_scale()` estaba escrita desde la v2 y **nadie la llamaba**: la
opción «intensidad de iluminación» del menú existía y no tenía ningún efecto. Lo mismo con
`shadows_enabled()`. Ahora las dos mueven cosas de verdad, y hay comprobaciones que lo
verifican. Un control que no controla nada es peor que no tenerlo, porque el jugador lo
mueve, no ve cambio y concluye que el juego está roto.

Lo que falta: luz ambiental, dirección de luz coherente, sombras de contacto bajo
personaje/enemigos/cofres, oscurecimiento bajo plataformas, luces locales, brillo en
coleccionables, emisión en gemas, destello al recoger, luz al abrir cofres.

### Efectos

| Archivo | Tamaño | Frames | Estado |
|---|---|---|---|
| `dust.png` | 32×8 | 4 de 8×8 | ✅ funciona (H8) |
| `spark.png` | 28×7 | 4 de 7×7 | ✅ funciona (H8) |
| `explosion.png` | 96×24 | 4 de 24×24 | 🟠 mejorable |

Hay pool de partículas y funciona (verificado: 200 efectos sin instanciar un nodo). Lo
que falta es **variedad**: hojas, fragmentos, estelas, ondas de impacto, resplandores.

### Interfaz

| Archivo | Tamaño | Uso |
|---|---|---|
| `btn_jump/trail/collapse.png` | 32×32 | botones táctiles |
| `btn_gear/pause.png` | 20×20 | franja superior |
| `joy_base/knob.png` | 40×40 / 20×20 | joystick |
| `hud_life.png` | **8×8** | icono de vida |
| `hud_clock.png` | **8×8** | reloj del contrarreloj |
| `hud_powerup.png` | 32×8 | 4 iconos de 8×8 |

Iconos de HUD de **8 × 8**. El prompt pide 24 × 24, 32 × 32 o 48 × 48. A 8 × 8 no cabe
un icono legible, solo una mancha reconocible por color.

**Tipografía:** ninguna. Se usa la fuente por defecto de Godot. Desde CT04 se rasteriza
a resolución nativa y se ve nítida, pero **no es una tipografía elegida**, y no hay
tipografía secundaria ni jerarquía.

## Problemas detectados, por prioridad

| # | Problema | Archivos | Prioridad | Riesgo de arreglarlo |
|---|---|---|---|---|
| 1 | Resolución interna 320×180: densidad de píxel de 8 bits | `project.godot` | 🔴 alta | **alto** — toca físicas, cámara, todo el arte |
| 2 | 4 tiles para un mundo entero | `forest_tiles.png`, `forest_tileset.tres` | 🔴 alta | bajo si no se tocan las colisiones |
| 3 | Personaje provisional de 12 colores | `player_placeholder.png` | 🔴 alta | bajo (solo arte) |
| 4 | Fondo = color plano + 2 nubes | `level.tscn` | 🔴 alta | bajo (capas nuevas) |
| 5 | Sin iluminación 2D ni sombras de contacto | — | 🟠 media | medio (rendimiento en gama baja) |
| 6 | Iconos de HUD de 8×8 | `assets/ui/` | 🟠 media | bajo |
| 7 | Sin tipografía propia | `ui_theme.gd` | 🟠 media | bajo |
| 8 | Enemigos de 3-4 frames, sin aviso visual propio | `assets/sprites/` | 🟠 media | bajo |
| 9 | Cofres sin estados (resaltado, apertura, luz) | `bonus.png`, `pickup.gd` | 🟠 media | bajo |
| 10 | Sin variedad de partículas | `fx_pool.gd` | 🟡 baja | bajo |

## Lo que YA está bien y no hay que tocar

Conviene decirlo, porque el prompt asume un proyecto en peor estado del que está:

- ✅ **Escalado y filtrado correctos.** Nada borroso, nada deformado, `integer` + nearest.
- ✅ **Pixel snapping activado** en transformadas y vértices.
- ✅ **Cámara** con seguimiento suave, zona muerta, look-ahead, límites por nivel y
  sacudida configurable. Ya cumple casi toda la Fase 9.
- ✅ **Pool de partículas** sin instanciación en caliente, verificado con 200 efectos.
- ✅ **Paleta definida** (`assets/palettes/forest.gpl`, 24 colores) y respetada.
- ✅ **Audio completo**: 30 efectos, 3 temas, 2 jingles, ducking, mezclador por buses.
- ✅ **Guardado atómico** con migración por versión de esquema.
- ✅ **Localización** ES/EN sin cadenas literales en la interfaz.
- ✅ **Accesibilidad parcial**: sacudida y fogonazos regulables por separado.
- ✅ **474 comprobaciones automáticas** que hay que mantener en verde durante todo esto.

## La decisión que condiciona todo lo demás

Subir la resolución interna **no es un ajuste, es una migración**. A 640 × 360 con tiles
de 16 px se verían 40 × 22 tiles en pantalla en lugar de 20 × 11: el doble de nivel, el
personaje la mitad de grande, y toda la geometría diseñada (el muro de 3 tiles, el foso
de 48 px, el encuadre de la cámara) dejaría de significar lo mismo.

La migración coherente es **640 × 360 con tiles de 32 px**, que mantiene 20 × 11 tiles en
pantalla y duplica la densidad de píxel. Eso obliga a:

1. `tile_size` 16 → 32 en los 9 `LevelConfig`. **Los mapas ASCII no cambian**: son
   rejillas de tiles, y el layout se conserva exacto.
2. **Duplicar todos los valores de física**: velocidad, altura de salto, gravedades,
   tope de caída, rozamientos, geometría del arco, velocidad de caída del colapso, marea.
3. **Redibujar todo el arte a 2×** con más detalle, no escalarlo (escalar ×2 da bloques
   de 2 × 2 y se ve peor que el original).
4. Reajustar el HUD, los controles táctiles y los paneles, que están en coordenadas de
   viewport.

Está detallado en [TECHNICAL_UPGRADE_PLAN.md](TECHNICAL_UPGRADE_PLAN.md).
