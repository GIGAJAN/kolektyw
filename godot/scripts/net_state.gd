# Shared cellar (#567, multiplayer stage M2), a child of the Net autoload ("Net/NetState"; RPCs need the same path on every peer).
# In a room the HOST's save is the cellar for everybody: money, metals, the stash, the elevator, upgrades, prices...
#   * A guest who joins gets the host's whole state (the welcome). His OWN state is set aside in _own, his own save file is
#     never written while he is a guest (GameState.net_guest), and everything comes back when he leaves the room.
#   * The logic files change GameState.state directly (stove, strip bench, scrapyard...), so there is no single "spend money"
#     function to hook. The one place every cellar action passes is GameState.save_game(): its on_commit hook calls flush()
#     (plus a 1 s timer). flush() compares the shared part of the state with the last agreed copy (_snap) and turns the
#     difference into small OPS: numbers = "add" (two players stripping cable at once: both results add up), a few = "max"
#     (day, elevator stage, upgrades), everything else = "set". A guest sends his ops to the host, the host applies them,
#     saves, and passes them on to the other guests; the host's own changes go out the same way.
#   * SPENDING (#1035): the HOST decides. A guest acts at once, but the host checks his whole message against the real
#     cellar (_refusal): enough money / metal / pieces, a one-off thing or level not yet bought, the elevator as he saw it. No =
#     nothing of it happens, he gets the host's cellar back, his later unanswered messages are put on top again, and he
#     reads why. Gains (cable, stripping) pass as before. One message is one action, as long as it ends in save_game().
#   * NOT shared: place, bag (each player's raid bag), confiscated (what guards took from that bag), health (each player's own wounds), raidOn (his own "a raid is on" mark, #1266), picked / dropped (the raid world: M3), minutes (the host's clock is
#     sent every few seconds and a guest never starts a new day himself, see world_clock.gd), policeDue (only the host's
#     window plays the militia raid; its confiscations then arrive as ops).
#   * The room's VEHICLE decides what a bag holds (#1303). When it takes less (on joining, a smaller one picked, the
#     last "yes", back from a raid) the surplus stays behind: the host's on his shelves, a guest's OWN pieces in the
#     wardrobe of _own, so in his own save; what he took off the host's shelves goes back there. Never on a raid.
# Offline (Net.online false) flush() returns at once and the game is exactly as before. Messages go guest -> host -> guests.
class_name NetState
extends Node

const Shop := preload("res://scripts/shop_logic.gd")
const PlacesScript := preload("res://scripts/places.gd")  # home_id
const Elevator := preload("res://scripts/elevator_logic.gd")
const Aftermath := preload("res://scripts/elevator_aftermath.gd")
const Market := preload("res://scripts/market_logic.gd")   # format_need ("10 kg")
const FilmAway := preload("res://scripts/elevator_ending_away.gd")
const GameData := preload("res://scripts/game_data.gd")
const VehicleLogic := preload("res://scripts/vehicle_logic.gd")
const Keep := preload("res://scripts/guest_keep.gd")        # what is a guest's own (#1038)

signal changed   # ops or a welcome arrived: screens that show money / stash may refresh
signal left_behind(text: String)  # the room's vehicle takes less and part of my bag stayed behind (#1210, #1303)
signal launch_started  # the elevator's lever was pulled in this room (#868): a player on the allotments plays the film there

const SKIP := ["place", "bag", "picked", "dropped", "confiscated", "health", "raidOn", "minutes", "policeDue", "lootDay", "nightCall", "radioKnows"]   # lootDay: the host's alone, sent with the welcome and the trip (#1101)
const MAX_PATHS := ["day", "elevator/stage", "elevator/launchDay", "elevator/heard", "elevator/heardDay", "upgrades", "sheds", "orders/nextId", "orders/offeredDay"]   # only ever go up
const CAP_PATHS := ["money", "metals", "inventory", "elevator/donated"]                         # never below 0 (a double spend)
const BOUGHT_LEVELS := ["upgrades", "sheds"]   # paid once per level: a level already there is not paid for again
const ID_LISTS := ["tools", "ownedVehicles"]   # lists of ids: sent as "add this id" / "remove this id", so two buyers don't overwrite each other
const FREE_DICTS := ["metals", "crafted", "prices", "priceHistory", "chemNotes", "elevator/donated"]   # dictionaries whose keys come and go
const MAX_OPS := 400                           # a guest's single message is never bigger than this (a host is not to be flooded)

var gs: Node                  # the GameState autoload (a test binds its own copy per side)
var autosave := true          # host: write his save soon after a guest changed it (tests turn it off)
var clock_every := 2.0        # seconds between the host's clock messages
var flush_every := 1.0

var _net: Node
var _snap := {}               # the last state both sides agree on (shared part, inventory as { item: count })
var _own := {}                # guest: his own state, set aside until he leaves
var _t_flush := 0.0
var _t_clock := 0.0
var _save_in := -1.0          # host: seconds until the next save (-1 = nothing to save)
var _sent: Array = []         # guest: my ops the host has not answered yet, oldest first (it answers each, in order)
var last_message := ""        # guest: why the host said no the last time (tests read it)
var last_left := ""           # the latest "it would not fit" line (tests read it)
var _borrowed := {}           # guest: id -> pieces of it in my bag that came off the host's shelves (#1303)

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	net.player_joined.connect(_on_joined)
	net.player_left.connect(func(id: int):
		if net.is_host:
			_server_film_done(id))
	net.left_room.connect(func(_r): _on_left())
	bind(net.get_node_or_null("/root/GameState"))

