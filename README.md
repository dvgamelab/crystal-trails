# Crystal Trails

<p align="center">
  <img src="release/google_play/graphics/feature_graphic_1024x500.png" alt="Crystal Trails, juego indie de plataformas 2D en pixel art para Android" width="1024">
</p>

<p align="center"><strong>Draw the ground. Drop it. · Dibuja el suelo. Déjalo caer.</strong></p>

<p align="center">
  <a href="https://dvgamelab.github.io/crystal-trails/">Web oficial</a> ·
  <a href="https://dvgamelab.github.io/crystal-trails/en/">English</a> ·
  <a href="https://dvgamelab.github.io/crystal-trails/privacy/">Privacidad</a>
</p>

**Crystal Trails is a single-player 2D pixel-art action platformer for Android,
built with Godot 4 and typed GDScript.** Create solid crystal trails in mid-air,
use them to climb and cross hazards, then collapse them onto enemies to build
score chains across 29 handcrafted levels and three distinct worlds.

**En español:** Crystal Trails es un juego indie de plataformas 2D y acción
arcade para Android. Su mecánica central consiste en **crear senderos sólidos de
energía en el aire** para escalar, bloquear y aplastar enemigos. El jugador
dibuja el suelo por el que va a pisar, y ese mismo suelo se convierte en su arma
cuando lo deja caer.

## El sendero es el camino y el arma

<p align="center">
  <img src="release/google_play/graphics/phone/01_forest_crystal_trail.png" alt="Timy crea un sendero de cristal en un nivel de plataformas pixel art" width="960">
</p>

- **29 niveles diseñados a mano** en el Bosque Antiguo, las Montañas Heladas y
  las Tierras Volcánicas.
- **Una mecánica propia:** crea plataformas temporales, encadena saltos y
  derrúmbalas sobre varios enemigos para multiplicar la puntuación.
- **Timy y Nia**, tres jefes, rutas alternativas, secretos, cofres,
  potenciadores, cosméticos y modo contrarreloj.
- **Controles móviles accesibles:** dos pulgares, gestos o una mano; tamaño,
  posición, opacidad, vibración y efectos visuales ajustables.
- **Español e inglés**, con teclado y mando compatibles durante el desarrollo.

- **Motor:** Godot 4.7 stable · GDScript tipado
- **Resolución interna:** 640×360, tiles 32×32, escalado entero, nearest
- **Orientación:** horizontal (landscape)
- **Perfil móvil inicial:** 30 FPS, calidad Media y VSync activa; el preset deja
  70 % efectivo de partículas, 50 % de iluminación, sombras desactivadas y cinco
  capas de fondo. Cada ajuste puede
  cambiarse y las preferencias ya guardadas se respetan.
- **Package id:** `com.crystaltrails.game`
- **Protagonistas:** Timy o Nia, con las mismas físicas. Quien no se elige queda
  atrapado en la Cáscara Antigua y hay siete fragmentos del Prisma por recuperar.
- **Estado:** v42 — juego completo de menú a menú, puerta neutral de edad,
  privacidad integrada y preparación local de Google Play. El código actual pasa
  **1.601 comprobaciones / 0 fallos**. La APK y el AAB v42 están firmados,
  auditados y el bundle está validado con `bundletool 1.18.0`. **Producción no está
  aprobada**: faltan la subida a Play Console y la prueba física.

> No hay nada publicado en ninguna tienda, y no se publicará hasta orden expresa.

## Publicidad

La primera ejecución empieza con una puerta de edad neutral: cuatro franjas con
el mismo peso visual, sin opción preseleccionada y sin explicar cuál habilita
publicidad. Solo guarda la franja en el dispositivo, nunca una fecha de
nacimiento. Para menores de 18 años y mientras la edad sea desconocida, el juego
**no inicializa UMP ni Google Mobile Ads** y no solicita anuncios.

Solo una persona que declara tener 18 años o más entra en el flujo UMP/AdMob. En
ese caso puede aparecer un **intersticial cada dos niveles completados**, en la
transición posterior a Resultados, nunca durante partida o cinemática. En Game
Over, un **vídeo bonificado voluntario** permite recuperar exactamente **una
vida** desde el último checkpoint, como máximo una vez por nivel. La
[política de privacidad](docs/PRIVACY.md) está incluida en el juego en ES/EN.

## Preparación para Google Play

