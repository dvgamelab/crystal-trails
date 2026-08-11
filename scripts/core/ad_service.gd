extends Node
## Punto unico de entrada para AdMob.
##
## El juego nunca conoce objetos del SDK ni muestra anuncios desde gameplay. Este
## autoload resuelve consentimiento, precarga, frecuencia y callbacks, y deja que
## los menus solo expresen una intencion: continuar una transicion o pedir una vida.

signal rewarded_availability_changed(available: bool)
signal rewarded_closed(reward_granted: bool, result_key: StringName)
signal privacy_options_requirement_changed(required: bool)

const ANDROID_APP_ID: String = "ca-app-pub-8925373215716658~3529816898"
const INTERSTITIAL_AD_UNIT_ID: String = "ca-app-pub-8925373215716658/6619014660"
const REWARDED_AD_UNIT_ID: String = "ca-app-pub-8925373215716658/9492590012"

## IDs oficiales de Google: los builds de desarrollo no generan trafico real.
const TEST_INTERSTITIAL_AD_UNIT_ID: String = "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_AD_UNIT_ID: String = "ca-app-pub-3940256099942544/5224354917"
const LEVELS_PER_INTERSTITIAL: int = 2
const SHOW_CALLBACK_TIMEOUT: float = 8.0

var completed_levels_this_session: int = 0

var _initialized: bool = false
var _initializing: bool = false
var _ads_allowed: bool = false
var _interstitial_pending: bool = false
var _interstitial_loading: bool = false
var _interstitial_showing: bool = false
var _interstitial_show_confirmed: bool = false
var _rewarded_loading: bool = false
var _rewarded_showing: bool = false
var _rewarded_show_confirmed: bool = false
var _reward_earned: bool = false
var _privacy_options_required: bool = false
var _request_generation: int = 0
var _interstitial_generation: int = 0
var _rewarded_generation: int = 0

var _interstitial_ad: InterstitialAd
var _rewarded_ad: RewardedAd
var _interstitial_completion: Callable = Callable()
var _consent_form: ConsentForm

## Se conservan como miembros: varios callbacks nativos son asincronos y un objeto
## local podria ser recogido antes de que Android responda.
var _initialization_listener: OnInitializationCompleteListener
var _request_configuration: RequestConfiguration
var _interstitial_load_callback: InterstitialAdLoadCallback
var _rewarded_load_callback: RewardedAdLoadCallback
var _interstitial_content_callback: FullScreenContentCallback
var _rewarded_content_callback: FullScreenContentCallback
var _reward_listener: OnUserEarnedRewardListener


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.level_completed.connect(_on_level_completed)
	AudienceProfile.choice_changed.connect(_on_audience_choice_changed)

	# En Android no se toca siquiera UMP hasta que la pantalla neutral confirme una
	# persona adulta. El SDK Next-Gen no está autocertificado para servir a menores en
	# Play Families; menores y edad desconocida juegan sin inicializar ningún SDK de ads.
	if OS.get_name() == "Android" and AudienceProfile.is_adult():
		_request_consent()
	elif OS.has_feature("editor"):
		_ads_allowed = true
		_initialize_mobile_ads()

# ---------------------------------------------------------------------------
# Consentimiento y arranque
# ---------------------------------------------------------------------------

func _request_consent() -> void:
	if not AudienceProfile.is_adult():
		push_warning("AdService: audiencia menor o desconocida; publicidad desactivada")
		return
	var request := ConsentRequestParameters.new()
	request.tag_for_under_age_of_consent = false
	UserMessagingPlatform.consent_information.update(
			request, _on_consent_update_success, _on_consent_update_failure)


func _on_audience_choice_changed(adult: bool) -> void:
	if not adult:
		_ads_allowed = false
		return
	if OS.get_name() == "Android" and not _initialized and not _initializing:
		_request_consent()


func _on_consent_update_success() -> void:
	_update_privacy_requirement()
	var info := UserMessagingPlatform.consent_information
	if info.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED \
			and info.get_is_consent_form_available():
		UserMessagingPlatform.load_consent_form(
				_on_consent_form_loaded, _on_consent_form_failed_to_load)
		return
	_finish_consent_flow()


func _on_consent_update_failure(error: FormError) -> void:
	if error != null:
		push_warning("AdService: no se pudo actualizar UMP: %s" % error.message)
	# Puede existir una decision valida de una sesion anterior. Solo se usa en ese
	# caso; UNKNOWN o REQUIRED mantienen el SDK apagado y nunca bloquean el juego.
	_update_privacy_requirement()
	_finish_consent_flow()


func _on_consent_form_loaded(form: ConsentForm) -> void:
	_consent_form = form
	form.show(_on_consent_form_dismissed)


func _on_consent_form_failed_to_load(error: FormError) -> void:
	if error != null:
		push_warning("AdService: no se pudo cargar el formulario UMP: %s" % error.message)
	_finish_consent_flow()


