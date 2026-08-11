# Configuración pendiente en la consola de AdMob

Cuenta indicada por el titular: `dvgamelab@gmail.com`.

## Identificadores verificados en el proyecto

- Aplicación Android: `ca-app-pub-8925373215716658~3529816898`
- Intersticial: `ca-app-pub-8925373215716658/6619014660`
- Vídeo bonificado: `ca-app-pub-8925373215716658/9492590012`

## Privacidad y mensajes

1. Crear y **publicar** un mensaje de normativa europea para Crystal Trails.
2. Crear y publicar el mensaje aplicable a normativas estatales de EE. UU.
3. Revisar los proveedores publicitarios elegidos y mantener solo los necesarios.
4. Verificar que UMP ofrece el punto de revocación cuando sea obligatorio.

La app llama a UMP solo después de que una persona seleccione 18 años o más. Un
menor o una edad desconocida no inicializa UMP ni Mobile Ads.

## Contenido y entrega

- Clasificación máxima del contenido del anuncio: **G**.
- Desactivar anuncios de alta interacción como medida conservadora.
- No activar mediación ni partner bidding sin una nueva revisión de políticas.
- Mantener los bloques reales solo en release; debug utiliza IDs oficiales de prueba.

## app-ads.txt y revisión de la aplicación

1. Alojar `../website/` en un dominio HTTPS.
2. Comprobar que `https://DOMINIO/app-ads.txt` devuelve exactamente el archivo
   preparado, con tipo texto y sin redirecciones problemáticas.
3. Añadir ese dominio como sitio web del desarrollador en la ficha de Play.
4. Enlazar la aplicación publicada de Google Play con AdMob.
5. Solicitar/verificar la revisión de preparación de AdMob y esperar la aprobación.

Estas operaciones requieren sesión autenticada en AdMob y no pueden sustituirse
mediante cambios en el código o en el AAB.
