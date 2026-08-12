# QA — definición de "terminado" y estado real

Regla: nada se declara terminado sin haberlo ejecutado. Esta tabla distingue
**verificado**, **no verificado** y **fuera de alcance todavía**, sin mezclarlos.

## H0 — Setup y pipeline de Android

| Criterio | Estado | Cómo se comprobó |
|---|---|---|
| Proyecto Godot 4.7 que abre sin errores | ✅ verificado | `--headless --import`, consola limpia |
| Estructura de carpetas de §8 | ✅ verificado | creada completa |
| `.gitignore` / `.gitattributes` | ✅ verificado | secretos de firma bloqueados |
| Repositorio git con commit inicial | ✅ verificado | `git log` |
| APK exportado | ✅ verificado en v40 | 89.615.035 bytes, SHA-256 `96927C…E38ECA9` |
| APK firmado | ✅ verificado en v40 | `apksigner verify` → firma debug v2, certificado de Godot |
| Package id, versión, SDKs, arquitecturas | ✅ verificado en v40 | `com.crystaltrails.game`, 40/40, min 24, target 36, ARMv7 + ARM64 |
| Manifest AdMob/UMP y permisos | ✅ verificado en v40 debug | App ID y `AdActivity` Next-Gen presentes; red, AD_ID, Privacy Sandbox y permisos auxiliares inventariados en `docs/RELEASE.md` |
| Configuración de la candidata v41 | ✅ inspeccionada | versión 41, viewport 640×360, presets `Android` (APK) y `Android Play` (AAB), target 36 |
| Puerta de edad y privacidad v41 | ✅ implementadas | cuatro franjas neutrales; menores/desconocidos no inicializan UMP ni Mobile Ads; política ES/EN incluida |
| Paquete local de Google Play | ✅ preparado | gráficos, ocho capturas, metadatos ES/EN, respuestas de consola, web y `app-ads.txt` bajo `release/google_play/` |
| Clave de subida | ✅ preparada fuera del repo | `%USERPROFILE%\DVGameLab-Signing\crystal-trails-upload.jks`, alias `dvgamelab`; exportador `tools/export_play_release.ps1` |
| Suite automática completa v41 | ✅ verificada | **1.585 comprobaciones / 0 fallos**; `ad_probe` 43/0 y `revision_probe` 96/0 |
| Perfil móvil inicial posterior al AAB v41 | ✅ verificado en código | 30 FPS, calidad Media, VSync activo, 70 % efectivo de partículas, 50 % de iluminación, sombras fuera y cinco capas; suite actual **1.599/0** |
| AAB release v41 | ✅ compilado y hasheado | `builds/crystaltrails-v41.aab`, 77.239.234 bytes, SHA-256 `44A0C020…83F35D21` |
| Firma y certificado | ✅ verificados | `jarsigner -verify` válido; huella igual al alias `dvgamelab`: `D7:B0:F1:3F:…:F4:74:CE:D5` |
| Bundle y contenido exportado | ✅ inspeccionados | 1.726 entradas, Manifest/BundleConfig, ARM64+ARMv7, ambas políticas; `tools/tests/docs/release` = 0 |
| Manifest fusionado v41 | ✅ inspeccionado | package correcto, 41/41, min 24, target 36, no debuggable, `allowBackup=false`, App ID correcto y sin `MobileAdsInitProvider` |
| `bundletool 1.18.0 validate` | ✅ válido | verificador reproducible en `tools/bundletool_validation`; `BUILD SUCCESSFUL` |
| Compatibilidad de páginas de 16 KB | ✅ verificada estáticamente | `PAGE_ALIGNMENT_16K`; las dos bibliotecas ARM64 tienen 3 segmentos LOAD con alineación y congruencia mínimas de 16.384 bytes |
| Candidata v42: gráficos y recordatorios | ✅ implementada y compilada | móvil nuevo: 30 FPS/Media; permiso Android 13+, canal propio, Doze, cancelación y restauración tras reinicio |
| Suite automática completa v42 | ✅ verificada | **1.601 comprobaciones / 0 fallos**; `revision_probe` 98/0 |
| APK release v42 | ✅ firmada y auditada | 77.280.031 bytes; SHA-256 `BE1186E8…6FE337F0`; firma v2, un firmante, ARM64+ARMv7 |
| AAB release v42 | ✅ firmado y validado | 77.242.196 bytes; SHA-256 `1199183E…9945390`; `bundletool 1.18.0 validate` y `PAGE_ALIGNMENT_16K` |
| Manifest fusionado v42 | ✅ inspeccionado | 42/42, min 24, target 36, permiso/receptores de recordatorios, sin alarmas exactas ni `MobileAdsInitProvider` |
| **Validación al subir a Play Console** | ⏳ **PENDIENTE** | la validación local oficial no sustituye la ingestión de la consola |
| **APK instalado y arrancando en móvil real** | ❌ **NO verificado** | no hay dispositivo conectado en `adb devices` |
| 30 FPS estables con el perfil móvil Media | ❌ NO verificado | requiere el móvil; probar también 60 FPS como opción en gama alta |
| Arranque en frío, logcat sin errores | ❌ NO verificado | requiere el móvil |

El APK debug v40 permanece como evidencia histórica. Las puertas locales v41
están cerradas: suite, AAB corregido, firma, certificado, inventario, manifest y
validación oficial con `bundletool`. Siguen pendientes el dispositivo real, la
subida a Play Console, el hosting HTTPS y la configuración autenticada de
Play/Familias, Data Safety, Play App Signing, AdMob y UMP.

## H1 — Controlador del jugador y game feel

Sonda automática: `godot --headless --path . "res://tests/gamefeel_probe.tscn"`
→ **16/16 comprobaciones, exit code 0.**

| Criterio | Estado | Valor medido |
|---|---|---|
| Aparece apoyado en el suelo | ✅ | posición exacta (72, 272) |
| Velocidad punta al correr | ✅ | 110,00 px/s (objetivo 110) |
| Se detiene al soltar el eje | ✅ | < 1 px/s en 20 frames |
| Altura de salto efectiva | ✅ | 43,85 px (objetivo 44 del GDD) |
| Muro de 3 tiles inalcanzable sin senderos | ✅ | 43,85 < 48 px |
| Salto de altura variable | ✅ | 22,0 px al soltar pronto (50 %) |
| Coyote time permite saltar tras el borde | ✅ | salto concedido con 0,090 s de ventana |
| Sin coyote NO se puede saltar en el aire | ✅ | no hay salto infinito |
| Jump buffering dispara al aterrizar | ✅ | pulsación recordada 120 ms |
| Plataforma one-way atravesable desde abajo | ✅ | se apoya en y = 240,0 |
| Caer al foso mata | ✅ | señal `player_died` emitida |
| La muerte descuenta una vida | ✅ | 3 → 2 |
| Consola sin errores ni warnings | ✅ | 300 frames headless, salida limpia |
| Apex hang, freeze frame, squash/stretch | ⚠️ implementado, **no medido** | son cualitativos: requieren tus manos |
| Sensación general ("¿se siente bien?") | ⚠️ pendiente de tu criterio | ninguna sonda sustituye a jugarlo |

### Bugs reales encontrados y corregidos por la sonda

1. `set_monitoring` llamado dentro de `area_entered` → error de Godot en cada
   muerte. Corregido con `set_deferred` en `player.gd`.
2. Altura de salto real 47,8 px con `jump_height = 44`, porque el apex hang añade
   ~4 px. Rozaba los 48 px de un muro de 3 tiles, lo que habría hecho que
   agarrarse a esos muros fuera aleatorio. `jump_height` bajado a 40 para que la
   **altura efectiva** sea 44. Documentado en `player_stats.gd`.
3. Muerte en una prueba dejaba al jugador en estado `DEAD` y arrastraba fallos a
   las tres pruebas siguientes. La sonda ahora espera el respawn.

## Secciones §13 — qué se ha podido medir en escritorio y qué necesita el móvil

`tests/perf_probe.tscn` (H9) cubre en escritorio lo que se puede cubrir sin
dispositivo. **Lo que mide es relativo, no absoluto**: sirve para cazar una
regresión, nunca para certificar el móvil. Un i7 con GPU dedicada no dice nada
sobre un Adreno de 2019, y esa distinción hay que mantenerla o la lista de arriba
se llena de marcas verdes que no significan nada.

| Criterio §13 | Estado | Cómo |
|---|---|---|
| Tiempo de carga entre niveles < 1,5 s | ✅ **en escritorio** | los 9 niveles entre 49 y 72 ms; presupuesto de 400 ms y tope de ×5 sobre la mediana |
| Sin fugas de memoria en sesión continuada | ✅ **90 s en escritorio** | 47,34 → 47,40 MB con 175 senderos, 112 derrumbes y 224 aterrizajes; nodos clavados en 811 y **cero huérfanos** |
| Presupuesto de dibujado | ✅ **en escritorio** | 25 llamadas de dibujado y 5 cuerpos activos en el nivel 1; 24 y 2 en la arena del jefe |
| **El guardado sobrevive a un cierre forzado** | ✅ **verificado** | los tres cortes posibles reproducidos en disco, ver abajo |
| Al perder el foco se sueltan las acciones | ✅ | ya cubierto por la sonda de H3 |

