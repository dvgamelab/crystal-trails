# Hojas macro del Mundo 3 — Tierras Volcánicas

- Fecha: 2026-08-07
- Origen: **autoradas en código**, no encargadas a un generador de imágenes
- Generador: `tools/gen_world3_atlas.ps1` + `tools/world3_atlas.cs`
- Formato: PNG RGBA de 1536×1024, rejilla estricta 4×3, fondo transparente
- Regeneración: `powershell -ExecutionPolicy Bypass -File tools\gen_world3_atlas.ps1`

## Por qué no hay prompts

Las seis hojas del Mundo 2 se encargaron a una herramienta de generación de imágenes
y su procedencia está en `assets/concepts/world2_atlases/PROMPTS.md`. Aquí no había
una disponible, y bajar el listón no era una opción.

La salida es la que este proyecto ya usa para casi todo su arte —tileset, entidades,
jefe, controles táctiles—: **dibujarlo con código**. Tiene dos ventajas sobre el
encargo, además de ser posible:

- **Es determinista.** Volver a ejecutar el generador produce los mismos bytes. Las
  hojas no son un activo irrepetible que haya que custodiar: son una salida.
- **Se corrige por partes.** Si una pieza no funciona se ajusta su primitiva y se
  rehornea en nueve segundos, sin volver a encargar la hoja entera ni arriesgarse a
  que las otras once cambien.

## Cómo está repartido el trabajo

- **La forma** la define `gen_world3_atlas.ps1` con polígonos y curvas de GDI+ sobre
  una máscara de tres códigos: cuerpo, veta caliente y cristal.
- **El material** lo aplica `world3_atlas.cs`: basalto columnar por Voronoi
  anisótropo, grietas que arden con la profundidad, costra de ceniza en las caras que
  miran al cielo, luz de canto a 45° y derrame de resplandor contenido.

Separarlos permite retocar el diseño sin tocar la técnica y al revés.

## Paleta

La fijó la fase 1 de CT-BL-022 midiendo separación de tono contra la vida roja del
HUD, la moneda, la camiseta del personaje y el tono dominante del mundo de hielo:

- **Basalto índigo**, tono 272°, nueve pasos de rampa.
- **Lava**, cinco pasos, y es el **único color caliente permitido en el bioma**. Si
  algo es naranja, mata.
- **Ceniza**, tres pasos, para las superficies horizontales expuestas.

## Contenido de las hojas

| Hoja | Papel |
|---|---|
| `world3_base` | cornisas, fleco de goterones, muro agrietado, montón, cristales, colada, chimenea |
| `world3_terrain` | cornisas, terrazas escalonadas, muro, pilares, fleco |
| `world3_strata` | grietas, muros, montones, escombro, agujas |
| `world3_vents` | chimeneas, coladas, cristales, agujas |
| `world3_platforms` | repisas con goterones, columnatas, pilares |
| `world3_caves` | arcos, cristales, colada, chimenea, grietas |

## Decisiones que costaron una iteración

- **`[int]` redondea, no trunca.** `[int](3/4)` vale 1. Con eso, cuatro de las doce
  piezas aterrizaban en la fila de al lado y dejaban dos celdas vacías.
- **Las grietas no son curvas.** La primera versión trazaba una senoide con un pincel
  de nueve píxeles: salía un arco pintado. Una fractura avanza en tramos rectos con
  giros bruscos, y fina, porque el resplandor lo pone el derrame y no el grosor.
- **Los montones se apilan en hileras.** Sembrar bloques al azar dentro de un
  rectángulo da fragmentos flotando; un montón se lee porque las piedras se apoyan
  unas en otras.
- **Los taludes van en escalones.** Una hipotenusa recta es una cuña geométrica. El
  basalto columnar se rompe por juntas verticales, así que sube a peldaños.
- **Una colada no es una elipse.** El borde tiene que seguir la piedra: superficie
  casi plana con ondulación corta y los extremos subiendo a encontrarse con la orilla.

## Verificación

Las seis pasan el importador real del pipeline (`Import-AtlasPack` de
`tools/world2_atlas.ps1`): 1536×1024, doce celdas con píxeles opacos, transparencia
útil y cero croma magenta. El generador además aborta si alguna celda queda con menos
de 4000 px de cuerpo, que es el fallo que dejaría al recortador sin nada que recortar.

Estas hojas **no viajan en el APK**: `assets/concepts/*` está en el `exclude_filter`
del preset de exportación, igual que las del Mundo 2.
