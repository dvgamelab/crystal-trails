# Modo desarrollador

Sirve para **calibrar el juego desde el móvil, jugando**. El tacto de un juego móvil
no se puede afinar en un PC: la velocidad correcta, la sensibilidad del pulgar, si
las partículas estorban o si el reloj se lee al sol son cosas que solo se saben con
el teléfono en la mano. Y el ciclo «cambiar un número → exportar APK → instalar →
probar» es demasiado lento para converger en nada.

## Cómo entrar

**Código: `4321`**

| Dónde | Cómo |
|---|---|
| Pantalla de título | **5 toques seguidos sobre el logotipo de cristales**, en menos de 2,5 s |
| Escritorio | **F8** en el título |
| Dentro de un nivel | pausa → **Modo desarrollador** (solo aparece si ya se desbloqueó en esta sesión) |

El acceso desde la pausa es el importante: calibrar el movimiento **exige estar
dentro de un nivel**, porque se cambia un valor, se cierra el panel y se nota en el
mismo salto. Desde el menú principal no se notaría nada.

El desbloqueo **no se guarda**: cada arranque de la app vuelve a pedir el código. Si
se recordase, un móvil prestado quedaría con el modo abierto para siempre.

## Sobre el código, sin adornos

**Esto no es seguridad, es un pestillo.** Su único trabajo es que nadie entre por
accidente ni tocando al azar. El hash está en el binario y cualquiera con ganas lo
saca en cinco minutos; da exactamente igual, porque detrás no hay nada sensible,
solo números de balance. Si algún día hubiera algo que de verdad hubiera que
proteger, no se protegería así.

Se guarda el SHA-256 y no el texto para que el código no aparezca al abrir el APK con
un editor de texto, que es el nivel de esfuerzo que esto pretende frenar y ninguno
más.

### Cambiar el código

1. Calcula el hash del nuevo código:
   ```powershell
   $h = [System.Security.Cryptography.SHA256]::Create().ComputeHash(
       [System.Text.Encoding]::UTF8.GetBytes("1234"))
   ($h | ForEach-Object { $_.ToString('x2') }) -join ''
   ```
2. Pégalo en `PASSWORD_HASH`, en `scripts/core/dev_tools.gd`.
3. Si usas más de 4 cifras, sube también `CODE_LENGTH` en `scripts/ui/dev_screen.gd`.

## Qué se puede calibrar

### Movimiento del personaje

Los 14 valores de `PlayerStats` que importan para el tacto: velocidad punta,
aceleración, rozamiento en suelo y aire, multiplicador de giro, altura de salto,
gravedad de subida y de bajada, tope de caída, corte de salto, coyote time, jump
buffer, apex hang y el squash del aterrizaje.

> **Aviso medido, no supuesto:** por debajo de **~100 px/s** de velocidad punta, el
> foso de 3 tiles del nivel 1 **deja de ser cruzable** y el nivel se vuelve
> imposible. El alcance de un salto con carrerilla es 60,5 px a 110 px/s y 47,3 px a
> 86; el foso mide 48. Si bajas la velocidad, comprueba que sigues cruzándolo.

### Senderos de cristal

Los 8 valores de `TrailStats`: número de segmentos, altura del arco, duración,
cuántos simultáneos, cooldown, tiempo de formación, velocidad de caída al derrumbar y
ventana de la cadena.

### Tacto y sensibilidad

- **Curva del joystick** (1,0 – 3,0). Es el ajuste que arregla la sensación de
  «demasiado sensible» **sin** bajar la velocidad punta. Con 1,7, media inclinación
  pide un 26 % de velocidad en vez del 50 %, y el tope sigue intacto al final del
  recorrido. Con 1,0 se recupera la respuesta lineal original.
- **Recorrido del joystick** (12 – 40 px): cuánto hay que arrastrar el dedo para
  llegar al máximo. Más recorrido = más control fino.
