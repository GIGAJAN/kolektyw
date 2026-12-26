# Headless test of karma (karma_logic.gd): tiers, morning news, heat, scrapyard pay, the clock, old saves, the room sync.
#   godot --headless --path godot -s res://test/karma_test.gd
# Prints "KARMA OK" (exit 0) or "KARMA FAIL: <reason>" (exit 1).
extends SceneTree

const Karma := preload("res://scripts/karma_logic.gd")
const Market := preload("res://scripts/market_logic.gd")
const Clock := preload("res://scripts/world_clock.gd")
const News := preload("res://scripts/news_logic.gd")
const NetStateScript := preload("res://scripts/net_state.gd")

var _gs: Node
var _failed := false

func _check(ok: bool, why: String) -> void:
	if not ok and not _failed:
		_failed = true
		print("KARMA FAIL: ", why)

func _night(lids: int) -> void:
	for i in lids:
		Karma.lid_stolen(_gs)
	var heat := float(_gs.state["heat"])
	var value := Karma.value_of(_gs)
	Karma.morning(_gs)
	var item: Dictionary = Karma.bulletin(_gs)[0]
	print("%d lid(s): karma %.0f, heat %.0f -> %.0f, radio: %s | %s" % [lids, value, heat, float(_gs.state["heat"]), item["headline"], item["detail"]])

