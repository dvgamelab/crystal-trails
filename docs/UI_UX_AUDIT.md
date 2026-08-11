# Auditoría de interfaz y experiencia

Fecha: 2026-07-26 · Versión auditada: **v1**

## Resumen en una frase

La **arquitectura** de interfaz ya es la que pide la Fase 26 —hay una base común con
componentes reutilizables y un tema central—, así que aquí no hay que reconstruir nada
desde cero. Lo que falta son **componentes que no existen** (slider, pestañas, diálogo de
confirmación, tarjeta de nivel, ranura de guardado, tooltip), **pantallas que no
existen** (inicio, selección de partida, controles, logros, estadísticas, victoria con
conteo) y **estados de botón** que el tema no define.

## Lo que ya está resuelto

| Fase del prompt | Estado |
|---|---|
| 26 · componentes reutilizables | 🟡 parcial — hay 10 constructores en `MenuScreen`, faltan 9 |
| 26 · tema global | ✅ `UiTheme` centraliza colores, tipografía, bordes, StyleBox y formato de tiempo |
| 12 · navegación con teclado y mando | ✅ foco nativo, foco inicial correcto, marca de foco visible |
| 15 · pausa real | ✅ el árbol se detiene de verdad; el menú usa `PROCESS_MODE_ALWAYS` |
| 16 · opciones por pestañas | 🟡 páginas en lugar de pestañas: Audio, Controles, Accesibilidad, Idioma |
| 17 · controles táctiles configurables | ✅ tamaño, opacidad, zurdo/diestro, 3 esquemas, arrastrar para recolocar |
| 18 · Game Over | ✅ recién añadida, con dos salidas |
| 20 · transiciones | 🟡 solo fundido a negro de 0,26 s; falta variedad pixelada |
| 22 · créditos | ✅ con aviso MIT de Godot obligatorio, sacado del motor |
| 25 · safe areas | ✅ `SafeArea` aplicada al HUD y a los controles táctiles |
| 29 · accesibilidad | 🟡 sacudida y fogonazos regulables; faltan 8 ajustes más |

**No hay duplicación grave.** El recuento de nodos creados a mano lo confirma: 13 en
`menu_screen.gd` (donde deben estar, es la base) y 6 en `hud.gd` (que no es un menú). Las
siete pantallas suman 25+54+56+60+80+121+211 = 607 líneas para siete pantallas, o sea
unas 87 líneas cada una, porque el marco, el tema, el sonido y el foco los pone la base.

## Componentes que faltan (Fase 26)

| Componente | ¿Existe? | Dónde hará falta |
|---|---|---|
| Botón | ✅ `add_action` | — |
| Panel | ✅ marco de `MenuScreen` | — |
| Toggle | ✅ `add_toggle` | — |
| Stepper | ✅ `add_stepper` | — |
| Fila de datos | ✅ `add_data_row` | — |
| Scroll | ✅ desde el arreglo del scroll | — |
| Pie fijo | ✅ `add_footer_action` | — |
| **Slider** | ❌ | volúmenes, sensibilidad, escalas. Hoy se usan steppers **a propósito**: un slider de 8 px es imposible con el pulgar. A 640×360 medirá 16 px y ya es viable |
| **Pestañas** | ❌ | opciones (hoy son páginas) |
| **Diálogo de confirmación** | ❌ | borrar partida, salir sin guardar, restaurar valores |
| **Tarjeta de nivel** | ❌ | selección de niveles con miniatura, medalla y récords |
| **Ranura de guardado** | ❌ | pantalla de partidas (no existe el sistema de ranuras) |
| **Tooltip** | ❌ | explicar ajustes sin llenar la pantalla de texto |
| **Notificación / aviso** | ❌ | objetivos, desbloqueos, objetos nuevos |
| **Barra de vida** | ❌ | hoy solo hay iconos de vidas y la barra del jefe, hecha a mano |
| **Icono de control** | ❌ | mostrar el botón del dispositivo activo en tutoriales |

## Estados de botón (Fase 12)

El tema define **5 de 7**:

| Estado | ¿Definido? |
|---|---|
| Normal | ✅ |
| Hover | ✅ |
| Pulsado | ✅ |
| Desactivado | ✅ |
| Foco | ✅ borde blanco |
| **Seleccionado** (distinto de foco) | ❌ |
| **Bloqueado** (distinto de desactivado) | ❌ |
| **Cargando** | ❌ |

Hoy «bloqueado» se representa reutilizando `disabled` y cambiando el texto a `---`, lo
que funciona pero no distingue «aún no lo has desbloqueado» de «no se puede pulsar ahora».

## Pantallas que faltan

| Pantalla | Fase | Estado |
|---|---|---|
| **Inicio** («pulsa cualquier botón», logo, versión) | 11 | ❌ hoy se entra directo al menú principal |
| **Selección de partida** (ranuras) | 13 | ❌ **no existe sistema de ranuras**: hay un único save |
| **Controles** (ver y reasignar) | 17 | ❌ no se puede reasignar nada |
| **Logros** | 12 | ❌ no existe sistema de logros |
| **Estadísticas** | 12 | ❌ el save guarda muertes, tiempo y mejor cadena, pero no se muestran |
| **Victoria con conteo animado** | 19 | 🟡 hay panel de resultados, sin animación de conteo ni medalla ni rango |
| **Carga** | 20 | ❌ no hay: las escenas cargan de golpe con un fundido |

## Problemas concretos de UX

| # | Problema | Prioridad |
|---|---|---|
| 1 | El HUD no muestra **vida**: el juego es de un golpe = una muerte, así que hay iconos de vidas pero no barra. Hay que decidir si eso es una carencia o una decisión de diseño | 🟠 decisión |
| 2 | Iconos de HUD de 8×8: reconocibles por color, no legibles como icono | 🟠 media |
| 3 | Sin tipografía elegida: se usa la de Godot | 🟠 media |
| 4 | Sin diálogo de confirmación en «borrar la partida» del modo desarrollador | 🔴 alta — es destructivo |
| 5 | Sin animación al cambiar valores del HUD (vida, monedas, puntuación) | 🟡 baja |
| 6 | Una sola transición (fundido negro) para todo | 🟡 baja |
| 7 | Las opciones no tienen «Aplicar / Cancelar / Restaurar»: todo se guarda al instante | 🟠 media — es una decisión defendible en móvil, pero no hay forma de descartar cambios |
| 8 | Sin escala de interfaz configurable | 🟠 media |
| 9 | Sin modo daltónico ni alto contraste | 🟠 media |
| 10 | Sin subtítulos (no hay diálogos, así que no aplica todavía) | ⚪ no aplica |

## Riesgo principal

`MenuScreen` es la base de **ocho** pantallas. Cualquier cambio en su marco, su scroll o
su pie las toca todas a la vez. Eso es bueno para mantener coherencia y malo para el
riesgo: un fallo ahí no rompe una pantalla, rompe el juego entero.

Mitigación: las 474 comprobaciones incluyen 15 de navegación y 8 de scroll que recorren
las seis pantallas del título. Cualquier cambio en la base se valida contra ellas antes de
seguir.
