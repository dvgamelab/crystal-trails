class_name CreditsScreen
extends MenuScreen
## Créditos y atribuciones.
##
## El aviso de licencia de Godot NO es opcional: el motor es MIT y la MIT obliga a
## incluir su copyright y su texto de permiso en las distribuciones del software.
## Por eso se muestra completo y con scroll, sacado del propio motor con
## Engine.get_license_text() en lugar de copiado a mano, que es como se queda
## desactualizado.

func _build_content() -> void:
	set_title(&"UI_CREDITS")

	add_text(tr(&"CREDITS_GAME"), UiTheme.TEXT_ACCENT, true)
	add_text(tr(&"CREDITS_ORIGINAL"), UiTheme.TEXT_DIM)
	add_text(tr(&"CREDITS_ENGINE") % Engine.get_version_info()["string"], UiTheme.TEXT)
	add_text(tr(&"CREDITS_ADMOB"), UiTheme.TEXT)
	add_scroll_text(_license_text())
	add_footer_action(&"UI_BACK", close)

func _license_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append(Engine.get_license_text())
	lines.append("")
	# Godot incluye componentes de terceros con sus propias licencias; el motor las
	# expone y hay que listarlas igual.
	for component: Dictionary in Engine.get_copyright_info():
		lines.append("· %s" % String(component["name"]))
	lines.append("")
	lines.append("Poing Studios — Godot AdMob Plugin 5.0.0")
	var poing_license: String = FileAccess.get_file_as_string(
			"res://addons/admob/LICENSE")
	lines.append(poing_license if not poing_license.is_empty() \
			else "MIT License — copyright Poing Studios")
	return "\n".join(lines)