## Hooks flush() into the given GameState's save_game(). Tests give each side its own copy.
func bind(g: Node) -> void:
	if gs != null and gs.on_commit == flush:
		gs.on_commit = Callable()
	if gs != null and gs.ask_host_take == _ask_take:
		gs.ask_host_take = Callable()
	if gs != null and gs.put_aside == _put_aside:
		gs.put_aside = Callable()
	if gs != null and gs.state_replaced.is_connected(_on_replaced):
		gs.state_replaced.disconnect(_on_replaced)
	_bind_own(g)
	gs = g
	if gs != null:
		gs.on_commit = flush
		gs.ask_host_take = _ask_take
		gs.put_aside = _put_aside
		if not gs.state_replaced.is_connected(_on_replaced):
			gs.state_replaced.connect(_on_replaced)

func is_guest() -> bool:
	return gs != null and gs.net_guest

# ---- finding and sending changes ----

## Sends what changed since the last agreed copy. Called by GameState.save_game() and every second.
func flush() -> void:
	if _net == null or gs == null or not _net.online or not (_net.is_host or gs.net_guest):
		return
	keep_own()   # a guest's bag is on disk before the room hears that something left it: never in two places (#1038)
	var cur := _view(gs.state)
	if _snap.is_empty():
		_snap = cur
		return
	var ops: Array = []
	_diff_dict(_snap, cur, [], ops)
	var base := _elevator_of(_snap)   # the elevator as it was before this change: what a donation was aimed at
	_snap = cur
	if ops.is_empty():
		return
	if _net.is_host:
		for id in _net.players:
			if id != 1:
				_ops_down.rpc_id(id, ops)
	else:
		_sent.append(ops)
		_after.append([])
		_ops_up.rpc_id(1, ops, base)

static func _elevator_of(view: Dictionary) -> Dictionary:
	var e: Dictionary = view["elevator"]
	return {"stage": int(e["stage"]), "donated": (e["donated"] as Dictionary).duplicate()}

# The shared part of a state as plain nested dictionaries (the stash list becomes { item: count }).
func _view(state: Dictionary) -> Dictionary:
	var v := {}
	for k in state:
		if not (k in SKIP):
			var x: Variant = state[k]
			v[k] = x.duplicate(true) if (x is Array or x is Dictionary) else x
	var inv := {}
	for e in state.get("inventory", []):
		inv[String(e["item"])] = int(inv.get(String(e["item"]), 0)) + int(e["count"])
	v["inventory"] = inv
	return v

static func _num(x: Variant) -> bool:
	return typeof(x) == TYPE_INT or typeof(x) == TYPE_FLOAT

static func _all_strings(a: Array) -> bool:
	for x in a:
		if typeof(x) != TYPE_STRING:
			return false
	return true

static func _under(path: Array, list: Array) -> bool:
	var p := "/".join(PackedStringArray(path))
	for q in list:
		if p == q or p.begins_with(q + "/"):
			return true
	return false

func _diff_dict(old: Dictionary, new: Dictionary, path: Array, ops: Array) -> void:
	var keys := {}
	for k in old:
		keys[k] = true
	for k in new:
		keys[k] = true
	for k in keys:
		var p := path + [String(k)]
		var in_old := old.has(k)
		var in_new := new.has(k)
		var o: Variant = old.get(k)
		var n: Variant = new.get(k)
		if (o is Dictionary or n is Dictionary) and (o is Dictionary or not in_old) and (n is Dictionary or not in_new):
			_diff_dict(o if o is Dictionary else {}, n if n is Dictionary else {}, p, ops)
		elif p.size() == 1 and p[0] in ID_LISTS and o is Array and n is Array and _all_strings(o) and _all_strings(n):
			for id in n:
				if not (id in o):
					ops.append([p, "la", id])
			for id in o:
				if not (id in n):
					ops.append([p, "lr", id])
		elif (_num(o) or not in_old) and (_num(n) or not in_new) and (_num(o) or _num(n)):
			if _under(p, MAX_PATHS):
				if in_new and (not in_old or n > o):
					ops.append([p, "m", n])
			else:
				var d: Variant = (n if in_new else 0) - (o if in_old else 0)
				if absf(float(d)) > 1e-9:
					ops.append([p, "a", d])
		elif not in_new:
			ops.append([p, "d", null])
		elif not in_old or o != n:
			ops.append([p, "s", n.duplicate(true) if (n is Array or n is Dictionary) else n])

# ---- applying ops ----

