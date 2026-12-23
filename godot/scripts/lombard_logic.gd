# Pawnshop numbers (port of src/market/lombard.js): offer = pawnValue x condition (rolled per item per day) x the day's wobble
# x a haggle result. One haggle per item per day: +15 % or the owner is offended (-10 %). Haggle results are not saved.
# Numbers: data/buyers.json "LOMBARD". Static functions so the screen and the test share them.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static var haggled := {}  # "day:item" -> multiplier

static func cfg() -> Dictionary:
	return GameData.load_data("buyers")["LOMBARD"]

static func items() -> Dictionary:
	return GameData.load_data("items")["ITEMS"]

# Same number for the same text, 0..1 (JS seeded()): today's offer does not change on every redraw.
static func seeded(text: String) -> float:
	var h := 2166136261
	for c in text.to_utf32_buffer().to_int32_array():
		h = ((h ^ c) * 16777619) & 0xFFFFFFFF
	return float(h % 10000) / 10000.0

static func _key(gs: Node, id: String) -> String:
	return "%d:%s" % [int(gs.state["day"]), id]

# Hot goods (#864, the catalytic converter): one flat price, no haggling, and the sale is talked about (Heat).
static func is_hot(id: String) -> bool:
	return (cfg()["hot"] as Dictionary).has(id)

static func _buys(id: String) -> bool:
	return items().has(id) and (items()[id].get("valuable", false) or is_hot(id))

static func offer_for(gs: Node, id: String) -> int:
	if is_hot(id):
		return int(items()[id]["priceRub"])
	var c := cfg()
	var day := int(gs.state["day"])
	var lo := float(c["conditionRange"][0])
	var hi := float(c["conditionRange"][1])
	var condition := lo + (hi - lo) * seeded("c%d%s" % [day, id])
	var wobble := 1.0 + (seeded("w%d%s" % [day, id]) * 2.0 - 1.0) * float(c["wobble"])
	return roundi(float(items()[id]["pawnValue"]) * condition * wobble * float(haggled.get(_key(gs, id), 1.0)))

static func condition_text(gs: Node, id: String) -> String:
	if is_hot(id):
		return "gorący towar"
	var v := float(offer_for(gs, id)) / float(items()[id]["pawnValue"])
	return "mocno zniszczone" if v < 0.75 else ("używane" if v < 1.0 else "w dobrym stanie")

# Valuable pieces in the cellar stash: [{item, count}].
static func valuables(gs: Node) -> Array:
	var out := []
	for e in gs.state["inventory"]:
		if _buys(e["item"]):
			out.append(e)
	return out

# Sells one piece; returns what was paid (0 = nothing sold).
static func sell(gs: Node, id: String) -> int:
	if not _buys(id) or not gs.remove_item(id, 1):
		return 0
	var pay := offer_for(gs, id)
	gs.state["money"] = int(gs.state["money"]) + pay
	if is_hot(id):
		gs.state["heat"] = clampf(float(gs.state["heat"]) + float(cfg()["hot"][id]["heat"]), 0.0, 100.0)
	return pay

static func has_haggled(gs: Node, id: String) -> bool:
	return haggled.has(_key(gs, id))

# Returns true if the owner gave in. `win` forces the roll (tests); -1 = random.
static func haggle(gs: Node, id: String, win := -1) -> bool:
	if is_hot(id) or has_haggled(gs, id):
		return false
	var c := cfg()
	var won := (randf() < float(c["haggleWin"])) if win < 0 else win == 1
	haggled[_key(gs, id)] = 1.0 + float(c["haggleBonus"]) if won else 1.0 - float(c["haggleOffence"])
	return won
