class_name ProbeTeardown
extends RefCounted
## Cierre limpio para las sondas. Sin clase padre común (cada sonda es un Node suelto),
## esto es lo que evita copiar el mismo bloque en seis archivos.
##
## POR QUÉ EXISTE. Las seis sondas terminaban con este par de líneas en la consola:
##
##   WARNING: 4 ObjectDB instances were leaked at exit
##   ERROR: 2 resources still in use at exit
##
## Los objetos son el .wav de la música y su reproductor, que siguen sonando cuando la
## sonda llama a quit(). No es un fallo del juego: al cerrar el juego de verdad el proceso
## entero desaparece y no hay nada que filtrar.
##
## Se arregla igualmente porque una salida con ruido entrena a ignorar la salida. La regla
## de este proyecto es que un ERROR en la consola signifique algo; en cuanto hay uno que
## siempre está y siempre es inofensivo, el siguiente que aparezca —el que sí importa— pasa
## desapercibido entre los de siempre.
##
## HASTA DÓNDE LLEGA ESTO, porque es importante no perder más tiempo aquí. Callar el audio
## y esperar dos fotogramas reduce mucho las fugas y deja ct_probe limpia siempre. El resto
## NO se puede cerrar desde GDScript, y se sabe porque el número CAMBIA DE UNA EJECUCIÓN A
## OTRA: la misma sonda sin tocar nada sale limpia una vez y con seis instancias la
## siguiente. Eso no es lógica, es una carrera con el hilo del servidor de audio, que suelta
## los objetos de reproducción cuando le toca y no cuando se le pide.
##
## Se probó también pausar el árbol antes de callar, por si durante la espera el nivel seguía
## vivo generando sonidos nuevos. Salió PEOR (10 líneas de aviso en lugar de 6), lo que
## confirma que el problema no está donde parecía. Se retiró.
##
## Así que el criterio es: los avisos que queden al cerrar una sonda son ruido de apagado
## conocido, no un fallo del juego —al cerrar el juego de verdad el proceso entero
## desaparece—. Lo que hay que vigilar es el `=== N comprobaciones, M fallos ===` y el
## código de salida.


## Detiene todo el audio y suelta los flujos. Llamar justo antes de quit().
##
## NO se usa AudioManager.stop_music(): hace el corte con un tween, y un tween necesita
## fotogramas para llegar al final. Al llamarlo justo antes de quit() no le queda ninguno,
## así que la música seguía sonando y seguía filtrándose. Aquí se para a mano.
## Hay que esperar dos fotogramas después de parar, y esto costó un rato entenderlo: parar
## un reproductor no destruye su objeto de reproducción en el acto, lo destruye el servidor
## de audio en su siguiente vuelta. Si se llama a quit() en el mismo fotograma, esa vuelta
## no llega nunca y los AudioStreamPlaybackWAV se cuentan como fugas.
##
## Se ve claro comparando: ct_probe tenía un `await` detrás por casualidad y salía limpia,
## y las otras cinco, sin él, filtraban exactamente los sonidos que habían tocado hace poco.
static func silence_audio(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	_silence_branch(tree.root)
	await tree.process_frame
	await tree.process_frame


## Recorre el árbol entero, no solo los hijos de AudioManager: los niveles y los paneles
## también pueden llevar su propio reproductor, y uno olvidado en cualquier rama filtra
## igual que el de la música.
static func _silence_branch(node: Node) -> void:
	var speaker: AudioStreamPlayer = node as AudioStreamPlayer
	if speaker != null:
		speaker.stop()
		# Soltar el flujo además de parar: parar deja la referencia viva, y la referencia
		# es lo que Godot cuenta como fuga.
		speaker.stream = null
	var speaker_2d: AudioStreamPlayer2D = node as AudioStreamPlayer2D
	if speaker_2d != null:
		speaker_2d.stop()
		speaker_2d.stream = null
	for child: Node in node.get_children():
		_silence_branch(child)
