# Sistema de tiles orgánicos

## Objetivo

El terreno conserva una rejilla física de 32×32, pero deja de presentarla como unidad
visual. La colisión y el arte están desacoplados: las transparencias, raíces, grietas,
carámbanos y salientes no cambian el espacio jugable.

## Capas

De atrás hacia delante:

1. `BackDecorTiles` (`z = -10`): paredes oscuras sólo en galerías acotadas. Deja huecos
   estables para que el fondo, la niebla y la iluminación sigan visibles.
2. `DecorTiles` (`z = -5`): sombras de contacto y vegetación que queda detrás de las
   entidades.
3. `Tiles` (`z = 0`): único plano con terreno y colisión.
4. `FrontDecorTiles` (`z = 5`): raíces, carámbanos, cristales y transiciones que cruzan
   los límites del tile. Nunca tiene colisión.

Las variantes se eligen con un hash de coordenada y una sal. Un nivel produce siempre
la misma composición, pero dos sistemas no caen en el mismo patrón.

## Atlas 8×14

| Fila | Función | Colisión |
|---|---|---|
| 0–4 | terreno base, esquinas, madera y piedra | sólida o one-way según pieza |
| 5 | decoración apoyada | no |
| 6 | superficies vivas | sólida |
| 7 | tierra con raíces, grava, musgo y cristales | sólida |
| 8 | pared de fondo | no |
| 9 | remates colgantes | no |
| 10 | bordes alternativos y plataformas naturales | sólida / one-way |
| 11 | transiciones superpuestas | no |
| 12 | roca lateral erosionada | sólida |
| 13 | plataforma de madera fina y rota | one-way |

Las filas decorativas no deben recibir polígonos. `tools/gen_tileset_resource.ps1`
genera los recursos de bosque e hielo y evita que esa regla dependa de edición manual.

## Identidad por bioma

Biomas disponibles:

- Bosque: césped, flores, musgo, raíces, ramas, piedras y cristal cian.
- Hielo: nieve irregular, hielo roto, carámbanos, grietas, roca fría y cristales.
  `tools/process_world2_art.gd` sustituye las filas decorativas; no es un recolor simple.

Para un bioma nuevo se conserva la topología del atlas y se redibujan materiales y
filas decorativas:

- volcán: roca fracturada, lava en grietas, ceniza;
- cueva: estalactitas, humedad, cristal y roca oscura;
- desierto: arena erosionada, piedra seca y cactus pequeños;
- costa: roca húmeda, algas y conchas;
- pantano: barro, agua, raíces y vegetación densa.

No se debe declarar un bioma terminado hasta que tenga su atlas, fondo y niveles; el
sistema ya admite la misma topología mediante `LevelConfig.tileset_path`.

## Regeneración y validación

```powershell
powershell -ExecutionPolicy Bypass -File tools\gen_tileset.ps1
powershell -ExecutionPolicy Bypass -File tools\gen_tileset_resource.ps1
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tools/process_world2_art.gd
```

Después se reimporta el proyecto y se ejecutan `ct_probe` y `world2_probe`. Las pruebas
comprueban el número de piezas, alfa real, ausencia de colisión en las tres capas
decorativas, one-way en plataformas y equivalencia entre el mapa ASCII y las celdas
con terreno.