`release/google_play/` contiene icono, gráfico de funciones, ocho capturas,
metadatos ES/EN, respuestas de consola y un paquete web local con la política y
`app-ads.txt`. La clave de subida vive fuera del repositorio bajo el alias
`dvgamelab`; `tools/export_play_release.ps1` usa el preset AAB `Android Play` sin
copiar credenciales al proyecto.

El AAB v42 definitivo incluye ambas políticas y excluye herramientas, pruebas,
documentación y el propio paquete de publicación. La verificación local oficial
de `bundletool` termina con `BUILD SUCCESSFUL`. Los recordatorios locales solicitan
el permiso de Android 13+, sobreviven a Doze y al reinicio del móvil, y usan un icono
de notificación propio. Todavía hay que subirlo y
validarlo en Play Console, alojar la web en HTTPS con `app-ads.txt` en la raíz,
completar Play y AdMob, activar Play App Signing y probar en un dispositivo real.
Si Play Console lo exige para esta cuenta, también habrá que completar una prueba
cerrada con al menos 12 testers durante 14 días. El orden completo está en
[release/google_play/UPLOAD_CHECKLIST.md](release/google_play/UPLOAD_CHECKLIST.md).

## Empezar

```powershell
$godot = Join-Path $env:USERPROFILE ".codex\toolchains\godot4\4.7-stable\Godot_v4.7-stable_win64_console.exe"

& $godot --headless --path . --import   # importar assets
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run_probes.ps1
& $godot --path .                       # jugar
```

El lanzador pone un **timeout externo** a cada sonda. No es un lujo: un error de
parseo deja a Godot headless vivo y completamente inactivo para siempre, y matarlo
desde fuera es la única defensa.

