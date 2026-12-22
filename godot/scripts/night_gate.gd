# Night-only places (#431): pure rules, testable headless. Port of calendar.js sunTimes/daylight,
# mapAccess.js dawnDeadline/tripInfo. Rules live in data/raid.json RAID.nightOnly, sun in data/time.json.
# "abs" minutes = day * 1440 + minutes since midnight, so a night that crosses midnight is one number line.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Clock := preload("res://scripts/world_clock.gd")

static func _raid() -> Dictionary:
	return GameData.load_data("raid")["RAID"]

static func rule_for(place_id: String) -> Dictionary:
	return (_raid().get("nightOnly", {}) as Dictionary).get(place_id, {})

static func has_rule(place_id: String) -> bool:
	return not rule_for(place_id).is_empty()

# Sunrise and sunset (minutes after midnight), blended between months by the day of the month.
static func sun_times(day: int) -> Vector2:
	var t: Dictionary = GameData.load_data("time")["TIME"]
	var d := Time.get_datetime_dict_from_unix_time(Clock._day_unix(day))
	var sun: Array = t["sun"]
	var a: Array = sun[int(d["month"]) - 1]
	var b: Array = sun[int(d["month"]) % 12]
	var k := (int(d["day"]) - 1) / 30.0
	return Vector2(a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k)

# 0 = deep night, 1 = full day, with twilight ramps around sunrise and sunset.
static func daylight(day: int, minutes: float) -> float:
	var s := sun_times(day)
	var tw := float(GameData.load_data("time")["TIME"]["twilight"])
	if minutes < s.x - tw or minutes > s.y + tw:
		return 0.0
	if minutes < s.x + tw:
		return (minutes - (s.x - tw)) / (2.0 * tw)
	if minutes > s.y - tw:
		return ((s.y + tw) - minutes) / (2.0 * tw)
	return 1.0

static func abs_now(gs: Node) -> float:
	return float(int(gs.state["day"])) * 1440.0 + float(gs.state["minutes"])

# The next "leave before sunrise" moment after start_abs, or -1.0 when the place has no night rule.
static func dawn_deadline(place_id: String, start_abs: float) -> float:
	var rule := rule_for(place_id)
	if rule.is_empty():
		return -1.0
	var day := int(floorf(start_abs / 1440.0))
	var at := day * 1440.0 + sun_times(day).x - float(rule["leaveBeforeSunrise"])
	if start_abs < at:
		return at
	return (day + 1) * 1440.0 + sun_times(day + 1).x - float(rule["leaveBeforeSunrise"])

static func _clk(abs_min: float) -> String:
	return Clock.time_text(fposmod(abs_min, 1440.0))

# "" when you may go, else a short Polish reason. A place with "waitAllowed" never refuses: you wait first (#816).
static func trip_block(place_id: String, gs: Node, trip_minutes: float) -> String:
	var rule := rule_for(place_id)
	if rule.is_empty() or bool(rule.get("waitAllowed", false)):
		return ""
	return _arrival_block(place_id, rule, abs_now(gs) + trip_minutes)

# Minutes to wait before setting off so that you ARRIVE at the opening hour; 0 when arriving now is fine
# (or waiting is not allowed). Too close to dawn counts as closed, so that waits for the next opening.
static func wait_minutes(place_id: String, now_abs: float, trip_minutes: float) -> float:
	var rule := rule_for(place_id)
	if rule.is_empty() or not bool(rule.get("waitAllowed", false)):
		return 0.0
	var arrive := now_abs + trip_minutes
	if _arrival_block(place_id, rule, arrive) == "":
		return 0.0
	var opens := floorf(arrive / 1440.0) * 1440.0 + float(rule["from"])
	if opens < arrive:
		opens += 1440.0
	return opens - arrive + 0.001  # a hair past, so float sums never read 20:59

# The line the map shows instead of a refusal: "" when there is nothing to wait for.
static func wait_text(place_id: String, gs: Node, trip_minutes: float) -> String:
	var now := abs_now(gs)
	var wait := wait_minutes(place_id, now, trip_minutes)
	if wait <= 0.0:
		return ""
	var arrive := now + wait + trip_minutes
	var tomorrow := "jutra, " if floorf(arrive / 1440.0) > floorf(now / 1440.0) else ""
	return "Poczekasz do %s%s." % [tomorrow, _clk(arrive)]

# Why arriving at this moment is no good ("" = fine), like tripInfo in JS.
static func _arrival_block(place_id: String, rule: Dictionary, arrive: float) -> String:
	var arrive_min := fposmod(arrive, 1440.0)
	var deadline := dawn_deadline(place_id, arrive)
	var closes := minf(float(rule["to"]), fposmod(deadline, 1440.0))
	var in_window := arrive_min >= float(rule["from"]) or arrive_min < closes
	if not in_window:
		return "tylko nocą (%s–%s)" % [Clock.time_text(float(rule["from"])), Clock.time_text(closes)]
	if deadline - arrive < 2.0 * float(_raid()["warnMinutes"]):
		return "dotarłbyś za późno, świta o %s" % _clk(deadline + float(rule["leaveBeforeSunrise"]))
	return ""
