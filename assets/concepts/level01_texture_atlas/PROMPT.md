# Atlas de texturas del bosque — fuente

- Fecha: 2026-07-29
- Modo: herramienta integrada OpenAI Image Generation
- Archivo fuente: `forest_decal_atlas_chroma.png`
- Archivo RGBA procesado: `forest_decal_atlas_alpha.png`
- Procesado reproducible: `tools/process_level01_texture_atlas.ps1`
- Integración: `tools/gen_level01_art.ps1`

No se utilizó ningún pack de pago. Las dos imágenes de referencia fueron la
dirección artística aportada en el hilo y el paint-over original creado para
Crystal Trails.

## Prompt final

Create a production-ready 2D pixel-art environment decal atlas for Crystal
Trails, matching the lush handcrafted forest material quality of the two
reference images. This is NOT a scene and NOT a mockup. It must be a clean
asset sheet on one perfectly flat solid chroma-magenta background, exact color
#FF00FF, with no shadows cast onto the background, no transparency, no
checkerboard, no text, no labels, no UI, no characters, no objects crossing
cell boundaries.

Use a strict 4 columns × 3 rows layout with wide magenta gutters. Each cell
contains exactly one isolated side-view game asset, fully visible and centered:

- Row 1: a horizontal soil ledge with grass/moss cap; a root-arch variant; a
  concave cliff/cave lip; a vertical cliff face.
- Row 2: two different root networks; an angular mossy rock cluster; a long
  moss fringe.
- Row 3: a fern/broadleaf cluster; a low leafy shrub; a mossy rock-and-root
  cluster; leaf litter, twigs, mushrooms and pebbles.

Style: cohesive high-detail 16-bit pixel art, hard pixel edges, limited deep
teal/olive/earth/gray-green palette, top-left light and readable silhouettes.
Roots must be woody, knotted and irregular, not tubes or Bézier bands. Rocks
must be angular and clustered, not circles. Grass must form clumps, gaps and
uneven drapes, not a flat strip. Assets must work over a 32 px collision grid
at visual sizes of 64, 128 and 256 px.