### El camino de *release* estaba roto y nadie lo sabía

Hasta H9 **todas** las compilaciones fueron `--export-debug`. La primera vez que se
ejecutó `--export-release` falló: *«No se pudo encontrar el almacén de claves de
lanzamiento, no se puede exportar»*.

No es un bug del juego, pero es exactamente el tipo de cosa que aparece el día que
hay prisa. Aquel flujo se verificó de punta a punta con un keystore desechable,
antes de AdMob y antes del preset AAB actual. Es evidencia histórica, no un verde
para el release v41.

Resultado **histórico anterior a v40 y a AdMob**:

| Dato | Debug antiguo | Release antiguo |
|---|---|---|
| Tamaño | 57,5 MB | **52,5 MB** |
| `application-debuggable` | sí | **no** |
| `uses-permission` | ninguno | **ninguno** |

La clave de subida real ya está preparada fuera del repositorio, con alias
`dvgamelab`. `tools/export_play_release.ps1` carga la credencial protegida, expone
temporalmente `GODOT_ANDROID_KEYSTORE_RELEASE_*`, exporta con `Android Play` y
limpia esas variables. La contraseña de la clave y la del almacén deben coincidir,
porque Godot recibe una sola contraseña de release.

La primera salida v41 se rechazó porque `legal/*.txt` no se empaquetaba por su
carga dinámica y `tools/*` sí entraba. El bundle corregido mide **77.239.234
bytes**, SHA-256
`44A0C0206C86EAB14CAFBE28F2269B51D45987F36508CD66165EF2B483F35D21`.
`jarsigner -verify` valida la firma y la huella coincide con `dvgamelab`:
`D7:B0:F1:3F:B0:72:69:D4:BE:39:1B:B0:40:95:AF:83:65:8C:8E:1E:A1:27:A3:72:1D:54:88:68:F4:74:CE:D5`.
No se usa el modo estricto, que penaliza el certificado autofirmado normal de
upload; se compara explícitamente la huella con el keystore externo.

El bundle final tiene 1.726 entradas, Manifest y BundleConfig, ARM64 y ARMv7,
`legal/privacy_es.txt` y `legal/privacy_en.txt`; no contiene nada de `tools/`,
`tests/`, `docs/` ni `release/`. El manifest mantiene package, versión, SDK,
App ID y protecciones correctos, sin `MobileAdsInitProvider`. Además pasa
`bundletool 1.18.0 validate` mediante `tools/bundletool_validation` con
`BUILD SUCCESSFUL`. Falta únicamente su ingestión real en Play Console.

El requisito de páginas de memoria de **16 KB** también queda cubierto de forma
estática: `bundletool dump config` devuelve `PAGE_ALIGNMENT_16K` y las dos
bibliotecas ARM64 (`libc++_shared.so` y `libgodot_android.so`) tienen tres
segmentos LOAD con mínimo 16.384 y congruencia de 16 KB. Esto cubre el requisito
de empaquetado vigente para API 35+, pero aún falta ejecutar la app en un
dispositivo o emulador Android configurado con páginas de 16 KB.

Todavía hay que conservar una copia segura de la clave de subida y activar Play
App Signing. La clave local firma **subidas**; no sustituye la clave de firma de
aplicación que gestiona Google Play.

Y esto sigue necesitando el móvil, sin excepción:

- [ ] **30 FPS estables** con el perfil Media en un móvil de gama baja, sin picos
- [ ] **60 FPS estables** al seleccionarlos manualmente en un móvil de gama alta
- [ ] Sin fugas tras **20 minutos** continuados (los 90 s de escritorio cazan una
      fuga por frame o por sendero; una fuga lenta de verdad solo se ve allí)
- [ ] Sobrevive a: rotación, minimizar y volver, llamada entrante, batería baja,
      modo silencio, auriculares conectados/desconectados
- [ ] Probado en gama baja, gama alta y tablet
- [ ] Tiempo de carga entre niveles < 1,5 s **en el dispositivo**

### El guardado sobrevive a un cierre forzado: cómo se prueba de verdad

Un cierre forzado en Android no avisa. Probarlo matando el proceso al azar es
inútil: solo reproduce el fallo si el hachazo cae dentro de la ventana de
escritura, que dura microsegundos, así que un verde no demuestra nada.

Lo que hace la sonda es dejar el disco **exactamente** como lo dejaría cada corte
posible, que es determinista y los cubre todos:

| Corte | Estado en disco | Qué tiene que pasar | Resultado |
|---|---|---|---|
| Mientras se escribe el temporal | `save.json` intacto | se carga normal | ✅ |
| **Entre renombrar `save`→`bak` y `tmp`→`save`** | **no existe `save.json`**, solo `.bak` | se recupera del `.bak` | ✅ |
| Renombrado no atómico | `save.json` truncado a medio JSON | se recupera del `.bak` | ✅ |
| Nada recuperable | ambos ilegibles | valores por defecto, sin reventar | ✅ |

El segundo es el peligroso: es la única ventana en la que el archivo bueno **no
existe**, y sin recuperación desde `.bak` el jugador perdería la partida entera.

La sonda copia los bytes del save real antes de tocar nada y lo restaura en
`_finish()` pase lo que pase. Verificado comparando el hash antes y después: el
archivo queda idéntico. Perder la partida de alguien con una sonda de rendimiento
sería imperdonable.

## Fuera de alcance en este punto (por hito, no por olvido)

- Senderos, colapso y cadenas → **H2**
- Controles táctiles, joystick virtual, zurdo/diestro → **H3**
- Enemigos, checkpoints, marea ascendente → **H4**
- Niveles reales, jefe, secretos, potenciadores → **H5/H6**
- UI, guardado por nivel, localización, audio definitivo → **H7**
- Arte final (los sprites actuales son placeholders) → **H8**

## H2 — Senderos, colapso y cadenas

Misma sonda, **56/56 comprobaciones, exit code 0.**

| Criterio | Estado | Valor medido |
|---|---|---|
| Se puede invocar un sendero | ✅ | 6 segmentos, 1 activo |
| Los segmentos salen del pool | ✅ | 72 → 66 libres, cero instanciación |
| El vértice del arco sube sobre los pies | ✅ | 25,0 px |
| El vértice es alcanzable de un salto | ✅ | 29,0 px < 44 px |
| El arco avanza en la dirección pedida | ✅ | 40 px |
| Cooldown impide invocar dos veces seguidas | ✅ | 240 ms |
| Se puede reinvocar al expirar el cooldown | ✅ | |
| Nunca más de 3 senderos a la vez | ✅ | 3 con 5 invocaciones |
| Sigue activo a mitad de su vida | ✅ | |
| Desaparece al agotarse la vida | ✅ | 2,5 s |
| Los segmentos vuelven al pool al expirar | ✅ | 72/72 |
| Ningún segmento dentro de geometría sólida | ✅ | 0 de 6 |
| El arco rebota al chocar con una pared | ✅ | 16 px hacia el otro lado |
| El jugador se apoya en el sendero | ✅ | |
| El jugador detecta que está sobre SU sendero | ✅ | habilita abajo + acción |
| Se puede derrumbar | ✅ | |
| Deja de ser plataforma al derrumbarse | ✅ | el jugador cae, no baja montado |
| Los 6 segmentos caen verticalmente | ✅ | 6/6 |
| Los segmentos caídos se reciclan | ✅ | 72/72 |
| El arco NO mata al formarse por encima | ✅ | 0 muertes |
| El colapso destruye lo que hay debajo | ✅ | 4 muñecos |
| Cada muerte suma un eslabón | ✅ | 4 eslabones |
| Multiplicador correcto | ✅ | x8 (2³) |
| Se alcanza el umbral de slow motion | ✅ | 4 ≥ 4 |
| La cadena se cierra al expirar su ventana | ✅ | 1,2 s |
| La mejor cadena se guarda en estadísticas | ✅ | |
| Partículas, números flotantes, sacudida, háptica | ⚠️ implementado, **no medido** | verificado a ojo en `builds/gym_chain.png` |
| ¿Derrumbar es placentero? (§6.3) | ⚠️ pendiente de tu criterio | ninguna sonda puede medirlo |

### Bug real encontrado por la sonda en H2

La prueba de la cascada daba 3 de 6 segmentos caídos. No era del juego: medía las
posiciones tan tarde que los primeros segmentos ya habían salido del mundo y el
pool los había aparcado fuera de pantalla, así que comparar su `y` daba un falso
negativo. Ahora un segmento cuenta como caído si bajó **o** si ya se recicló.