func _on_consent_form_dismissed(error: FormError) -> void:
	_consent_form = null
	if error != null:
		push_warning("AdService: el formulario UMP termino con error: %s" % error.message)
	_update_privacy_requirement()
	_finish_consent_flow()


func _finish_consent_flow() -> void:
	var status: int = UserMessagingPlatform.consent_information.get_consent_status()
	var allowed: bool = status == ConsentInformation.ConsentStatus.NOT_REQUIRED \
			or status == ConsentInformation.ConsentStatus.OBTAINED
	_ads_allowed = allowed
	if allowed:
		_initialize_mobile_ads()
		if _initialized:
			_load_interstitial()
			_load_rewarded()
	else:
		_destroy_interstitial()
		_destroy_rewarded()


func _initialize_mobile_ads() -> void:
	if not _ads_allowed or _initialized or _initializing:
		return
	_initializing = true

	_request_configuration = RequestConfiguration.new()
	# Solo llega aquí una persona adulta confirmada por la pantalla neutral. Aun así,
	# el inventario se limita a G porque el contenido de la aplicación es para todos.
	_request_configuration.max_ad_content_rating = \
			RequestConfiguration.MAX_AD_CONTENT_RATING_G
	_request_configuration.tag_for_child_directed_treatment = \
			RequestConfiguration.TagForChildDirectedTreatment.FALSE
	_request_configuration.tag_for_under_age_of_consent = \
			RequestConfiguration.TagForUnderAgeOfConsent.FALSE
	_request_configuration.test_device_ids = []

	_initialization_listener = OnInitializationCompleteListener.new()
	_initialization_listener.on_initialization_complete = _on_mobile_ads_initialized
	MobileAds.initialize(_initialization_listener)


func _on_mobile_ads_initialized(_status: InitializationStatus) -> void:
	_initializing = false
	_initialized = true
	# GMA Next-Gen exige initialize() antes de cualquier otra llamada al SDK.
	# La configuración se aplica en este callback y antes de la primera solicitud.
	if _request_configuration != null:
		MobileAds.set_request_configuration(_request_configuration)
	if _ads_allowed:
		_load_interstitial()
		_load_rewarded()


func _update_privacy_requirement() -> void:
	var required: bool = UserMessagingPlatform.consent_information \
			.get_privacy_options_requirement_status() \
			== ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED
	if required == _privacy_options_required:
		return
	_privacy_options_required = required
	privacy_options_requirement_changed.emit(required)


func is_privacy_options_required() -> bool:
	return _privacy_options_required


func present_privacy_options() -> bool:
	if not _privacy_options_required:
		return false
	UserMessagingPlatform.show_privacy_options_form(_on_privacy_options_dismissed)
	return true


func _on_privacy_options_dismissed(error: FormError) -> void:
	if error != null:
		push_warning("AdService: opciones de privacidad UMP: %s" % error.message)
	# Un anuncio precargado pertenece a la elección anterior. Se descarta aunque la
	# elección nueva también permita anuncios y se solicita otro bajo el estado nuevo.
	_request_generation += 1
	_interstitial_loading = false
	_rewarded_loading = false
	_destroy_interstitial()
	_destroy_rewarded()
	_update_privacy_requirement()
	_finish_consent_flow()


func has_release_age_configuration() -> bool:
	return AudienceProfile.has_choice()


func is_ad_audience_eligible() -> bool:
	return AudienceProfile.is_adult()


# ---------------------------------------------------------------------------
# Intersticial: uno al salir de resultados por cada dos niveles completados
# ---------------------------------------------------------------------------

func _on_level_completed(_level_id: StringName, _score: int, _time: float,
		_fragments: int, _best_chain: int) -> void:
	completed_levels_this_session += 1
	if completed_levels_this_session % LEVELS_PER_INTERSTITIAL == 0:
		_interstitial_pending = true
	# Un fallo de carga previo vuelve a intentarse durante el siguiente nivel, no en
	# mitad de la transicion donde el jugador ya ha elegido su destino.
	if _ads_allowed and _initialized and _interstitial_ad == null:
		_load_interstitial()


func is_interstitial_due() -> bool:
	return _interstitial_pending


## Ejecuta `completion` al cerrar/fallar el anuncio o inmediatamente si no toca o
## no esta precargado. Una red lenta nunca puede secuestrar la navegacion.
func continue_after_interstitial(completion: Callable) -> void:
	if not completion.is_valid() or _interstitial_showing:
		return

	var was_due: bool = _interstitial_pending
	_interstitial_pending = false
	if not was_due or not _ads_allowed or not _initialized or _interstitial_ad == null:
		completion.call()
		if _initialized and _interstitial_ad == null:
			_load_interstitial()
		return

	_interstitial_completion = completion
	_interstitial_showing = true
	_interstitial_show_confirmed = false
	var generation: int = _interstitial_generation
	_interstitial_ad.show()
	_watch_interstitial_show_callback(generation)