- **Zona muerta** (0 – 30 %).
- **Esquema**: dos pulgares / una mano / joystick + toques.

### Gráficos y rendimiento

- Partículas encendidas o apagadas (para ver si aportan o estorban).
- Contador de FPS en pantalla, con tiempo de proceso.
- Formas de colisión visibles.
- Sincronía vertical.
- **Límite de FPS** (ajuste del jugador / 30 / 45 / 60 / 90 / 120): la forma de
  comprobar cómo se siente el juego en un móvil de gama baja sin alterar la
  preferencia normal.
- Escala de tiempo (0,2× – 2,0×): útil para ver una cadena de colapso a cámara lenta.

### Reglas de juego

- **Exigir todos los cristales** para abrir la salida (CT05). Es un interruptor y no
  una constante porque endurece bastante la curva y hay que poder comparar jugando
  las dos versiones.
- Vidas iniciales (1 – 9).
- Invulnerable. **No** protege de caerse al vacío ni de la marea: si protegiese, te
  quedarías cayendo eternamente, que es justo el fallo de CT02.
- Senderos sin límite de cantidad simultánea (para escalar un nivel entero y verlo
  con calma). No toca la duración: eso es un valor aparte.
- Velocidad de enemigos y de la marea (0× – 3×). Se **multiplican** por el
  modificador del nivel, no lo sustituyen: si lo sustituyesen, calibrar apagaría sin
  avisar el modificador de un nivel concreto y las conclusiones no valdrían.
- Abrir todos los niveles **sin escribir en el save**, para probar el jefe sin
  falsear el progreso real.

### Ir a un nivel

Entra a cualquiera de los 9, desbloqueado o no. Convierte «probar el jefe» en dos
toques en vez de ocho niveles.

### Diagnóstico

FPS, tiempo de proceso y de física en ms, número de nodos y objetos, llamadas de
dibujado, memoria, resolución de ventana y de viewport, posición y velocidad del
jugador, y cristales pendientes. Es la única página que se refresca cada frame.

### Atajos y borrados

Reiniciar el tutorial · desbloquear niveles en el save · borrar récords y secretos ·
restaurar toda la calibración · **borrar la partida** (separado y avisado: es lo único
de aquí que no se puede deshacer).

## Dónde se guarda la calibración

En **`user://dev.cfg`**, un archivo aparte de `settings.cfg` y de `save.json`. Tres
motivos concretos:

1. Borrar la calibración no debe borrar la partida ni la configuración.
2. En Android **`res://` es de solo lectura**, así que no se puede guardar sobre los
   `.tres` como hace el overlay F3 en el PC.
3. Así se puede enviar a alguien una calibración concreta copiando un archivo.

En Android está en
`/data/data/com.crystaltrails.game/files/dev.cfg`, y se saca con:

```powershell
adb exec-out run-as com.crystaltrails.game cat files/dev.cfg > dev.cfg
```

## El aviso de «valores modificados»

Si algún valor está fuera de su valor de disco, el menú del modo desarrollador lo
dice en naranja, arriba y sin poder ignorarlo.

No es decoración. **Jugar con valores tocados y sacar conclusiones sobre «el juego»
es el error más fácil de cometer aquí**, y el más caro: se acaba tomando una decisión
de diseño sobre una versión que nadie va a jugar. «Restaurar toda la calibración»
devuelve todo a los `.tres` y borra el archivo.

## Lo que este modo NO hace

- No desactiva nada en la build de publicación: **va dentro del APK**, porque el
  objetivo es precisamente usarlo en el móvil. Detrás del código no hay nada que
  comprometa al jugador.
- No sustituye al overlay **F3** del PC, que sigue existiendo y que además puede
  **guardar en los `.tres`** con F5. Este modo guarda en `user://`, que es lo único
  posible en Android.
- No calibra el audio: los volúmenes ya están en Opciones, donde los necesita el
  jugador.
