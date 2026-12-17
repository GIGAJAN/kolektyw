# Headless test of market news (news_logic.gd + market_logic.gd advance_day + radio_station.gd).
#   godot --headless --path godot -s res://test/news_test.gd
# Prints "NEWS OK" (exit 0) or "NEWS FAIL: <reason>" (exit 1).
extends SceneTree

const News := preload("res://scripts/news_logic.gd")
const Market := preload("res://scripts/market_logic.gd")
const Radio := preload("res://scripts/radio_station.gd")

var _frames := 0
var _place: Node
var _gs: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _fail(why: String) -> bool:
	print("NEWS FAIL: ", why)
	quit(1)
	return true

func _mult(id: String) -> float:
	return News.event_multiplier(_gs, id)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_gs.state["news"] = {"active": [{"id": "chile_strike", "left": 3, "days": 3, "real": true}], "today": null}
	if absf(_mult("copper_burnt") - 1.3) > 1e-6 or absf(_mult("copper_bright") - 1.3) > 1e-6:
		return _fail("copper multiplier at full strength should be 1.3, is %s" % _mult("copper_burnt"))
	if absf(_mult("steel") - 1.0) > 1e-9:
		return _fail("steel must not move")
	# fades: left 1 of 3 -> +10%
	_gs.state["news"]["active"][0]["left"] = 1
	if absf(_mult("copper_burnt") - (1.0 + 0.3 / 3.0)) > 1e-6:
		return _fail("fading multiplier wrong: %s" % _mult("copper_burnt"))
	# a rumour that is not real moves nothing
	_gs.state["news"]["active"][0]["real"] = false
	if absf(_mult("copper_burnt") - 1.0) > 1e-9:
		return _fail("false rumour moved prices")
	# "all" hits every metal
	_gs.state["news"] = {"active": [{"id": "militia_crackdown", "left": 3, "days": 3, "real": true}], "today": null}
	for id in Market.metals().keys():
		if absf(_mult(String(id)) - 0.85) > 1e-6:
			return _fail("'all' should give 0.85 for %s, is %s" % [id, _mult(String(id))])
	# the forced event starts, raises the copper price vs a no-event run, and ends
	Market.ensure_prices(_gs)
	var start_prices: Dictionary = (_gs.state["prices"] as Dictionary).duplicate(true)
	_gs.state["news"] = {"active": [], "today": null}
	var days := 0
	News.roll_news_day(_gs, "chile_strike")
	var ev_days := int(_gs.state["news"]["active"][0]["days"])
	if ev_days < 3 or ev_days > 5 or _gs.state["news"]["today"]["kind"] != "event":
		return _fail("forced event not started right")
	if _gs.state["news"]["active"][0]["left"] != ev_days:
		return _fail("event should start at full days")
	var text := Radio.bulletin_text(News.todays_bulletin(_gs))
	if not text.contains("Strajk") or not text.contains("Miedź"):
		return _fail("bulletin text missing headline/meaning: " + text)
	# price effect through advance_day: same random seed, with vs without the active event
	seed(7)
	_gs.state["prices"] = start_prices.duplicate(true)
	_gs.state["priceHistory"] = {}
	Market.ensure_prices(_gs)
	_gs.state["news"] = {"active": [{"id": "chile_strike", "left": 4, "days": 4, "real": true}], "today": null}
	Market.advance_day(_gs)
	var with_news := float(_gs.state["prices"]["copper_burnt"])
	seed(7)
	_gs.state["prices"] = start_prices.duplicate(true)
	_gs.state["news"] = {"active": [], "today": null}
	Market.advance_day(_gs)
	var without := float(_gs.state["prices"]["copper_burnt"])
	# (a random new event may start in either run, so only compare when none started)
	if with_news <= without * 0.999 and _gs.state["news"]["active"].is_empty():
		return _fail("copper with news %s should beat %s" % [with_news, without])
	# expiry: after `days` roll days (no new events: chance forced off by maxActive), the event is gone
	_gs.state["news"] = {"active": [{"id": "chile_strike", "left": 2, "days": 2, "real": true}], "today": null}
	News.roll_news_day(_gs)
	News.roll_news_day(_gs)
	for a in _gs.state["news"]["active"]:
		if a["id"] == "chile_strike":
			return _fail("event did not expire")
	if absf(_mult("copper_burnt") - 1.0) > 1e-9 and not _gs.state["news"]["active"].size() > 0:
		return _fail("multiplier stayed after expiry")
	# quiet/flavour days always give a non-empty bulletin
	for i in 20:
		_gs.state["news"] = {"active": [], "today": null}
		News.roll_news_day(_gs)
		if Radio.bulletin_text(News.todays_bulletin(_gs)).length() < 10:
			return _fail("empty bulletin")
	var radio := _place.find_child("Radio", true, false)
	if radio == null:
		return _fail("no Radio node in the cellar")
	radio.open()
	if not radio.is_open or radio.shown_text.length() < 10:
		return _fail("radio did not open")
	radio.close()
	paused = false
	print("NEWS OK")
	quit(0)
	return true