# Writes ops into a dictionary tree: the agreed copy, or the real state (the stash list is handled apart).
func _apply_to(root: Dictionary, ops: Array) -> void:
	for op in ops:
		var path: Array = op[0]
		var cur: Dictionary = root
		var ok := true
		for i in path.size() - 1:
			if not (cur.get(path[i]) is Dictionary):
				if op[1] == "d":
					ok = false
					break
				cur[path[i]] = {}
			cur = cur[path[i]]
		if not ok:
			continue
		var key: String = path[path.size() - 1]
		match op[1]:
			"a":
				cur[key] = _added(cur.get(key), op[2], path)
				if _under(path, ["metals", "inventory"]) and float(cur[key]) < 1e-9:
					cur.erase(key)
			"m":
				var old: Variant = cur.get(key)
				if not _num(old) or op[2] > old:
					cur[key] = op[2]
			"s":
				var v: Variant = op[2]
				cur[key] = v.duplicate(true) if (v is Array or v is Dictionary) else v
			"d":
				cur.erase(key)
			"la":
				if not (cur.get(key) is Array):
					cur[key] = []
				if not (op[2] in cur[key]):
					cur[key].append(op[2])
			"lr":
				if cur.get(key) is Array:
					cur[key].erase(op[2])

func _added(old: Variant, delta: Variant, path: Array) -> Variant:
	var o: Variant = old if _num(old) else 0
	var r: Variant = o + delta
	if typeof(o) == TYPE_INT and absf(float(delta) - roundf(float(delta))) < 1e-9:
		r = int(roundf(float(r)))
	if _under(path, CAP_PATHS):
		r = maxf(float(r), 0.0) if typeof(r) == TYPE_FLOAT else maxi(int(r), 0)
	if path[0] == "heat":
		r = clampf(float(r), 0.0, 100.0)
	if path == ["karma", "value"]:   # two thefts add up, never past the floor (#1128)
		r = clampf(float(r), float(GameData.load_data("karma")["min"]), 0.0)
	return r

func _apply_remote(ops: Array) -> void:
	flush()   # my own unsent changes go out first, so _snap is current and nothing of mine is overwritten
	_write(ops)
	changed.emit()
	if ops.any(func(op: Array) -> bool: return op[0] == ["vehicle"]):
		gs.after_agreed(_friend_took_vehicle)   # not while a purchase of mine still waits for its answer (#1038)

# The room's vehicle carries less now: what no longer fits in MY bag stays at home too, as when I pick it myself (#1210).
func _friend_took_vehicle(_ok: bool, _why: String) -> void:
	fit_to_room()

# ---- the bag against the room's vehicle (#1303) ----

## Cuts my bag to what the room's vehicle takes and says so. `trip`: I am about to change places.
func fit_to_room(trip := false) -> void:
	var line := _fit_mine()
	if line != "":
		_tell_left(line, trip)

# Returns the line to say ("" = it all fits). Not on a joint raid or with one of my own open: nobody's bag shrinks on
# the way. `vehicle_id`: the one to fit, "" = the one my picture of the room has.
func _fit_mine(vehicle_id := "") -> String:
	if gs == null or (_raid() != null and _raid().in_raid()) or String(gs.state["raidOn"]) != "":
		return ""
	var note := VehicleLogic.fit_bag(gs, vehicle_id)
	if note == "":
		return ""
	gs.save_game()
	var id := vehicle_id if vehicle_id != "" else VehicleLogic.current_id(gs)
	return "Jedziecie: %s. %s" % [VehicleLogic.vehicles()[id]["name"], note]

# A line shown while a place changes is lost in the fade: then it waits with the note for the arrival.
func _tell_left(line: String, trip := false) -> void:
	last_left = line
	var places := get_node_or_null("/root/Places")
	if places != null and (trip or String(places.pending_note) != ""):
		places.pending_note = line if String(places.pending_note) == "" else "%s\n%s" % [places.pending_note, line]
	elif not left_behind.get_connections().is_empty():
		left_behind.emit(line)
	elif places != null and DisplayServer.get_name() != "headless":
		places.show_note(line, 4.0)

## Host, at the last "yes" (net_raid.gd): every bag is cut to the vehicle the room leaves with, before anybody counts as
## on a raid and whatever a guest's own unanswered pick still says.
func send_off() -> void:
	_fit_for_trip.rpc(VehicleLogic.current_id(gs))

@rpc("authority", "call_local", "reliable")
func _fit_for_trip(vehicle_id: String) -> void:
	if gs == null or not (_net.is_host or gs.net_guest):
		return
	var line := _fit_mine(vehicle_id)
	if line != "":
		_tell_left(line, true)

# vehicle_logic.fit_bag asks, before a piece leaves a guest's bag. True = it is in his own wardrobe now; false = it is
# the host's (off his shelves, or still waiting at the anvil, which takes it from bag or shelf later).
func _put_aside(id: String) -> bool:
	if _own.is_empty():
		return false
	if int(_borrowed.get(id, 0)) > 0:
		_borrowed[id] = int(_borrowed[id]) - 1
		return false
	var held: Array = gs.get_meta("bag_held", [])
	if held.count(id) >= (gs.state["bag"] as Array).count(id):
		return false
	Keep.shelve(_own, id)
	_written = {}   # the file must be written with it, even if the bag it lists does not change
	return true

# Puts ops into the real state and into the agreed copy.
func _write(ops: Array) -> void:
	var rest: Array = []
	for op in ops:
		var path: Array = op[0]
		if path[0] == "inventory" and path.size() == 2 and op[1] == "a":
			var n := int(op[2])
			if n > 0:
				gs.add_item(String(path[1]), n)
			else:
				gs.remove_item(String(path[1]), mini(-n, gs.count_item(String(path[1]))))
		elif path[0] != "inventory":
			rest.append(op)
	_apply_to(gs.state, rest)
	_apply_to(_snap, ops)