APK release para el móvil y AAB para Play Console:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\export_play_release.ps1
adb install -r builds\crystaltrails-v42.apk
```

Detalle completo en [docs/RELEASE.md](docs/RELEASE.md).

## Controles (teclado / mando)

| Acción | Teclado | Mando |
|---|---|---|
| Mover | ← → / A D | stick izq. / cruceta |
| Saltar | Espacio / Z | A |
| **Invocar sendero** | X / C | X |
| **Derrumbar sendero** | ↓ + X (estando sobre él) | ↓ + X |
| Pausa | Esc | Start |
| Overlay de afinado | **F3** | — |
| Probar el táctil con el ratón | **F4** | — |
| Reiniciar | R | — |

El bucle central: invoca un sendero, salta encima, invoca otro desde ahí para
seguir subiendo. Y cuando tengas enemigos debajo, pulsa **abajo + acción** y
déjalo caer: cada víctima dobla el multiplicador (x2, x4, x8, x16).

## Controles táctiles

Tres esquemas, y se cambia en **Opciones → Controles**.

**Por defecto: dos pulgares.** Joystick flotante (aparece donde pones el pulgar, solo
izquierda/derecha) y **dos botones grandes: salto y sendero**. Un tercer botón de
derrumbar aparece solo cuando estás de pie sobre tu propio sendero: en táctil no hay
"abajo" que combinar, así que la acción se vuelve contextual.

Los otros dos usan gestos en lugar de botones:
- **Joystick + toques**: un pulgar mueve, el otro toca. Toque = sendero, doble toque
  o swipe arriba = salto, swipe abajo = derrumbar.
- **Una mano**: toda la pantalla es superficie de gestos, y el arrastre también mueve.

La **curva del joystick** es lo que da control fino: a media inclinación pide un 26 %
de velocidad en vez del 50 %, así que se puede caminar despacio hasta un borde sin
perder velocidad punta. Se ajusta en el modo desarrollador.

Con el engranaje de arriba se abre la personalización: diestro/zurdo, tamaño,
opacidad, vibración, esquema de una mano y **mover controles** para arrastrarlos
donde te vengan bien. En accesibilidad, la **sacudida de pantalla** y los
**fogonazos** se regulan por separado: son dos molestias distintas y apagar una no
debería costarte la otra.

Para probarlos en el PC sin móvil: pulsa **F4** y el ratón pasa a funcionar como
un dedo.

Con el overlay abierto: **Tab** elige parámetro, **Q/E** lo cambia (Shift = ×5),
**F5** lo guarda en el `.tres`, **F6** descarta. Sirve para afinar el game feel
jugando, sin reiniciar.

## Modo desarrollador

Calibrar el juego **desde el móvil, jugando**: velocidad, salto, senderos,
sensibilidad del pulgar, partículas, FPS, reglas y atajos para saltar a cualquier
nivel. Se entra con **5 toques sobre el logotipo** del título (o **F8** en el PC) y un
código de 4 cifras.

Todo el detalle, incluido el código, en **[docs/DEV_MODE.md](docs/DEV_MODE.md)**.

## Aprender a jugar y contrarreloj

No hay tutorial que leer. Donde hace falta una mecánica y **no te puedes morir**
aparece flotando el icono del botón que la activa, y desaparece para siempre en
cuanto la haces una vez. Son dos avisos en el nivel 1: uno al pie del muro que no se
puede saltar, y otro sobre el enemigo que hay que aplastar.

En la selección de nivel se puede activar el **contrarreloj**: el mismo mapa con el
reloj en la esquina y el tiempo objetivo en los resultados. Fuera de ese modo el
reloj no existe, porque el HUD solo lleva lo imprescindible.

## Protagonistas y personalización

Desde el título se abre **Personalización**. Timy y Nia están disponibles desde
el inicio; elegir uno no cambia velocidad, salto, cuerpo ni hurtbox. La
introducción adapta quién rescata a quién para no contradecir la elección.

Las túnicas y accesorios se desbloquean permanentemente con fragmentos obtenidos
jugando. No hay moneda premium ni compras integradas; la publicidad se limita a
los formatos descritos arriba. Al derrotar a la Cáscara Antigua se desbloquea el
Guardián del Bosque.

## Estructura

```
assets/      sprites, tilesets, iconos, ui, audio, shaders, paletas
scenes/      player, enemies, trails, levels, ui, fx, pickups
scripts/     core (autoloads), gameplay, enemies (+states), ui, utils
resources/   datos de balance: PlayerStats, TrailStats, TrailStyle, EnemyStats
resources/levels/  un .tres por nivel: el mapa es texto, no código
localization/  CSV de traducciones
tests/       sondas automáticas y capturas, ejecutables sin editor
docs/        GDD, QA, RELEASE, ASSET_LICENSES, PRIVACY
legal/       política ES/EN incluida dentro del juego
release/google_play/  gráficos, metadatos y web local para la ficha
tools/       generadores y exportación release reproducible
builds/      salidas de exportación y capturas (ignorado por git)
```

Los niveles son **datos**: hay una escena `Level` y N `LevelConfig`. Añadir un
nivel es escribir un `.tres` con su mapa ASCII, no duplicar una escena.

## Documentación

| Archivo | Contenido |
|---|---|
| [docs/GDD.md](docs/GDD.md) | decisiones técnicas, contratos, números de game feel medidos |
| [docs/DEV_MODE.md](docs/DEV_MODE.md) | modo desarrollador: como entrar, que se calibra y donde se guarda |
| [docs/QA.md](docs/QA.md) | qué está verificado, qué no, y cómo probarlo |
| [docs/RELEASE.md](docs/RELEASE.md) | comandos reproducibles de build, firma e instalación |
| [docs/ASSET_LICENSES.md](docs/ASSET_LICENSES.md) | procedencia de cada asset |
| [docs/PRIVACY.md](docs/PRIVACY.md) | política integrada; publicación web HTTPS pendiente |
| [docs/BACKLOG.md](docs/BACKLOG.md) | mejoras propuestas, criterios de aceptación, dependencias y decisiones pendientes |

## Propiedad intelectual

La identidad central del proyecto es original: nombre, protagonistas, enemigos,
jefes, mundos, música, UI y diseño de niveles. El juego se inspira en la
*mecánica* general de construir arcos para ascender, que no es apropiable. El
bosque incorpora un paquete gráfico CC0 de Luis Zuno / ansimuz, transformado y
atribuido de forma explícita; la procedencia de cada componente se detalla en
[docs/ASSET_LICENSES.md](docs/ASSET_LICENSES.md).

El nombre "Crystal Trails" es plausible y genérico: **está pendiente de verificar**
en Google Play, App Store, Steam, EUIPO y OEPM antes de encargar cualquier
logotipo o material de marca.

## Licencia

Copyright © 2026 DVGameLab. Todos los derechos reservados. La publicación del
código fuente en GitHub no concede permiso para copiar, redistribuir o explotar
el juego ni sus assets originales. Los componentes de terceros conservan sus
respectivas licencias, documentadas en
[docs/ASSET_LICENSES.md](docs/ASSET_LICENSES.md).
