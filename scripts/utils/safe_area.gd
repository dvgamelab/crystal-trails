class_name SafeArea
extends RefCounted
## Área segura del dispositivo en coordenadas de viewport.
##
## Existe como utilidad compartida porque la necesitan los controles táctiles y
## el HUD, y tener dos copias del mismo cálculo es la forma segura de que un día
## discrepen y el HUD acabe debajo del notch en un móvil y no en el otro.

## Margen mínimo que se deja siempre, incluso sin notch.
const DEFAULT_MARGIN: float = 3.0

## Devuelve el rectángulo utilizable. En escritorio no se consulta el sistema:
## DisplayServer.get_display_safe_area() devuelve la PANTALLA, no la ventana, y
## daría un rectángulo sin relación con el juego.
static func get_rect(viewport: Viewport, margin: float = DEFAULT_MARGIN) -> Rect2:
	var visible: Rect2 = viewport.get_visible_rect()
	if not OS.has_feature("mobile"):
		return visible.grow(-margin)

	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return visible.grow(-margin)

	var to_viewport: Transform2D = viewport.get_final_transform().affine_inverse()
	var top_left: Vector2 = to_viewport * Vector2(safe.position)
	var bottom_right: Vector2 = to_viewport * Vector2(safe.end)
	var result: Rect2 = Rect2(top_left, bottom_right - top_left).intersection(visible)

	# Si el cálculo sale degenerado es mejor un margen fijo que una interfaz
	# apilada en una esquina.
	if result.size.x < 64.0 or result.size.y < 48.0:
		return visible.grow(-margin)
	return result.grow(-margin)

static func get_logical_rect(viewport: Viewport, scale: float = UiTheme.UI_SCALE,
		margin: float = DEFAULT_MARGIN) -> Rect2:
	var rect: Rect2 = get_rect(viewport, margin * scale)
	return Rect2(rect.position / scale, rect.size / scale)
