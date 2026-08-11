extends Node
## Contratos de monetización: frecuencia, IDs seguros, recompensa y continuación.

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_watchdog()
	await get_tree().create_timer(0.75, true, false, true).timeout
	_test_configuration()
	_test_interstitial_frequency()
	_test_reward_callbacks()
	_test_checkpoint_continue()
	await _test_audience_and_privacy_ui()
	await _test_game_over_ui()
	_finish()


func _test_configuration() -> void:
	_check("el App ID de Android es el entregado por AdMob",
			ProjectSettings.get_setting("admob/general/android/app_id", "")
			== AdService.ANDROID_APP_ID)
	_check("el plugin Poing AdMob v5 está instalado",
			MobileAds.get_version() == "v5.0.0")
	_check("los binarios Android 4.7 están versionados",
			FileAccess.file_exists(
					"res://addons/admob/android/bin/ads/libs/poing-godot-admob-ads-release.aar"))
	_check("el intersticial de producción coincide con AdMob",
			AdService.INTERSTITIAL_AD_UNIT_ID
			== "ca-app-pub-8925373215716658/6619014660")
	_check("el bonificado de producción coincide con AdMob",
			AdService.REWARDED_AD_UNIT_ID
			== "ca-app-pub-8925373215716658/9492590012")
	_check("debug selecciona el intersticial oficial de prueba",
			not OS.is_debug_build() or AdService.get_interstitial_ad_unit_id()
			== AdService.TEST_INTERSTITIAL_AD_UNIT_ID)
	_check("debug selecciona el bonificado oficial de prueba",
			not OS.is_debug_build() or AdService.get_rewarded_ad_unit_id()
			== AdService.TEST_REWARDED_AD_UNIT_ID)
	var previous_band: AudienceProfile.AgeBand = AudienceProfile.age_band
	AudienceProfile.age_band = AudienceProfile.AgeBand.UNKNOWN
	_check("la edad desconocida nunca habilita AdMob",
			not AdService.has_release_age_configuration()
			and not AdService.is_ad_audience_eligible())
	AudienceProfile.age_band = AudienceProfile.AgeBand.UNDER_13
	_check("una persona menor queda fuera de toda publicidad",
			AdService.has_release_age_configuration()
			and not AdService.is_ad_audience_eligible())
	AudienceProfile.age_band = AudienceProfile.AgeBand.ADULT
	_check("solo una persona adulta confirmada habilita el flujo publicitario",
			AdService.is_ad_audience_eligible())
	AudienceProfile.age_band = previous_band
	_check("la app arranca por la pantalla neutral de edad",
			ProjectSettings.get_setting("application/run/main_scene", "")
			== "res://scenes/ui/audience_gate.tscn")
	_check("la política completa existe dentro del paquete en los dos idiomas",
			FileAccess.file_exists("res://legal/privacy_es.txt")
			and FileAccess.file_exists("res://legal/privacy_en.txt"))
	var mock: Object = MobileAds._plugin
	_check("la configuración se aplica después de inicializar GMA Next-Gen",
			mock == null or not bool(mock.get(
					"_request_configuration_before_initialization")))
	var preset: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check("Android apunta a targetSdk 36", 'gradle_build/target_sdk="36"' in preset)
	_check("los dos presets fuerzan la política dinámica dentro del export",
			preset.count("legal/*.txt") == 2)
	_check("los dos presets excluyen herramientas de desarrollo",
			preset.count("tools/*") == 2)
	_check("el inventario de anuncios se limita a clasificación G",
			"MAX_AD_CONTENT_RATING_G" in FileAccess.get_file_as_string(
					"res://scripts/core/ad_service.gd"))


