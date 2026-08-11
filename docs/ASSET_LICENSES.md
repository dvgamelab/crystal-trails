# Licencias y procedencia de assets

Regla del proyecto: **ningún asset entra sin procedencia documentada.** Si no se
puede rellenar una fila de esta tabla, el asset no se usa. Ver §2 del documento
maestro.

## Estado actual (v41)

El proyecto usa principalmente arte original. La única fuente gráfica externa
actual es un paquete CC0 documentado y transformado para el bosque del nivel 1.

| Archivo | Tipo | Autor | Licencia | Origen |
|---|---|---|---|---|
| `assets/concepts/world1_atlases/*.png` | Cinco atlas de macrotiles y decals del Mundo 1, 60 piezas | Generado para este proyecto con OpenAI Image Generation | Propiedad del proyecto | Encargos, fuentes y conversión RGBA documentados en `assets/concepts/world1_atlases/PROMPTS.md`, 2026-07-29 |
| `assets/generated/level_0{1..9}_{terrain,foreground}.png`, `assets/generated/level_0{1..8}_secret.png` | 26 composiciones visuales horneadas del Mundo 1 | Generado para este proyecto | Propiedad del proyecto | Composición determinista de los atlas propios mediante `tools/gen_world1_art.ps1`; colisión de 32 px conservada por separado |
| `assets/generated/world1_moving_platform.png` | Plataforma móvil orgánica del Mundo 1 | Generado para este proyecto | Propiedad del proyecto | Pixel art procedural reproducible mediante `tools/gen_world1_moving_platform.ps1` |
| `assets/sprites/player.png` | Sprite 16x24, 24 poses, 17 colores | Generado para este proyecto | Propiedad del proyecto | Script procedural (System.Drawing), dibujado por parámetros de pose |
| `assets/sprites/player_hd.png` | Sprite HD 32×48, 24 poses | Generado y refinado para este proyecto | Propiedad del proyecto | Rediseño de alta densidad basado en la identidad y poses del sprite original |
| `assets/sprites/*.png` (enemigos y recogidas) | 9 hojas del mundo Bosque | Generado para este proyecto | Propiedad del proyecto | Script procedural (System.Drawing) |
| `assets/sprites/{slug,puddle,bat,shroom,explosion,checkpoint,fragment}.png` | Rediseño forestal de enemigos, efectos, checkpoint y fragmento | Generado para este proyecto | Propiedad del proyecto | Pixel art procedural y determinista mediante `tools/gen_world1_entities.ps1`; paleta Bosque, alpha duro y contratos de frames validados en origen |
| `assets/sprites/boss_turtle.png` | Jefe Guardián del Bosque, 5 estados de 64×48 | Generado para este proyecto | Propiedad del proyecto | Pixel art procedural y determinista mediante `tools/gen_boss_turtle.ps1` |
| `assets/sprites/white_1px.png` | Textura 1x1 | Generado para este proyecto | Propiedad del proyecto | Script procedural |
| `assets/tilesets/forest_tiles.png` | Tileset 16x16, 48 tiles | Generado para este proyecto | Propiedad del proyecto | Script procedural |
| `assets/backgrounds/{clouds_far,foliage_near,forest_silhouette,hills,mountains,sky_gradient}.png` | Capas de parallax procedurales | Generado para este proyecto | Propiedad del proyecto | Script procedural |
| `assets/ui/*.png` | Controles táctiles e iconos del HUD | Generado para este proyecto | Propiedad del proyecto | Script procedural |
| `assets/branding/proposals/*.png` | Tres propuestas de icono | Generado para este proyecto con OpenAI Image Generation | Propiedad del proyecto | Prompts específicos de Crystal Trails, 2026-07-27 |
| `assets/branding/icon_timy_foreground*.png` | Fuente adaptativa elegida | Generado para este proyecto con OpenAI Image Generation | Propiedad del proyecto | Variante sin fondo del concepto elegido |
| `assets/icon.png` | Icono 512x512 | Generado para este proyecto | Propiedad del proyecto | Derivado reproducible de la propuesta de Timy con `tools/build_app_icons.gd` |
| `assets/android/icon_192.png` | Icono launcher | Generado para este proyecto | Propiedad del proyecto | Derivado reproducible con `tools/build_app_icons.gd` |
| `assets/android/icon_adaptive_bg_432.png` | Icono adaptativo (fondo) | Generado para este proyecto | Propiedad del proyecto | Derivado reproducible con `tools/build_app_icons.gd` |
| `assets/android/icon_adaptive_fg_432.png` | Icono adaptativo (frente) | Generado para este proyecto | Propiedad del proyecto | Derivado reproducible con `tools/build_app_icons.gd` |
| `assets/android/icon_adaptive_mono_432.png` | Icono monocromo (Android 13+) | Generado para este proyecto | Propiedad del proyecto | Derivado reproducible con `tools/build_app_icons.gd` |
| `assets/audio/sfx/*.wav` (30 archivos) | Efectos de sonido | Generado para este proyecto | Propiedad del proyecto | Sintetizados por script (osciladores + envolvente) |
| `assets/audio/music/*.wav` (7 archivos) | 5 temas y 2 jingles | Generado para este proyecto | Propiedad del proyecto | Sintetizados por script (patrones de notas) |
| `assets/backgrounds/world_ice_v20.png` | Fondo panorámico del mundo 2 | Generado para este proyecto con OpenAI Image Generation | Propiedad del proyecto | Prompt específico de Montañas Heladas, 2026-07-28 |
| `assets/enemies/world2/*.png` | Saltador, espíritu de hielo y Yeti | Generado para este proyecto con OpenAI Image Generation y procesado local | Propiedad del proyecto | Hojas originales por estados, cromado y atlas reproducible con `tools/process_world2_art.gd` |
| `assets/tilesets/ice_tiles.png` | Tileset exacto 8×14 del mundo 2 | Generado para este proyecto | Propiedad del proyecto | Transformación reproducible del atlas técnico propio con `tools/process_world2_art.gd` |
| `assets/concepts/level01_texture_atlas/*.png` | Atlas original de terreno, raíces, roca, musgo y vegetación del nivel 1 | Generado para este proyecto con OpenAI Image Generation | Propiedad del proyecto | Prompt y pipeline documentados en `assets/concepts/level01_texture_atlas/PROMPT.md`, 2026-07-29 |
| `assets/third_party/sunnyland_tall_forest_cc0/**/*.png` | Capas, roca, musgo y vegetación fuente del bosque | Luis Zuno / ansimuz | CC0 1.0 Universal | [OpenGameArt](https://opengameart.org/content/sunnyland-tall-forest-environment), descarga 2026-07-29; copia de licencia en `docs/licenses/SUNNYLAND_TALL_FOREST_CC0.txt` |
| `assets/backgrounds/level_01_forest.png` | Fondo forestal transformado del Mundo 1 | Proyecto + Luis Zuno / ansimuz | Propiedad del proyecto + componentes CC0 1.0 | Generado por `tools/gen_level01_art.ps1`; recoloreado, reescalado y composición sobre las fuentes CC0 documentadas |

Hasta la v3 estos sprites eran **placeholders funcionales** para afinar el game feel. Ya no:
el fondo (v3), el tileset (v4), el personaje (v5) y los enemigos y recogidas (v6) son arte
hecho a propósito. `player_placeholder.png` se borró en la v5 y no queda nada que lo
referencie.

Que se generen por script no los hace provisionales, los hace **paramétricos**: subir toda
la resolución al doble es cambiar una constante de escala en cada generador en lugar de
redibujar 47 archivos a mano. Es la razón de haberlo montado así.

El audio también es original y sintetizado aquí: **ni un sample de terceros**. Los
efectos van en WAV por latencia, como pide §7. La música va en WAV en lugar de OGG
porque no hay codificador disponible en el pipeline actual; cuando haya música
definitiva se pasará a OGG Vorbis a ~128 kbps, que es lo que el documento pide y
lo que conviene para el tamaño del APK.

**Ninguna melodía deriva de ninguna obra con derechos.** Los temas son patrones
pentatónicos y menores generados a partir de escalas, no arreglos de nada. En
particular, y por §2, no hay ni rastro de *Somewhere Over the Rainbow* ni de
ninguna otra melodía reconocible.

## Motor y plantillas

| Componente | Licencia | Nota |
|---|---|---|
| Godot Engine 4.7 stable | MIT | Obliga a incluir el aviso de copyright de Godot y de sus dependencias de terceros en los créditos del juego (§UI). Godot expone la lista con `Engine.get_license_text()` y `Engine.get_copyright_info()`. |
| Poing Studios Godot AdMob Plugin 5.0.0 | MIT | Puente Android para Google Mobile Ads y UMP. Su aviso completo se empaqueta desde `addons/admob/LICENSE` y se muestra en los créditos. |

**Hecho en H7:** la pantalla de créditos muestra el aviso de licencia de Godot
completo y la lista de sus componentes de terceros, sacados del propio motor con
`Engine.get_license_text()` y `Engine.get_copyright_info()` en lugar de copiados a
mano, que es como se quedan desactualizados. Es una obligación de la MIT, no un
detalle opcional.

## Cuando se añada un asset de terceros

Requisitos, sin excepción:

1. Licencia compatible con uso comercial: **CC0**, **CC-BY** (con atribución
   cumplida en pantalla de créditos) o compra con recibo archivado.
2. Fila nueva en la tabla con: archivo, tipo, autor, licencia exacta con versión,
   URL de origen y fecha de descarga.
3. El recibo o el texto de la licencia, guardado en `docs/licenses/`.
4. Prohibido: assets de procedencia dudosa, "encontrados en internet", rips de
   otros juegos, o material generado a partir de obras con derechos vigentes.

## Prohibiciones permanentes (§2)

- Nada de `Rainbow Islands`, `Bubble Bobble`, `Taito` ni variantes reconocibles
  en título, metadatos, código, assets o materiales de tienda.
- Nada de sprites, tilesets, layouts, fuentes o sonidos extraídos o recreados
  píxel a píxel de ningún original.
- Nada de melodías con derechos vigentes, incluido cualquier arreglo de
  *Somewhere Over the Rainbow*.
