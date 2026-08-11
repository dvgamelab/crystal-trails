# Compilación, pruebas y empaquetado

Todos los comandos son reproducibles y se ejecutan desde la raíz del proyecto en
PowerShell. No hay pasos manuales en el editor para construir el APK.

## Entorno verificado

| Componente | Ruta / versión | Verificado |
|---|---|---|
| Godot | `%USERPROFILE%\.codex\toolchains\godot4\4.7-stable\Godot_v4.7-stable_win64.exe` — `4.7.stable.official.5b4e0cb0f` | sí |
| Plantillas de exportación | `%APPDATA%\Godot\export_templates\4.7.stable` (solo Android) | sí |
| Plantilla Gradle del proyecto | `android/build` — compilación Gradle activa en el preset Android | sí |
| Preset de Play | `Android Play` — `export_format=1` (AAB), versión 41, target 36 | compilado, auditado y validado con bundletool |
| Plugin de anuncios | Poing Studios Godot AdMob Plugin `5.0.0` (Android) | sí |
| Android SDK | `%USERPROFILE%\.codex\toolchains\android-webview\sdk` — build-tools 34/35/36, platforms 35/36 | sí |
| JDK | `%USERPROFILE%\.codex\toolchains\android-webview\jdk17` | sí |
| Keystore de depuración | `%APPDATA%\Godot\keystores\debug.keystore` | sí |
| Clave de subida | `%USERPROFILE%\DVGameLab-Signing\crystal-trails-upload.jks`, alias `dvgamelab` | sí, fuera del repo |
| adb | en PATH (`winget` Google.PlatformTools) | sí |
| Git | MinGit portable: `%LOCALAPPDATA%\Microsoft\WinGet\Packages\Git.MinGit_*\cmd\git.exe` | sí |

Las rutas del SDK y del JDK **ya están configuradas** en Editor Settings
(`export/android/android_sdk_path`, `export/android/java_sdk_path`). El export
por línea de comandos las lee de ahí, así que no hay que pasarlas como argumento.

> **Git for Windows normal no se pudo instalar**: su instalador exige elevación
> (UAC) y en un shell no interactivo el prompt se cancela solo. Se instaló
> `Git.MinGit` en ámbito de usuario. Si prefieres el Git completo, ejecútalo tú
> aceptando el UAC: `winget install --id Git.Git`.

## Variables de conveniencia

```powershell
$godot = Join-Path $env:USERPROFILE ".codex\toolchains\godot4\4.7-stable\Godot_v4.7-stable_win64_console.exe"
$sdk   = Join-Path $env:USERPROFILE ".codex\toolchains\android-webview\sdk\build-tools\36.0.0"
$git   = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Git.MinGit_Microsoft.Winget.Source_8wekyb3d8bbwe\cmd\git.exe"
```

Usa el binario `_console.exe` en la línea de comandos: el otro no escribe en
stdout en Windows y parece que no hace nada.

## 1. Importar assets (tras clonar o tras añadir arte nuevo)

```powershell
& $godot --headless --path . --import
```

## 2. Pruebas automáticas del controlador

```powershell
& $godot --headless --path . "res://tests/gamefeel_probe.tscn"
```

Devuelve **exit code 0** si las 16 comprobaciones pasan y **1** si alguna falla.
Mide velocidad, altura efectiva de salto, corte de salto, coyote time, ausencia
de salto aéreo, jump buffering, plataformas one-way y muerte por caída.

Pásalas **siempre** después de tocar `resources/player_stats_default.tres`: los
valores de game feel están acoplados entre sí y el diseño de niveles depende de
la altura de salto medida (ver el comentario de `jump_height` en
`scripts/gameplay/player_stats.gd`).

## 3. Jugar en el PC (iteración rápida)

```powershell
& $godot --path .
```

No hace falta exportar: no hay plantillas de escritorio instaladas y tampoco son
necesarias. Teclado: flechas/A-D mover, Espacio/Z saltar, X sendero, Esc pausa,
**F3 overlay de afinado**, R reiniciar.

## 4. Exportar APK de depuración (para probar en el móvil)

```powershell
New-Item -ItemType Directory -Force -Path builds | Out-Null
& $godot --headless --path . --export-debug "Android" "builds/crystaltrails-v41.apk"
```

Firmado automáticamente con el keystore de depuración. Este build selecciona
**siempre los IDs de prueba oficiales de Google**; no usa los bloques reales ni
genera impresiones válidas. La plantilla de depuración incluye símbolos y el
servidor de depuración, por lo que será mayor que el release.

## 5. Instalar en el móvil