# ---- checking a guest's ops (the host only) ----

## The valid ops of a message, in order; everything else is dropped silently.
func clean_ops(ops: Variant) -> Array:
	var out: Array = []
	if not (ops is Array) or (ops as Array).size() > MAX_OPS:
		return out
	for op in ops:
		if _valid_op(op):
			out.append(op)
	return out

# Same type, with int and float counting as one; null (an empty slot like news/today) fits anything.
static func _same_type(a: Variant, b: Variant) -> bool:
	if a == null or b == null:
		return true
	if _num(a) and _num(b):
		return true
	return typeof(a) == typeof(b)

func _valid_op(op: Variant) -> bool:
	if not (op is Array) or (op as Array).size() != 3 or not (op[0] is Array) or typeof(op[1]) != TYPE_STRING:
		return false
	var path: Array = op[0]
	var kind: String = op[1]
	var v: Variant = op[2]
	if path.is_empty() or path.size() > 6 or not (kind in ["a", "s", "m", "d", "la", "lr"]):
		return false
	for k in path:
		if typeof(k) != TYPE_STRING or (k as String).is_empty() or (k as String).length() > 64:
			return false
	var top: String = path[0]
	if top in SKIP or not gs.state.has(top):
		return false
	if typeof(v) == TYPE_FLOAT and not is_finite(v):
		return false
	if top == "inventory":   # the stash is a list on the host, but ops speak { item: count }: only "add n pieces" makes sense
		return kind == "a" and path.size() == 2 and _num(v)
	# What is there now, to compare with (a missing branch is fine: it gets created)
	var cur: Variant = gs.state
	for i in path.size() - 1:
		var d: Dictionary = cur
		if not d.has(path[i]):
			cur = null
			break
		if not (d[path[i]] is Dictionary):
			return false
		cur = d[path[i]]
	var key: String = path[path.size() - 1]
	var has_old: bool = cur != null and (cur as Dictionary).has(key)
	var old: Variant = (cur as Dictionary)[key] if has_old else null
	if kind == "a":
		return _num(v) and (not has_old or _num(old))
	if kind == "m":
		return _num(v) and (not has_old or _num(old)) and not (_under(path, CAP_PATHS) and v < 0)
	if kind == "s":
		if has_old and not _same_type(old, v):
			return false
		return not (_num(v) and _under(path, CAP_PATHS) and v < 0)
	if kind == "d":
		return path.size() >= 2 and _under(path, FREE_DICTS)   # only entries of the loose lists (a metal used up...), never a fixed key like elevator/stage
	# "la" / "lr": one id in a list of ids
	return path.size() == 1 and top in ID_LISTS and typeof(v) == TYPE_STRING and (v as String).length() <= 64 \
		and (not has_old or old is Array)

@rpc("any_peer", "call_remote", "reliable")
func _ops_up(ops: Array, base: Dictionary = {}) -> void:
	if not _net.is_host or gs == null:
		return
	var from := multiplayer.get_remote_sender_id()
	if not _net.players.has(from):
		return
	ops = clean_ops(ops)   # a guest is not trusted: wrong ops are dropped before they touch the host's save
	var why := _refusal(ops, base)
	if not why.is_empty():   # refused whole: he gets my cellar back (money returned, no piece)
		flush()
		_refused_down.rpc_id(from, _shared_state(), why)
		return
	if not ops.is_empty():
		_apply_remote(ops)
		for id in _net.players:
			if id != 1 and id != from:
				_ops_down.rpc_id(id, ops)
		if autosave:
			_save_in = 3.0   # the host's file should hold the guests' work too
	_ack_down.rpc_id(from, _till())   # every message is answered, so he knows which of his are still on the way

# Why a guest's message must not happen ([text key], or ["noMetal", metal, kg short]; [] = fine), against my cellar now.
func _refusal(ops: Array, base: Dictionary) -> Array:
	var short_money := false
	var short_metal: Array = []
	for op: Array in ops:
		var path: Array = op[0]
		var top: String = path[0]
		if op[1] == "la" and (gs.state[top] as Array).has(op[2]):
			return ["lootTooSlow"]   # the one-off thing is bought already
		if op[1] == "m" and top in BOUGHT_LEVELS and int((gs.state[top] as Dictionary).get(path[-1], 0)) >= int(op[2]):
			return ["lootTooSlow"]
		if top == "cart_repaired" and gs.state[top]:
			return ["lootTooSlow"]   # a friend repaired the cart first (#852): he does not pay twice
		if top == "elevator" and path.size() > 1 and path[1] in ["stage", "donated"] and not _elevator_is(base):
			return ["lootTooSlow"]   # somebody else put something in (or finished the stage) since he looked
		if op[1] != "a" or float(op[2]) >= 0.0:
			continue
		if top == "inventory" and gs.count_item(String(path[1])) + int(op[2]) < 0:
			return ["lootTooSlow"]
		if top == "money" and path.size() == 1 and float(gs.state["money"]) + float(op[2]) < -1e-6:
			short_money = true
		if top == "metals" and path.size() == 2:
			var left := float(gs.state["metals"].get(path[1], 0.0)) + float(op[2])
			if left < -1e-6:
				short_metal = ["noMetal", String(path[1]), -left]
	if Shop.oversells(gs, ops):   # the kiosk's last piece
		return ["lootTooSlow"]
	return ["noMoney"] if short_money else short_metal

