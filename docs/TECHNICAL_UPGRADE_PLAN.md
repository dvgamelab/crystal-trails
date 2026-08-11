# Plan técnico de modernización

Fecha: 2026-07-26 · Punto de partida: **v1** · Rama de seguridad: `backup/pre-modernizacion`

## La decisión que condiciona todo: 640 × 360 con tiles de 32 px

El prompt pide 640 × 360 de resolución interna y tiles de 32 o 48 px. Las dos cosas van
juntas y **no es negociable que vayan juntas**, por aritmética:

| Configuración | Tiles en pantalla | Efecto |
|---|---|---|
| 320×180, tiles 16 | 20 × 11 | actual |
| **640×360, tiles 16** | **40 × 22** | ❌ el doble de nivel visible, personaje la mitad de grande, toda la geometría diseñada deja de significar lo mismo |
| **640×360, tiles 32** | **20 × 11** | ✅ mismo encuadre, **el doble de densidad de píxel** |

Con tiles de 32 se conserva exactamente el encuadre: el muro infranqueable sigue midiendo
3 tiles, el foso sigue midiendo 3 tiles, la cámara sigue enseñando lo mismo. Lo único que
cambia es que cada tile tiene 4 veces más píxeles para dibujar detalle.

### Lo que arrastra el cambio

**1. Los mapas ASCII no cambian.** Son rejillas de tiles y `tile_size` es una propiedad
del `LevelConfig`. Cambiar 16 → 32 conserva el layout exacto de los 9 niveles. Esto es la
razón de que la migración sea viable: si los mapas fuesen coordenadas en píxeles, habría
que rehacerlos.

**2. Todos los valores de física se duplican.** Están en px/s y px/s², y el mundo pasa a
medir el doble en píxeles:

| Valor | v1 | Tras migrar |
|---|---|---|
| `move_speed` | 104 | 208 |
| `acceleration` | 760 | 1520 |
| `ground_friction` | 1200 | 2400 |
| `air_acceleration` | 700 | 1400 |
| `air_friction` | 400 | 800 |
| `jump_height` | 40 | 80 |
| `gravity` | 1300 | 2600 |
| `fall_gravity` | 1600 | 3200 |
| `max_fall_speed` | 520 | 1040 |
| `apex_threshold` | 45 | 90 |
| `floor_snap_length` | 4 | 8 |
| `hard_land_speed` | 300 | 600 |
| Arco: `segment_size` | 8 | 16 |
| Arco: `arc_rise` | 26 | 52 |
| `collapse_fall_speed` | 440 | 880 |
| Marea: `tide_speed` | 6,0–7,5 | 12,0–15,0 |
| `wind_force` por nivel | ±30 | ±60 |

Los valores **adimensionales no se tocan**: `turn_multiplier`, `jump_cut_multiplier`,
`coyote_time`, `jump_buffer_time`, `apex_hang_time`, `apex_gravity_scale`, `land_squash`,
`jump_stretch`, `squash_recovery`, `lifetime`, `cooldown`, `chain_window`.

Esto es importante: **duplicar los tiempos rompería el game feel**. El coyote time son
0,09 s tanto si el mundo mide 320 como 640 px de ancho.

**3. Todo el arte se redibuja a 2×, no se escala.** Escalar ×2 produce bloques de 2 × 2 y
se ve *peor* que el original, porque delata el escalado. Hay que redibujar aprovechando
los píxeles nuevos para meter detalle.

**4. El HUD, los controles táctiles y los paneles se reajustan.** Están en coordenadas de
viewport (320 × 180), así que todos sus números se duplican. La ventaja: con 640 × 360, un
icono de HUD puede medir 16 × 16 en lugar de 8 × 8, y un slider mide 16 px de alto, que ya
es usable con el pulgar.

**5. La comprobación de alcance del salto cambia de número.** El foso de 3 tiles pasa a
medir 96 px y el alcance del salto pasa a ~114 px. La sonda mide el **margen**, no el
número absoluto, así que sigue valiendo — pero `MIN_JUMP_REACH` hay que duplicarlo.

### Riesgo y mitigación

| Riesgo | Mitigación |
|---|---|
| El game feel cambia sin que se note en las sondas | La sonda mide velocidad punta, altura efectiva y alcance del salto **en tiles**, no en píxeles: si la proporción se mantiene, el tacto se mantiene |
| Se olvida duplicar un valor y algo se mueve a media velocidad | Tabla exhaustiva arriba + una comprobación que verifica que la altura efectiva del salto sigue siendo **2,7 tiles** y que el muro de 3 tiles sigue siendo infranqueable |
| El rendimiento cae en móvil de gama baja | 640×360 son 4 veces más píxeles de fill rate. Con `gl_compatibility` y 2D plano el coste es bajo, pero hay que **medirlo** con el limitador de FPS del modo desarrollador |
| Los guardados existentes dejan de valer | No: el save guarda ids de nivel, récords y fragmentos, nada en píxeles. **Los tiempos récord sí quedan comparables**, porque el nivel es el mismo |
| Todo el arte queda desparejado a mitad de migración | Se migra **arte primero, resolución después**: mientras el arte nuevo se dibuja a 2×, el juego sigue a 320×180 y el arte nuevo se ve a mitad de tamaño pero correcto. El cambio de resolución es el último paso y es de una línea |

