class_name MechaBat
extends Enemy
## Murciélago mecánico (§6.7): vuelo sinusoidal, ignora el suelo.
##
## No añade comportamiento: todo está en el estado FlySine. Existe como clase
## propia porque un tipo con nombre se puede comprobar con `is` desde el código y
## desde las pruebas, y porque los mundos 2-8 tendrán variantes que heredarán de
## aquí. Distinguir enemigos por el nombre del nodo no vale: al instanciar dos
## iguales, Godot renombra el segundo y la comprobación se rompe en silencio.
