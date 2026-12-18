# World clock logic (pure statics, testable headless). Port of src/world/clock.js + calendar.js.
# state.minutes = minutes since midnight (float), state.day = game day (1 = TIME.startDate).
# Crossing midnight calls MarketLogic.advance_day, which also does day += 1 and moves the scrapyard prices.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const MarketLogic := preload("res://scripts/market_logic.gd")
const HeatLogic := preload("res://scripts/heat_logic.gd")

const WEEKDAYS := ["nd", "pn", "wt", "śr", "cz", "pt", "sb"]  # index 0 = Sunday

static func _time() -> Dictionary:
	return GameData.load_data("time")["TIME"]

static func minutes_per_second() -> float:
	return float(_time()["minutesPerSecond"])

# Adds game minutes; every full 1440 starts a new day (and new prices).
static func advance(gs: Node, minutes: float) -> void:
	var m := float(gs.state["minutes"]) + maxf(0.0, minutes)
	if gs.net_guest:  # a guest never starts a new day himself: the host's clock does (net_state.gd)
		gs.state["minutes"] = minf(m, 1439.99)
		return
	while m >= 1440.0:
		m -= 1440.0
		MarketLogic.advance_day(gs)
		HeatLogic.new_day(gs)  # the neighbours cool a little; still hot = the militia knock (#435)
	gs.state["minutes"] = m

# "18:42"
static func time_text(minutes: float) -> String:
	var m := int(floorf(minutes)) % 1440
	return "%02d:%02d" % [m / 60, m % 60]

# Unix seconds (UTC) of midnight on the given game day.
static func _day_unix(day: int) -> int:
	var s: Dictionary = _time()["startDate"]
	var t := Time.get_unix_time_from_datetime_dict({"year": int(s["year"]), "month": int(s["month"]), "day": int(s["day"]), "hour": 0, "minute": 0, "second": 0})
	return t + (day - 1) * 86400

# "wt 14.10.1997"
static func date_text(day: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(_day_unix(day))
	return "%s %d.%02d.%d" % [WEEKDAYS[int(d["weekday"])], int(d["day"]), int(d["month"]), int(d["year"])]