```powershell
adb devices -l                                    # el móvil debe aparecer como "device"
adb install -r builds\crystaltrails-v41.apk
adb shell am start -n com.crystaltrails.game/com.godot.game.GodotApp
```

En el móvil hace falta: **Opciones de desarrollador** activadas y **Depuración
por USB** activada. La primera conexión pide autorizar la huella del PC en una
ventana del propio teléfono.

Ver logs y errores en tiempo real:

```powershell
adb logcat -c                                     # limpiar el buffer antes
adb logcat -s godot:V GodotApp:V AndroidRuntime:E DEBUG:E
```

Desinstalar:

```powershell
adb uninstall com.crystaltrails.game
```

## 6. Verificar el APK antes de repartirlo

```powershell
& "$sdk\apksigner.bat" verify --print-certs builds\crystaltrails-v41.apk
& "$sdk\aapt2.exe" dump badging builds\crystaltrails-v41.apk |
    Select-String -Pattern "^package|sdkVersion|uses-permission|native-code"
```

Último APK auditado, conservado solo como referencia histórica de v40:

```
package: name='com.crystaltrails.game' versionCode='40' versionName='40'
minSdkVersion:'24'   targetSdkVersion:'36'
native-code: 'arm64-v8a' 'armeabi-v7a'
tamaño debug: 89.615.035 bytes (85,46 MiB)
SHA-256: 96927CA6A8E9BDE039628D5CC59B46D29A1BAADA1A6E8149A115A32D4E38ECA9
```

La candidata v41 debe mostrar `versionCode=41`, `versionName=41`, min 24 y
target 36. Su tamaño, hash, firma y manifest todavía deben registrarse; no se
copian los valores de v40 para darla por aprobada.

Permisos fusionados del APK debug v40 histórico: `POST_NOTIFICATIONS`, `AD_ID`,
`ACCESS_NETWORK_STATE`, `INTERNET`, `READ_BASIC_PHONE_STATE`,
`ACCESS_ADSERVICES_TOPICS`, `ACCESS_ADSERVICES_AD_ID`,
`ACCESS_ADSERVICES_ATTRIBUTION`, `com.google.android.gms.permission.AD_ID`,
`WAKE_LOCK`, `FOREGROUND_SERVICE` y el permiso de firma interno
`com.crystaltrails.game.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`. La lista mezcla
permisos del juego y de las dependencias fusionadas; hay que volver a capturarla
para el AAB release definitivo.

También se verificaron el App ID
`ca-app-pub-8925373215716658~3529816898`, la actividad Next-Gen
`com.google.android.libraries.ads.mobile.sdk.common.AdActivity`, alineación ZIP
correcta y firma debug v2 válida. El certificado de depuración de Godot no sirve
para publicar.

No se debe copiar aquí el resultado de una versión anterior. Además del
`badging`, conviene inspeccionar el manifest fusionado porque AdMob incorpora
componentes y permisos mediante Gradle:

```powershell
& "$sdk\aapt2.exe" dump xmltree builds\crystaltrails-v41.apk `
    --file AndroidManifest.xml |
    Select-String -Pattern "APPLICATION_ID|INTERNET|ACCESS_NETWORK_STATE|AD_ID|AdActivity|MobileAds"
