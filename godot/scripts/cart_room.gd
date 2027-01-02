# The scrap cart in a room (#850, #1186): what one cart does about the others. Joining and leaving, the poses that go out, the
# hitch, and what the host says to a guest. What the host does with a friend's wish is cart_room_host.gd; the messages are
# net_loot_cart.gd. One per cart (scrap_cart.gd `room`), so that the cart itself reads as a cart that also works alone.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

var cart: CharacterBody3D    # scrap_cart.gd
var linked: Node = null      # the room I have told about myself (null = offline): see check
var borrowed := false        # guest: what I show is the room's cart, never into my save (until mine is back)
var wanted := false          # guest: I asked for the handle and wait for the host's yes (a late echo must not re-grab)
var unsent := false          # a move the others have not been sent yet
var _was_host := false
var _asks := 0               # guest: hitch wishes the host has not answered; what I did myself is newer than what he sends
var _waiting: CharacterBody3D = null   # guest: my player, let through me until the host answers (hold_off)
var _quiet_pose := 0.0       # seconds a pose has been waiting to go out
var _pose_left := 0.0

func _init(of_cart: CharacterBody3D) -> void:
	cart = of_cart

# ---- joining and leaving ----

# Looked at every frame: the room may open or close while the cart stands here.
func check() -> void:
	var loot: Node = cart._link()
	if loot == linked or not cart.is_in_group(cart.GROUP):
		return
	linked = loot
	if loot != null:
		join(loot)
	elif cart.place_id == NetLoot.HOME:
		_leave()

# I am in a room from now on. The host's cart is the room's; a guest lets go of his own and asks for that one.
func join(loot: Node) -> void:
	linked = loot
	_was_host = loot.is_host()
	_asks = 0
	if not loot.is_host():
		borrowed = true
		unhook()
		cart.release()
		wanted = false
		loot.cart = cart
		loot.cart_send("hello", {})
		return
	loot.cart = cart
	if cart.place_id == NetLoot.HOME and loot is NetLoot:
		if cart.holder == 0:
			cart.holder = int(loot.home["holder"])   # a friend may have it in his hands already
		cart.hitched = cart.hitched or bool(loot.home["hitched"])   # ... or on the bike
		keep_home(loot)

# The room closed. A guest's cart is his own again, as his own save has it; the host's stays.
func _leave() -> void:
	wanted = false
	_asks = 0
	if _was_host:
		if cart.holder != 1:
			cart.holder = 0
		return
	unhook()
	cart.release()   # still borrowed: the room's cart let go of here is not written down
	let_in()
	cart.holder = 0
	cart.last_pusher = 0
	unsent = false
	var mine: Dictionary = (cart._gs().state["cart"] as Dictionary).get(cart.place_id, {})
	if cart._valid(mine):
		cart._apply(mine)
	elif not cart._spot.is_empty():
		var p: Array = cart._spot["pos"]
		cart.position = Vector3(p[0], p[1], p[2])
		cart.rotation.y = deg_to_rad(float(cart._spot["yawDeg"]))
		cart.load_ids = []
		cart._show_load()
	cart._close_up()
	borrowed = false

# The cart leaves the tree: gone from the allotments with the handle, the room must not think I still push.
func exit() -> void:
	var loot: Node = cart._link()
	if loot == null or cart.place_id != NetLoot.HOME or cart.pusher == null or cart.finished:
		return
	if loot.is_host():
		cart.holder = 0
		keep_home(loot)
		loot.cart_broadcast(cart.entry())
	else:
		loot.cart_send("release", cart._pose())

func keep_home(loot: Node) -> void:
	if cart.place_id == NetLoot.HOME and loot is NetLoot:
		loot.home["holder"] = cart.holder
		loot.home["hitched"] = cart.hitched

# One physics tick.
func tick(delta: float) -> void:
	var loot: Node = cart._link()
	if loot != null and loot.is_host() and cart.holder > 1 and not loot.has_player(cart.holder):
		cart.holder = 0  # he left the room with it
		cart._changed()
	if unsent:
		_quiet_pose += delta
		if _quiet_pose > 1.0 / float(cart.cfg["netPosesPerSecond"]):
			flush_pose()

# ---- the poses ----

# The cart has moved under my hands or behind my bike: told at netPosesPerSecond.
func send_pose(delta: float) -> void:
	var loot: Node = cart._link()
	_pose_left -= delta
	_quiet_pose = 0.0
	unsent = loot != null
	if loot == null or _pose_left > 0.0:
		return
	_ship_pose(loot)

func _ship_pose(loot: Node) -> void:
	_pose_left = 1.0 / float(cart.cfg["netPosesPerSecond"])
	unsent = false
	if loot.is_host():
		loot.cart_broadcast(cart.entry())
	else:
		loot.cart_send("pose", cart._pose())
	cart._clank_news = false