## H3 — Controles táctiles

Misma sonda, **74/74 comprobaciones, exit code 0.** Los toques se inyectan con
`Input.parse_input_event`, no llamando a los métodos internos: así se prueba el
camino completo *dedo → TouchControls → acción del InputMap → jugador*. Si se
llamase a los métodos directamente, el test pasaría aunque el enrutado de eventos
estuviese roto.

| Criterio | Estado | Nota |
|---|---|---|
| Los controles se pueden activar | ✅ | auto en móvil, forzables con F4 en PC |
| Por defecto: diestro (movimiento a la izquierda) | ✅ | convención de la industria (§5.2) |
| Por defecto: esquema de dos pulgares | ✅ | |
| El joystick táctil pulsa `move_right` | ✅ | fuerza 1,00 |
| El jugador se mueve con el dedo | ✅ | > 50 px/s |
| Arrastrar al otro lado pulsa `move_left` | ✅ | es un joystick, no un botón |
| El eje contrario queda liberado | ✅ | |
| Al levantar el dedo se sueltan los dos ejes | ✅ | |
| La deadzone del 8 % no deja temblar al jugador | ✅ | 1 px de arrastre = 0 movimiento |
| El botón de salto hace saltar | ✅ | |
| Zurdo intercambia la zona de movimiento | ✅ | |
| Zurdo intercambia los botones | ✅ | |
| El joystick funciona en disposición zurda | ✅ | |
| Sin sendero debajo NO hay botón de derrumbar | ✅ | contextual |
| De pie sobre el sendero aparece | ✅ | |
| El botón contextual derrumba de verdad | ✅ | sin necesitar eje vertical |
| Al perder el foco se sueltan las acciones | ✅ | §13: llamada entrante, minimizar |
| Área segura con notch | ⚠️ implementado, **no medido** | solo se puede comprobar en un móvil real |
| Vibración háptica distinta por acción | ⚠️ implementado, **no medido** | idem |
| ¿Se juega bien con los pulgares? | ⚠️ pendiente de tu criterio | §5.2 dice medirlo con 5 personas reales, no discutirlo |

### Desviación consciente de la especificación

§6.3 pide **abajo + acción** para derrumbar. En táctil no existe "abajo": el
joystick de este juego es solo horizontal por diseño (§5.1). La solución es un
**botón contextual de derrumbar** que aparece únicamente cuando estás de pie sobre
tu propio sendero: es descubrible, no colisiona con nada y enseña la mecánica al
aparecer. Con teclado y mando se sigue usando abajo + acción, que ahí es lo
natural.

### Aviso sobre el esquema de una mano

§5.3 pide *tap = sendero, doble tap = salto*. Para que el tap dispare el sendero
sin retardo hay que ejecutarlo al soltar, así que **un doble tap dispara sendero y
después salto**. La alternativa sería esperar la ventana del doble tap (280 ms)
antes de cada sendero, y meter 280 ms de latencia a la acción más repetida del
juego es peor. Por eso se añade **swipe arriba = saltar**, que es instantáneo y no
tiene ese efecto: es la forma recomendada de saltar en ese esquema.

## H4 y H5 — Enemigos, marea, nivel 1 y puntuación

Sonda propia: `tests/level_probe.tscn` → **54/54 comprobaciones, exit code 0.**
Es una suite aparte porque carga otra escena, y porque dos suites cortas y
legibles valen más que una larga en la que nadie sabe qué falló.

| Criterio | Estado | Nota |
|---|---|---|
| El mapa se pinta con filas uniformes | ✅ | 86×20 tiles |
| Entidades colocadas: 2 checkpoints, 1 meta, 2 babosas, 1 murciélago, 1 hongo | ✅ | |
| 7 cristales con los 7 índices cromáticos | ✅ | base del secreto de §6.10 |
| Cada cristal muestra el frame de su propio color | ✅ | guarda contra un bug real (ver abajo) |
| El jugador aparece donde dice el mapa | ✅ | (56, 256) exacto |
| Recoger fragmento suma fragmentos y puntos | ✅ | |
| El cristal informa de su índice cromático | ✅ | |
| El checkpoint pasa a ser el punto de reaparición | ✅ | |
| La babosa patrulla | ✅ | 17,3 px en 40 frames |
| La babosa se despeña por los bordes | ✅ | §6.7, es intencionado |
| El sendero mata al enemigo que toca al formarse | ✅ | §6.2 |
| La babosa deja charco eléctrico y desaparece a su tiempo | ✅ | 1 s |
| El arco NO mata a un enemigo que queda por debajo | ✅ | |
| Derrumbar el sendero mata al enemigo de debajo | ✅ | §6.3 |
| La muerte por colapso cuenta como eslabón de cadena | ✅ | |
| El murciélago no cae y oscila 36 px | ✅ | ignora el suelo |
| El hongo espera, telegrafía y explota | ✅ | 500 ms |
| El radio de aviso es mayor que el de daño | ✅ | 46 > 34 px |
| En el borde de la detección avisa pero no mata | ✅ | §6.9 |
| Dentro del radio de daño, la explosión mata | ✅ | |
| Al reaparecer el jugador los enemigos vuelven vivos y a su sitio | ✅ | convención arcade |
| El nivel 1 NO lleva marea | ✅ | §6.6, es de exploración horizontal |
| La marea mata al contacto | ✅ | |
| La marea sube a 6 px/s | ✅ | 6,10 medido |
| En el último tercio sube un 25 % más | ✅ | 4,63 px en 0,6 s (esperado 4,50) |
| Tocar la meta completa el nivel | ✅ | |
| Se guardan récords de tiempo y puntuación | ✅ | escritura atómica |
| El nivel queda marcado como completado | ✅ | |
| ¿El nivel 1 se juega bien de principio a fin? | ⚠️ pendiente de tu criterio | la sonda comprueba que funciona, no que sea divertido |

### Tres bugs reales encontrados por esta sonda

1. **Un peligro que aparece encima de algo no lo mataba.** No existe evento
   `area_entered` para un solape que ya existía cuando el área se activa, así que
   un sendero formándose sobre un enemigo, una explosión bajo los pies o un charco
   apareciendo debajo no hacían nada. Ahora tanto la hurtbox del jugador como el
   daño del sendero **consultan** el solape cada frame en lugar de esperar el
   evento. Era invisible jugando en escritorio y habría producido muertes que "no
   cuentan".
2. **`revive()` no reiniciaba la máquina de estados.** `transition_to()` ignora las
   transiciones al mismo estado, así que un hongo que ya había explotado revivía
   atascado en `Explode` con su bandera de "ya terminé" puesta: nunca volvía a
   explotar. Se añadió `StateMachine.restart()`.
3. **Los 7 cristales salían del mismo color.** El color se asignaba después de
   añadir el nodo al árbol, cuando `Pickup._ready()` ya había fijado el frame. El
   secreto del orden cromático era literalmente irresoluble. Lo delató una captura
   de QA, y ahora hay una comprobación que lo vigila.

### Y dos lecciones sobre la propia sonda

- La sonda provoca muertes a propósito. La tercera disparaba GAME_OVER, el nivel
  respondía recargando la escena actual —que era la propia sonda— y la suite
  entera volvía a empezar en bucle infinito. Ahora repone vidas tras cada muerte
  provocada y aborta si se queda fuera del árbol.
- Los récords son el **máximo** entre partidas y el save persiste entre
  ejecuciones. Comprobarlos por igualdad falla en cuanto otra ejecución dejó una
  marca mejor; la propiedad correcta es que nunca empeoren.

## H6 — Mundo completo, secretos, potenciadores y jefe

Sonda propia: `tests/h6_probe.tscn` → **83/83 comprobaciones, exit code 0.**

