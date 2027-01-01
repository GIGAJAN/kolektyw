# The shared cart at home while the host is not on the allotments (#1186): there is no cart node of his there, so a friend's
# wishes are worked on the cart as it is in the host's save. `loot` is the host's NetLoot (net_loot_cart.gd).
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

const HOME := "plots"   # the allotments: the only place outside a raid with a shared cart

# The same wishes as cart_room_host.gd net_op, worked on the cart as it is in the save.
static func op(loot: Node, from: int, op: String, data: Dictionary) -> void:
	var gs: Node = loot._net.state_sync.gs
	if not bool(gs.state["cart_repaired"]):
		return
	var e: Dictionary = ((gs.state["cart"] as Dictionary).get(HOME, {}) as Dictionary).duplicate(true)
	if e.is_empty():   # never moved: where the wreck stood (cart.json)
		var wreck: Dictionary = GameData.load_data("cart")["WRECK"]
		e = {"pos": [wreck["at"][0], 0.0, wreck["at"][1]], "yaw": deg_to_rad(float(wreck["yawDeg"])), "load": []}
	var holder := int(loot.home["holder"])
	var id := String(data.get("item", ""))
	match op:
		"grab":
			if bool(loot.home["hitched"]) or (holder != 0 and holder != from):
				loot.cart_to(from, "busy", {"place": HOME})
				return
			holder = from
		"release", "pose":
			if holder != from and not (op == "pose" and bool(loot.home["hitched"]) and loot.bike_rider() == from):
				return
			var last: Array = e["pos"]
			if loot.near_pose(data, Vector3(last[0], last[1], last[2]), HOME):
				_put(loot, e, data)
			else:   # as cart_room_host.gd _refuse
				holder = 0 if holder == from else holder
				if loot.bike_rider() == from:
					loot.home["hitched"] = false
				var no := e.duplicate(true)
				no.merge({"holder": holder, "hitched": loot.home["hitched"], "place": HOME, "refused": true})
				loot.cart_to(from, "sync", no)
			if op == "release":
				holder = 0
		"add":
			if (GameData.load_data("items")["ITEMS"] as Dictionary).has(id):
				(e["load"] as Array).append(id)
		"take":
			var i := (e["load"] as Array).rfind(id)
			if i >= 0:
				(e["load"] as Array).remove_at(i)
				loot.cart_to(from, "give", {"item": id, "place": HOME})
		"lost", "caught":
			if op == "lost" or holder == from:
				(e["load"] as Array).clear()
				holder = 0
		"hitch", "unhitch":
			var was: Array = e["pos"]
			var on := op == "hitch"
			if loot.may_hitch(from, on, Vector3(was[0], was[1], was[2]), float(e["yaw"]), data, holder, bool(loot.home["hitched"])):
				_put(loot, e, data)
				loot.home["hitched"] = on
				holder = 0 if on else holder
			var answer := e.duplicate(true)
			answer.merge({"holder": holder, "hitched": loot.home["hitched"], "place": HOME})
			loot.cart_to(from, "answer", answer)
		"hello":
			pass
		_:
			return
	loot.home["holder"] = holder
	(gs.state["cart"] as Dictionary)[HOME] = e
	_tell(loot, e)

static func roll_back(loot: Node) -> void:
	var e: Dictionary = (loot._net.state_sync.gs.state["cart"] as Dictionary).get(HOME, {})
	if e.is_empty():
		return
	var back := float(GameData.load_data("bike")["TOW"]["unhitchBackM"])
	var p: Array = e["pos"]
	var to := Vector3(p[0], p[1], p[2]) - Basis(Vector3.UP, float(e["yaw"])) * Vector3(0.0, 0.0, back)
	e["pos"] = [to.x, to.y, to.z]
	_tell(loot, e)   # or a friend still there would go on seeing it on the hook, where it was

# The home cart as the host's save now has it, to everybody.
static func _tell(loot: Node, e: Dictionary) -> void:
	var out := e.duplicate(true)
	out.merge({"holder": int(loot.home["holder"]), "hitched": bool(loot.home["hitched"]), "place": HOME})
	loot.cart_broadcast(out)

static func _put(loot: Node, e: Dictionary, data: Dictionary) -> void:
	if loot.sane_pose(data):
		e["pos"] = (data["pos"] as Array).duplicate()
		e["yaw"] = float(data["yaw"])