# Is the elevator still as the guest saw it (_elevator_of)?
func _elevator_is(base: Dictionary) -> bool:
	var mine := _elevator_of(gs.state)
	if base.is_empty() or int(base.get("stage", -1)) != int(mine["stage"]) or not base.get("donated") is Dictionary:
		return false
	var theirs: Dictionary = base["donated"]
	var keys: Dictionary = (mine["donated"] as Dictionary).merged(theirs)
	return keys.keys().all(func(k: Variant) -> bool: return absf(float(mine["donated"].get(k, 0.0)) - float(theirs.get(k, 0.0))) < 1e-6)

# The host's numbers that can never go below 0, sent with every "yes": a guest whose own spend was under way while other
# changes arrived may have been cut off at 0 in between.
func _till() -> Dictionary:
	var v := _view(gs.state)
	return {"money": v["money"], "metals": v["metals"], "inventory": v["inventory"], "donated": v["elevator"]["donated"],
		"vehicle": v["vehicle"]}   # two who pick at once: whoever reached the host last, for everybody (#1210)

@rpc("authority", "call_remote", "reliable")
func _ack_down(till: Dictionary) -> void:
	if gs == null or not gs.net_guest:
		return
	_sent.pop_front()
	var waiting: Array = _after.pop_front() if not _after.is_empty() else []
	flush()
	if _sent.is_empty():   # nothing of mine on the way: the host's numbers are the numbers
		var rode := String(gs.state["vehicle"])
		_set_till(till)
		if String(gs.state["vehicle"]) != rode:
			fit_to_room()
	_answered(waiting, true, "")

func _set_till(till: Dictionary) -> void:
	var before := _view(gs.state)
	gs.state["money"] = till["money"]
	gs.state["vehicle"] = till["vehicle"]
	gs.state["metals"] = (till["metals"] as Dictionary).duplicate()
	gs.state["elevator"]["donated"] = (till["donated"] as Dictionary).duplicate()
	var want: Dictionary = till["inventory"]
	for id: String in (before["inventory"] as Dictionary).merged(want).keys():
		var diff: int = int(want.get(id, 0)) - int(gs.count_item(id))
		if diff > 0:
			gs.add_item(id, diff)
		elif diff < 0:
			gs.remove_item(id, -diff)
	_snap = _view(gs.state)
	if _snap != before:
		changed.emit()

# The host said no to the oldest message of mine.
@rpc("authority", "call_remote", "reliable")
func _refused_down(st: Dictionary, why: Array) -> void:
	if gs == null or not gs.net_guest:
		return
	var rode := String(gs.state["vehicle"])
	flush()   # what I did meanwhile goes out, and is put back on top below
	_sent.pop_front()
	var waiting: Array = _after.pop_front() if not _after.is_empty() else []
	for k in st:
		if k == "minutes" or not (k in SKIP):   # my place, bag and what lies on my floor stay mine
			gs.state[k] = st[k]
	_snap = _view(gs.state)
	for ops: Array in _sent:
		_write(ops)
	_say(why)
	changed.emit()
	_answered(waiting, false, last_message)
	# A bigger vehicle turned down: what I packed for it meanwhile no longer fits (#1303).
	if _sent.is_empty() and String(gs.state["vehicle"]) != rode:
		fit_to_room()

# One plain line in the middle of the screen (as net_loot.gd's "too slow").
func _say(why: Array) -> void:
	var t: String = _net.text(String(why[0]))
	if why[0] == "noMetal":
		var of: Dictionary = GameData.load_data("net")["METAL_OF"]
		t = t % [Market.format_need(why[1], why[2]), of.get(why[1], why[1])]
	last_message = t
	var places := get_node_or_null("/root/Places")
	if places != null and places.has_method("show_note") and DisplayServer.get_name() != "headless":
		places.show_note(t, 3.0)

@rpc("authority", "call_remote", "reliable")
func _ops_down(ops: Array) -> void:
	if gs != null and gs.net_guest:
		_apply_remote(ops)

# ---- taking from the stash (#905) ----

# Two takes in one moment must not give two pieces: a guest only asks, and the host takes it off the shelf once.
func _ask_take(item_id: String) -> void:
	if _net != null and _net.online:
		_take_up.rpc_id(1, item_id)

@rpc("any_peer", "call_remote", "reliable")
func _take_up(item_id: String) -> void:
	if not _net.is_host or gs == null:
		return
	var from := multiplayer.get_remote_sender_id()
	if not _net.players.has(from) or not gs.can_take(item_id):
		return
	flush()
	if not gs.remove_item(item_id):
		return   # gone: the asker already has (or is about to get) the ops that emptied the shelf
	flush()   # the shelf goes out to everybody before the piece goes to the one who asked (same ordered channel)
	_take_down.rpc_id(from, item_id)
	changed.emit()
	if autosave:
		_save_in = 3.0

@rpc("authority", "call_remote", "reliable")
func _take_down(item_id: String) -> void:
	if gs == null or not gs.net_guest:
		return
	if not gs.bag_add(item_id):   # the bag filled up while I waited: back onto the shelf
		gs.add_item(item_id, 1)
		flush()
	else:
		_borrowed[item_id] = int(_borrowed.get(item_id, 0)) + 1
	changed.emit()