| Bloque | Estado | Nota |
|---|---|---|
| La secuencia tiene 9 niveles y se puede recorrer entera | ✅ | 9/9 sin cortes en la cadena de "siguiente" |
| Los 9 mapas: filas uniformes, 1 aparición, 1 meta | ✅ | validado por datos, sin instanciar |
| Los 8 niveles de recorrido: 7 cristales cada uno | ✅ | 56 cristales en total |
| Los 8: sala oculta con muro secreto y bonus | ✅ | |
| Como máximo 1 modificador ambiental por nivel | ✅ | §6.9, comprobado nivel a nivel |
| El mundo introduce 6 modificadores distintos | ✅ | viento, hielo, gravedad, marea, oscuridad, enemigos rápidos |
| La arena del jefe cabe en una pantalla | ✅ | 22×12 tiles = 352×192 px |
| Potenciador de sendero largo: +3 segmentos y el arco los usa | ✅ | 6 → 9 |
| Potenciador de sendero extra: +2 simultáneos | ✅ | 3 → 5 |
| Potenciador de velocidad: ×1,35 | ✅ | |
| Los tres temporales revierten al terminar | ✅ | |
| El escudo absorbe un golpe y se consume | ✅ | el jugador sobrevive a una caída al foso |
| El secreto cuenta los cristales en orden | ✅ | |
| Uno fuera de orden reinicia la cuenta y no desbloquea | ✅ | §6.10: si perdonase el fallo dejaría de ser un secreto |
| Los 7 en orden cromático desbloquean el secreto | ✅ | |
| La capa de muros secretos se desactiva y deja de verse | ✅ | |
| El secreto queda guardado en la partida | ✅ | logro local de §9 |
| El jefe: 12 impactos, empieza en fase 1 | ✅ | |
| La salida está cerrada mientras el jefe viva | ✅ | |
| Un segmento QUIETO no daña al jefe | ✅ | **§6.8: obliga a usar el colapso** |
| Un segmento cayendo con el caparazón cerrado tampoco | ✅ | |
| Un colapso con el caparazón abierto sí daña | ✅ | |
| Encajar un golpe cierra el caparazón | ✅ | un solo colapso no se lo lleva entero |
| Las fases cambian cada 4 impactos y acortan la ventana | ✅ | fase 1 → 2 → 3 |
| 12 impactos lo derrotan y se abre la salida | ✅ | |
| ¿La dificultad está bien repartida entre los 8 niveles? | ⚠️ pendiente de tu criterio | la sonda comprueba que funcionan, no que la curva sea buena |
| ¿Se descubre el secreto sin que nadie lo explique? | ⚠️ pendiente de playtesting | §6.10 apuesta a que se comparte entre jugadores |

### Dos hallazgos de esta tanda

1. **El color de fondo no lo afecta `CanvasModulate`**, porque se dibuja antes que
   los canvas items. En el nivel a oscuras el mundo se apagaba pero el cielo
   seguía azul intenso, y parecía un error de render. Se oscurece aparte con
   `RenderingServer.set_default_clear_color()`.
2. **Las hashtables de PowerShell son insensibles a mayúsculas.** En el generador
   de niveles, la `p` de la planta y la `P` de la aparición se contaban como lo
   mismo, y el validador reportaba dos apariciones en el nivel 6. Las claves pasaron
   a ser códigos de carácter.

Y una corrección de un test propio: la prueba del potenciador de sendero largo
creaba el arco a ras de suelo, chocaba con una colina y se truncaba por el recorte
de §6.2. Fallaba por hacer bien su trabajo. Ahora se mide en aire libre.

## H7 — Interfaz, audio y localización

Sonda propia: `tests/h7_probe.tscn` → **40/40 comprobaciones, exit code 0.**

Lo que comprueba tiene un patrón: **cosas que se rompen en silencio**. Un efecto
que falta no da error, solo deja de sonar; una clave sin traducir sale como
`UI_LO_QUE_SEA` en pantalla; un menú que no construye sus filas se ve vacío. Nada
de eso lanza excepciones, así que hay que ir a buscarlo.

| Bloque | Estado | Nota |
|---|---|---|
| Los 30 efectos existen en disco | ✅ | |
| Todos los efectos que el código usa están cargados | ✅ | comprobado id por id |
| Existen los 3 temas y los 2 jingles | ✅ | |
| La música se marca como bucle y cubre el archivo | ✅ | se activa en runtime, no en el `.import` |
| Las 32 claves críticas traducidas en ES y EN | ✅ | |
| ES y EN son traducciones distintas | ✅ | detecta una columna duplicada |
| El CSV tiene 73 claves y ninguna columna vacía | ✅ | una celda vacía = botón sin texto |
| La pantalla de título carga y navega | ✅ | con foco inicial para mando (§5.4) |
| Las 4 pantallas del título existen y construyen filas | ✅ | |
| Las 4 páginas de opciones construyen filas | ✅ | |
| Los récords listan una fila por nivel | ✅ | |
| Los créditos incluyen el aviso MIT de Godot | ✅ | **obligación de la licencia**, no un detalle |
| Los créditos citan la versión del motor | ✅ | sacada del motor, no escrita a mano |
| La selección lista los 9 niveles y respeta el desbloqueo | ✅ | con partida nueva solo el primero |
| Abrir la pausa pausa el juego y el árbol | ✅ | |
| El menú de pausa sigue procesando en pausa | ✅ | si no, no habría forma de reanudar |
| Cerrar la pausa reanuda | ✅ | |
| Las opciones se abren desde el nivel | ✅ | mismo panel que desde el título |
| ¿Se entiende el menú sin instrucciones? | ⚠️ pendiente de tu criterio | |
| ¿La música cansa a los 10 minutos? | ⚠️ pendiente de tu criterio | son bucles de 8 s: es probable que sí |

### Hallazgo importante sobre las fugas de memoria

§13 exige no tener fugas. Al añadir la música empezaron a aparecer 2 instancias
filtradas al salir... **pero solo en headless.** Con un driver de audio real el
cierre es limpio; con el driver nulo de `--headless` el playback no se libera.

Es un artefacto del teardown de Godot, no del juego. **Consecuencia práctica: las
comprobaciones de fugas hay que hacerlas en ejecución con ventana, no en
headless**, o se persigue un fantasma. Aun así se dejó puesta la limpieza explícita
en `AudioManager._exit_tree()`, que es lo correcto en cualquier caso.

```powershell
& $godot --path . --quit-after 240     # comprobar fugas: con ventana
```

Un fallo de maquetación que cazó una captura: el botón de salir del título
quedaba cortado por debajo del marco, porque una etiqueta de título vacía sigue
ocupando 11 px y en un panel de 98 px eso se come la última fila.

## H8 — Pulido, tutorial integrado y contrarreloj

Sonda propia: `tests/h8_probe.tscn` → **84/84 comprobaciones, exit code 0.**

Todo lo que añade H8 es *ausencia* de problema: un efecto que no sale, un aviso que
sale cuando no debe, un fundido que se queda a medias en negro. Nada de eso lanza un
error; solo hace que el juego parezca roto.

| Bloque | Estado | Nota |
|---|---|---|
| Las hojas de polvo y destello son divisibles en 4 fotogramas | ✅ | si alguien regenera el arte con otro número, saldrían recortados sin dar error |
| Los fotogramas de efecto miden ≤ 12 px | ✅ | sobre un jugador de 20 px, más sería un fogonazo |
| El pool se construye al arrancar (33 nodos) | ✅ | |
| **200 efectos seguidos no crean ni un nodo nuevo** | ✅ | la comprobación que de verdad importa (§8) |
| Cada señal produce su efecto (fragmento, cristal, sendero, derrumbe) | ✅ | 12 señales conectadas |
| Un aterrizaje suave NO levanta polvo; uno fuerte sí, y dos nubes | ✅ | umbral en 130 px/s |
| Un derrumbe de 16 segmentos levanta más polvo que uno de 3 | ✅ | la respuesta dice cuánto sendero has gastado |
| Pasada su duración no queda ningún efecto encendido | ✅ | si no, el pool se agotaría solo |
| El fogonazo arranca con opacidad visible (0,50) | ✅ | **contar llamadas no basta**: un fogonazo al 6% es indistinguible de no tenerlo |
| Y nunca llega a tapar la pantalla (≤ 0,6) | ✅ | un blanco total tapa la acción |
| Con `flash_intensity` a 0 no se dispara ninguno | ✅ | |
| `flash_intensity` es independiente de `screen_shake` | ✅ | mareo y fotosensibilidad son problemas distintos |
| Y sobrevive a guardar y cargar | ✅ | un ajuste de accesibilidad que no persiste es inútil |
| El fundido arranca transparente, no come toques y va sobre el HUD | ✅ | capa 128 |
| Fundir a negro llega a opaco y volver deja la pantalla limpia | ✅ | |
| Un fundido **interrumpido** termina igualmente en transparente | ✅ | quedarse a medias en negro se confunde con un cuelgue |
| El fundido dura menos de 0,4 s | ✅ | 0,26 s |
| El nivel 1 tiene una zona de tutorial de cada mecánica | ✅ | símbolos `h` y `H` en el mapa |
| La del sendero pisa suelo firme y **no tiene ningún enemigo** en 3 celdas | ✅ | §6.4: se enseña donde no puedes morir |
| Y está junto a un muro de 3 tiles | ✅ | la mecánica no es opcional ahí, es la única salida |
| La del derrumbe **sí** tiene un enemigo cerca | ✅ | sin enemigo no hay nada que enseñar |
| El tutorial no usa ni una etiqueta de texto | ✅ | §6.4 al pie de la letra |
| El icono arranca invisible y aparece al entrar | ✅ | |
| Aprender la mecánica hace desaparecer la zona | ✅ | |
| Y queda guardado en el save | ✅ | cerrar la app no resucita el aviso |
| Al volver al nivel, la zona aprendida ya no está | ✅ | se libera en su propio `_ready` |
| En partida normal **no hay reloj** en el HUD | ✅ | §7: el HUD es sagrado |
| En contrarreloj está visible, con icono, y coincide con el cronómetro | ✅ | |
| Pasado el objetivo el reloj cambia de color | ✅ | no hay cuenta atrás: mentiría |
| Los resultados muestran el objetivo y avisan de haberlo batido | ✅ | solo en contrarreloj |
| Los 9 niveles tienen `par_time` > 0 | ✅ | sin objetivo el modo no tiene sentido |
| El interruptor es la primera fila pero **no roba el foco inicial** | ✅ | quien abre esa pantalla viene a jugar |
| Pulsarlo cambia el modo y la etiqueta lo refleja | ✅ | |
| `format_time` y `format_time_short` dan valores exactos | ✅ | incluido el caso negativo |
| **Reiniciar el nivel 5 recarga el 5, no el 1** | ✅ | ver abajo |
| Los 11 bloques de la sonda llegan al final | ✅ | guarda contra el verde falso, ver abajo |
| ¿Se entiende el tutorial sin haber leído nada? | ⚠️ pendiente de tu criterio | |
| ¿El polvo y los destellos aportan o estorban? | ⚠️ pendiente de tu criterio | el polvo es deliberadamente discreto |

