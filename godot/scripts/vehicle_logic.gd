# Garage logic (port of src/cellar/garage.js + mapAccess.js accessOf): which vehicle you ride, which pins it reaches,
# buying and switching, and what stays behind when the bag is heavier than the vehicle carries. Numbers: data/vehicles.json.
# Pure static functions on the GameState node, so tests can call them without a scene.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func vehicles() -> Dictionary:
	return GameData.load_data("vehicles")["VEHICLES"]

# Cheapest first (the JSON order): bicycle, Lada, UAZ.
static func order() -> Array:
	return vehicles().keys()

static func current_id(gs: Node) -> String:
	var id := String(gs.state.get("vehicle", "bicycle"))
	return id if vehicles().has(id) else String(GameData.load_data("vehicles")["START_VEHICLE"])

static func current(gs: Node) -> Dictionary:
	return vehicles()[current_id(gs)]

# How fast you drive to a place (travel.gd): the vehicle you ride now, not the best one you own.
static func speed_kmh(gs: Node, id := "") -> float:
	if id == "":
		id = current_id(gs) if gs != null else String(GameData.load_data("vehicles")["START_VEHICLE"])
	return float(vehicles()[id]["speedKmh"])

static func owns(gs: Node, id: String) -> bool:
	return id in (gs.state.get("ownedVehicles", []) as Array) or id == String(GameData.load_data("vehicles")["START_VEHICLE"])

static func can_reach_tier(gs: Node, tier: int) -> bool:
	return tier <= int(current(gs)["maxTier"])

# The cheapest vehicle that reaches a tier, for "potrzebny: ..." texts ("" if none).
static func name_for_tier(tier: int) -> String:
	for id in order():
		if int(vehicles()[id]["maxTier"]) >= tier:
			return String(vehicles()[id]["name"])
	return ""

# { locked: bool, need: "Łada 2105" } for a pin of travel_places.json (tier 1 = open from the start; noVehicle = always open).
static func access_of(gs: Node, place: Dictionary) -> Dictionary:
	if bool(place.get("noVehicle", false)):
		return {"locked": false, "need": ""}
	var tier := int(place.get("tier", 1))
	return {"locked": not can_reach_tier(gs, tier), "need": "" if tier <= 1 else name_for_tier(tier)}

# The ones you can take, cheapest first.
static func owned(gs: Node) -> Array:
	return order().filter(func(id: String) -> bool: return owns(gs, id))

# Returns { ok, message } (Polish, ready to show). Buying also puts you on the new vehicle.
# Whatever no longer fits leaves the bag only once the vehicle is really paid for: a guest the host turns down keeps his
# bag (#1038). He hears what stayed behind through `later` (offline and for the host it is already in the message).
static func buy(gs: Node, id: String, later := Callable()) -> Dictionary:
	if not vehicles().has(id):
		return {"ok": false, "message": "Nie ma takiego pojazdu."}
	if owns(gs, id):
		return {"ok": false, "message": "Już to masz."}
	var price := int(vehicles()[id]["price"])
	if int(gs.state["money"]) < price:
		return {"ok": false, "message": "Za mało pieniędzy: brakuje %d rub." % (price - int(gs.state["money"]))}
	gs.state["money"] = int(gs.state["money"]) - price
	(gs.state["ownedVehicles"] as Array).append(id)
	gs.state["vehicle"] = id
	gs.save_game()
	var said := {"note": "", "returned": false}
	gs.after_agreed(func(ok: bool, _why: String) -> void:
		if not ok:
			return
		said["note"] = fit_bag(gs)
		if said["note"] != "":
			gs.save_game()
			if said["returned"] and later.is_valid():
				later.call(said["note"]))
	said["returned"] = true
	var note: String = said["note"]
	return {"ok": true, "message": ("Kupiono: %s!" % vehicles()[id]["name"]) + ("" if note == "" else " " + note)}

# Switches to an owned vehicle. Returns the overflow note ("" if the bag fits).
static func select(gs: Node, id: String) -> String:
	if not vehicles().has(id) or not owns(gs, id):
		return ""
	gs.state["vehicle"] = id
	return fit_bag(gs)

# Getting in with a bag heavier than the vehicle carries: the last pieces picked up stay behind (go back to the cellar
# shelves, as the garage is at home). Returns "Nie zmieści się: ..." or "".
static func fit_bag(gs: Node) -> String:
	var left: Array = []
	while gs.bag_weight() > gs.bag_capacity() + 1e-9 and not (gs.state["bag"] as Array).is_empty():
		var id: String = gs.bag_remove_at((gs.state["bag"] as Array).size() - 1)
		gs.add_item(id)
		left.append(id)
	if left.is_empty():
		return ""
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var names: Array = []
	for id in left:
		names.append(String(items[id]["name"]).to_lower())
	var more := names.size() - 3  # the caption has room for a few
	return "Nie zmieści się: %s%s (zostaje w domu)." % [", ".join(names.slice(0, 3)), "" if more <= 0 else " i %d więcej" % more]
