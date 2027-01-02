# The shared scrap cart's half of NetLoot (#850, #1186): the messages and the host's checks. net_loot.gd extends this, so the
# node ("Net/NetLoot") and the names of the @rpc functions are what they were: both machines must agree on them.
# The host's cart is the truth: guests send wishes (cart_room_host.gd net_op), the host answers with the whole cart
# (cart_room.gd net_down). The same goes for the cart at home on the allotments (#1186): one cart for the room. Every message
# carries the place of the cart it is about. While the host is not on the allotments there is no cart node of his there: he
# answers from his save (net_cart_away.gd).
extends Node

const GameData := preload("res://scripts/game_data.gd")
const CartDims := preload("res://scripts/cart_dims.gd")
const Away := preload("res://scripts/net_cart_away.gd")

const HOME := Away.HOME

var _net: Node
var cart: Node   # the cart in my scene (set by it)
var home := {"holder": 0, "hitched": false}   # host: what of the home cart is not in the save, kept while he is elsewhere

func my_id() -> int:
	return _net.my_id()

func has_player(id: int) -> bool:
	return _net.players.has(id)

# Is a friend still on the raid I am leaving?
func others_inside() -> bool:
	var raid: Node = _net.raid
	return raid != null and raid.raid_states.keys().any(func(id: int) -> bool:
		return id != my_id() and _net.players.has(id) and raid.raid_states[id] == "inside")

# Host: the cart's load came home; everybody who was on the raid reads what was on it.
func cart_home(ids: Array) -> void:
	for other in _net.players:
		if other != 1:
			_cart_down.rpc_id(other, "home", {"items": ids})
	_tell_home.call_deferred(ids)   # after the host's own "what you brought" note is set

# On the waiting screen or fading home the line joins the note shown on arrival, otherwise it is shown now.
func _tell_home(ids: Array) -> void:
	var places := get_node_or_null("/root/Places")
	if places != null:
		load("res://scripts/raid_run.gd").cart_note(places, ids, places.fading or _net.raid.raid_place != "")

func cart_send(op: String, data: Dictionary) -> void:
	_cart_up.rpc_id(1, op, _placed(data))

func cart_to(id: int, op: String, data: Dictionary) -> void:
	_cart_down.rpc_id(id, op, _placed(data))

func cart_broadcast(entry: Dictionary) -> void:
	var out := _placed(entry)
	for other in _net.players:
		if other != 1:
			_cart_down.rpc_id(other, "sync", out)

func _placed(data: Dictionary) -> Dictionary:
	if data.has("place") or not is_instance_valid(cart):
		return data
	var out := data.duplicate()
	out["place"] = cart.place_id
	return out

@rpc("any_peer", "call_remote", "reliable")
func _cart_up(op: String, data: Variant) -> void:
	var from := multiplayer.get_remote_sender_id()
	if not (_net.is_host and _net.players.has(from) and data is Dictionary):
		return
	var place := String((data as Dictionary).get("place", ""))
	if is_instance_valid(cart) and (place == "" or cart.place_id == place):
		cart.net_op(from, op, data)
	elif place == HOME:
		Away.op(self, from, op, data)

@rpc("authority", "call_remote", "reliable")
func _cart_down(op: String, data: Variant) -> void:
	if data is Dictionary and op == "home":
		_tell_home(data["items"])
	elif data is Dictionary and is_instance_valid(cart) and String((data as Dictionary).get("place", cart.place_id)) == cart.place_id:
		cart.net_down(op, data)

# Host: a friend's line is gone. (This runs before net_bike.gd frees the bike: it was connected first, net.gd.)
func _cart_let_go(id: int) -> void:
	if int(home["holder"]) == id:
		home["holder"] = 0
	if bike_rider() == id:   # he was towing: the cart comes off the hook and stands just behind the bike
		var was := bool(home["hitched"])
		home["hitched"] = false
		if is_instance_valid(cart) and cart.place_id == HOME:   # not a raid's cart: that one is not on the bike
			cart.rider_lost.call_deferred()
		elif was:
			Away.roll_back(self)

## Who rides the room's bike (net_bike.gd), 0 = nobody.
func bike_rider() -> int:
	return 0 if _net.bike == null else int(_net.bike.rider)

static func sane_pose(data: Dictionary) -> bool:
	var number := func(c: Variant) -> bool: return (c is float or c is int) and is_finite(float(c))
	var pos: Variant = data.get("pos")
	return pos is Array and (pos as Array).size() == 3 and (pos as Array).all(number) and number.call(data.get("yaw"))

## Host: is `data` a pose the one who holds or tows the cart can have moved it to from `at`, the last one accepted?
## Not further than netMaxStepM (cart.json), and at home not past the fence (data/plots/site.json).
static func near_pose(data: Dictionary, at: Vector3, place: String) -> bool:
	if not sane_pose(data):
		return false
	var pos: Array = data["pos"]
	var to := Vector3(pos[0], pos[1], pos[2])
	if to.distance_to(at) > float(GameData.load_data("cart")["CART"]["netMaxStepM"]):
		return false
	if place != HOME:
		return true
	var half: Array = GameData.load_data("plots/site")["fence"]["half"]
	return absf(to.x) <= float(half[0]) and absf(to.z) <= float(half[1])

## Host: may player `from` hook the cart on (`on`) or take it off? By the host's own data: who holds it, who rides, where
## the bike stands. `at`, `yaw`: the cart as the host has it; `data`: where the asker says it is afterwards.
func may_hitch(from: int, on: bool, at: Vector3, yaw: float, data: Dictionary, holder: int, hitched: bool) -> bool:
	if hitched == on or (holder != 0 and holder != from) or bike_rider() != 0 or not sane_pose(data):
		return false
	var tow: Dictionary = GameData.load_data("bike")["TOW"]
	var spare: Dictionary = GameData.load_data("bike")["net"]
	var pos: Array = data["pos"]
	var to := Vector3(pos[0], pos[1], pos[2])
	if absf(to.y - at.y) > float(GameData.load_data("cart")["CART"]["netMaxStepM"]):
		return false
	if not on:
		return _flat(at, to) <= float(tow["unhitchBackM"]) + float(spare["unhitchSpareM"])
	var bike: NetBike = _net.bike
	if bike == null or not bike.known:
		return false   # I do not know where the bike is, so not how near the cart he is either
	var reach := float(tow["hitchReachM"]) + float(spare["hitchSpareM"])
	var ahead := Basis(Vector3.UP, bike.yaw) * Vector3.RIGHT
	var hook: Vector3 = bike.spot - ahead * float(tow["hitchBackM"])
	var handle := at + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, CartDims.HANDLE_Z)
	var handle_after := to + Basis(Vector3.UP, float(data["yaw"])) * Vector3(0.0, 0.0, CartDims.HANDLE_Z)
	return minf(_flat(handle, hook), _flat(handle, bike.spot)) <= reach and _flat(handle_after, hook) <= float(spare["hitchedGapM"])

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
