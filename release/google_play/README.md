# Crystal Trails — materiales de Google Play

Paquete local preparado para la ficha principal de Google Play. Todas las capturas
proceden de ejecuciones reales del juego; únicamente se han convertido a PNG RGB
de 24 bits para eliminar el canal alfa. No se ha añadido gameplay, personajes ni
interfaces que no existan en el producto.

## Orden de carga

1. `graphics/app_icon_512.png` — icono de la ficha.
2. `graphics/feature_graphic_1024x500.png` — gráfico de funciones compartido por
   ES y EN; usa el fondo original del menú y el nombre del juego.
3. `graphics/phone/01_...png` a `08_...png` — capturas de teléfono en este orden.
4. `metadata/es-ES.json` — ficha principal en español de España.
5. `metadata/en-US.json` — traducción al inglés de Estados Unidos.
6. `metadata/console_fields.md` — valores sugeridos para los campos no textuales.

Las ocho capturas no llevan eslóganes añadidos, por lo que pueden compartirse
entre las fichas ES y EN. Su interfaz visible está en español porque son las
capturas reales disponibles. Google indica que la interfaz del juego no tiene que
localizarse por ficha cuando no se añade texto promocional externo. Un segundo
juego de capturas con la interfaz inglesa sería una mejora posterior, no un
requisito para publicar.

## Validación realizada el 11 de agosto de 2026

- Icono: PNG de 32 bits con canal alfa, 512 × 512 px, 357.494 bytes
  (límite oficial: 1.024 KB).
- Gráfico de funciones: PNG RGB de 24 bits sin alfa, 1024 × 500 px.
- Capturas: ocho PNG RGB de 24 bits sin alfa, 1920 × 1080 px y relación 16:9.
- Todas las capturas están entre 320 y 3840 px y la dimensión mayor no supera el
  doble de la menor.
- Nombre: 14/30 caracteres en ES y EN.
- Descripción breve: menos de 80 caracteres en ES y EN.
- Descripción completa: menos de 4.000 caracteres en ES y EN.
- El texto usa términos de descubrimiento de manera natural: plataformas,
  aventura arcade, pixel art, niveles, cristales, jefes y contrarreloj. No nombra
  ni sugiere relación con ningún juego o marca de terceros.

## Fuentes oficiales

- Requisitos de imágenes y capturas:
  https://support.google.com/googleplay/android-developer/answer/9866151
- Límites de nombre y descripciones:
  https://support.google.com/googleplay/android-developer/answer/9859152
- Buenas prácticas de la ficha:
  https://support.google.com/googleplay/android-developer/answer/13393723

Los hashes, orígenes y textos alternativos están en `asset_manifest.csv`.