### El fallo que la sonda cazó: reiniciar el nivel 5 llevaba al 1

Al pasar el reinicio de «restaurar cada objeto a mano» a «recargar la escena», se
abrió un agujero silencioso: la escena `Level` carga su configuración **por defecto**
(nivel 1) si nadie le dice otra cosa. Nada falla, nada avisa: simplemente reinicias
el nivel 5 y apareces en el 1.

Está corregido guardando la configuración en curso antes de recargar, y hay una
comprobación dedicada. `GameManager.get_current_level_config()` existe como función
aparte precisamente para poder comprobarlo sin provocar un cambio de escena, que en
una sonda se llevaría por delante la propia escena de pruebas.

### Dos lecciones de esta tanda

**1. Una corrutina que revienta da verde, no rojo.** La primera versión de esta sonda
informó de **69 comprobaciones y 0 fallos** habiéndose saltado dos bloques enteros.
Un `SCRIPT ERROR` dentro de una corrutina la aborta en silencio: lo que no se
ejecuta no falla. Habían pasado dos cosas:

- Leer `_alpha` de una `HintZone` que ya se había liberado sola (el comportamiento
  correcto era justo que desapareciese). Ahora se comprueba `is_instance_valid()`.
- Cargar `res://scenes/ui/level_select.tscn`, que **no existe**: la selección de
  nivel es un nodo dentro del título, porque en todo el juego solo hay dos escenas de
  nivel superior (§8).

La defensa es estructural, no un parche: cada bloque se apunta al terminar y
`_finish()` comprueba que están **los 11**. Sin eso, cualquier error futuro a mitad
de una corrutina volvería a dar un verde falso.

**2. Una medición contra la referencia equivocada miente igual que un bug.** Midiendo
el fogonazo comparé el píxel de cielo de dos capturas con la cámara en posiciones
distintas —en una ese píxel caía dentro de una nube— y concluí que el fogonazo salía
al 6% de su intensidad. No era cierto: aplicaba el 50% exacto. Comparando el mismo
frame con y sin fogonazo salen 50% y 57% según la zona, que es lo correcto.

De ahí salieron dos cosas que sí valen: la comprobación de opacidad de arranque del
fogonazo (que antes no existía, y un fogonazo invisible es un fallo real que contar
llamadas no detecta) y capturar con el tween pausado, para que las imágenes de QA
sean comparables entre ejecuciones en lugar de depender de cuándo cayó el render.

### Y una cosa que solo se vio ampliando una captura

El polvo salía **medio enterrado** en el borde del suelo, porque el disco del sprite
está en la parte baja de su fotograma de 8×8. A tamaño real no se distinguía; se vio
recortando la zona de los pies y ampliándola ×6. De ahí sale `DUST_LIFT = -3`.

Conviene recordarlo para H9: **a 640×360, un fallo de 2 px es invisible en una
captura completa.** Si algo se sospecha, hay que ampliar.

## Tanda CT — los 8 arreglos y el modo desarrollador

Sonda propia: `tests/ct_probe.tscn` → **134/134 comprobaciones, exit code 0.**

Cada bloque comprueba **un punto de la lista**, y donde el punto tenía un motivo
concreto se comprueba el motivo, no la implementación.

| Bloque | Estado | Nota |
|---|---|---|
| **CT01** la velocidad bajó respecto a 110 | ✅ | 104 |
| **CT01** un salto con carrerilla cruza el foso de 3 tiles con margen | ✅ | 57,2 px sobre 48. **Esta es la comprobación que importa**, no el número de la velocidad |
| **CT01** a media inclinación el joystick pide menos de media velocidad | ✅ | 26 % con curva 1,7 |
| **CT01** y a inclinación completa sigue dando el 100 % | ✅ | el techo no baja |
| **CT01** con curva 1,0 se recupera la respuesta lineal de §5.1 | ✅ | |
| **CT02** con escudo, un enemigo no mata y el escudo se consume | ✅ | para eso está el potenciador |
| **CT02** con escudo, el vacío SÍ mata | ✅ | |
| **CT02** ni la invulnerabilidad del modo dev salva del vacío | ✅ | si salvase, volvería el bug |
| **CT02** pero invulnerable sí protege de los enemigos | ✅ | |
| **CT02** la marea mata con escudo | ✅ | mismo tipo de causa que el vacío |
| **CT02** las zonas letales están en su grupo | ✅ | `lethal_zone` + `kill_zone` |
| **CT02** **caerse de verdad** por debajo del nivel con escudo mata | ✅ | ver abajo: es la única que cazaba el bug |
| **CT04** el modo de estirado es `canvas_items` | ✅ | la causa real de la borrosidad |
| **CT04** el escalado sigue siendo entero | ✅ | el pixel art no tiembla |
| **CT04** el viewport interno es 640×360 | ✅ | el HUD conserva sus unidades mediante `CanvasLayer` 2× |
| **CT05** el nivel 1 tiene 7 cristales y la salida arranca cerrada | ✅ | |
| **CT05** el HUD muestra el contador y empieza en 0/7 | ✅ | sin esto la regla parece un bug |
| **CT05** la salida no se abre con cristales pendientes | ✅ | comprobado tras **cada** cristal |
| **CT05** recogidos los 7 se abre y el HUD marca 7/7 | ✅ | |
| **CT05** con la regla apagada, abierta desde el inicio y sin contador | ✅ | |
| **CT05** la arena del jefe NO exige cristales | ✅ | **no tiene: si no, el juego no se podría acabar** |
| **CT06** existe el esquema joystick + toques y es el de por defecto | ✅ | |
| **CT06** las 3 traducciones del selector de esquema existen | ✅ | |
| **CT07** las 5 pantallas centran su marco por anclas | ✅ | no por un offset sobre 320 |
| **CT08** la ilustración existe y cabe a lo ancho | ✅ | 320x116 |
| **CT08** las 4 páginas traducidas, con contenido y distintas en ES/EN | ✅ | |
| **CT08** la historia nombra a Timy y dice a quién salvar | ✅ | Nia |
| **CT08** la historia **no contiene términos prohibidos por §2** | ✅ | comprobado contra una lista negra |
| **CT08** la intro abre en la página 1 y avanza | ✅ | |
| **dev** arranca bloqueado, un código malo no abre, el bueno sí | ✅ | |
| **dev** solo se guarda el hash, no el código | ✅ | |
| **dev** el desbloqueo NO se persiste | ✅ | cada arranque lo pide |
| **dev** el jugador usa el MISMO recurso que edita el modo | ✅ | por eso los cambios se notan sin reiniciar |
| **dev** cambiar la velocidad se aplica sin reiniciar, y restaurar también | ✅ | |
| **dev** los 22 campos calibrables existen en sus recursos | ✅ | caza una tabla desincronizada de la interfaz |
| **dev** todos los campos tienen rango y paso coherentes | ✅ | un paso 0 dejaría el stepper atascado |
| **dev** con un valor tocado, avisa de que no es el juego original | ✅ | |
| **dev** restaurar todo devuelve los valores de disco y apaga el aviso | ✅ | |
| **dev** las vidas salen del modo, con topes 1 y 9 | ✅ | |
| **dev** las 28 claves de la pantalla están traducidas | ✅ | |
| **dev** la calibración va en su propio archivo, aparte de ajustes y partida | ✅ | en Android `res://` es de solo lectura |
| **dev** un valor y una regla sobreviven a guardar y cargar | ✅ | |
| **dev** restaurar borra el archivo de calibración | ✅ | |
| ¿Se siente bien el personaje con la curva nueva? | ⚠️ pendiente de tu criterio | es lo único que ninguna sonda mide |
| ¿La regla de los 7 cristales mejora o frustra? | ⚠️ pendiente de tu criterio | interruptor en el modo dev para comparar |

