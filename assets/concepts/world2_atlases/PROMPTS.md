# Macro-atlas authored del Mundo 2

- Fecha: 2026-08-06
- Modo: herramienta integrada OpenAI Image Generation (`imagegen`)
- Caso de uso: `style-transfer`
- Formato de trabajo: PNG opaco sobre croma `#FF00FF`
- Formato de integración: PNG RGBA con fondo transparente
- Procesado reproducible: `tools/process_level01_texture_atlas.ps1`
- Integración: `tools/gen_world2_art.ps1`

Las seis hojas conservan el contrato aprobado del Mundo 1: lienzo de
1536x1024, cuadrícula estricta 4x3 y doce macroformas aisladas por hoja. La
primera imagen de cada encargo fue el atlas equivalente del bosque como objetivo
de edición; `world2_terrain_chroma.png` se usó después como referencia compartida
de paleta, nieve, iluminación y densidad.

## Restricciones compartidas del prompt

> Production 2D game environment macro-asset atlas for Crystal Trails ice
> world. Preserve the edit target's exact strict 4 columns x 3 rows layout,
> per-cell functional role, approximate silhouette and scale. High-density
> handcrafted 16-bit pixel art, crisp hard pixel edges, readable gameplay
> silhouettes, cold top-left light, deep navy occlusion, cyan ice highlights,
> pale snow and restrained violet only in deep cracks. Preserve the 1536x1024
> canvas, wide gutters and exactly one centered, fully visible isolated asset
> per cell. Use a perfectly flat, uniform, opaque exact #FF00FF background with
> no shadows, gradients, texture or lighting variation. Do not use #FF00FF in
> the assets. No overlap, text, labels, UI, characters, logos, watermark,
> checkerboard or blur.

## Contenido específico por hoja

### `world2_base`

- Cornisa glaciar horizontal, arco erosionado, labio cóncavo y pared vertical.
- Dos redes de fisuras, roca congelada y fleco largo de nieve/carámbanos.
- Vegetación alpina helada, arbusto oscuro bajo nieve, composición mixta de
  hielo-roca-cristal y restos pequeños.

### `world2_terrain`

- Cuatro cornisas distintas de nieve, hielo estratificado y pizarra congelada.
- Cuatro esquinas, entrantes y cortes de acantilado.
- Pendientes izquierda/derecha, pilar estrecho y techo colgante.

### `world2_roots_rocks`

- Cuatro redes distintas de fisuras, vetas glaciares y estratos fracturados.
- Cuatro formaciones angulares de pizarra e hielo azul.
- Cuatro mezclas de roca, hielo, cavidades, carámbanos y cristales escasos.

### `world2_vegetation`

- Matorral alpino, juncos rígidos, hojas oscuras enterradas y flores de hielo.
- Cuatro flecos horizontales distintos de nieve rota, liquen y carámbanos.
- Colgantes helados, masas de primer plano y restos de ramas/pizarra/nieve.

### `world2_climb_wood`

- Cuatro plataformas distintas de madera antigua, pizarra rúnica e hielo.
- Cuatro soportes verticales con madera, piedra tallada y hielo envolvente.
- Remates, partes inferiores, pedestal/tocón helado y uniones modulares.

### `world2_caves_crystals`

- Pared de cueva, muro secreto agrietado, arco y techo con carámbanos.
- Puerta rúnica, bloque rompible, santuario y baliza/checkpoint congelado.
- Cristal cian, cristal violeta, mezcla incrustada y parche bioluminiscente.

## Conversión y validación

El conversor recomendado por la habilidad `imagegen` no pudo ejecutarse porque
el equipo no dispone de Python. Se usó el conversor PowerShell del propio
proyecto, el mismo que produjo los atlas aprobados del bosque. Todas las hojas
finales cumplen:

- 1536x1024 px;
- doce celdas con alfa útil;
- cuatro esquinas transparentes;
- cero muestras magenta visibles;
- bordes endurecidos para pixel art.
