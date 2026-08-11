# Guía de dirección artística

Estilo: **pixel art retro moderno**, referencia de 16/32 bits. Alta resolución de salida,
píxel nítido, paleta controlada. No es arte vectorial, no es realista, no lleva sprites
suavizados.

## Rejilla y tamaños

Todo se mide en la **rejilla base** para que nada quede desparejado. Un asset que no
respete la rejilla se nota inmediatamente, y es el error más común al mezclar arte nuevo
con arte viejo.

| Elemento | v1 (actual) | Objetivo |
|---|---|---|
| Resolución interna | 320 × 180 | **640 × 360** |
| Tile | 16 × 16 | **32 × 32** |
| Personaje | 16 × 24 | **32 × 48** |
| Enemigo pequeño | 16 × 12 | **32 × 24** |
| Enemigo grande | 16 × 20 | **32 × 40** |
| Jefe | 40 × 40 | **80 × 80** |
| Coleccionable | 8–10 | **16–20** |
| Icono de HUD | 8 × 8 | **16 × 16** |
| Botón táctil | 32 × 32 | **64 × 64** |
| Efecto de partícula | 7–8 | **14–16** |

**Regla dura:** ningún asset con resolución visual incompatible. Si un sprite se dibuja a
32 px de rejilla, sus píxeles miden lo mismo que los del tile. Nada se escala a mano.

## Paleta

Base: `assets/palettes/forest.gpl`, **24 colores** por mundo. Se mantiene y se amplía a
32 para dar sitio a los tonos intermedios que hoy faltan (el problema medido: la mayoría
de sprites usa 2–6 colores, que es lo que los hace parecer planos).

Uso funcional del color, y esto no es decorativo — es lo que hace el juego legible:

| Función | Tratamiento |
|---|---|
| **Jugable** (personaje, enemigos, plataformas) | saturación alta, contraste alto contra el fondo |
| **Fondo** | saturación **reducida** y valor desplazado hacia el cielo: nunca compite con lo jugable |
| **Peligro** | rojo–naranja cálido, siempre con **forma** además de color (púas, chispa) |
| **Recompensa** | dorado y cian brillante, con brillo propio |
| **Información** (HUD) | blanco con contorno oscuro, ámbar para lo urgente |
| **Bloqueado** | desaturado al 30 % y oscurecido, **nunca solo desaturado**: hay que distinguirlo sin color |
| **Sendero de cristal** | prismático blanco–cian–violeta. **Nunca las 7 franjas de arcoíris** (§2) |

Toda información basada en color lleva **una segunda señal**: forma, icono, posición o
animación. Es requisito de accesibilidad y además mejora la lectura de todos.

## Luz y volumen

- **Dirección de luz fija:** arriba-izquierda, 45°. Coherente en todo el juego.
- **Volumen por grupos de píxeles**, no por degradados. Tres valores por material:
  luz, base, sombra. Un cuarto valor solo para el brillo especular puntual.
- **Contorno:** 1 px, color oscuro derivado del material (no negro puro). El contorno se
  **omite** en el lado iluminado para que el volumen se lea.
- **Sombra de contacto** bajo todo lo que se apoye: elipse achatada, oscurecimiento por
  multiplicación, nunca desenfoque gaussiano.
- **Iluminación 2D cuantizada.** Una luz suave y continua sobre pixel art delata que el
  pixel art es falso; hay que escalonarla en 3–4 pasos.

## Fondo: 8 capas

De atrás a delante, con su factor de parallax:

| # | Capa | Parallax | Saturación |
|---|---|---|---|
| 1 | Cielo (degradado) | 0,00 | media |
| 2 | Nubes muy lejanas | 0,05 | muy baja |
| 3 | Montañas lejanas | 0,15 | muy baja, azulada |
| 4 | Colinas intermedias | 0,30 | baja |
| 5 | Bosque / siluetas | 0,50 | baja, oscura |
| 6 | Vegetación cercana | 0,75 | media |
| 7 | Partículas ambientales | independiente | baja |
| 8 | Niebla / atmósfera | 0,90 | muy baja, aditiva |

**Perspectiva atmosférica:** cuanto más lejos, menos saturado y más cerca del color del
cielo. Es lo que crea profundidad sin necesidad de más detalle.

**Límite:** el fondo nunca debe dificultar ver una plataforma, un enemigo o un
coleccionable. Si hay duda, el fondo pierde.

## Tipografía

| Uso | Tamaño en viewport de 640×360 | Mínimo |
|---|---|---|
| Título de pantalla | 24 px | — |
| Botón y fila de menú | 16 px | 16 |
| Texto informativo | 16 px | 16 |
| Dato del HUD | 16 px | 16 |
| Nota secundaria | 12 px | 12 |

Todo texto sobre el juego lleva **contorno de 1–2 px** o sombra. Sin eso, el blanco
desaparece sobre el cielo claro.

## Animación

| Acción | Frames | FPS |
|---|---|---|
| Idle | 4 | 6 |
| Idle alternativo (cada ~8 s) | 6 | 8 |
| Caminar | 6 | 10 |
| Correr | 8 | 12 |
| Salto (inicio / subida / ápice / caída) | 2 / 1 / 2 / 1 | — |
| Aterrizaje | 3 | 14 |
| Daño | 2 | 10 |
| Muerte | 6 | 8 |
| Victoria | 6 | 8 |

Principios que se aplican: **anticipación** antes de cada acción, *squash & stretch*
moderado (ya implementado, 1,25 al aterrizar y 1,15 al saltar), **movimiento secundario**
en pelo y ropa con un frame de retardo, y **parada de impacto** de 60–90 ms en los golpes
importantes (ya implementado).

## Lo que está prohibido

- Escalar un sprite a un factor no entero.
- Mezclar rejillas de 16 y 32 px en la misma escena.
- Desenfoque gaussiano sobre pixel art.
- Antialiasing en los bordes de los sprites.
- Degradados suaves dentro de un sprite.
- Rotación de sprites en ángulos no múltiplos de 90° sin rehacer el frame.
- Posiciones fraccionarias en cámara, sprites o tiles.
- Las 7 franjas del arcoíris, en cualquier contexto (§2).