### El bug que solo cazaba una comprobación de las cuatro

Las comprobaciones de CT02 que llaman a `player.die(&"pit")` directamente **pasaban
todas** con los grupos mal escritos en la escena, porque se saltan justo la parte que
hay que verificar: que el jugador **sepa** que lo que ha tocado es el vacío y no un
enemigo.

Y estaban mal escritos: en `.tscn` los grupos van en la **cabecera del nodo**
(`[node name="X" type="Area2D" parent="." groups=["lethal_zone"]]`), no como una línea
de propiedad. Godot ignora la propiedad en silencio.

La que lo cazó es la que **tira al jugador de verdad** por debajo del nivel. Lección
para las próximas: cuando el arreglo consiste en distinguir dos cosas, la prueba tiene
que llegar por el camino que las confunde.

### El bug más gordo, y llevaba ahí desde H7: los submenús del título no hacían nada

Reportado como «al salir al título no funciona ni ver niveles, ni créditos, ni
récords». Reproducido con un nodo de diagnóstico reparentado a la raíz (para que
sobreviva al cambio de escena) y la salida fue inequívoca:

```
refs: niveles=<null> opciones=<null> records=<null> creditos=<null> dev=<null>
```

**Las seis referencias del título eran `null`.** Los botones llamaban a `_open(null)`,
que hace `return` en su primera línea, así que no ocurría absolutamente nada.

La causa: escribir `level_select = NodePath("../LevelSelect")` en el `.tscn` **no
funciona** cuando la propiedad está declarada como `@export var level_select:
LevelSelect`. Godot intenta asignar un `NodePath` a una propiedad tipada como nodo,
**falla en silencio** y la deja en null. Ni un error, ni un warning.

Comprobado con `git show aa138ea:` que el `.tscn` tenía exactamente la misma forma en
H8: **el fallo no se introdujo en la tanda CT, venía de H7**. Solo que hasta ahora
nadie había pulsado esos botones — el botón «Jugar» sí funcionaba, porque llama a un
método directamente en lugar de pasar por `_open()`.

Arreglado resolviendo las pantallas **por nombre** en `_ready()`, con el export como
override opcional, y quitando del `.tscn` las líneas `NodePath` que nunca hicieron
nada.

**Por qué no lo cazó ninguna sonda, que es la parte importante:** las cuatro sondas que
tocaban esas pantallas las abrían llamando a `screen.open()` directamente. **Un test
que se salta el botón no prueba el botón.** Ahora hay un bloque que busca cada botón
del título por su texto, emite su `pressed` y comprueba que la pantalla correcta se
hace visible. Y otro que comprueba que ninguna de las seis referencias es null.

### «Han desaparecido los botones de salto y de sendero»

No era un bug: era la consecuencia directa de haber puesto el esquema de gestos por
defecto en CT06. Revertido —los botones vuelven a ser el valor por defecto— y el
esquema de gestos pasa a un selector de tres posiciones en Opciones → Controles.

De aquí salieron tres comprobaciones nuevas que antes no existían, y que miran los
**nodos** en lugar del ajuste, porque «los botones no se ven» es un fallo de lo que se
ve: el ajuste correcto con la visibilidad mal refrescada da el mismo síntoma.

### Los 8 cofres del juego estaban sellados, y mi tutorial de H8 con ellos

Reportado como "no hay manera de abrir los cofres, no se puede acceder a ellos". Se
escribio un relleno por inundacion sobre el espacio libre de los 9 mapas, desde el
punto de aparicion, y el resultado fue tajante:

```
PASADA 1: muros secretos CERRADOS (partida normal)
  nivel 1: cofre 'B' en (9,15)  +  tutorial sendero 'h' en (10,15)
  niveles 2-8: 1 cofre inaccesible cada uno
PASADA 2: muros secretos ABIERTOS (secreto resuelto)
  los 9 niveles: todo accesible
```

**Los ocho cofres estaban dentro de habitaciones secretas.** Eso es intencionado: el
cofre es la recompensa del secreto cromatico, y el muro secreto se distingue a la vista
(ladrillo rojizo frente al suelo naranja). La segunda pasada lo confirma: al resolver el
secreto todo se abre.

Pero el diseno fallaba en la practica: **en una partida normal el tipo de recogida
"cofre" no existia**. Los ves detras de un muro desde el primer nivel y nunca puedes
abrir ninguno, porque para eso hay que resolver el secreto entero. Anadido **un cofre
alcanzable en el camino normal de cada nivel jugable**, elegido con el propio analisis
de accesibilidad: region conectada al inicio, apoyado en suelo solido, sin enemigos a 3
celdas y lejos del punto de aparicion. El del secreto se queda donde estaba.

**Y de paso salio un fallo mio bastante peor.** El aviso del tutorial del sendero que
coloque en H8 habia caido en (10,15), **dentro de la habitacion secreta del nivel 1**.
O sea: el aviso que ensena la mecanica central del juego era invisible hasta el final
de la partida.

Lo que la sonda de H8 comprobaba de aquel aviso era que estuviese en suelo firme, sin
enemigos a 3 celdas y junto a un muro de 3 tiles. **Todo cierto, y todo irrelevante**,
porque no comprobaba que se pudiera LLEGAR. Movido a (22,15), en el suelo justo antes
del muro de 3 tiles de c24-c25, que es el primer obstaculo del nivel que de verdad no se
puede saltar.

Comprobaciones nuevas, y encodifican la intencion en lugar de un numero:

| Comprobacion | Que caza |
|---|---|
| Con los secretos ABIERTOS, nada queda sin alcanzar | algo sellado para siempre, que ningun secreto salva |
| Todo nivel jugable tiene >= 1 cofre ALCANZABLE | que el tipo de recogida exista en partida normal |
| Ningun aviso de tutorial dentro de una habitacion secreta | exactamente el fallo de arriba |
| El nivel 1 conserva su cofre TRAS el muro secreto | que la recompensa del secreto siga siendo recompensa |
| El aviso del tutorial es alcanzable (en h8_probe) | el hueco que dejo pasar el fallo |

Y se relajo una comprobacion que era una restriccion inventada: se exigia que el muro de
3 tiles estuviese en la celda **pegada** al aviso. El aviso se ve desde cualquier punto
de su rectangulo de 5 celdas, asi que ahora se busca en todo ese ancho. Al mover el
aviso a un sitio accesible el muro quedo a dos celdas y la comprobacion fallaba sin que
nada estuviera mal.
### Auditoria del guion de menus: cuatro callejones sin salida

Pedida como "faltan botones como volver al menu principal, boton de retroceder". Se
mapeo el grafo entero de navegacion y salieron cuatro agujeros. Los cuatro tienen la
misma forma: no dan error, no se ven en una captura, y solo aparecen jugando.

**1. NO HABIA PANTALLA DE FIN DE PARTIDA.** El agujero grande. Al agotar las tres
vidas, el nivel soltaba el jingle de derrota y **se reiniciaba solo**, sin decir nada
y sin dar ninguna opcion. La clave `UI_GAME_OVER` llevaba traducida desde H7 **sin
usarse en ningun sitio**.

Consecuencias: no habia forma de abandonar un nivel que no consigues pasar salvo abrir
la pausa y buscar la salida, y perder no se leia como perder — entre el jingle y el
fundido parecia que el juego se habia reiniciado por su cuenta.

Ahora hay `GameOverPanel` con lo conseguido antes de caer y **dos salidas**:
reintentar y volver al titulo. Para el arbol mientras esta abierta, y su retroceso
**no hace nada** a proposito: es la unica pantalla del juego que obliga a elegir,
porque cerrarla dejaria un nivel en derrota, sin vidas y sin nada que hacer.

**2. LOS RESULTADOS NO TENIAN SALIDA AL TITULO.** Al terminar un nivel solo se podia
reintentar o seguir. Para dejar de jugar habia que **entrar al nivel siguiente**, abrir
la pausa y salir desde alli. Añadido como tercer boton del pie.

**3. EL RETROCESO Y EL BOTON "VOLVER" HACIAN COSAS DISTINTAS.** Estando en "Opciones >
Audio", el boton de retroceso del mando cerraba **todo** mientras el boton "Volver" de
la misma pantalla subia **una pagina**. Dos gestos de retroceso con dos
comportamientos, que es exactamente lo que ensena a no fiarse de ninguno. Ahora
`MenuScreen.go_back()` es sobreescribible y las pantallas paginadas (opciones,
desarrollador) suben una pagina.

**4. VOLVER A VER LA INTRO ARRANCABA PARTIDA.** La conexion de `finished` se hacia una
vez al empezar partida nueva y se quedaba puesta, asi que reproducir la historia desde
el menu del titulo **te metia en un nivel** al terminarla. Y con la tecla de escape
tambien. Arreglado con una bandera que distingue "esta intro viene de Jugar" de "la
estoy viendo por gusto".