# The last move since the last message goes out now (the cart has stopped, or I am getting off the bike).
func flush_pose() -> void:
	var loot: Node = cart._link()
	if unsent and loot != null:
		_ship_pose(loot)

# A friend pushes it and here is where to: the body goes there at once (guards, exit), the picture follows smoothly, and the
# wheels are heard from here. A jump of over 2 m (a late joiner) is not rolled.
func follow(e: Dictionary, pos: Vector3, yaw: float) -> void:
	var seen: Transform3D = cart.global_transform * cart._lag
	var from := cart.global_position
	cart.position = pos
	cart.rotation.y = yaw
	var went := Vector2(cart.global_position.x - from.x, cart.global_position.z - from.z).length()
	cart._lag = cart.global_transform.affine_inverse() * seen
	cart.slow = bool(e.get("slow", false))
	if bool(e.get("clank", false)):   # before the jump check: a tug (#1234) can set the cart over 2 m away and is heard
		cart._clank_news = true  # the host passes it on
		cart.sound.clank(cart.load_share())
	if went > 2.0:
		cart._close_up()
		return
	if went > 0.001:
		cart._ground_left -= went
		if cart.ground == "" or cart._ground_left <= 0.0:
			cart._ground_left = float(cart._noise["sampleM"])
			cart.ground = cart.ground_kind()
		cart.rolled.emit(went, cart.load_kg())
	cart._show_lag()

# ---- the hitch ----

# My bike.gd has hooked the cart on or taken it off (#1186). The host's own is already the truth; a guest asks him.
func tell_hitch(on: bool) -> void:
	var loot: Node = cart._link()
	if loot == null:
		return
	if loot.is_host():
		cart._changed()
		return
	_asks += 1
	loot.cart_send("hitch" if on else "unhitch", cart._pose())

# Somebody else's hitch: the link and the tow appear on my bike, or go, as the room says.
func match_hitch() -> void:
	if cart.hitched == (cart.hitch != null):
		return
	if cart.hitch != null:
		cart.hitch.get("tow").call("drop")
		return
	for bike: Node in cart.get_tree().get_nodes_in_group("ride_bike"):
		if (bike as Node3D).get_world_3d() == cart.get_world_3d() and bike.get("tow") == null:
			load("res://scripts/bike_tow.gd").call("adopt", bike, cart)
			return

# Off any hook, whatever the room said before.
func unhook() -> void:
	cart.hitched = false
	match_hitch()

func _i_tow() -> bool:
	return cart.hitch != null and cart.hitch.get("rider") != null

# Guest, just off the hook and waiting for the host's yes: I stand where the cart was a moment ago. Until physics has
# heard that it rolled back it must not shove me into the bike, or there is no room to take the handle.
func hold_off(body: CharacterBody3D) -> void:
	let_in()
	if body == null:
		return
	_waiting = body
	cart.add_collision_exception_with(body)
	body.add_collision_exception_with(cart)

func let_in() -> void:
	if _waiting != null and is_instance_valid(_waiting) and cart.pusher != _waiting:
		cart._free_player(_waiting)
	_waiting = null

# ---- guest: what the host says ----

func net_down(op: String, data: Dictionary) -> void:
	if op == "give":
		var id := String(data.get("item", ""))
		if not cart._gs().bag_add(id):
			cart._link().cart_send("add", {"item": id})
		return
	if op == "busy":
		wanted = false
		let_in()
		cart._busy()
		return
	if op == "answer":
		_asks = maxi(0, _asks - 1)
	elif op != "sync":
		return
	if not cart._valid(data):
		return
	if bool(data.get("refused", false)):   # the host will not have my pose: hands off, off the hook, his cart is the one
		unhook()
		cart.release()
		_asks = 0
	var who := int(data.get("holder", 0))
	var hooked := bool(data.get("hitched", false))
	# I drive (by hand or behind the bike), or a wish of mine is still on its way: only the load is news.
	if (cart.pusher != null and who == cart._my_id()) or (_i_tow() and hooked) or _asks > 0:
		cart.load_ids = (data["load"] as Array).duplicate()
		cart._show_load()
		return
	if not hooked:
		unhook()
	var p: Array = data["pos"]
	cart.load_ids = (data["load"] as Array).duplicate()
	cart._show_load()
	follow(data, Vector3(p[0], p[1], p[2]), float(data.get("yaw", 0.0)))
	cart.holder = who
	cart.hitched = hooked
	match_hitch()
	if who == cart._my_id() and wanted:
		wanted = false
		if not cart.grab(cart.get_tree().get_first_node_in_group("player") as Node3D):
			cart._link().cart_send("release", cart._pose())
		let_in()
