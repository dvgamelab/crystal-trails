# Respuestas preparadas — Seguridad de los datos

Base: versión 41 con Google Mobile Ads Next-Gen y UMP. Revalidar contra la
[divulgación vigente del SDK](https://developers.google.com/admob/android/next-gen/privacy/play-data-disclosure)
en cada actualización.

## Resumen del formulario

| Pregunta | Respuesta |
|---|---|
| ¿La aplicación recoge o comparte datos? | Sí, únicamente mediante los SDK de Google para usuarios que declaran 18+ |
| ¿Los datos se cifran durante la transmisión? | Sí, TLS según Google |
| ¿Los usuarios pueden solicitar eliminación? | No hay cuentas ni servidor propio; los datos locales se borran desde Android o al desinstalar |
| ¿La aplicación sigue la política de Familias? | Sí: pantalla neutral y cero inicialización publicitaria para menores/desconocidos |

## Tipos que deben declararse

Los cuatro grupos siguientes son **recogidos y compartidos** automáticamente por
Google Mobile Ads cuando se habilita para un adulto. Se consideran necesarios
para la función publicitaria, ya que no existe un interruptor general para
desactivar los intersticiales.

| Categoría de Play | Dato | Finalidades que marcar |
|---|---|---|
| Ubicación | Ubicación aproximada derivada de la dirección IP | Publicidad o marketing; analítica; prevención de fraude, seguridad y cumplimiento |
| Actividad en la aplicación | Interacciones con la aplicación, pulsaciones y visualizaciones de vídeo | Publicidad o marketing; analítica; prevención de fraude, seguridad y cumplimiento |
| Información y rendimiento de la aplicación | Diagnósticos, tiempo de inicio, bloqueos y consumo | Analítica; prevención de fraude, seguridad y cumplimiento |
| Dispositivo u otros IDs | Advertising ID, App Set ID y otros identificadores aplicables | Publicidad o marketing; analítica; prevención de fraude, seguridad y cumplimiento |

## Datos que no se envían a DVGameLab

Progreso, récords, estadísticas, ajustes, idioma, controles y franja de edad se
guardan localmente. No se recopilan nombre, correo del jugador, teléfono,
contactos, fotos, audio, archivos, mensajes, información financiera, salud ni
ubicación precisa. Los recordatorios son notificaciones locales.

## Coherencia obligatoria

- La política pública, la política incluida en la app y este formulario deben
  indicar que los menores no reciben publicidad.
- Si se añade analítica, nube, inicio de sesión, compras o mediación publicitaria,
  estas respuestas dejan de ser válidas y deben actualizarse antes de publicar.
