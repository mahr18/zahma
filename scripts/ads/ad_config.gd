class_name AdConfig
extends RefCounted
## One file for every ad decision. Real unit IDs drop in here at the end; nothing
## else in the game knows an ad ID, a placement or a rule.

# --- unit ids (placeholders until the AdMob account is ready) ---------------
const ANDROID_APP_ID := "ca-app-pub-0000000000000000~0000000000"
const ANDROID_REWARDED := "ca-app-pub-0000000000000000/0000000001"
const ANDROID_INTERSTITIAL := "ca-app-pub-0000000000000000/0000000002"
const ANDROID_BANNER := "ca-app-pub-3940256099942544/6300978111"  # Google test banner
const IOS_APP_ID := "ca-app-pub-0000000000000000~0000000000"
const IOS_REWARDED := "ca-app-pub-0000000000000000/0000000001"
const IOS_INTERSTITIAL := "ca-app-pub-0000000000000000/0000000002"
const IOS_BANNER := "ca-app-pub-3940256099942544/2934735716"

# --- rules (his, verbatim in effect) ----------------------------------------
const FIRST_MISSIONS_WITHOUT_ADS := 3   # no ads at all during the first three
const INTERSTITIAL_EVERY := 3           # only after every third completed mission
const MIN_SECONDS_BETWEEN_ADS := 60.0   # never two ads within a minute
const INTERSTITIAL_ON_RESULT_ONLY := true

# --- placements -------------------------------------------------------------
enum Placement { REWARDED_DOUBLE_GOLD, REWARDED_REVIVE, INTERSTITIAL_RESULT, BANNER_MISSION_SELECT }

const PLACEMENT_ENABLED := {
	Placement.REWARDED_DOUBLE_GOLD: true,
	Placement.REWARDED_REVIVE: true,
	Placement.INTERSTITIAL_RESULT: true,
	Placement.BANNER_MISSION_SELECT: true,
}

## Ads never exist in the browser build. Checked at load, not stubbed at runtime.
const WEB_HAS_ADS := false


static func unit_id(placement: int) -> String:
	var android := OS.get_name() == "Android"
	match placement:
		Placement.REWARDED_DOUBLE_GOLD, Placement.REWARDED_REVIVE:
			return ANDROID_REWARDED if android else IOS_REWARDED
		Placement.INTERSTITIAL_RESULT:
			return ANDROID_INTERSTITIAL if android else IOS_INTERSTITIAL
		Placement.BANNER_MISSION_SELECT:
			return ANDROID_BANNER if android else IOS_BANNER
	return ""