# ---- the finale (#868, #1037) ----

var film: Node              # the film this machine is playing (elevator_ending.gd puts itself here)
var film_on := false        # from the launch until EVERY player's film is over (the host says): a joint raid stands still
var _watching: Array = []   # host: who is still watching
var _watch_left := 0.0      # host: game seconds before he stops waiting for one who never answers
var _night_due := false     # host: the night has not passed yet (a joint raid is on: a dawn would end it)

## Either player's lever. The host decides, so two pulls in one instant are one launch.
func ask_launch() -> void:
	if _net == null or gs == null or not _net.online:
		return
	if _net.is_host:
		_host_launch()
	else:
		_launch_up.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _launch_up() -> void:
	if _net.is_host and gs != null and _net.players.has(multiplayer.get_remote_sender_id()):
		_host_launch()

func _host_launch() -> void:
	if Aftermath.launched(gs) or Elevator.stage_index(gs) < Elevator.stages().size():
		return
	Aftermath.mark(gs)
	flush()   # the flag reaches everybody before the start of the film
	_night_due = true
	_pass_night()
	_watching = _net.players.keys()   # those in the room now: who joins later gets no film
	var cfg: Dictionary = GameData.load_data("ending")
	_watch_left = float(cfg["room"]["extraS"])
	for p: Array in cfg["phases"]:
		_watch_left += float(p[1])
	for id in _net.players:
		if id != 1:
			_launch_down.rpc_id(id)
	_play_launch()
	if autosave:
		_save_in = 3.0

@rpc("authority", "call_remote", "reliable")
func _launch_down() -> void:
	_play_launch()

# Whoever stands on the allotments plays it there; anybody else in a copy of them, his own place left as it is.
func _play_launch() -> void:
	film_on = true
	film = null
	launch_started.emit()
	if film == null:
		FilmAway.start(self)

## On a joint raid, or waiting for it to end.
func in_raid() -> bool:
	return _net != null and _net.online and _net.raid != null and _net.raid.in_raid()

# The host: once, to the dawn. With a joint raid on it waits for the last one home (every raid place is night-only).
func _pass_night() -> void:
	if not _night_due or (_net.raid != null and _net.raid.raid_going()):
		return
	_night_due = false
	Aftermath.to_dawn(gs, get_node_or_null("/root/WorldClock"))
	flush()
	_t_clock = clock_every   # the hour goes out at once

## My film has reached its end.
func film_done() -> void:
	if _net == null or not _net.online:
		return
	if _net.is_host:
		_server_film_done(1)
	else:
		_film_done_up.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _film_done_up() -> void:
	if _net.is_host:
		_server_film_done(multiplayer.get_remote_sender_id())

# Also a player who left: nobody waits for him.
func _server_film_done(id: int) -> void:
	_watching.erase(id)
	if film_on and _watching.is_empty():
		_films_over.rpc()

@rpc("authority", "call_local", "reliable")
func _films_over() -> void:
	film_on = false

# ---- joining and leaving ----

func _on_joined(id: int, _info: Dictionary) -> void:
	if not _net.is_host or id == 1 or gs == null:
		return
	flush()   # the guests already inside hear about my latest changes first
	_send_welcome(id)

## The host's whole state to one guest (his place, bag, health, raid mark and policeDue stay his own).
func _send_welcome(id: int) -> void:
	_welcome.rpc_id(id, _shared_state())

func _shared_state() -> Dictionary:
	var st: Dictionary = gs.state.duplicate(true)
	for k in ["place", "bag", "confiscated", "health", "raidOn", "policeDue", "nightCall", "radioKnows"]:
		st.erase(k)
	return st

## The host started a new game or loaded a save while the room is open: the guests get the new cellar whole,
## because ops could never take it back down (day, stages and upgrades only go up) and the old diff must not be sent.
func _on_replaced() -> void:
	if _net == null or gs == null or not _net.online or not _net.is_host:
		return
	_snap = _view(gs.state)
	for id in _net.players:
		if id != 1:
			_send_welcome(id)

# The host's state arrives: keep mine aside and play in his cellar.
@rpc("authority", "call_remote", "reliable")
func _welcome(st: Dictionary) -> void:
	if gs == null or _net.is_host:
		return
	var was_guest: bool = gs.net_guest
	var quit_note := ""
	# Only the game's own connection: the side connections of a test share this GameState and walk nobody out of a raid.
	if not was_guest and is_inside_tree() and _net == get_node_or_null("/root/Net"):  # a NetState outside the tree (tests) has no /root
		quit_note = load("res://scripts/raid_run.gd").settle_quit(gs)  # joining walks out of my own raid (#1207)
		if quit_note != "":
			last_message = quit_note
			_net.raid.home_fn.call_deferred()
	if not was_guest:
		_own = gs.state.duplicate(true)   # a second welcome keeps the first backup
	var fresh: Dictionary = st.duplicate(true)
	# the first welcome: place and bag are the ones of my own save; a later welcome (the host started over): the ones I have now
	var mine: Dictionary = gs.state if was_guest else _own
	fresh["place"] = mine.get("place", PlacesScript.home_id)
	fresh["bag"] = mine.get("bag", [])
	fresh["confiscated"] = mine.get("confiscated", {})
	fresh["health"] = mine.get("health", {})
	fresh["raidOn"] = mine.get("raidOn", "")
	fresh["policeDue"] = false
	gs.state = fresh
	gs.net_guest = true
	_snap = _view(gs.state)
	_drop_sent()
	if not was_guest:   # my file holds what I walk in with, before anything can happen to it
		_kept = Keep.of(_own)
		_written = {}
		_heard_ms = 0
		_borrowed = {}
	keep_own()
	changed.emit()
	# Last: an unfinished raid of mine is paid from the full bag (above) before the surplus goes home (#1303).
	var line := _fit_mine()
	if quit_note == "":
		if line != "":
			_tell_left(line)
		return
	last_left = line
	var places := get_node_or_null("/root/Places")
	if places != null and DisplayServer.get_name() != "headless":
		places.show_note(quit_note if line == "" else "%s\n%s" % [quit_note, line], 6.0)

