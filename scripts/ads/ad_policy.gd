class_name AdPolicy
extends RefCounted
## Every rule about when an ad may appear, with no plugin and no engine in the
## way, so it can be tested directly.

var missions_completed := 0
var last_ad_at := -9999.0

func _init(completed: int = 0, last_ad: float = -9999.0) -> void:
	missions_completed = completed
	last_ad_at = last_ad


func ads_allowed_at_all() -> bool:
	## No ads at all during the first three missions.
	return missions_completed >= AdConfig.FIRST_MISSIONS_WITHOUT_ADS


func gap_ok(now: float) -> bool:
	return now - last_ad_at >= AdConfig.MIN_SECONDS_BETWEEN_ADS


func interstitial_ready(now: float, on_result_screen: bool) -> bool:
	if not ads_allowed_at_all() or not gap_ok(now):
		return false
	if AdConfig.INTERSTITIAL_ON_RESULT_ONLY and not on_result_screen:
		return false
	# only after every third completed mission: 3, 6, 9 ...
	if missions_completed <= 0 or missions_completed % AdConfig.INTERSTITIAL_EVERY != 0:
		return false
	return true


func rewarded_ready(now: float) -> bool:
	## Rewarded ads are always the player's choice; the caller only asks after
	## the player taps the offer, never on its own.
	return ads_allowed_at_all() and gap_ok(now)


func banner_ready(_now: float) -> bool:
	## The banner lives on mission select only, so it is not held to the
	## interstitial gap; it still never appears in the first three missions.
	return ads_allowed_at_all()


func note_ad_shown(now: float) -> void:
	last_ad_at = now