func _fresh() -> void:
	_gs.reset_state()

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
	_gs = root.get_node("GameState")
	await process_frame

	# tiers, heat, pending lids
	for c: Array in [[1, -10.0, 10.0, 0], [3, -30.0, 20.0, 1], [6, -60.0, 30.0, 2]]:
		_fresh()
		_night(c[0])
		var ids: Array = (Karma._cfg()["tiers"][c[3]]["news"] as Array).map(func(n: Dictionary) -> String: return n["id"])
		_check(Karma.value_of(_gs) == c[1] and float(_gs.state["heat"]) == c[2], "%d lids: karma %s heat %s" % [c[0], Karma.value_of(_gs), _gs.state["heat"]])
		_check(ids.has(_gs.state["karma"]["news"]) and int(_gs.state["karma"]["lids"]) == 0, "%d lids: wrong tier or lids left" % c[0])
		_check(News.extra_items(_gs)[0] == Karma.bulletin(_gs)[0], "the accident is not first among the extras")
	_fresh()
	for i in 15:
		Karma.lid_stolen(_gs)
	_check(Karma.value_of(_gs) == -100.0, "no floor at -100")

	# the same text never twice running
	_fresh()
	var before := ""
	for i in 60:
		Karma.lid_stolen(_gs)
		_gs.state["karma"]["value"] = -30.0
		Karma.morning(_gs)
		_check(_gs.state["karma"]["news"] != before, "same text twice running")
		before = _gs.state["karma"]["news"]

	# a quiet night gives 5 back, never above 0, and clears the news
	_gs.state["karma"]["value"] = -12.0
	for want: float in [-7.0, -2.0, 0.0, 0.0]:
		Karma.morning(_gs)
		_check(Karma.value_of(_gs) == want and Karma.bulletin(_gs).is_empty(), "recovery: %s, wanted %s" % [Karma.value_of(_gs), want])

	# scrapyard: only what is paid is cut, the stored price stays
	for c: Array in [[0.0, 200], [-30.0, 185], [-60.0, 170], [-100.0, 170]]:
		_fresh()
		_gs.state["karma"]["value"] = c[0]
		Market.ensure_prices(_gs)
		_gs.state["metals"] = {"steel": 100.0, "silver": 0.01}
		var price := Market.price_of(_gs, "steel")
		var silver_next: float = Market.quote_sale(_gs, "silver", 0.01)["newPrice"]
		var shown := Market.value_of(_gs, "steel", 100.0)
		var pay := Market.sell_metal(_gs, "steel")
		var silver := Market.sell_metal(_gs, "silver")
		print("karma %.0f: 100 kg steel pays %d (shown %d), stored %.1f, silver 10 g pays %d, \"%s\"" % [c[0], pay, shown, Market.price_of(_gs, "steel"), silver, Karma.scrapyard_line(_gs)])
		_check(pay == c[1] and shown == c[1], "karma %s: paid %d, wanted %d" % [c[0], pay, c[1]])
		_check(Market.price_of(_gs, "steel") == price and absf(Market.price_of(_gs, "silver") - silver_next) <= 0.05, "karma %s changed a stored price" % c[0])

	# the clock: one long sleep over midnight is one morning, after the new day
	_fresh()
	Karma.lid_stolen(_gs)
	_gs.state["minutes"] = 1320.0
	var day := int(_gs.state["day"])
	Clock.advance(_gs, 600.0)
	print("sleep 22:00 +10 h: day %d -> %d, %s, heat %.0f, news %s" % [day, int(_gs.state["day"]), Clock.time_text(_gs.state["minutes"]), float(_gs.state["heat"]), _gs.state["karma"]["news"]])
	# heat 10 after it: the midnight (and its cooling) came first
	_check(int(_gs.state["day"]) == day + 1 and float(_gs.state["minutes"]) == 480.0 and float(_gs.state["heat"]) == 10.0, "sleep over the morning")
	_check(_gs.state["karma"]["news"] != "" and Karma.value_of(_gs) == -10.0, "morning missed, or fired twice (recovery)")
	# standing exactly on 06:00 and going on does not fire again
	_fresh()
	_gs.state["karma"]["value"] = -20.0
	_gs.state["minutes"] = 359.0
	Clock.advance(_gs, 1.0)
	Clock.advance(_gs, 1.0)
	_check(Karma.value_of(_gs) == -15.0, "06:00 counted %s" % Karma.value_of(_gs))
	Clock.advance(_gs, 2.0 * 1440.0)
	_check(Karma.value_of(_gs) == -5.0, "two days are two mornings, got %s" % Karma.value_of(_gs))
	# a guest's clock never does it
	_gs.net_guest = true
	_gs.state["minutes"] = 300.0
	Clock.advance(_gs, 600.0)
	_check(Karma.value_of(_gs) == -5.0, "a guest had a morning")
	_gs.net_guest = false

	# saves: an old one without the key gets the default, a new one keeps it
	var file := FileAccess.open(_gs.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 2, "money": 5}))
	file.close()
	_gs.state["karma"]["value"] = -40.0
	_check(_gs.load_game() and _gs.state["karma"] == {"value": 0.0, "lids": 0, "news": "", "last": ""}, "old save: %s" % _gs.state["karma"])
	_night(3)
	var kept: String = _gs.state["karma"]["news"]
	_gs.save_game()
	_fresh()
	_check(_gs.load_game() and Karma.value_of(_gs) == -30.0 and _gs.state["karma"]["news"] == kept and Karma.bulletin(_gs).size() == 1, "karma lost by saving")

	# the room: a theft travels as a difference, two players' thefts both count
	_fresh()
	var sync: Node = NetStateScript.new()
	sync.gs = _gs
	var base: Dictionary = sync._view(_gs.state)
	Karma.lid_stolen(_gs)   # the guest's theft, as ops against the agreed copy
	var ops: Array = []
	sync._diff_dict(base, sync._view(_gs.state), [], ops)
	_fresh()
	Karma.lid_stolen(_gs)   # the host's own, meanwhile
	_check(sync.clean_ops(ops).size() == ops.size() and ops.size() == 2, "ops refused: %s" % [ops])
	sync._write(ops)
	print("two thefts in a room: karma %.0f, lids %d, ops %s" % [Karma.value_of(_gs), int(_gs.state["karma"]["lids"]), ops])
	_check(Karma.value_of(_gs) == -20.0 and int(_gs.state["karma"]["lids"]) == 2, "a theft was lost in the room")
	_gs.state["karma"]["value"] = -95.0
	sync._write(ops)
	_check(Karma.value_of(_gs) == -100.0, "the room went below the floor")
	sync.free()

	DirAccess.remove_absolute("user://save.json")
	if not _failed:
		print("KARMA OK")
	quit(1 if _failed else 0)