# Left the room, the host closed it, or the game is closing: my own cellar comes back. The place, the wounds and what
# guards took stay as they are now; the bag and the raid mark are what Keep.left_with says.
func _on_left() -> void:
	if gs != null and not gs.net_guest and _save_in >= 0.0:
		gs.save_game()   # host: a guest's work is still waiting for the 3 s timer, the room is closing now
	var was_guest := gs != null and not _own.is_empty()
	var mid_raid := was_guest and (_left_mid_raid or haul_open() or String(gs.state["raidOn"]) != "")
	var closing := _closing
	var by_host := _host_ended
	var caught := _caught_out
	_closing = false
	_left_mid_raid = false
	_host_ended = false
	_caught_out = false
	_heard_ms = 0
	_alarm.reset()
	if was_guest:
		var back: Dictionary = _own
		var left := Keep.left_with(_kept, gs.state, by_host, caught)
		back["place"] = PlacesScript.home_id if mid_raid else String(gs.state.get("place", PlacesScript.home_id))
		back["bag"] = left["bag"]
		back["raidOn"] = left["raidOn"]
		back["confiscated"] = (_kept if caught else gs.state).get("confiscated", {}).duplicate(true)
		back["health"] = gs.state.get("health", {})
		gs.state = back
	_own = {}
	_kept = {}
	_written = {}
	_borrowed = {}
	film_on = false   # the room is gone: nobody left to wait for
	_watching.clear()
	_night_due = false
	if gs != null:
		gs.net_guest = false
	_snap = {}
	_save_in = -1.0
	_drop_sent()
	if was_guest:
		gs.save_game()   # left, or the connection dropped: what he carries is written at once (#1038)
	# Closing: nothing more now, the next launch settles a mark that is still there (places.gd).
	if mid_raid and not closing:
		# The host's end is free (#1070). My own leaving pays like closing the game: "" when this raid is paid or over.
		_raid_cut(_net.text("raidHostGoneSeen" if caught else "raidHostGone") if by_host
				else String(load("res://scripts/raid_run.gd").settle_quit(gs)))
	changed.emit()

# The host's world clock: a guest's own clock only runs between these messages.
@rpc("authority", "call_remote", "unreliable")
func _clock(minutes: float, day: int) -> void:
	if gs != null and gs.net_guest:
		_heard_ms = Time.get_ticks_msec()
		gs.state["minutes"] = minutes
		if day > int(gs.state["day"]):
			gs.state["day"] = day

# A guest closes the window: his own cellar (and the bag he carries) must be written, not the host's one.
# (GameState's own close handler writes nothing while net_guest is on; _on_left restores and then writes.)
func _notification(what: int) -> void:
	if what == Node.NOTIFICATION_WM_CLOSE_REQUEST and gs != null and gs.net_guest:
		note_leaving("quit")
		_on_left()

# ---- the guest's own things, safe from a crash (#1038, guest_keep.gd) ----

var away_fn: Callable         # () -> bool: am I out on a raid (tests set it, one process has one Places)
var _kept := {}               # guest: bag, confiscated and wounds as he brought them (#1070 goes back to this)
var _written := {}            # guest: what his file holds now
var _heard_ms := 0            # guest: when the host's clock last came, real time; 0 = not heard yet
var _closing := false         # guest: the game itself is going, not just the room
var _after: Array = []        # guest: beside _sent, who waits to hear whether that message was accepted
var _left_mid_raid := false   # guest: the line went while my raid was still on
var _host_ended := false      # guest: it was the host's end of it that went (closed the room, or he is just gone)
var _caught_out := false      # guest: a guard had me then (#1070)
var _alarm := Keep.Alarm.new()

func is_away() -> bool:
	if away_fn.is_valid():
		return away_fn.call()
	var raid := _raid()
	if raid == null:
		return false
	if raid.raid_place != "":
		return true
	var places := get_node_or_null("/root/Places")
	return places != null and raid.is_raid_place(String(places.current))

# The room's raid (net_raid.gd); none where only the cellar sync stands on a bare Net (fall_health_test).
func _raid() -> Node:
	return _net.get("raid") as Node

# My joint raid is still on: what I picked up is not mine yet (it is once I am out, also while I wait for the others).
func haul_open() -> bool:
	var raid := _raid()
	return raid != null and raid.raid_place != "" and not raid.waiting and String(raid.raid_states.get(_net.my_id(), "")) == "inside"