func _watch_interstitial_show_callback(generation: int) -> void:
	await get_tree().create_timer(SHOW_CALLBACK_TIMEOUT, true, false, true).timeout
	if generation == _interstitial_generation and _interstitial_showing \
			and not _interstitial_show_confirmed:
		push_warning("AdService: el intersticial no confirmo apertura; se continua")
		_finish_interstitial(generation)


func _load_interstitial() -> void:
	if not _ads_allowed or not _initialized or _interstitial_loading \
			or _interstitial_ad != null:
		return
	_interstitial_loading = true
	var request_generation: int = _request_generation
	_interstitial_load_callback = InterstitialAdLoadCallback.new()
	_interstitial_load_callback.on_ad_loaded = func(ad: InterstitialAd) -> void:
		_on_interstitial_loaded(ad, request_generation)
	_interstitial_load_callback.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		_on_interstitial_failed_to_load(error, request_generation)
	InterstitialAdLoader.new().load(
			get_interstitial_ad_unit_id(), AdRequest.new(), _interstitial_load_callback)


func _on_interstitial_loaded(ad: InterstitialAd, request_generation: int = -1) -> void:
	if request_generation >= 0 and request_generation != _request_generation:
		ad.destroy()
		return
	_interstitial_loading = false
	if not _ads_allowed:
		ad.destroy()
		return
	_interstitial_ad = ad
	_interstitial_generation += 1
	var generation: int = _interstitial_generation
	_interstitial_content_callback = FullScreenContentCallback.new()
	_interstitial_content_callback.on_ad_showed_full_screen_content = \
			func() -> void: _on_interstitial_showed(generation)
	_interstitial_content_callback.on_ad_dismissed_full_screen_content = \
			func() -> void: _on_interstitial_dismissed(generation)
	_interstitial_content_callback.on_ad_failed_to_show_full_screen_content = \
			func(error: AdError) -> void: _on_interstitial_failed_to_show(error, generation)
	ad.full_screen_content_callback = _interstitial_content_callback


func _on_interstitial_failed_to_load(error: LoadAdError,
		request_generation: int = -1) -> void:
	if request_generation >= 0 and request_generation != _request_generation:
		return
	_interstitial_loading = false
	if error != null:
		push_warning("AdService: intersticial no disponible: %s" % error.message)


func _on_interstitial_showed(generation: int = -1) -> void:
	if generation < 0 or generation == _interstitial_generation:
		_interstitial_show_confirmed = true


func _on_interstitial_dismissed(generation: int = -1) -> void:
	_finish_interstitial(generation)


func _on_interstitial_failed_to_show(error: AdError, generation: int = -1) -> void:
	if generation >= 0 and generation != _interstitial_generation:
		return
	if error != null:
		push_warning("AdService: fallo al mostrar intersticial: %s" % error.message)
	_finish_interstitial(generation)


func _finish_interstitial(generation: int = -1) -> void:
	if not _interstitial_showing or (generation >= 0 \
			and generation != _interstitial_generation):
		return
	_interstitial_showing = false
	_interstitial_show_confirmed = false
	_destroy_interstitial()
	var completion: Callable = _interstitial_completion
	_interstitial_completion = Callable()
	_load_interstitial()
	if completion.is_valid():
		completion.call()


func _destroy_interstitial() -> void:
	if _interstitial_ad == null:
		return
	_interstitial_ad.destroy()
	_interstitial_ad = null
	_interstitial_generation += 1


# ---------------------------------------------------------------------------
# Bonificado: la UI solicita el video; aqui se valida la recompensa del proveedor
# ---------------------------------------------------------------------------

func is_rewarded_available() -> bool:
	return _ads_allowed and _initialized and _rewarded_ad != null and not _rewarded_showing


func can_offer_rewarded_life() -> bool:
	if OS.get_name() == "Android":
		return AudienceProfile.is_adult()
	return OS.has_feature("editor")


func is_rewarded_loading() -> bool:
	return _initializing or _rewarded_loading


func prepare_rewarded() -> void:
	if _ads_allowed and _initialized and _rewarded_ad == null:
		_load_rewarded()


func show_rewarded_life() -> bool:
	if not is_rewarded_available():
		prepare_rewarded()
		return false
	_rewarded_showing = true
	_rewarded_show_confirmed = false
	_reward_earned = false
	rewarded_availability_changed.emit(false)
	var generation: int = _rewarded_generation
	_reward_listener = OnUserEarnedRewardListener.new()
	_reward_listener.on_user_earned_reward = \
			func(item: RewardedItem) -> void: _on_user_earned_reward(item, generation)
	_rewarded_ad.show(_reward_listener)
	_watch_rewarded_show_callback(generation)
	return true