```

## Qué NO entra en el APK

`exclude_filter` del preset descarta `tests/*`, `builds/*`, `docs/*`,
`assets/concepts/*`, `assets/levels/*`, `assets/third_party/*` y los ejemplos,
documentación, C# y recursos iOS no usados del plugin. La licencia MIT de Poing es
la excepción intencional: `include_filter` la empaqueta para mostrarla en Créditos.

`docs/*` se añadió en la v31. Las capturas de comparación viven ahí y Godot las
importa como recurso, así que `export_filter="all_resources"` se las llevaba
dentro: **9,5 MB de PNG de documentación viajando en cada APK**. Nada del juego
carga desde `res://docs`; el único que la nombra es el arnés de capturas, que
corre desde el proyecto y ya estaba excluido.

Desde v40 el proyecto **sí usa red y publicidad**. El manifest final incluirá lo que fusionen el
SDK de Google Mobile Ads y sus dependencias; no se mantiene ninguna expectativa
de «cero permisos». Cada permiso y cada categoría de datos debe contrastarse
contra el APK/AAB final y declararse en Google Play Data Safety.

## 7. AdMob, builds de prueba y consentimiento

La integración Android usa Poing Studios Godot AdMob Plugin `5.0.0`, la
plantilla Gradle activa y `targetSdk 36`. Los IDs están separados por tipo de
build en `AdService`:

| Build | Intersticial | Vídeo bonificado |
|---|---|---|
| Debug | ID de prueba de Google `…/1033173712` | ID de prueba de Google `…/5224354917` |
| Release | bloque real `…/6619014660` | bloque real `…/9492590012` |

La v41 empieza, antes incluso del splash, con una puerta neutral de edad. Las
cuatro franjas tienen el mismo peso visual, ninguna está preseleccionada y solo se
guarda la franja localmente. Una edad desconocida o cualquier opción menor de 18
años corta el flujo **antes de UMP y Mobile Ads**, de modo que esos SDK no se
inicializan ni solicitan publicidad. Solo la opción 18+ habilita el flujo adulto y
aplica la configuración no infantil/no menor de consentimiento.

Esta barrera técnica no completa por sí sola la política de Familias: el público
objetivo, la participación aplicable y las respuestas de contenido deben
declararse de forma coherente en Play Console antes de enviar la aplicación.

Los intersticiales se intentan únicamente en la salida de Resultados tras cada
dos niveles completados; si el anuncio no está preparado, la navegación sigue y
no se muestra tarde. El vídeo bonificado es voluntario en Game Over: con cero
vidas puede conceder exactamente una vida y restaurar el checkpoint, una sola
vez por nivel, solo después de que el SDK confirme la recompensa.

UMP se ejecuta **antes** de inicializar Mobile Ads. Esto no sustituye la
configuración del servidor: antes de distribuir cualquier build con anuncios hay
que crear y publicar en **AdMob → Privacidad y mensajes** el mensaje aplicable a
las regiones y finalidades elegidas. Si corresponde, el acceso «Privacidad de
anuncios» de Opciones permite volver a abrir las opciones de privacidad.

Prueba mínima en un dispositivo Android real con el APK debug:

- primera apertura: las cuatro opciones neutrales, sin selección ni ventaja
  visual previa;
- instalación limpia por cada franja menor: sin inicialización UMP/Mobile Ads,
  sin solicitudes ni espacios publicitarios;
- selección 18+: formulario UMP y reapertura de opciones de privacidad;
- intersticial de prueba al salir del nivel completado número 2 y del 4, nunca
  durante la partida ni una cinemática;
- bonificado de prueba con cero vidas, retorno al checkpoint con `+1` y rechazo
  de un segundo uso en el mismo nivel;
- cerrar/cancelar el anuncio y simular red ausente: el juego no debe bloquearse
  ni conceder la recompensa;
- revisar Logcat y confirmar visualmente que Google etiqueta los anuncios como
  anuncios de prueba.

## 8. Release firmado para Google Play

La v41 tiene dos presets separados: `Android` produce el APK de prueba y
`Android Play` produce AAB (`export_format=1`). No basta con cambiar la extensión
de un APK a `.aab`.

La clave de **subida** ya existe fuera del repositorio en
`%USERPROFILE%\DVGameLab-Signing\crystal-trails-upload.jks`, con alias
`dvgamelab`. La credencial protegida está en la misma carpeta. No se deben copiar
ninguno de los dos archivos al workspace ni escribir la contraseña en la consola,
un script o `export_presets.cfg`. Como Godot recibe una única contraseña de
release, el almacén y la clave del alias deben usar la misma.

El único comando de exportación release documentado es:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass `
  -File tools\export_play_release.ps1
```

El script comprueba los archivos externos y el alias `dvgamelab`, carga la
credencial, define temporalmente `GODOT_ANDROID_KEYSTORE_RELEASE_*`, exporta con
el preset `Android Play`, limpia las variables incluso si falla y ejecuta
`jarsigner -verify`. Después compara explícitamente la huella SHA-256 del
certificado del bundle con la del alias externo. La salida es
`builds/crystaltrails-v41.aab`.

`apksigner` verifica APK, no AAB. Para el bundle se usa `jarsigner -verify`, sin
`-strict`: el modo estricto penaliza el certificado autofirmado normal de una
clave de subida. La comprobación reproducible combina firma válida y coincidencia
exacta de huella con el keystore esperado.

### Estado local v41

| Dato | Resultado |
|---|---|
| Suite completa | **1.585 comprobaciones / 0 fallos** |
| Sondas nuevas | `ad_probe` **43/0**; `revision_probe` **96/0** |
| Archivo | `builds/crystaltrails-v41.aab` |
| Tamaño | **77.239.234 bytes** |
| SHA-256 del AAB | `44A0C0206C86EAB14CAFBE28F2269B51D45987F36508CD66165EF2B483F35D21` |
| Firma | `jarsigner -verify` válida; certificado coincide con alias `dvgamelab` |
| SHA-256 del certificado | `D7:B0:F1:3F:B0:72:69:D4:BE:39:1B:B0:40:95:AF:83:65:8C:8E:1E:A1:27:A3:72:1D:54:88:68:F4:74:CE:D5` |
| Estructura | ZIP con **1.726 entradas**, Manifest y BundleConfig; ARM64 + ARMv7 |
| Contenido | `legal/privacy_es.txt` y `privacy_en.txt` presentes; `tools/tests/docs/release` = 0 |
| Manifest fusionado | `com.crystaltrails.game`, 41/41, min 24, target 36, no debuggable, `allowBackup=false`, App ID correcto, sin `MobileAdsInitProvider` |
| Validación oficial local | `bundletool 1.18.0 validate` → `BUILD SUCCESSFUL` |
| Páginas de memoria de 16 KB | `PAGE_ALIGNMENT_16K`; `libc++_shared.so` y `libgodot_android.so` tienen 3 LOAD, mínimo 16.384 y congruencia 16 KB |

La ausencia de `MobileAdsInitProvider` es intencional: evita inicializar Mobile
Ads antes de la puerta de edad. El verificador reproducible de bundletool vive en
`tools/bundletool_validation`.

Las puertas locales están cerradas. Sigue pendiente subir y validar el AAB en
Play Console, además de generar los APKs derivados que se probarán en dispositivo.
La auditoría local no autoriza producción.

La comprobación estática de 16 KB cubre el requisito de empaquetado para API 35+
pero no sustituye una prueba runtime en dispositivo o emulador Android con páginas
de 16 KB; esa prueba permanece abierta junto a las demás pruebas físicas.

### Play App Signing

La clave local `dvgamelab` es la clave de subida. Antes de la primera publicación
hay que activar **Play App Signing**, aceptar o generar la clave de firma de
aplicación que custodiará Google y registrar el certificado de subida correcto.
Son dos roles distintos. Guarda una copia segura de la clave y su recuperación
fuera de este equipo; nunca va al repositorio.

## 9. Paquete de publicación y bloqueos externos

El repositorio ya prepara, pero no publica:

- política de privacidad ES/EN incluida en `legal/` y accesible desde Opciones;
- web local en `release/google_play/website/`, con portada, `/privacy/` y
  `app-ads.txt`;
- icono de 512 px, gráfico de funciones y ocho capturas de teléfono;
- ficha ES/EN, respuestas de contenido/Data Safety y checklist de AdMob.

Antes de enviar v41 hay que completar fuera del repositorio:

- alojar la web en una URL HTTPS pública y estable, con `app-ads.txt` en la raíz,
  y comprobar respuesta 200, contenido exacto y rastreo por Google;
- completar la ficha, audiencia mixta/Familias, IARC, Data Safety, política de
  privacidad y Play App Signing en Play Console;
- enlazar la aplicación de Play con AdMob, publicar los mensajes UMP aplicables,
  revisar proveedores, clasificación G y estado de `app-ads.txt`;
- subir y validar en Play Console el AAB ya verificado localmente con bundletool;
- probar la puerta de edad, el camino sin SDK para menores, UMP y ambos formatos
  de anuncio en dispositivos físicos;
- si Play Console lo exige por el tipo o antigüedad de la cuenta, completar una
  prueba cerrada con al menos **12 testers durante 14 días** antes de solicitar
  acceso a producción.

La lista operativa, sin mezclar pasos locales y de consola, está en
`release/google_play/UPLOAD_CHECKLIST.md`.

## Solución de problemas

| Síntoma | Causa | Solución |
|---|---|---|
| Error de dependencia/AAR de AdMob al exportar | Plantilla Gradle ausente, plugin desactivado o descarga Maven fallida | Confirmar `android/build`, plugin Poing v5 habilitado y conectividad de Gradle |
| El debug muestra un bloque real | Selección de ID incorrecta | Detener la prueba: un debug debe usar exclusivamente los IDs oficiales de test |
| No aparece UMP | Mensaje no publicado o no aplicable a la región/dispositivo | Revisar AdMob Privacidad y mensajes y probar con geografía de depuración |
| `No project icon specified` | Falta `config/icon` | Ya definido: `res://assets/icon.png` |
| `file reference to 'res/mipmap-anydpi-v26/themed_icon.xml'` | Falta el icono monocromo | Ya definido: `icon_adaptive_mono_432.png` |
| El comando de Godot no imprime nada | Se usó `Godot_v4.7-stable_win64.exe` | Usar el `_console.exe` |
| `adb devices` vacío | Sin depuración USB o sin autorizar | Activar Opciones de desarrollador y aceptar la huella en el móvil |