func _test_interstitial_frequency() -> void:
	var was_initialized: bool = AdService._initialized
	AdService._initialized = false
	AdService._destroy_interstitial()
	AdService.completed_levels_this_session = 0
	AdService._interstitial_pending = false

	AdService._on_level_completed(&"one", 0, 0.0, 0, 0)
	_check("un nivel completado todavía no pide intersticial",
			not AdService.is_interstitial_due())
	AdService._on_level_completed(&"two", 0, 0.0, 0, 0)
	_check("el segundo nivel completado sí lo pide", AdService.is_interstitial_due())

	var continued: Array[bool] = []
	AdService.continue_after_interstitial(func() -> void: continued.append(true))
	_check("sin anuncio precargado la transición continúa", continued.size() == 1)
	_check("y el candidato se consume sin aparecer tarde",
			not AdService.is_interstitial_due())

	AdService._on_level_completed(&"three", 0, 0.0, 0, 0)
	_check("el tercer nivel no produce dos anuncios seguidos",
			not AdService.is_interstitial_due())
	AdService._on_level_completed(&"four", 0, 0.0, 0, 0)
	_check("el cuarto vuelve a ser candidato", AdService.is_interstitial_due())
	AdService._interstitial_pending = false
	AdService._initialized = was_initialized
	if was_initialized:
		AdService._load_interstitial()


func _test_reward_callbacks() -> void:
	var outcomes: Array[Dictionary] = []
	var listener := func(granted: bool, key: StringName) -> void:
		outcomes.append({"granted": granted, "key": key})
	AdService.rewarded_closed.connect(listener)

	var was_initialized: bool = AdService._initialized
	AdService._initialized = false
	AdService._destroy_rewarded()

	AdService._rewarded_showing = true
	AdService._reward_earned = false
	AdService._on_rewarded_dismissed()
	_check("cerrar antes de completar no concede premio",
			outcomes.size() == 1 and not bool(outcomes[0]["granted"])
			and outcomes[0]["key"] == &"AD_REWARD_INCOMPLETE")

	AdService._rewarded_showing = true
	AdService._reward_earned = false
	AdService._on_user_earned_reward(null)
	_check("el callback de premio espera al cierre seguro", outcomes.size() == 1)
	AdService._on_rewarded_dismissed()
	_check("solo el callback válido concede la vida",
			outcomes.size() == 2 and bool(outcomes[1]["granted"])
			and outcomes[1]["key"] == &"AD_REWARD_EARNED")

	AdService._rewarded_showing = true
	AdService._on_rewarded_failed_to_show(null)
	_check("un fallo de proveedor no concede premio",
			outcomes.size() == 3 and not bool(outcomes[2]["granted"])
			and outcomes[2]["key"] == &"AD_REWARD_ERROR")

	AdService._rewarded_showing = true
	AdService._reward_earned = false
	var stale_generation: int = AdService._rewarded_generation + 1
	AdService._on_user_earned_reward(null, stale_generation)
	AdService._on_rewarded_dismissed(stale_generation)
	_check("un callback tardío de otro anuncio no concede ni cierra el actual",
			outcomes.size() == 3 and not AdService._reward_earned
			and AdService._rewarded_showing)
	AdService._rewarded_showing = false

	AdService.rewarded_closed.disconnect(listener)
	AdService._initialized = was_initialized
	if was_initialized:
		AdService._load_rewarded()


func _test_checkpoint_continue() -> void:
	GameManager.start_level(&"ad_probe", Vector2(24.0, 48.0))
	GameManager.checkpoint_position = Vector2(72.0, 96.0)
	GameManager.checkpoint_score = 120
	GameManager.checkpoint_fragments = 3
	GameManager.checkpoint_has_key = true
	GameManager.level_score = 999
	GameManager.level_fragments = 8
	GameManager.level_has_key = false
	GameManager.lives = 0
	GameManager.set_state(GameManager.GameState.GAME_OVER)

	var respawns: Array[Vector2] = []
	var listener := func(position: Vector2) -> void: respawns.append(position)
	EventBus.player_respawned.connect(listener)
	var granted: bool = GameManager.continue_from_game_over_with_reward()
	_check("la recompensa válida concede exactamente una vida",
			granted and GameManager.lives == 1)
	_check("reanuda desde el checkpoint seguro",
			GameManager.state == GameManager.GameState.PLAYING
			and respawns == [Vector2(72.0, 96.0)])
	_check("restaura la fotografía de puntuación y recogidas",
			GameManager.level_score == 120 and GameManager.level_fragments == 3
			and GameManager.level_has_key)
	_check("la misma recompensa no puede cobrarse dos veces",
			not GameManager.continue_from_game_over_with_reward()
			and respawns.size() == 1 and GameManager.lives == 1)
	EventBus.player_respawned.disconnect(listener)

	GameManager.start_level(&"ad_probe_reset", Vector2.ZERO)
	GameManager.lives = 0
	GameManager.set_state(GameManager.GameState.GAME_OVER)
	_check("un nivel nuevo restablece la única continuación permitida",
			GameManager.can_continue_from_game_over_with_reward())