func _watch_rewarded_show_callback(generation: int) -> void:
	await get_tree().create_timer(SHOW_CALLBACK_TIMEOUT, true, false, true).timeout
	if generation == _rewarded_generation and _rewarded_showing \
			and not _rewarded_show_confirmed:
		push_warning("AdService: el bonificado no confirmo apertura")
		_finish_rewarded(false, &"AD_REWARD_ERROR", generation)


func _load_rewarded() -> void:
	if not _ads_allowed or not _initialized or _rewarded_loading or _rewarded_ad != null:
		return
	_rewarded_loading = true
	rewarded_availability_changed.emit(false)
	var request_generation: int = _request_generation
	_rewarded_load_callback = RewardedAdLoadCallback.new()
	_rewarded_load_callback.on_ad_loaded = func(ad: RewardedAd) -> void:
		_on_rewarded_loaded(ad, request_generation)
	_rewarded_load_callback.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		_on_rewarded_failed_to_load(error, request_generation)
	RewardedAdLoader.new().load(
			get_rewarded_ad_unit_id(), AdRequest.new(), _rewarded_load_callback)


func _on_rewarded_loaded(ad: RewardedAd, request_generation: int = -1) -> void:
	if request_generation >= 0 and request_generation != _request_generation:
		ad.destroy()
		return
	_rewarded_loading = false
	if not _ads_allowed:
		ad.destroy()
		return
	_rewarded_ad = ad
	_rewarded_generation += 1
	var generation: int = _rewarded_generation
	_rewarded_content_callback = FullScreenContentCallback.new()
	_rewarded_content_callback.on_ad_showed_full_screen_content = \
			func() -> void: _on_rewarded_showed(generation)
	_rewarded_content_callback.on_ad_dismissed_full_screen_content = \
			func() -> void: _on_rewarded_dismissed(generation)
	_rewarded_content_callback.on_ad_failed_to_show_full_screen_content = \
			func(error: AdError) -> void: _on_rewarded_failed_to_show(error, generation)
	ad.full_screen_content_callback = _rewarded_content_callback
	rewarded_availability_changed.emit(true)


func _on_rewarded_failed_to_load(error: LoadAdError,
		request_generation: int = -1) -> void:
	if request_generation >= 0 and request_generation != _request_generation:
		return
	_rewarded_loading = false
	if error != null:
		push_warning("AdService: bonificado no disponible: %s" % error.message)
	rewarded_availability_changed.emit(false)


func _on_user_earned_reward(_item: RewardedItem, generation: int = -1) -> void:
	if generation >= 0 and generation != _rewarded_generation:
		return
	# El premio se recuerda, pero se aplica al cerrar el fullscreen. Asi el jugador
	# no reaparece y vuelve a recibir dano mientras el anuncio aun tapa la partida.
	_reward_earned = true


func _on_rewarded_showed(generation: int = -1) -> void:
	if generation < 0 or generation == _rewarded_generation:
		_rewarded_show_confirmed = true


func _on_rewarded_dismissed(generation: int = -1) -> void:
	if generation >= 0 and generation != _rewarded_generation:
		return
	_finish_rewarded(_reward_earned,
			&"AD_REWARD_EARNED" if _reward_earned else &"AD_REWARD_INCOMPLETE",
			generation)


func _on_rewarded_failed_to_show(error: AdError, generation: int = -1) -> void:
	if generation >= 0 and generation != _rewarded_generation:
		return
	if error != null:
		push_warning("AdService: fallo al mostrar bonificado: %s" % error.message)
	_finish_rewarded(false, &"AD_REWARD_ERROR", generation)


func _finish_rewarded(granted: bool, result_key: StringName,
		generation: int = -1) -> void:
	if not _rewarded_showing or (generation >= 0 and generation != _rewarded_generation):
		return
	_rewarded_showing = false
	_rewarded_show_confirmed = false
	_reward_earned = false
	_destroy_rewarded()
	_load_rewarded()
	rewarded_closed.emit(granted, result_key)


func _destroy_rewarded() -> void:
	if _rewarded_ad == null:
		return
	_rewarded_ad.destroy()
	_rewarded_ad = null
	_rewarded_generation += 1
	rewarded_availability_changed.emit(false)


func get_interstitial_ad_unit_id() -> String:
	return TEST_INTERSTITIAL_AD_UNIT_ID if OS.is_debug_build() \
			else INTERSTITIAL_AD_UNIT_ID


func get_rewarded_ad_unit_id() -> String:
	return TEST_REWARDED_AD_UNIT_ID if OS.is_debug_build() else REWARDED_AD_UNIT_ID


func is_initialized() -> bool:
	return _initialized


func _exit_tree() -> void:
	_destroy_interstitial()
	_destroy_rewarded()
