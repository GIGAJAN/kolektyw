# The kiosk's rules (#760, #772): buy one piece for money, it goes into the stash; each thing has so many pieces a day.
# Numbers: data/shop.json. Static functions so the screen and the test share them.
# The save keeps only what was sold, filed under the day: a new day needs no restocking write (in a room two players
# restocking at once would add up to a double shelf, net_state.gd sends numbers as "add").
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func cfg() -> Dictionary:
	return GameData.load_data("shop")

static func ids() -> Array:
	return cfg()["GOODS"].map(func(g: Dictionary) -> String: return g["id"])

static func good(id: String) -> Dictionary:
	for g: Dictionary in cfg()["GOODS"]:
		if g["id"] == id:
			return g
	return {}

static func price(id: String) -> int:
	return int(tool(id)["price"] if sells_tool(id) else good(id)["price"])

# A tool (#864) is bought once and kept in state["tools"]; name and price are data/tools.json's.
static func sells_tool(id: String) -> bool:
	return bool(good(id).get("tool", false))

static func tool(id: String) -> Dictionary:
	return GameData.load_data("tools")["TOOLS"][id]

static func name_of(id: String) -> String:
	return String(tool(id)["name"] if sells_tool(id) else GameData.load_data("items")["ITEMS"][id]["name"])

static func _day(gs: Node) -> String:
	return "d%d" % int(gs.state["day"])

# Pieces still on the shelf today.
static func stock(gs: Node, id: String) -> int:
	if good(id).is_empty():
		return 0
	if sells_tool(id):
		return 0 if (gs.state["tools"] as Array).has(id) else 1
	var sold: Dictionary = (gs.state["shop"].get("sold", {}) as Dictionary).get(_day(gs), {})
	return maxi(0, int(good(id)["perDay"]) - int(sold.get(id, 0)))

# Returns "" when bought, else why not ("unknown" | "soldOut" | "owned" | "money"); then nothing has changed.
static func buy(gs: Node, id: String) -> String:
	if good(id).is_empty():
		return "unknown"
	if stock(gs, id) <= 0:
		return "owned" if sells_tool(id) else "soldOut"
	if int(gs.state["money"]) < price(id):
		return "money"
	if sells_tool(id):
		gs.state["money"] = int(gs.state["money"]) - price(id)
		(gs.state["tools"] as Array).append(id)
		return ""
	var all: Dictionary = gs.state["shop"].get("sold", {})
	gs.state["shop"]["sold"] = all
	var day := _day(gs)
	for k: String in all.keys():  # yesterday's sales mean nothing any more
		if k != day:
			all.erase(k)
	var today: Dictionary = all.get(day, {})
	all[day] = today
	today[id] = int(today.get(id, 0)) + 1
	gs.state["money"] = int(gs.state["money"]) - price(id)
	gs.add_item(id, 1)
	return ""

# A room-mate's ops (net_state.gd) that would sell more than the day's shelf: both bought the last piece at once, and the
# host got there first (#759).
static func oversells(gs: Node, ops: Array) -> bool:
	for op: Array in ops:
		var path: Array = op[0]
		if path.size() == 4 and path[0] == "shop" and path[1] == "sold" and op[1] == "a" and not good(path[3]).is_empty():
			var day: Dictionary = (gs.state["shop"].get("sold", {}) as Dictionary).get(path[2], {})
			if int(day.get(path[3], 0)) + int(op[2]) > int(good(path[3])["perDay"]):
				return true
	return false