func _test_audience_and_privacy_ui() -> void:
	var previous_band: AudienceProfile.AgeBand = AudienceProfile.age_band
	AudienceProfile.age_band = AudienceProfile.AgeBand.UNKNOWN
	var gate := (load("res://scenes/ui/audience_gate.tscn") as PackedScene).instantiate() \
			as AudienceGate
	add_child(gate)
	await get_tree().process_frame
	var age_buttons: Array[Button] = []
	for key: StringName in [&"AGE_GATE_UNDER_13", &"AGE_GATE_13_15",
			&"AGE_GATE_16_17", &"AGE_GATE_ADULT"]:
		var button: Button = _find_button(gate, tr(key))
		if button != null:
			age_buttons.append(button)
	_check("la pantalla neutral bloquea el arranque hasta elegir",
			gate.visible and GameManager.modal_open)
	_check("las cuatro franjas se muestran como botones equivalentes",
			age_buttons.size() == 4)
	var gate_text: String = _node_text(gate).to_lower()
	_check("la pregunta no revela qué edad activa anuncios",
			not gate_text.contains("anuncio") and not gate_text.contains("advert"))
	gate.queue_free()
	await get_tree().process_frame
	GameManager.modal_open = false
	AudienceProfile.age_band = previous_band

	var options := OptionsMenu.new()
	add_child(options)
	await get_tree().process_frame
	options._show_page(OptionsMenu.Page.PRIVACY)
	await get_tree().process_frame
	var privacy_text: String = _node_text(options)
	_check("la política se puede leer íntegramente dentro del juego",
			privacy_text.contains("DVGameLab")
			and privacy_text.contains("dvgamelab@gmail.com"))
	_check("la política ofrece un enlace de contacto",
			_find_button(options, tr(&"OPT_PRIVACY_EMAIL")) != null)
	options.queue_free()
	await get_tree().process_frame


func _test_game_over_ui() -> void:
	GameManager.set_state(GameManager.GameState.PLAYING)
	GameManager.lives = 0
	var panel := (load("res://scenes/ui/game_over_panel.tscn") as PackedScene).instantiate() \
			as GameOverPanel
	add_child(panel)
	var config := LevelConfig.new()
	config.name_key = &"LEVEL_01_NAME"
	panel.bind(config)
	await get_tree().process_frame
	GameManager.set_state(GameManager.GameState.GAME_OVER)
	await get_tree().create_timer(0.1, true, false, true).timeout

	_check("Game Over muestra la opción voluntaria de vídeo",
			_find_button(panel, tr(&"UI_AD_REWARD_LIFE")) != null)
	_check("mantiene reintentar y salir sin anuncio",
			_find_button(panel, tr(&"UI_RETRY")) != null
			and _find_button(panel, tr(&"UI_QUIT_TO_TITLE")) != null)
	_check("las tres decisiones quedan siempre en el pie",
			panel._footer.get_child_count() == 3)
	_check("el estado del vídeo se explica aunque no haya inventario",
			panel._reward_status != null and not panel._reward_status.text.is_empty())
	panel.go_back()
	_check("retroceso sigue sin abandonar una derrota", panel.visible)
	panel._close_and_resume()
	panel.queue_free()
	await get_tree().process_frame


func _find_button(node: Node, text: String) -> Button:
	for child: Node in node.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button != null and button.text == text:
			return button
	return null


func _node_text(node: Node) -> String:
	var lines := PackedStringArray()
	for child: Node in node.find_children("*", "Label", true, false):
		lines.append((child as Label).text)
	for child: Node in node.find_children("*", "Button", true, false):
		lines.append((child as Button).text)
	return "\n".join(lines)


func _check(label: String, condition: bool) -> void:
	_checks += 1
	if condition:
		print("[ OK ] " + label)
		return
	_failures += 1
	print("[FALLO] " + label)


func _start_watchdog() -> void:
	get_tree().create_timer(20.0, true, false, true).timeout.connect(func() -> void:
		if _checks == 0 or _failures >= 0:
			push_error("ad_probe agotó el tiempo")
			get_tree().quit(1))


func _finish() -> void:
	print("\n=== %d comprobaciones, %d fallos ===" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
