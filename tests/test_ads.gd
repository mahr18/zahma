extends SceneTree
## Rules for ad placement, checked without any plugin or network.

var fails := 0

func check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1

func _init() -> void:
	# no ads at all during the first three missions
	var p := AdPolicy.new(0, -9999.0)
	check("m0 no ads", not p.ads_allowed_at_all())
	p = AdPolicy.new(2, -9999.0)
	check("m2 no ads", not p.ads_allowed_at_all())
	p = AdPolicy.new(3, -9999.0)
	check("m3 ads allowed", p.ads_allowed_at_all())

	# interstitial only after every third completed mission, on the result screen
	p = AdPolicy.new(3, -9999.0)
	check("interstitial at m3", p.interstitial_ready(1000.0, true))
	check("interstitial not mid-run", not p.interstitial_ready(1000.0, false))
	p = AdPolicy.new(4, -9999.0)
	check("no interstitial at m4", not p.interstitial_ready(1000.0, true))
	p = AdPolicy.new(6, -9999.0)
	check("interstitial at m6", p.interstitial_ready(1000.0, true))

	# never two ads within a minute
	p = AdPolicy.new(6, 1000.0)
	check("gap blocks 30s", not p.interstitial_ready(1030.0, true))
	check("gap blocks 59s", not p.interstitial_ready(1059.0, true))
	check("gap allows 60s", p.interstitial_ready(1060.0, true))
	check("gap allows 90s", p.interstitial_ready(1090.0, true))

	# rewarded is opt-in: same first-three-missions gate, never automatic
	p = AdPolicy.new(3, -9999.0)
	check("rewarded available", p.rewarded_ready(1000.0))
	p = AdPolicy.new(1, -9999.0)
	check("rewarded blocked early", not p.rewarded_ready(1000.0))

	# banner on mission select only, still not in the first three missions
	p = AdPolicy.new(3, 1000.0)
	check("banner ok on select", p.banner_ready(1000.0))
	p = AdPolicy.new(2, 1000.0)
	check("banner blocked early", not p.banner_ready(1000.0))

	print("ADS ", "OK" if fails == 0 else "FAILURES " + str(fails))
	quit()
