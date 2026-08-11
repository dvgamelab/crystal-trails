# Checklist de subida — Crystal Trails v41

Estado: **candidata, no aprobada para producción**. Este archivo separa lo que ya
existe localmente de las operaciones que requieren credenciales, consola o un
dispositivo. No marcar una sección por la mera presencia de un archivo en
`builds/`.

## Preparado localmente

- [x] Versión 41 en Godot y en los presets Android; `targetSdk 36`.
- [x] Preset `Android Play` con compilación Gradle y `export_format=1`.
- [x] Puerta neutral de edad antes del splash; cuatro franjas sin opción
      preseleccionada.
- [x] Menores de 18 años y edad desconocida cortan el flujo antes de UMP/Mobile
      Ads; solo 18+ puede habilitar publicidad.
- [x] Política ES/EN incluida en la aplicación y accesible desde Opciones.
- [x] Web local con portada, `/privacy/` y `app-ads.txt`.
- [x] Icono, gráfico de funciones, ocho capturas, ficha ES/EN y borradores de
      respuestas de Play/AdMob/Data Safety.
- [x] Clave de subida fuera del repositorio, alias `dvgamelab`, y exportador
      `tools/export_play_release.ps1`.

## Puerta técnica de v41

- [x] Ejecutar la batería completa con
      `powershell -NoProfile -ExecutionPolicy Bypass -File tests\run_probes.ps1`.
- [x] Registrar el resultado v41: **1.585 comprobaciones / 0 fallos**;
      `ad_probe` 43/0 y `revision_probe` 96/0.
- [x] Regenerar con `tools/export_play_release.ps1`: **77.239.234 bytes**,
      SHA-256 `44A0C0206C86EAB14CAFBE28F2269B51D45987F36508CD66165EF2B483F35D21`.
- [x] Confirmar `jarsigner -verify` y huella igual a la clave `dvgamelab`:
      `D7:B0:F1:3F:B0:72:69:D4:BE:39:1B:B0:40:95:AF:83:65:8C:8E:1E:A1:27:A3:72:1D:54:88:68:F4:74:CE:D5`.
- [x] Inspeccionar ZIP/manifest: 1.726 entradas, Manifest y BundleConfig,
      ARM64+ARMv7, package/versión/SDK correctos, no debuggable,
      `allowBackup=false`, App ID correcto y sin `MobileAdsInitProvider`.
- [x] Confirmar `legal/privacy_es.txt` y `privacy_en.txt`; cero entradas de
      `tools/`, `tests/`, `docs/` y `release/`.
- [x] Confirmar que release selecciona los bloques reales y debug exclusivamente
      los IDs oficiales de prueba (`ad_probe` 43/0).
- [x] Validar con `bundletool 1.18.0` mediante `tools/bundletool_validation`:
      `BUILD SUCCESSFUL`.
- [x] Verificar 16 KB estáticamente: `PAGE_ALIGNMENT_16K`; las dos bibliotecas
      ARM64 tienen tres segmentos LOAD con mínimo 16.384 y congruencia 16 KB.
- [ ] Subir y validar mediante Play Console; la validación local oficial no
      sustituye la ingestión real de la consola.
- [ ] Subir primero a una pista interna y generar APKs instalables desde el bundle;
      no intentar instalar el AAB directamente con `adb`.

## Hosting HTTPS

- [ ] Elegir un dominio público y estable controlado por DVGameLab.
- [ ] Publicar el contenido de `website/` sin cambiar la política aprobada.
- [ ] Comprobar `https://DOMINIO/privacy/` desde una sesión no autenticada.
- [ ] Comprobar `https://DOMINIO/app-ads.txt`: HTTP 200, texto exacto, MIME
      adecuado y sin redirecciones problemáticas.
- [ ] Usar la raíz como web del desarrollador y `/privacy/` como URL de política
      en Play Console; esperar a que Google rastree `app-ads.txt`.

## Play Console

- [ ] Crear o completar la aplicación con package id `com.crystaltrails.game`.
- [ ] Activar **Play App Signing** y registrar el certificado de la clave de
      subida `dvgamelab`. La clave de subida no es la clave de firma de app.
- [ ] Cargar la ficha ES/EN y los gráficos de `graphics/` en el orden documentado.
- [ ] Declarar «Contiene anuncios: sí» y «Compras integradas: no».
- [ ] Completar IARC con violencia fantástica leve, sin anticipar su resultado.
- [ ] Revisar y enviar público objetivo mixto, Familias y atractivo para menores
      de forma coherente con la puerta neutral y el camino sin SDK.
- [ ] Completar Data Safety contra el AAB y la documentación vigente del SDK, no
      solo copiando el borrador local.
- [ ] Añadir correo de asistencia y las URLs HTTPS definitivas.
- [ ] Comprobar la identidad del desarrollador y el registro de
      `com.crystaltrails.game`. Desde el 30-09-2026 Google exige que los paquetes
      de Play estén registrados; no bloquea por sí solo la subida actual si la
      consola lo registra automáticamente.
- [ ] Si la consola lo exige por el tipo o la antigüedad de la cuenta, mantener al
      menos **12 testers dados de alta durante 14 días continuos** en prueba
      cerrada antes de solicitar acceso a producción.

## AdMob

- [ ] Entrar con la cuenta autorizada y vincular Crystal Trails a su ficha de
      Google Play.
- [ ] Publicar los mensajes UMP aplicables a normativa europea y estatal de EE. UU.
- [ ] Revisar proveedores, finalidades y punto de revocación de consentimiento.
- [ ] Mantener clasificación máxima del anuncio en G y revisar las protecciones
      para audiencia mixta.
- [ ] Verificar el estado de `app-ads.txt` y la preparación/revisión de la app.
- [ ] No activar mediación ni partner bidding sin una nueva revisión de privacidad
      y Data Safety.

## Prueba física obligatoria

- [ ] Instalación limpia para cada franja menor: ningún arranque de UMP/Mobile Ads,
      ninguna solicitud ni hueco publicitario.
- [ ] Instalación limpia 18+: UMP antes de Mobile Ads y acceso posterior a
      «Privacidad de anuncios» cuando corresponda.
- [ ] Intersticial tras las finalizaciones 2 y 4, solo al salir de Resultados.
- [ ] Bonificado con cero vidas: `+1`, checkpoint y un solo uso por nivel.
- [ ] Cancelación, error y red ausente: sin recompensa indebida y sin bloqueo.
- [ ] Arranque en frío, segundo plano, rotación, audio, notificaciones, rendimiento
      y Logcat en al menos un móvil real; añadir gama baja/tablet antes de producción.
- [ ] Ejecutar en un dispositivo o emulador Android con páginas de memoria de
      16 KB; la comprobación ELF estática no prueba el runtime.

## Autorización final

- [ ] Suite v41, AAB, hosting, consolas y prueba física documentados en verde.
- [ ] Copia de seguridad externa de la clave de subida y recuperación comprobada.
- [ ] Aprobación expresa del titular para promover el release a producción.