Y un quinto, menor: abrir opciones **desde la pausa** te devolvia al juego en marcha al
cerrarlas, no a la pausa. Ajustar un volumen a mitad de nivel te reanudaba de golpe sin
haberlo pedido. Ahora vuelve a la pausa.

Comprobaciones nuevas: retroceso paginado en opciones y en el modo desarrollador, que
la intro vista desde el menu no arranca partida, que el nivel tiene pantalla de fin de
partida con dos salidas y que su retroceso no la cierra, que los resultados tienen tres
salidas incluyendo el titulo, y que la pausa tiene las cuatro suyas.
### Ningun menu se podia desplazar

Reportado como "no se puede hacer scroll en los diferentes menus". Es aritmetica
simple, y no me habia parado a hacerla: el panel deja **156 px utiles** y cada fila
ocupa **15**, asi que caben **diez filas**. Y varias pantallas tienen mas:

| Pantalla | Filas | Consecuencia |
|---|---|---|
| Seleccion de nivel | 12 | los niveles 8 y 9 y "Volver" fuera del marco |
| Records | 13 | las ultimas marcas y "Volver" fuera |
| Opciones > Controles | 10 + nota | la nota y "Volver" al limite |
| **Resultados de nivel** | 11 con contrarreloj | **"Siguiente" fuera: terminabas un nivel y no podias pasar al siguiente** |
| Intro | 3 + botones | al limite si el texto crece |

El scroll existia solo en la pantalla de desarrollador, donde lo puse al ver una
captura desbordada. Lo que no hice entonces fue preguntarme **cuantas otras pantallas
tenian el mismo problema**, y eran casi todas.

Arreglado en tres partes:

1. `scroll_rows` pasa a estar **activado por defecto** en `MenuScreen`. Una pantalla
   que no cabe es lo normal, no la excepcion.
2. Todos los botones de salir (`UI_BACK`, `UI_RETRY`, `UI_CONTINUE_NEXT`,
   `UI_QUIT_TO_TITLE`, los de la intro) pasan al **pie fijo**, fuera del scroll. Un
   "volver" dentro de una lista desplazable puede quedarse fuera de la vista, que es el
   mismo problema con otro nombre.
3. `scroll_deadzone = 6` para que arrastrar el dedo desplace **sin** que un toque
   destinado a un boton se interprete como arrastre.

Y un detalle que solo se vio en la captura: al abrir, `follow_focus` desplazaba la
lista para ensenar el boton enfocado, y eso dejaba la **primera fila justo por encima
del area visible**. En la seleccion de nivel desaparecia el interruptor de
contrarreloj, sin nada que indicase que estaba ahi. Ahora el scroll se sube al
principio despues de dar el foco.

Comprobaciones nuevas: que las 6 pantallas del titulo tienen scroll, que todas tienen
pie fijo con su boton de salir, que la seleccion de nivel **desborda de verdad** y aun
asi se puede recorrer entera, que el arrastre con el dedo esta habilitado, y que los
dos botones de los resultados estan en el pie.
### Dos fallos reales encontrados de rebote

1. **Cambiar de esquema táctil no actualizaba la visibilidad de los controles.**
   `TouchControls._on_settings_changed` llamaba a `_layout()` pero no a
   `_apply_visibility()`, así que al cambiar de esquema desde Opciones los botones del
   esquema anterior se quedaban en pantalla hasta el siguiente cambio de escena. No
   daba ningún error: simplemente se veían controles que ya no hacían nada. Lo
   destapó la sonda de H1-H3 al fijar el esquema para probar los botones.
2. **La página de calibración desbordaba el panel.** Catorce filas no caben en 168 px,
   y las últimas más el botón de volver quedaban **debajo del marco, inalcanzables**.
   Lo vio una captura. Arreglado con `scroll_rows` en `MenuScreen` y un pie fijo
   (`add_footer_action`) para que «volver» no se pueda perder de vista nunca.

### Y una cosa que NO era un bug del juego

La sonda daba 6 de 7 cristales recogidos. No era la puerta de CT05: al morir, el
nivel **restaura todos los cristales a propósito** (§6.10, para que el secreto
cromático siga siendo resoluble después de una muerte), así que una muerte a mitad del
recorrido devolvía a su sitio los que ya estaban cogidos. Era el juego haciendo
exactamente lo que tiene que hacer. La sonda ahora recoge con invulnerabilidad puesta
y en varias pasadas.

### Un cuelgue de 20 minutos, y la defensa que salió de él

Un **error de parseo** en una sonda deja a Godot headless **vivo y completamente
inactivo, para siempre**: no imprime el error en stdout, no consume CPU y no termina.
El perro guardián interno no puede hacer nada, porque el script ni se ha cargado.

Dos defensas, las dos permanentes:

- **`tests/run_probes.ps1`**: lanza todas las sondas con **timeout externo**, mata la
  que se pase, y busca el motivo en stderr, que es el único sitio donde aparece un
  error de parseo. Las sondas se lanzan siempre desde aquí.
- **Perro guardián dentro de cada sonda** (180 s): convierte «una corrutina se abortó
  en silencio» en un fallo con mensaje y exit code 1 en lugar de un cuelgue.

Y dos trampas de PowerShell 5.1 que costaron tiempo y quedan anotadas:
- `-ArgumentList` con array **une por espacios sin citar**, y la ruta del proyecto
  lleva un espacio: Godot recibía la ruta partida y arrancaba sin proyecto, sin dar
  error.
- PS 5.1 lee un `.ps1` **sin BOM como ANSI**, no como UTF-8. Escribir acentos
  directamente en un script generador los dejaba doble codificados y en el juego se
  veía `vivÃ­a`. Los textos con acentos se construyen ahora por código de carácter.
- `Set-Content -Encoding utf8` **añade BOM**, y un `.tscn` con BOM no lo parsea Godot.
  Los archivos de escena se escriben con `UTF8Encoding($false)`.

## H9 — Rendimiento, sesión larga y resistencia del guardado

Sonda propia: `tests/perf_probe.tscn` → **23/23 comprobaciones, exit code 0.**
Se ejecuta **con ventana**; el lanzador ya lo sabe y la excluye del `--headless`.

Mediciones de la última pasada (escritorio, AMD Radeon integrada):

```
  Construcción de nivel (instanciar + _ready): 49-72 ms los nueve
  Presupuesto por frame:
    level_01   draws 25   objetos 291   cuerpos 5   nodos 817
    level_09   draws 24   objetos 218   cuerpos 2   nodos 711
  Sesión de 90 s: 47,34 -> 47,40 MB, nodos 811 -> 811, huérfanos 0
  Actividad: 175 senderos, 112 derrumbes, 112 saltos, 224 aterrizajes, 8293 px
```

### La lección de esta sonda: una sesión larga que no ejercita nada da verde igual

La primera versión midió 90 segundos y salió impecable: memoria plana, nodos
planos, cero huérfanos. **Y no probaba nada**, porque una sesión con el jugador
parado da exactamente esos mismos números.

Por eso la sonda lleva *testigos de actividad*: cuenta senderos, derrumbes, saltos,
aterrizajes y píxeles recorridos, y **falla si alguno es cero**. Con los testigos
puestos, el resultado real fue **112 senderos y 0 derrumbes**: el camino más caro
del juego —cadenas, partículas, números flotantes, sacudida— no se ejecutaba ni una
vez. Hicieron falta tres correcciones para que se ejecutara:

1. **Conductor consciente del estado.** El ciclo de fases a ciegas pulsaba
   abajo+acción en momentos en los que el jugador no estaba sobre ningún sendero.
2. **Colocarlo sobre el vértice.** Corriendo, el jugador pasa por *debajo* del arco
   que acaba de invocar y casi nunca cae encima. Se le coloca encima, igual que hace
   la sonda de H2. Legítimo aquí: esto mide el **coste** del derrumbe, no si el nivel
   se puede superar; lo segundo lo miden las otras sondas.
3. **Un hueco quieto tras colocarlo.** Sin él, el frame siguiente ya pulsaba
   movimiento y el jugador se bajaba del segmento —8 px de ancho— antes de que
   `_cache_support_segment` registrase el apoyo. Aterrizaba 49 veces y derrumbaba 0.

### Y un hallazgo que afecta a CUALQUIER sonda que inyecte entrada

**`Input.action_release()` seguido de `Input.action_press()` en el mismo frame NO
llega nunca como `is_action_just_pressed`.** Para el motor no hubo transición.

Medido comparando los dos patrones sobre el mismo sendero, en igualdad de
condiciones:

| Patrón inyectado | Derrumbes |
|---|---|
| Soltar y volver a pulsar cada frame | **0** |
| Pulsar, mantener 2 frames, soltar, hueco de 2 | funciona |

