# The host's side of the scrap cart in a room (#850, #1186): his cart is the truth, so here a friend's wish is judged and
# done (net_loot_cart.gd has checked he is in the room), and the cart is looked after when a rider's line is gone.
# `cart` is scrap_cart.gd; the link to the room is its `room` (cart_room.gd).
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const CartDims := preload("res://scripts/cart_dims.gd")

static func net_op(cart: CharacterBody3D, from: int, op: String, data: Dictionary) -> void:
	var loot: Node = cart._link()
	if loot == null or cart.finished:
		return
	var id := String(data.get("item", ""))
	var known: bool = (GameData.load_data("items")["ITEMS"] as Dictionary).has(id)
	match op:
		"grab":
			if cart.hitched:
				loot.cart_to(from, "busy", {})
			elif cart.holder == 0:
				cart.holder = from
				cart._mark(from)
			elif cart.holder != from:
				loot.cart_to(from, "busy", {})
		"release", "pose":
			# A hitched cart has no holder: whoever rides the bike moves it.
			if cart.holder != from and not (op == "pose" and cart.hitched and loot.bike_rider() == from):
				return
			if not NetLoot.near_pose(data, cart.global_position, cart.place_id):
				_refuse(cart, from, loot)
				return
			var pos: Array = data["pos"]
			cart.room.follow(data, Vector3(pos[0], pos[1], pos[2]), float(data["yaw"]))
			cart._mark(from)
			if op == "release":
				cart.holder = 0
		"add":
			if known:
				cart.load_ids.append(id)  # he has it off the floor already: never lose it, even a little over the limit
		"take":
			var i: int = cart.load_ids.rfind(id)
			if i >= 0:
				cart.load_ids.remove_at(i)
				loot.cart_to(from, "give", {"item": id})
		"lost":
			cart.load_ids.clear()
			cart.holder = 0
		"caught":
			if cart.holder == from:
				cart.holder = 0
				cart._mark(from)
			cart._confiscate(from)
			return
		"hitch", "unhitch":
			var on := op == "hitch"
			if loot.may_hitch(from, on, cart.global_position, cart.rotation.y, data, cart.holder, cart.hitched):
				var pos: Array = data["pos"]
				if not on:
					cart.hitched = false
					cart.room.match_hitch()
				cart.room.follow(data, Vector3(pos[0], pos[1], pos[2]), float(data["yaw"]))
				if on:
					cart.holder = 0
					cart.hitched = true
					cart.room.match_hitch()
				cart._mark(from)
			loot.cart_to(from, "answer", cart.entry())
		"hello":
			pass
		_:
			return
	cart._changed()

# A pose he cannot have moved it to. His hands and his hook are emptied and he is given my cart, or he would go on
# pushing one that is somewhere else, every pose after this one refused too.
static func _refuse(cart: CharacterBody3D, from: int, loot: Node) -> void:
	if cart.holder == from:
		cart.holder = 0
	if cart.hitched and loot.bike_rider() == from:
		cart.room.unhook()
	cart._mark(from)
	var no: Dictionary = cart.entry()
	no["refused"] = true
	loot.cart_to(from, "sync", no)
	cart._changed()

# The line to a rider is gone (net_loot_cart.gd): the cart comes off the hook and, as when it is taken off by hand,
# stands a little behind the bike, or nobody could get to its handle. Called after the bike has been stood (deferred).
static func rider_lost(cart: CharacterBody3D) -> void:
	if not cart.hitched:
		return
	var bike := cart.hitch as Node3D
	var back := float(load("res://scripts/bike_tow.gd").call("data")["unhitchBackM"])
	var to := cart.global_position - cart.global_basis.z * back
	var yaw := cart.rotation.y
	if bike != null:   # behind the bike as it stands here, which may be a step from where the cart was last heard of
		var ahead: Vector3 = bike.call("ahead")
		var hook: Vector3 = bike.call("middle") - ahead * float(load("res://scripts/bike_tow.gd").call("data")["hitchBackM"])
		var behind := hook - ahead * (back + CartDims.HANDLE_Z)
		if Vector2(behind.x - cart.global_position.x, behind.z - cart.global_position.z).length() < float(GameData.load_data("bike")["net"]["riderLostM"]):
			to = Vector3(behind.x, cart.global_position.y, behind.z)
			yaw = atan2(ahead.x, ahead.z)
	cart.room.unhook()
	if cart._clear(cart, to, yaw):
		cart.position = to
		cart.rotation.y = yaw
	cart._changed()
