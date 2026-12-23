extends Node
## The only thing the game talks to about ads. On the web there is no backend at
## all: every call returns "not available" and nothing is ever drawn, so the
## browser build has no ad boxes to break or to wait on.

signal rewarded_finished(placement: int, granted: bool)

var _policy: AdPolicy
var _backend: Object = null      # the platform plugin, when there is one
var _online := true


func _ready() -> void:
	_policy = AdPolicy.new()
	_online = not _is_offline()
	if not _ads_exist_on_this_target():
		return
	_backend = _find_backend()
	if _backend == null:
		push_warning("Ads: no AdMob backend in this build; ad slots stay dormant")


func _ads_exist_on_this_target() -> bool:
	## Browser build: ads are compiled out, not stubbed.
	if OS.has_feature("web"):
		return false
	return AdConfig.WEB_HAS_ADS and AdConfig.PLACEMENT_ENABLED.size() > 0


func _find_backend() -> Object:
	# poing-studios godot-admob-plugin exposes itself as a singleton; if it is
	# not in this build we simply stay dormant.
	if Engine.has_singleton("AdMob"):
		return Engine.get_singleton("AdMob")
	return null


func _is_offline() -> bool:
	# Offline-first game: with no connection the slots quietly do not exist.
	if OS.has_feature("web"):
		return true
	return false


func available() -> bool:
	return _backend != null and _online and not OS.has_feature("web")


func set_online(value: bool) -> void:
	_online = value


func note_missions_completed(total: int) -> void:
	_policy.missions_completed = total


func can_offer_rewarded() -> bool:
	return available() and _policy.rewarded_ready(_now())


func can_show_interstitial(on_result_screen: bool) -> bool:
	return available() and _policy.interstitial_ready(_now(), on_result_screen)


func can_show_banner() -> bool:
	return available() and _policy.banner_ready(_now())


func show_rewarded(placement: int) -> void:
	if not can_offer_rewarded():
		rewarded_finished.emit(placement, false)
		return
	_policy.note_ad_shown(_now())
	if _backend.has_method("load_rewarded"):
		_backend.call("load_rewarded", AdConfig.unit_id(placement))
	if _backend.has_method("show_rewarded"):
		_backend.call("show_rewarded")


func show_interstitial(on_result_screen: bool) -> bool:
	if not can_show_interstitial(on_result_screen):
		return false
	_policy.note_ad_shown(_now())
	if _backend.has_method("load_interstitial"):
		_backend.call("load_interstitial", AdConfig.unit_id(AdConfig.Placement.INTERSTITIAL_RESULT))
	if _backend.has_method("show_interstitial"):
		_backend.call("show_interstitial")
	return true


func show_banner() -> void:
	if not can_show_banner():
		return
	if _backend.has_method("show_banner"):
		_backend.call("show_banner", AdConfig.unit_id(AdConfig.Placement.BANNER_MISSION_SELECT))


func hide_banner() -> void:
	if _backend != null and _backend.has_method("hide_banner"):
		_backend.call("hide_banner")


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
