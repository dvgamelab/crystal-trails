class_name UiTheme
extends RefCounted
## Tema compartido de toda la interfaz.
##
## Un solo sitio donde vive el aspecto. Antes cada panel se construía su propio
## Theme y sus propios StyleBox: con siete pantallas eso serían siete sitios donde
## un cambio de color se puede olvidar, y la interfaz acabaría desigual.
##
## Se construye por código y no como .tres porque a 320x180 los valores son
## enteros pequeños y muy sensibles: verlos juntos y comentados vale más que
## poder editarlos en el inspector.

# Paleta de la interfaz, derivada de la del mundo Bosque.
const INK: Color = Color(0.05, 0.07, 0.16)
const PANEL_BG: Color = Color(0.06, 0.11, 0.26, 0.97)
const PANEL_BORDER: Color = Color(0.55, 0.9, 0.98)
const BUTTON_BG: Color = Color(0.13, 0.22, 0.42)
const BUTTON_HOVER: Color = Color(0.2, 0.34, 0.6)
const BUTTON_PRESSED: Color = Color(0.4, 0.78, 0.9)
const TEXT: Color = Color(1, 1, 1)
const TEXT_DIM: Color = Color(0.66, 0.78, 0.92)
const TEXT_ACCENT: Color = Color(1.0, 0.93, 0.5)
const BACKDROP: Color = Color(0.03, 0.05, 0.12, 0.86)
## La migración 320×180 -> 640×360 duplica el mundo sin convertir la UI en
## miniatura. Los layouts siguen expresados en unidades lógicas y el CanvasLayer
## los transforma una sola vez.
const UI_SCALE: float = 2.0

static func logical_view_size(viewport: Viewport) -> Vector2:
	return viewport.get_visible_rect().size / UI_SCALE

## Tamaño de fuente base. 8 px es el mínimo legible en 320x180 escalado.
const FONT_SIZE: int = 8
## Alto de fila. Con 13 px un botón mide ~78 px reales en un móvil de 1080p, muy
## por encima del mínimo táctil de 56 dp.
const ROW_HEIGHT: float = 13.0

## Formato de tiempo mm:ss.d, único en todo el juego. Vive aquí porque lo usan el
## reloj del contrarreloj, los resultados y la pantalla de récords, y hasta H8
## había dos implementaciones distintas: dos formatos para el mismo dato es cómo se
## acaba comparando récords que no coinciden con lo que marcaba el reloj.
##
## Una décima y no dos: dos cifras cambian tan rápido que se leen como ruido, y una
## décima ya distingue dos intentos.
static func format_time(seconds: float) -> String:
	var total: float = maxf(seconds, 0.0)
	var whole: int = int(total)
	return "%d:%02d.%d" % [whole / 60, whole % 60, int((total - float(whole)) * 10.0)]

## Variante sin décimas para listas densas: en la pantalla de récords hay nueve
## filas de 13 px y cada carácter cuenta. Un tiempo a 0 se muestra como guion, que
## es lo que significa un nivel sin marca.
static func format_time_short(seconds: float) -> String:
	if seconds <= 0.0:
		return "-"
	var whole: int = int(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]

static func build() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font_size = FONT_SIZE

	var normal: StyleBoxFlat = _box(BUTTON_BG, PANEL_BORDER)
	var hover: StyleBoxFlat = _box(BUTTON_HOVER, PANEL_BORDER)
	var pressed: StyleBoxFlat = _box(BUTTON_PRESSED, Color.WHITE)
	var disabled: StyleBoxFlat = _box(Color(0.1, 0.12, 0.2), Color(0.3, 0.36, 0.46))
	# El foco se marca con un borde blanco: es lo que hace navegable el menú con
	# mando y teclado (§5.4), y sin marca visible esa navegación es inservible.
	var focus: StyleBoxFlat = _box(BUTTON_HOVER, Color.WHITE)

	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", TEXT)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color(0.45, 0.5, 0.6))
	theme.set_color("font_color", "Label", TEXT)
	theme.set_stylebox("panel", "PanelContainer", _box(PANEL_BG, PANEL_BORDER))
	return theme

static func panel_style() -> StyleBoxFlat:
	return _box(PANEL_BG, PANEL_BORDER)

static func _box(background: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_content_margin_all(1.0)
	return style

## Ajustes de etiqueta con contorno, para el texto que va sobre el juego.
static func label_settings(size: int = FONT_SIZE, color: Color = TEXT) -> LabelSettings:
	var settings: LabelSettings = LabelSettings.new()
	settings.font_size = size
	settings.font_color = color
	settings.outline_size = 3
	settings.outline_color = Color(0.05, 0.04, 0.1, 0.9)
	return settings
