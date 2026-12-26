# Karma: what the neighbourhood pays for stolen manhole lids (#1128). Pure statics on the GameState node, testable headless.
# state["karma"] = {"value": 0 .. -100, "lids": stolen since the last 06:00, "news": today's accident id, "last": the one before}.
# Numbers and words: data/karma.json.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func _cfg() -> Dictionary:
	return GameData.load_data("karma")

static func _karma(gs: Node) -> Dictionary:
	return gs.state["karma"]

static func value_of(gs: Node) -> float:
	return float(_karma(gs)["value"])

# A lid is gone. Does not save: the caller does (in a room save_game() is what sends it to the others).
static func lid_stolen(gs: Node) -> void:
	var k := _karma(gs)
	k["value"] = maxf(float(_cfg()["min"]), float(k["value"]) - float(_cfg()["lidCost"]))
	k["lids"] = int(k["lids"]) + 1

# The tier for a karma value (the deeper, the more serious the accident).
static func tier_of(value: float) -> Dictionary:
	var out: Dictionary = {}
	for t: Dictionary in _cfg()["tiers"]:
		if out.is_empty() or value <= float(t["atOrBelow"]):
			out = t
	return out

# The clock has passed 06:00 (world_clock.gd): either somebody fell into an open hole, or a quiet night is forgiven a little.
static func morning(gs: Node) -> void:
	var k := _karma(gs)
	if int(k["lids"]) <= 0:
		k["news"] = ""
		k["value"] = minf(0.0, float(k["value"]) + float(_cfg()["recoverPerDay"]))
		return
	var tier := tier_of(float(k["value"]))
	var pool: Array = (tier["news"] as Array).filter(func(n: Dictionary) -> bool: return String(n["id"]) != String(k["last"]))
	var picked := String((pool[randi() % pool.size()] as Dictionary)["id"])
	k["news"] = picked
	k["last"] = picked
	k["lids"] = 0
	gs.state["heat"] = clampf(float(gs.state["heat"]) + float(tier["heat"]), 0.0, 100.0)

# Radio bulletin items (news_logic.gd): [] or the accident of the morning.
static func bulletin(gs: Node) -> Array:
	var id := String(_karma(gs)["news"])
	for t: Dictionary in _cfg()["tiers"]:
		for n: Dictionary in t["news"]:
			if String(n["id"]) == id:
				return [{"headline": String(n["headline"]), "detail": String(n["detail"]), "meaning": "", "note": ""}]
	return []

# What the scrapyard pays of the board price.
static func price_mult(gs: Node) -> float:
	var t := clampf(value_of(gs) / float(_cfg()["priceFloorKarma"]), 0.0, 1.0)
	return lerpf(1.0, float(_cfg()["priceMultMin"]), t)

# The scrapyard's line about it, "" while nothing is taken off.
static func scrapyard_line(gs: Node) -> String:
	var percent := roundi(snappedf((1.0 - price_mult(gs)) * 100.0, 0.001))  # snapped: 7.4999999 is 7.5
	return String(_cfg()["texts"]["scrapyard"]) % percent if percent > 0 else ""
