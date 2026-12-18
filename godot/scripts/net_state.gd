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
#   * NOT shared: place, bag (each player's raid bag), picked / dropped (the raid world: M3), minutes (the host's clock is
#     sent every few seconds and a guest never starts a new day himself, see world_clock.gd), policeDue (only the host's
#     window plays the militia raid; its confiscations then arrive as ops).
# Offline (Net.online false) flush() returns at once and the game is exactly as before. Messages go guest -> host -> guests.
class_name NetState
extends Node

signal changed   # ops or a welcome arrived: screens that show money / stash may refresh

const SKIP := ["place", "bag", "picked", "dropped", "minutes", "policeDue"]
const MAX_PATHS := ["day", "elevator/stage", "upgrades", "orders/nextId", "orders/offeredDay"]   # only ever go up
const CAP_PATHS := ["money", "metals", "inventory", "elevator/donated"]                         # never below 0 (a double spend)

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

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	net.player_joined.connect(_on_joined)
	net.left_room.connect(func(_r): _on_left())
	bind(net.get_node_or_null("/root/GameState"))

## Hooks flush() into the given GameState's save_game(). Tests give each side its own copy.
func bind(g: Node) -> void:
	if gs != null and gs.on_commit == flush:
		gs.on_commit = Callable()
	gs = g
	if gs != null:
		gs.on_commit = flush

func is_guest() -> bool:
	return gs != null and gs.net_guest

# ---- finding and sending changes ----

## Sends what changed since the last agreed copy. Called by GameState.save_game() and every second.
func flush() -> void:
	if _net == null or gs == null or not _net.online or not (_net.is_host or gs.net_guest):
		return
	var cur := _view(gs.state)
	if _snap.is_empty():
		_snap = cur
		return
	var ops: Array = []
	_diff_dict(_snap, cur, [], ops)
	_snap = cur
	if ops.is_empty():
		return
	if _net.is_host:
		for id in _net.players:
			if id != 1:
				_ops_down.rpc_id(id, ops)
	else:
		_ops_up.rpc_id(1, ops)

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

func _added(old: Variant, delta: Variant, path: Array) -> Variant:
	var o: Variant = old if _num(old) else 0
	var r: Variant = o + delta
	if typeof(o) == TYPE_INT and absf(float(delta) - roundf(float(delta))) < 1e-9:
		r = int(roundf(float(r)))
	if _under(path, CAP_PATHS):
		r = maxf(float(r), 0.0) if typeof(r) == TYPE_FLOAT else maxi(int(r), 0)
	if path[0] == "heat":
		r = clampf(float(r), 0.0, 100.0)
	return r

func _apply_remote(ops: Array) -> void:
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
	changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _ops_up(ops: Array) -> void:
	if not _net.is_host or gs == null:
		return
	var from := multiplayer.get_remote_sender_id()
	if not _net.players.has(from):
		return
	_apply_remote(ops)
	for id in _net.players:
		if id != 1 and id != from:
			_ops_down.rpc_id(id, ops)
	if autosave:
		_save_in = 3.0   # the host's file should hold the guests' work too

@rpc("authority", "call_remote", "reliable")
func _ops_down(ops: Array) -> void:
	if gs != null and gs.net_guest:
		_apply_remote(ops)

# ---- joining and leaving ----

func _on_joined(id: int, _info: Dictionary) -> void:
	if not _net.is_host or id == 1 or gs == null:
		return
	flush()   # the guests already inside hear about my latest changes first
	var st: Dictionary = gs.state.duplicate(true)
	for k in ["place", "bag", "policeDue"]:
		st.erase(k)
	_welcome.rpc_id(id, st)

# The host's state arrives: keep mine aside and play in his cellar.
@rpc("authority", "call_remote", "reliable")
func _welcome(st: Dictionary) -> void:
	if gs == null or _net.is_host:
		return
	if not gs.net_guest:
		_own = gs.state.duplicate(true)   # a second welcome keeps the first backup
	var fresh: Dictionary = st.duplicate(true)
	fresh["place"] = _own.get("place", gs.state.get("place", "cellar"))
	fresh["bag"] = _own.get("bag", [])
	fresh["policeDue"] = false
	gs.state = fresh
	gs.net_guest = true
	_snap = _view(gs.state)
	changed.emit()

# Left the room (or the host closed it): my own cellar comes back; the raid bag and the place stay as they are now.
func _on_left() -> void:
	if gs != null and not _own.is_empty():
		var back: Dictionary = _own
		back["place"] = gs.state.get("place", back.get("place", "cellar"))
		back["bag"] = gs.state.get("bag", [])
		gs.state = back
	_own = {}
	if gs != null:
		gs.net_guest = false
	_snap = {}
	_save_in = -1.0
	changed.emit()

# The host's world clock: a guest's own clock only runs between these messages.
@rpc("authority", "call_remote", "unreliable")
func _clock(minutes: float, day: int) -> void:
	if gs != null and gs.net_guest:
		gs.state["minutes"] = minutes
		if day > int(gs.state["day"]):
			gs.state["day"] = day

func _process(delta: float) -> void:
	if _net == null or gs == null or not _net.online:
		return
	_t_flush += delta
	if _t_flush >= flush_every:
		_t_flush = 0.0
		flush()
	if not _net.is_host:
		return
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