## Orden de trabajo real

Reordenado respecto a la Fase 31 por una razón: **el cambio de resolución va casi al
final**, no al principio. Si se hace primero, todo el arte viejo se ve a mitad de tamaño
durante todo el proceso y no se puede juzgar nada.

### Bloque A — Fundamentos que no dependen del arte ✅ EMPEZADO

| # | Tarea | Estado |
|---|---|---|
| A1 | Versionado v1/v2/v3 en los tres sitios + comprobación | ✅ hecho |
| A2 | Rama de seguridad | ✅ `backup/pre-modernizacion` |
| A3 | Auditoría (5 documentos) | ✅ hecho |
| A4 | Opciones gráficas completas: calidad, vsync, FPS, partículas, iluminación, parallax, escala de UI | ⬜ |
| A5 | Componentes de UI que faltan: slider, pestañas, confirmación, tarjeta, tooltip, notificación | ⬜ |
| A6 | Estados de botón que faltan: seleccionado, bloqueado, cargando | ⬜ |
| A7 | Transiciones variadas: fundido pixelado, cortinilla, iris, mosaico | ⬜ |
| A8 | Diálogo de confirmación en acciones destructivas | ⬜ |

### Bloque B — Arte a 2× (el bloque largo)

| # | Tarea | Depende de |
|---|---|---|
| B1 | Tileset completo del Bosque a 32 px: 47 tiles con esquinas, bordes, variantes y decoración | — |
| B2 | Autotiling por reglas de vecindad | B1 |
| B3 | Fondo multicapa: cielo con degradado, montañas, colinas, bosque, vegetación | — |
| B4 | Personaje a 32×48 con las 19 animaciones de la Fase 7 | — |
| B5 | Los 5 enemigos y el jefe a 2× con aviso visual propio | — |
| B6 | Cofres con 5 estados y coleccionables animados | — |
| B7 | Iconos de HUD a 16×16 y tipografía elegida | — |
| B8 | Efectos nuevos: hojas, fragmentos, estelas, ondas, resplandores | — |

### Bloque C — El interruptor

| # | Tarea | Depende de |
|---|---|---|
| C1 | `tile_size` 16 → 32 en los 9 `LevelConfig` | B1 |
| C2 | Duplicar los 17 valores de física de la tabla | C1 |
| C3 | Resolución interna 320×180 → 640×360 | C1, C2 |
| C4 | Duplicar coordenadas de HUD, controles táctiles y paneles | C3 |
| C5 | Reverificar las 474 comprobaciones y medir FPS en gama baja | C4 |

### Bloque D — Lo que el arte nuevo habilita

| # | Tarea | Depende de |
|---|---|---|
| D1 | Iluminación 2D: ambiental, sombras de contacto, luces locales, brillo en gemas | C3 |
| D2 | Pantalla de inicio con logo y fondo animado | A5 |
| D3 | Selección de niveles con tarjetas, miniaturas y medallas | A5, B1 |
| D4 | Victoria con conteo animado, medalla y rango | A5 |
| D5 | Pantalla de controles con reasignación e iconos por dispositivo | A5 |
| D6 | Sistema de notificaciones y tutoriales reutilizable | A5 |

### Bloque E — Cierre

| # | Tarea |
|---|---|
| E1 | Accesibilidad completa: escala de texto y UI, alto contraste, daltonismo, reducir movimiento |
| E2 | Optimización: atlas, draw calls, pooling, medición en gama baja |
| E3 | Pruebas en las 6 resoluciones y con los 4 tipos de control |
| E4 | `QA_CHECKLIST.md`, `BUGS_FOUND.md`, `FINAL_UPGRADE_REPORT.md` |

## Lo que NO se va a hacer, y por qué

Es más honesto decirlo que dejarlo abierto:

| Petición del prompt | Por qué no |
|---|---|
| **Sistema de ranuras de guardado** (Fase 13) | El juego tiene **un** save. Añadir ranuras es una funcionalidad nueva de diseño, no una mejora visual, y el documento maestro no la pide. Se puede hacer, pero es una decisión tuya, no una consecuencia de modernizar el arte |
| **Logros** (Fase 12) | Igual: sistema nuevo, no modernización. Y en §12 del documento maestro los logros son **[POST]** |
| **Estadísticas como pantalla** | Los datos existen en el save; mostrarlos es una pantalla nueva. Barato, pero es alcance nuevo |
| **Subtítulos** (Fase 29) | No hay diálogos hablados. Aplicarlo sería inventar contenido |
| **Filtro CRT y scanlines** (Fase 16) | Se pueden añadir, pero **desactivados por defecto** como pide el prompt. Prioridad baja: a 640×360 con escalado entero el juego ya se ve como se pretende, y un CRT encima resta legibilidad en móvil |
| **Voces** (Fase 23) | No hay |
| **Reducir a 8 bits** | Descartado por ti explícitamente |

## Criterio para dar cada bloque por terminado

El mismo de siempre en este proyecto: **nada se declara hecho sin haberlo ejecutado.**
Cada bloque cierra con las 474+ comprobaciones en verde, capturas nuevas donde el cambio
sea visual, y una entrega numerada (v2, v3…) con su APK verificado.
