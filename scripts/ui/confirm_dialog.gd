class_name ConfirmDialog
extends MenuScreen
## Diálogo de confirmación: una pregunta y dos salidas (Fase 26).
##
## POR QUÉ HACE FALTA. Hay acciones que no se pueden deshacer y hasta ahora se ejecutaban
## al primer toque: restaurar los valores por defecto borra la configuración entera, y
## salir al título desde una partida tira el progreso del nivel en curso. En un mando o un
## teclado un resbalón de una tecla cuesta poco; en un móvil, con los dedos encima de la
## pantalla, es cuestión de tiempo.
##
## DOS DECISIONES QUE IMPORTAN:
##
## El foco inicial va en CANCELAR, no en confirmar. Quien abre un diálogo por error quiere
## salir de él, y si el foco estuviera en «sí», el segundo toque del resbalón lo confirmaría.
##
## Y el botón de confirmar dice lo que va a hacer —«Borrar», «Salir»— en vez de «Sí». Un
## «¿Seguro? / Sí» obliga a haber leído la pregunta para saber qué se está aceptando; un
## verbo se entiende solo.

var _on_confirm: Callable
var _cancel_button: Button


func _ready() -> void:
	# Más pequeño que un menú normal: es una pregunta, no una pantalla.
	panel_top = 56.0
	panel_bottom = 124.0
	scroll_rows = false
	super()
	hide()


func _build_content() -> void:
	pass


## Abre el diálogo. `confirm_key` es el VERBO de la acción, no un «sí».
func ask(title_key: StringName, question: String, confirm_key: StringName,
		on_confirm: Callable) -> void:
	_on_confirm = on_confirm
	clear_rows()
	set_title(title_key)
	add_text(question, UiTheme.TEXT, true)
	add_spacer()

	var row: HBoxContainer = add_footer_row()

	_cancel_button = Button.new()
	_cancel_button.text = tr(&"UI_CANCEL")
	_cancel_button.custom_minimum_size = Vector2(0.0, UiTheme.ROW_HEIGHT)
	_cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel_button.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_back")
		close())
	row.add_child(_cancel_button)

	var confirm: Button = Button.new()
	confirm.text = tr(confirm_key)
	confirm.custom_minimum_size = Vector2(0.0, UiTheme.ROW_HEIGHT)
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_accept")
		close()
		if _on_confirm.is_valid():
			_on_confirm.call())
	row.add_child(confirm)

	# El foco arranca en cancelar. Ver la explicación de arriba: es la diferencia entre que
	# un resbalón se quede en nada o borre algo.
	_first_button = _cancel_button
	open()


## Escapar o el botón atrás cancelan, nunca confirman. Es la misma idea: la salida barata
## de un diálogo tiene que ser la que no hace nada.
func go_back() -> void:
	close()
