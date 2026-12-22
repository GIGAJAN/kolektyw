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
	return int(good(id)["price"])

static func _day(gs: Node) -> String:
	return "d%d" % int(gs.state["day"])

# Pieces still on the shelf today.
static func stock(gs: Node, id: String) -> int:
	if good(id).is_empty():
		return 0
	var sold: Dictionary = (gs.state["shop"].get("sold", {}) as Dictionary).get(_day(gs), {})
	return maxi(0, int(good(id)["perDay"]) - int(sold.get(id, 0)))

# Returns "" when bought, else why not ("unknown" | "soldOut" | "money"); then nothing has changed.
static func buy(gs: Node, id: String) -> String:
	if good(id).is_empty():
		return "unknown"
	if stock(gs, id) <= 0:
		return "soldOut"
	if int(gs.state["money"]) < price(id):
		return "money"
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