## Net.leave() calls this first, before the raid and the room forget who I was. "quit" = the game is closing.
func note_leaving(reason := "") -> void:
	_closing = reason == "quit"
	_left_mid_raid = haul_open()
	# Only server_disconnected says "hostGone". A host silent too long counts the same: the line is dead already and
	# the game just has not given it up, so nothing he does now may cost him (#1266).
	_host_ended = reason == "hostGone" or host_silent()
	_caught_out = _left_mid_raid and _host_ended and _guard_had_me()

## A guest who has heard the host's clock and then nothing for a long while (real seconds).
func host_silent() -> bool:
	return _heard_ms > 0 and Time.get_ticks_msec() - _heard_ms > int(float(_keep_cfg()["hostSilentS"]) * 1000.0)

## Would "leave the room" cost a share of the bag now? The mailboxes warn first (net_lobby.gd).
func leaving_costs() -> bool:
	return gs != null and gs.net_guest and String(gs.state["raidOn"]) != "" and not host_silent()

# A guard had me a moment ago (#1070). At quit the nodes are out of the tree: then only the memory speaks.
func _guard_had_me() -> bool:
	var g := _guards()
	return g != null and (_alarm.seen_ago < float(_keep_cfg()["seenMemoryS"])
			or (g.is_inside_tree() and Keep.Alarm.hands_on(g, g._my_player())))

func _guards() -> NetGuards:
	return _net.get("guards_sync") as NetGuards

func _keep_cfg() -> Dictionary:
	return GameData.load_data("net")["GUEST_KEEP"]

func _watch_alarm(delta: float) -> void:
	var g := _guards()
	if g == null or not gs.net_guest or not haul_open():
		_alarm.reset()
		return
	_alarm.tick(delta, g, g._my_player(), float(_keep_cfg()["chaseNearM"]),
			float(GameData.load_data("net")["GUEST_SENSE"]["staleSeconds"]))

# Out of the room mid-raid, whatever he keeps: the raid ends here, at home. `line` = what he reads ("" = nothing).
func _raid_cut(line: String) -> void:
	get_tree().call_group("scrap_cart", "set", "finished", true)   # the cart's load is the room's: not into my save
	gs.bag_changed.emit()
	last_message = line
	var places := get_node_or_null("/root/Places")
	if line != "" and places != null and places.has_method("show_note") and DisplayServer.get_name() != "headless":
		places.show_note(last_message, 6.0)
	_net.raid.home_fn.call_deferred()   # deferred: not at all if the game is just closing

## Writes the guest's own save if it must change: the bag and the raid mark as they are now, so a killed or crashed
## game is settled at the next launch like a closed one (#1266). `_kept`: at home all of it, on a raid what left the bag.
func keep_own() -> void:
	if gs == null or _own.is_empty() or not gs.net_guest:
		return
	for id: String in _borrowed:   # what left the bag is no longer counted as borrowed
		_borrowed[id] = mini(int(_borrowed[id]), (gs.state["bag"] as Array).count(id))
	var out: bool = is_away() and not (_raid() != null and _raid().waiting)   # out and waiting: the haul is in
	_kept = Keep.away(_kept, gs.state) if out else Keep.of(gs.state)
	var gone := host_silent()   # then the file says what a vanished host would leave: a killed frozen game pays nothing
	var held := Keep.left_with(_kept, gs.state, gone, gone and haul_open() and _guard_had_me())
	held["confiscated"] = _kept["confiscated"].duplicate(true)
	held["health"] = _kept["health"].duplicate(true)
	if held == _written:
		return
	_written = held
	gs.write_save(Keep.file_of(_own, held))

func _bind_own(g: Node) -> void:
	if gs != null and gs.bag_changed.is_connected(keep_own):
		gs.bag_changed.disconnect(keep_own)
	if gs != null and gs.when_agreed == _when_agreed:
		gs.when_agreed = Callable()
	if g != null:
		g.bag_changed.connect(keep_own)
		g.when_agreed = _when_agreed

# GameState.after_agreed(): hang on the last message that is still unanswered.
func _when_agreed(done: Callable) -> void:
	if _after.is_empty():
		done.call(true, "")
	else:
		(_after[-1] as Array).append(done)

func _answered(waiting: Array, ok: bool, why: String) -> void:
	for done: Callable in waiting:
		if done.is_valid():
			done.call(ok, why)

# No answer will come any more (left the room, the host started over): none of those count as paid.
func _drop_sent() -> void:
	var all := _after
	_after = []
	_sent.clear()
	for waiting: Array in all:
		_answered(waiting, false, "")

func _process(delta: float) -> void:
	if _net == null or gs == null or not _net.online:
		return
	_t_flush += delta
	if _t_flush >= flush_every:
		_t_flush = 0.0
		flush()
	if not _net.is_host:
		_watch_alarm(delta)
		return
	if film_on:
		_watch_left -= delta
		if _watch_left <= 0.0:
			_watching.clear()
			_films_over.rpc()
	_pass_night()
	_t_clock += delta
	if _t_clock >= clock_every:
		_t_clock = 0.0
		for id in _net.players:
			if id != 1:
				_clock.rpc_id(id, float(gs.state["minutes"]), int(gs.state["day"]))
	if _save_in >= 0.0:
		_save_in -= delta
		if _save_in < 0.0:
			gs.save_game()
