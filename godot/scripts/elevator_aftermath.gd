# What the world knows once the capsule has left (#868): the day of the first dawn after it, and what hangs on that day:
# the radio's new items, the board's second note, the neighbours at dawn. Game days only, nothing runs on the wall clock.
# Saved in state.elevator (launchDay, heard, heardDay) next to "launched". Numbers: data/ending.json "aftermath".
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Clock := preload("res://scripts/world_clock.gd")

static func launched(gs: Node) -> bool:
	return bool(gs.state["elevator"].get("launched", false))

static func _wake() -> float:
	return float(GameData.load_data("ending")["wakeHour"]) * 60.0

# Call before the clock is moved: a pull before the dawn hour counts that same day's dawn.
static func mark(gs: Node) -> void:
	var el: Dictionary = gs.state["elevator"]
	el["launched"] = true
	el["launchDay"] = int(gs.state["day"]) + (1 if float(gs.state["minutes"]) >= _wake() else 0)

# The night passes, once: a second call finds the dawn already there.
static func to_dawn(gs: Node, clock: Node) -> void:
	var left := (int(gs.state["elevator"]["launchDay"]) - int(gs.state["day"])) * 1440.0 + _wake() - float(gs.state["minutes"])
	if left <= 0.0:
		return
	if clock != null:
		clock.add_minutes(left)
	else:
		Clock.advance(gs, left)

# Days since that dawn's day; negative before it, and always before the launch.
static func days_since(gs: Node) -> int:
	return int(gs.state["day"]) - int(gs.state["elevator"].get("launchDay", 0)) if launched(gs) else -1

# Today's new radio item, {} if none: one a day at most, each on the first day somebody listens from its "after" on, in order.
# It stays on the air for that day, then is gone for good.
static func radio_item(gs: Node) -> Dictionary:
	var since := days_since(gs)
	if since < 0:
		return {}
	var list: Array = GameData.load_data("news")["AFTERMATH"]
	var el: Dictionary = gs.state["elevator"]
	var heard := int(el.get("heard", 0))
	if heard == 0 or int(el.get("heardDay", 0)) != int(gs.state["day"]):
		if heard >= list.size() or since < int(list[heard]["after"]):
			return {}
		heard += 1
		el["heard"] = heard
		el["heardDay"] = int(gs.state["day"])
	var it: Dictionary = list[heard - 1]
	return {"headline": it["headline"], "detail": it["detail"], "meaning": "", "note": ""}

# "The lift is leaving!" must not come on again after it has left.
static func stale(gs: Node, item: Dictionary) -> bool:
	if not launched(gs):
		return false
	for f: Dictionary in GameData.load_data("news")["FLAVOUR"]:
		if f["id"] == "elev_done":
			return String(item["headline"]).ends_with(String(f["headline"]))
	return false

static func note_up(gs: Node) -> bool:
	var since := days_since(gs)
	return since >= 0 and since < int(GameData.load_data("plots/gate_note")["after"]["days"])

# The first morning only, gone by noon.
static func watchers(gs: Node) -> bool:
	var c: Dictionary = GameData.load_data("ending")["aftermath"]
	var hour := float(gs.state["minutes"]) / 60.0
	return days_since(gs) == 0 and hour >= float(c["from"]) and hour < float(c["to"])
