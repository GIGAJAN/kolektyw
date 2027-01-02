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

# Seats (#1291): a joint raid sets off only if everybody in the room has a place. The crew is passed in, so no scene is needed.
static func crew(net: Node) -> int:
	return (net.players as Dictionary).size() if net != null and net.online else 1

# "" = they can all go, else why not. `ownEach` (the bicycle): everybody has his own, nobody is ever left behind.
static func seats_block(id: String, riders: int) -> String:
	var v: Dictionary = vehicles()[id]
	if riders <= 1 or bool(v.get("ownEach", false)) or int(v["seats"]) >= riders:
		return ""
	return "za mało miejsc: %s ma %s, a was jest %d" % [v["name"], _places(int(v["seats"])), riders]

# The same reason as a sentence of its own, for the map and the garage.
static func seats_note(id: String, riders: int) -> String:
	var why := seats_block(id, riders)
	return "" if why == "" else why.left(1).to_upper() + why.substr(1) + "."

# What the map and the garage say about a vehicle's room.
static func seats_text(id: String, riders: int) -> String:
	var v: Dictionary = vehicles()[id]
	return "każdy na swoim" if riders > 1 and bool(v.get("ownEach", false)) else _places(int(v["seats"]))

static func _places(n: int) -> String:
	if n == 1:
		return "1 miejsce"
	return "%d %s" % [n, "miejsca" if n % 10 in [2, 3, 4] and not n % 100 in [12, 13, 14] else "miejsc"]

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

# Getting in with a bag heavier than the vehicle carries (`vehicle_id`: that one, not the one in use): the last pieces
# picked up stay behind (go back to the cellar shelves, as the garage is at home). A guest's own pieces go to HIS home
# instead (#1303). Returns "Nie zmieści się: ..." or "".
static func fit_bag(gs: Node, vehicle_id := "") -> String:
	var shelved: Array = []
	var own: Array = []
	var limit: float = gs.bag_capacity(vehicle_id)
	while gs.bag_weight() > limit + 1e-9 and not (gs.state["bag"] as Array).is_empty():
		var last: int = (gs.state["bag"] as Array).size() - 1
		var id := String(gs.state["bag"][last])
		# Asked BEFORE the piece leaves the bag: removing it writes the guest's file, and that one write must hold both.
		var mine: bool = gs.net_guest and gs.put_aside.is_valid() and gs.put_aside.call(id)
		gs.bag_remove_at(last)
		if mine:
			own.append(id)
		else:
			gs.add_item(id)
			shelved.append(id)
	var said: Array = []
	if not own.is_empty():
		said.append(_left_text(own, "czeka u ciebie w domu"))
	if not shelved.is_empty():
		said.append(_left_text(shelved, "zostaje w domu"))
	return " ".join(said)

static func _left_text(left: Array, where: String) -> String:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var names: Array = []
	for id in left:
		names.append(String(items[id]["name"]).to_lower())
	var more := names.size() - 3  # the caption has room for a few
	return "Nie zmieści się: %s%s (%s)." % [", ".join(names.slice(0, 3)), "" if more <= 0 else " i %d więcej" % more, where]
