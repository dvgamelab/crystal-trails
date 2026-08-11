# Atlas complementarios del Mundo 1

- Fecha: 2026-07-29
- Modo: herramienta integrada OpenAI Image Generation
- Formato de trabajo: PNG opaco sobre croma `#FF00FF`
- Formato de integración: PNG RGBA con fondo transparente
- Procesado reproducible: `tools/process_level01_texture_atlas.ps1`
- Integración reproducible: `tools/gen_world1_art.ps1`
- Referencia de estilo: atlas original aprobado de Crystal Trails,
  `assets/concepts/level01_texture_atlas/forest_decal_atlas_chroma.png`

Estas cinco hojas se generaron expresamente para Crystal Trails. No incluyen
packs de pago, material descargado ni sprites procedentes de otros juegos. Cada
hoja contiene 12 piezas aisladas en una cuadrícula de 4 columnas por 3 filas:
60 piezas nuevas, que se suman a las 12 del atlas original.

## Reglas compartidas

Los cinco encargos usaron estas restricciones:

- Lienzo horizontal de 1536 por 1024 píxeles.
- Fondo plano, uniforme y opaco de color `#FF00FF`.
- Cuadrícula estricta 4x3, con separaciones anchas y sin solapamientos.
- Sin texto, etiquetas, interfaz, personajes, damero ni sombras sobre el croma.
- Pixel art 16-bit de alta densidad, bordes duros y siluetas jugables.
- Paleta coherente de tierra marrón cálida, musgo oliva/teal, piedra gris-verde
  y luz superior izquierda.
- Formas erosionadas, orgánicas y asimétricas; nunca bloques cuadrados
  repetidos.
- Piezas utilizables como macrotiles y decals de 64, 128 y 256 píxeles sobre
  una colisión independiente de 32 píxeles.

## 1. Terreno y transiciones

Archivos:

- `world1_terrain_chroma.png`
- `world1_terrain_alpha.png`
- Fuente conservada:
  `call_9s1Nu2VicsQMQ0CuBoyILyQk.png`

Contenido encargado: cuatro cornisas de tierra claramente diferentes
(musgo, erosión, raíces y piedra), esquinas exteriores e interiores, pendientes
izquierda/derecha, pilar estrecho y franja inferior/techo con raíces colgantes.

## 2. Raíces, rocas y erosión

Archivos:

- `world1_roots_rocks_chroma.png`
- `world1_roots_rocks_alpha.png`
- Fuente conservada:
  `call_KqXHqO6ZejQFQ7YNHrhKIZy8.png`

Contenido encargado: cuatro redes de raíces con trazados distintos, cuatro
formaciones rocosas de silueta diferente y cuatro composiciones mixtas de
raíces, piedra, musgo, tierra erosionada y cavidades.

## 3. Vegetación y hojarasca

Archivos:

- `world1_vegetation_chroma.png`
- `world1_vegetation_alpha.png`
- Fuente conservada:
  `call_IFn9fngjXhcYX0AVOmsrE6R7.png`

Contenido encargado: helechos, hojas anchas, arbustos y setas; cuatro franjas
distintas de hierba/musgo; lianas, masas de primer plano y pequeños parches de
hojarasca, ramas y guijarros.

## 4. Madera, troncos y escalada

Archivos:

- `world1_climb_wood_chroma.png`
- `world1_climb_wood_alpha.png`
- Fuente conservada:
  `call_FfumiVENUVapDxW6PJOY9MZu.png`

Contenido encargado: cuatro plataformas distintas de tronco, madera y raíces;
columnas de piedra y tronco; remates laterales, partes inferiores, tocón y
piezas de unión para las zonas de escalada.

## 5. Cuevas, secretos y cristales

Archivos:

- `world1_caves_crystals_chroma.png`
- `world1_caves_crystals_alpha.png`
- Fuente conservada:
  `call_Gl6utHIujS6WxR0gGcsVjcCQ.png`

Prompt específico:

> Create a new complementary environment sprite atlas for Crystal Trails
> World 1, matching the exact high-detail handcrafted 16-bit pixel-art style,
> scale language, palette, lighting, edge treatment, and organic richness of
> the provided approved forest atlas. Use a strict 4x3 layout on a uniform
> opaque `#FF00FF` background. Row 1: mossy cave wall, subtly cracked secret
> wall, root-and-rock cave arch, rocky ceiling with hanging roots. Row 2:
> disguised root door, breakable boulder cluster, forest shrine/pedestal,
> mossy checkpoint stump with crystal cradle. Row 3: cyan crystal cluster,
> amber crystal cluster, mixed embedded crystals, bioluminescent
> mushroom/moss/root patch. Keep crystal glow restrained and the forest palette
> dominant. No overlaps, text, labels, UI, characters, checkerboard or cast
> shadows; hard pixel edges and clean gameplay silhouettes.

## Conversión del croma

Ejemplo:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\process_level01_texture_atlas.ps1 `
  -Source assets\concepts\world1_atlases\world1_terrain_chroma.png `
  -Output assets\concepts\world1_atlases\world1_terrain_alpha.png
```

La validación final exige 1536x1024, esquinas transparentes, alfa endurecido,
12 celdas no vacías y cero píxeles magenta dominantes visibles.