Es especialmente traicionero porque *parece* funcionar: en la sonda salían 109
senderos creados, así que el camino de invocación sí se ejercitaba de vez en cuando
—cuando la pulsación coincidía con el frame adecuado— y solo fallaba de forma
sistemática el que se pulsaba en todos los frames seguidos.

**Regla para futuras sondas:** las direcciones se mantienen pulsadas (se leen con
`is_action_pressed`, y además es lo que hace un dedo real); las acciones de flanco
—saltar, invocar— necesitan pulso explícito con hueco entre pulsaciones.

## H9 — Maquetación a distintas relaciones de aspecto

Sonda propia: `tests/layout_probe.tscn` → **64/64 comprobaciones, exit code 0.**
También **con ventana**: sin ventana no hay nada que redimensionar.

Con `keep_height` la altura son siempre 180 px, pero el **ancho cambia con el
dispositivo**, y ese dato estaba sin comprobar desde H0:

| Relación | Ancho lógico | Dispositivos |
|---|---|---|
| 16:9 | 320 px | **el ancho de diseño**, y hoy es el raro |
| 19,5:9 | 390 px | iPhone y buena parte de Android |
| 20:9 | 400 px | la mayoría de los móviles actuales |
| 21:9 | 420 px | los alargados |
| 4:3 | **320 px con bandas**, no 240 | tablet |

Ese último dato no es obvio y conviene tenerlo claro: con `scale_mode = integer`
Godot **no reduce por debajo del viewport base**, así que una tablet 4:3 sale con
bandas arriba y abajo en lugar de con menos ancho. **El caso estrecho, que era el
que daba miedo, no existe.** El que sí existe es el ancho.

### El fallo que encontró: la marca del título, torcida en casi todos los móviles

El título, el subtítulo y el logotipo de 7 cristales se colocaban con constantes
calculadas sobre 320 px: etiquetas de ancho fijo 320 con texto centrado, cristales
en `x = 112 + i·16`, zona de toque en `x = 104`.

En un móvil 20:9 el ancho lógico es 400, así que **toda la marca aparecía 40 px a la
izquierda del centro**. Medido por la sonda: 35 px a 19,5:9, 40 px a 20:9, 50 px a
21:9. Y como casi ningún móvil actual es 16:9, se veía torcida en casi todos —
justo en la primera pantalla que ve cualquiera.

De paso arrastraba la zona de toque del logotipo, que es la entrada al modo
desarrollador: había que pulsar donde el logotipo **no** estaba.

Es el tipo de fallo que se escapa a todo lo demás: **no se sale de la pantalla**, así
que una comprobación de "está dentro del viewport" lo aprueba; simplemente está en el
sitio equivocado. Y ninguna captura lo enseñaba porque todas se tomaban a 16:9, que
es precisamente la relación en la que el fallo no se manifiesta.

Corregido centrando sobre el ancho real del viewport y recolocando en
`size_changed`.

### Y la sonda se verificó rompiendo el juego a propósito

Un test que pasa no demuestra que detecte nada. Se volvió a poner el ancho fijo de
320 y se comprobó que la sonda **falla**, con los tres desvíos esperados (35, 40 y
50 px) en las tres relaciones anchas y 0 px en las dos de 320. Después se restauró.

Sin ese paso, lo único que se sabría es que la sonda no protesta.

## Herramientas de verificación

| Herramienta | Comando | Para qué |
|---|---|---|
| Sonda de bugs críticos v14 | `& $godot --headless --path . "res://tests/bugfix_probe.tscn"` | 32 comprobaciones: sendero, límites, plataforma, checkpoint, llave/cofre, muerte, jefe, respawn y UI |
| Sonda de game feel y controles (H1-H3) | `& $godot --headless --path . "res://tests/gamefeel_probe.tscn"` | 76 comprobaciones; exit code 0/1, encadenable en un script |
| Sonda de nivel, enemigos y marea (H4-H5) | `& $godot --headless --path . "res://tests/level_probe.tscn"` | 57 comprobaciones sobre el nivel 1 real |
| Sonda de mundo, secretos y jefe (H6) | `& $godot --headless --path . "res://tests/h6_probe.tscn"` | 91 comprobaciones: los 9 mapas, potenciadores, secreto y jefe |
| Sonda de UI, audio y localización (H7) | `& $godot --headless --path . "res://tests/h7_probe.tscn"` | 40 comprobaciones: efectos, música, CSV y las 7 pantallas |
| Sonda de pulido, tutorial y contrarreloj (H8) | `& $godot --headless --path . "res://tests/h8_probe.tscn"` | 85 comprobaciones: pool de efectos, fundido, zonas de tutorial y reloj |
| Sonda de maquetación multi-aspecto (H9) | `& $godot --path . "res://tests/layout_probe.tscn"` | 64 comprobaciones: marca del título, paneles y HUD a 16:9, 19,5:9, 20:9, 21:9 y 4:3. **Con ventana**: sin ventana no hay nada que redimensionar |
| Sonda de rendimiento y guardado (H9) | `& $godot --path . "res://tests/perf_probe.tscn"` | 23 comprobaciones: carga de los 9 niveles, presupuesto de dibujado, sesión de 90 s y los tres cortes del guardado. **Con ventana, no headless**: con renderizador nulo los monitores de dibujado devuelven 0 y el presupuesto aprobaría sin medir |
| Sonda de la tanda CT | `& $godot --headless --path . "res://tests/ct_probe.tscn"` | 349 comprobaciones: regresión general, arte, UI, modo desarrollador, vídeo y versión |
| Sonda de publicidad, edad y privacidad | `& $godot --headless --path . "res://tests/ad_probe.tscn"` | **43 comprobaciones / 0 fallos** en v41 |
| Sonda de revisión y paquete de publicación | `& $godot --headless --path . "res://tests/revision_probe.tscn"` | **96 comprobaciones / 0 fallos** en v41 |
| **Todas las sondas de golpe** | `powershell -NoProfile -ExecutionPolicy Bypass -File tests\run_probes.ps1` | **la forma recomendada.** Timeout externo por sonda: un error de parseo deja a Godot headless colgado para siempre y esto es la única defensa. Código actual: **1.599/0**; snapshot del AAB v41: **1.585/0** |
| Capturas de la interfaz | `& $godot --path . "res://tests/ui_screenshot.tscn"` | 9 imágenes: título, niveles, opciones, récords, créditos, HUD, pausa y resultados |
| Capturas del mundo | `& $godot --path . "res://tests/h6_screenshot.tscn"` | 6 imágenes: viento, gravedad baja, marea, oscuridad, plataformas y jefe |
| Capturas del nivel | `& $godot --path . "res://tests/level_screenshot.tscn"` | 6 imágenes en `builds/`: inicio, muro, enemigos, escalada, HUD y resultados |
| Capturas del pulido (H8) | `& $godot --path . "res://tests/h8_screenshot.tscn"` | 9 imágenes: los 2 avisos del tutorial, polvo, destellos, fogonazo, reloj, reloj pasado el objetivo, resultados y fundido |
| Capturas de la tanda CT | `& $godot --path . "res://tests/ct_screenshot.tscn"` | 10 imagenes: las 6 del modo desarrollador, 2 de la intro y la salida cerrada/abierta. **Desde CT04 salen a 1280x720**, que es lo que permite juzgar la tipografia |
| Captura de QA visual | `& $godot --path . "res://tests/screenshot.tscn"` | deja 4 imágenes en `builds/`: `gym_shot`, `gym_chain`, `gym_touch`, `gym_settings`; añade `-- --overlay` para incluir el overlay. **Sin** `--headless`: el renderizador nulo daría una imagen vacía |
| Probar el táctil en el PC | en el juego, **F4** | fuerza los controles táctiles y hace que el ratón genere toques reales. Es la única forma de iterar §5 sin un móvil en la mano |
| Arranque limpio | `& $godot --headless --path . --quit-after 300` | 300 frames; cualquier error o warning aparece en consola |
| Cierre sin fugas | `& $godot --path . --quit-after 300` | **con ventana, no headless**: el driver de audio nulo finge fugas que no existen |

## Cómo probar el H1 a mano

1. `& $godot --path .`
2. Pulsa **F3**: aparece el overlay con FPS, estado, velocidad y los
   temporizadores de coyote/buffer/apex en vivo.
3. **Tab** selecciona parámetro, **Q/E** lo cambia (Shift = ×5). Cambia
   `jump_height` o `coyote_time` y nótalo al instante.
4. **F5** guarda esos valores en `resources/player_stats_default.tres`.
   **F6** descarta y recarga del disco.
5. Recorrido del gym, de izquierda a derecha, cada zona mide una cosa:
   suelo largo (aceleración y giro) → escalera de 1 tile (precisión) → foso
   (distancia y coyote) → escalones de 1 y 2 tiles (alcanzables) → muro de 3
   tiles (**imposible a propósito**: ahí hará falta el sendero del H2) →
   plataformas one-way (atravesar desde abajo) → techo (golpe de cabeza).
