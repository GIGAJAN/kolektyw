# Shared loot in a joint raid (#568, M3), a child of the Net autoload ("Net/NetLoot"; RPCs need the same path on every peer).
# Online, inside a joint raid (net_raid.gd raid_place != ""), the building is one world:
#   1. Taking a piece (pickup_item.gd, cable_run.gd): the player asks the HOST; the first request wins. The winner gets
#      the piece into his own bag (the bag stays his own), everybody else loses it from the floor (and the loser of a
#      race hears "ktos byl szybszy"). The host remembers what was taken in this raid.
#   2. Dropping a piece from the bag (pickup_spawner.gd spawn_dropped): it appears for everybody at the same spot.
#      Each drop gets an id that is unique in the room (the save's own "d1", "d2" would clash between two bags).
# Messages go guest -> host -> everybody, never guest to guest. Offline (or outside a joint raid) shared() is null and
# the pickups behave exactly as before. Tests set net_loot on a pickup or call ask() / announce_drop() directly.
class_name NetLoot
extends Node

const GameData := preload("res://scripts/game_data.gd")
const PickupSpawnerScript := preload("res://scripts/pickup_spawner.gd")
const LootRoll := preload("res://scripts/loot_roll.gd")

var spawner_fn: Callable   # (place_id: String) -> the PickupSpawner for drops in the building I am in (null = none); tests replace it
var respawn_fn: Callable   # (place_id: String, spot_id: String) -> put a spot of the building's list back on my floor; tests replace it
var player_fn: Callable    # (place_id: String) -> my own player in that building (null = I am not there); tests replace it
var last_message := ""     # the latest "too slow" note (tests read it)

var _net: Node
var _items := {}           # "place|spot" -> the floor node (pickup_item.gd / cable_run.gd) so the answers find it
var _levers := {}          # host only: "place|box" -> false = the main switch of that electrical box is down this raid (#847)
var _lever_nodes := {}     # "place|box" -> the box on my floor (fuse_box.gd)
var _taken := {}           # host only: "place|spot" -> id of the player who got it this raid
var _holds := {}           # host only: "place|box" -> id of the player under that car (#1035, catalytic_car.gd)
var _grants := {}          # host only: "place|spot" -> {t, item, entry}: what was handed out (to give it back if the winner loses it)
var _pending := {}         # keys I asked for and have no answer to yet: one piece at a time keeps the bag check honest
var _uid_n := -1           # -1 = not scanned yet (see claim_uid)
const GRANT_WINDOW_MS := 1000
var _salt := ""            # short random part per launch, so a restarted host never repeats an old id

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	spawner_fn = _default_spawner
	respawn_fn = _default_respawn
	player_fn = _default_player
	_salt = "%04x" % (randi() & 0xFFFF)
	net.left_room.connect(func(_r):
		_reset()
		home = {"holder": 0, "hitched": false})
	net.player_left.connect(_on_player_left)

## The NetLoot a floor piece must use, or null when it should behave as offline (no room, not in a joint raid).
## A piece may carry its own `net_loot` (tests); otherwise the Net autoload's.
static func shared(node: Node) -> NetLoot:
	var own: Variant = node.get("net_loot")
	if own != null:
		return own as NetLoot
	var net := node.get_node_or_null("/root/Net")
	if net == null or not net.online or net.loot == null or net.raid == null or net.raid.raid_place == "":
		return null
	return net.loot as NetLoot

func is_host() -> bool:
	return _net.is_host

static func key_of(place_id: String, spot_id: String) -> String:
	return place_id + "|" + spot_id

## A floor piece announces itself so the answers can find it. Called by the piece in _ready.
func register(node: Node) -> void:
	var k := key_of(String(node.get("place_id")), String(node.get("spot_id")))
	_items[k] = node
	node.tree_exited.connect(func():
		if _items.get(k) == node:
			_items.erase(k))

# ---- 1. taking ----

## The player pressed E on a piece. True = the request is on its way (the caller does nothing more; the answer
## calls net_take() or net_gone() on the piece). False = the bag would not hold it: the caller plays its usual refusal.
func ask(node: Node) -> bool:
	var item_id := String(node.get("item_id"))
	var near: Node = load("res://scripts/scrap_cart.gd").reachable(node)
	if not get_node("/root/GameState").bag_fits(item_id) and not (near != null and near.has_room(item_id)):
		return false
	if not _pending.is_empty():
		return true   # still waiting for the last answer
	register(node)
	var place_id := String(node.get("place_id"))
	var spot_id := String(node.get("spot_id"))
	var dropped := bool(node.get("dropped"))   # only a hint for my own answer: the host works it out himself
	_pending[key_of(place_id, spot_id)] = true
	if _net.is_host:
		_server_take(1, place_id, spot_id, dropped)
	else:
		_take.rpc_id(1, place_id, spot_id, dropped)
	return true

@rpc("any_peer", "call_remote", "reliable")
func _take(place_id: String, spot_id: String, dropped: bool) -> void:
	if _net.is_host:
		_server_take(multiplayer.get_remote_sender_id(), place_id, spot_id, dropped)

func _server_take(id: int, place_id: String, spot_id: String, claimed_dropped: bool) -> void:
	if not _net.players.has(id):
		return
	var k := key_of(place_id, spot_id)
	var gs := get_node("/root/GameState")
	# Whether it is a drop and what it is comes from the host's own world, never from what the guest says.
	var entry := _find_drop(gs, place_id, spot_id)
	var is_drop := not entry.is_empty()
	var item := String(entry.get("item", "")) if is_drop else _spot_item(place_id, spot_id)
	# Taken this raid, or (a spot from the building's list) already picked in the host's world: not any more.
	var ok: bool = _net.raid != null and _net.raid.raid_place == place_id and item != "" and not _taken.has(k) \
			and (is_drop or id == 1 or not gs.is_picked(place_id, spot_id))
	if ok:
		_taken[k] = id
		_grants[k] = {"t": Time.get_ticks_msec(), "item": item, "entry": entry}
	var flag: bool = is_drop if ok else claimed_dropped
	_answer(id, place_id, spot_id, flag, ok)
	if not ok:
		return
	for other in _net.players:
		if other != id:
			_answer(other, place_id, spot_id, flag, false)   # for the others it is simply gone

# A copy of my save's drop with this id ({} = none).
func _find_drop(gs: Node, place_id: String, uid: String) -> Dictionary:
	for e in gs.dropped_in(place_id):
		if String(e.get("uid", "")) == uid:
			return (e as Dictionary).duplicate(true)
	return {}

# The item lying at a spot of a building's list (pickups.json, depot 6 roll and stones); "" = no such spot.
static func _spot_item(place_id: String, spot_id: String) -> String:
	if place_id == "depot":
		var rolled := LootRoll.item_at(spot_id)  # depot 6: what the standing roll put there (#1101)
		if rolled != "":
			return rolled
	for file in ["pickups", "depot6/stones", "pgr/loot"]:
		for p in GameData.load_data(file).get(place_id, []):
			if String(p["id"]) == spot_id:
				return String(p["item"])
	return ""

# One answer to one player: ok = "yours", otherwise "gone". The host's own is handled at once.
func _answer(id: int, place_id: String, spot_id: String, dropped: bool, ok: bool) -> void:
	if id == 1:
		_on_answer(place_id, spot_id, dropped, ok)
	else:
		_answer_rpc.rpc_id(id, place_id, spot_id, dropped, ok)

@rpc("authority", "call_remote", "reliable")
func _answer_rpc(place_id: String, spot_id: String, dropped: bool, ok: bool) -> void:
	_on_answer(place_id, spot_id, dropped, ok)

func _on_answer(place_id: String, spot_id: String, dropped: bool, ok: bool) -> void:
	var k := key_of(place_id, spot_id)
	var node: Node = _items.get(k)
	var asked := _pending.erase(k)   # "gone" for a piece I asked for = I lost the race; for a bystander there is nothing to say
	if node == null or not is_instance_valid(node) or node.is_queued_for_deletion():
		if ok:
			_give_back_to_host(place_id, spot_id)   # it is mine but there is nothing here to take
		else:
			_forget(place_id, spot_id, dropped)   # not on my floor: keep my save in line anyway
		return
	if ok:
		# net_take() says false when the bag did not take it after all: the piece must not vanish for everybody.
		if node.call("net_take") == false:
			_give_back_to_host(place_id, spot_id)
	else:
		node.call("net_gone")
		if asked:
			_note("lootTooSlow")

# What the world looks like now in my save: the piece is gone for good.
func _forget(place_id: String, spot_id: String, dropped: bool) -> void:
	var gs := get_node("/root/GameState")
	if dropped:
		gs.remove_dropped(place_id, spot_id)
	else:
		gs.mark_picked(place_id, spot_id)

func _note(key: String) -> void:
	var t: String = _net.text(key)
	last_message = t
	var places := get_node_or_null("/root/Places")
	if places != null and places.has_method("show_note") and DisplayServer.get_name() != "headless":
		places.show_note(t, 3.0)

# ---- 1b. the main switch of an electrical box (#847, fuse_box.gd) ----
# Not a piece anybody takes: just up or down, one for the whole room. The host keeps it for the raid and tells everybody.

func register_lever(box: Node) -> void:
	var place_id := String(box.get("place_id"))
	var box_id := String(box.get("box_id"))
	var k := key_of(place_id, box_id)
	_lever_nodes[k] = box
	box.tree_exited.connect(func():
		if _lever_nodes.get(k) == box:
			_lever_nodes.erase(k))
	if not _net.is_host:
		_ask_lever.rpc_id(1, place_id, box_id)   # it may have been thrown before my floor was built
	elif _levers.has(k):
		box.call("set_live", _levers[k])

func set_lever(box: Node, on: bool) -> void:
	var place_id := String(box.get("place_id"))
	var box_id := String(box.get("box_id"))
	if _net.is_host:
		_server_lever(1, place_id, box_id, on)
	else:
		_lever_up.rpc_id(1, place_id, box_id, on)

@rpc("any_peer", "call_remote", "reliable")
func _lever_up(place_id: String, box_id: String, on: bool) -> void:
	if _net.is_host:
		_server_lever(multiplayer.get_remote_sender_id(), place_id, box_id, on)

@rpc("any_peer", "call_remote", "reliable")
func _ask_lever(place_id: String, box_id: String) -> void:
	var k := key_of(place_id, box_id)
	var from := multiplayer.get_remote_sender_id()
	if _net.is_host and _net.players.has(from) and _levers.has(k):
		_lever_down.rpc_id(from, place_id, box_id, _levers[k])

func _server_lever(id: int, place_id: String, box_id: String, on: bool) -> void:
	var known := (GameData.load_data("depot6/boxes")["BOXES"] as Array).any(func(b: Dictionary) -> bool: return b["id"] == box_id) or box_id == "water_valve" or box_id.begins_with("cat_") or box_id.begins_with("lid_")  # depot6_water_valve.gd (#1125); catalytic_car.gd's "taken" / "cut" flags (#862), manhole.gd's "open" (#1128)
	if not _net.players.has(id) or _net.raid == null or _net.raid.raid_place != place_id or not known:
		return
	# A car's two flags are claims, and the host decides them (#1035): one person under a car, one cut of it.
	var car := box_id.begins_with("cat_")
	var k := key_of(place_id, box_id)
	if car and box_id.ends_with("_taken"):
		if on:   # letting go: only the one who holds it (not one who was turned away)
			if _holds.get(k, -1) != id:
				return
			_holds.erase(k)
		elif _holds.get(k, id) != id:
			_answer_claim(id, place_id, box_id, false)
			return
		else:
			_holds[k] = id
	var cut := (car and box_id.ends_with("_cut") or box_id.begins_with("lid_") and box_id.ends_with("_open")) and not on
	if cut and not _levers.get(k, true):
		_answer_claim(id, place_id, box_id, false)
		return
	_set_for_all(place_id, box_id, on)
	if cut:
		_answer_claim(id, place_id, box_id, true)

func _set_for_all(place_id: String, box_id: String, on: bool) -> void:
	_levers[key_of(place_id, box_id)] = on
	_on_lever(place_id, box_id, on)
	for other in _net.players:
		if other != 1:
			_lever_down.rpc_id(other, place_id, box_id, on)

# Yes or no to whoever asked (after the flags went out, on the same ordered channel).
func _answer_claim(id: int, place_id: String, box_id: String, ok: bool) -> void:
	if id == 1:
		_on_claim(place_id, box_id, ok)
	else:
		_claim_down.rpc_id(id, place_id, box_id, ok)

@rpc("authority", "call_remote", "reliable")
func _claim_down(place_id: String, box_id: String, ok: bool) -> void:
	_on_claim(place_id, box_id, ok)

func _on_claim(place_id: String, box_id: String, ok: bool) -> void:
	if not ok:
		_note("lootTooSlow")
	var box: Node = _lever_nodes.get(key_of(place_id, box_id))
	if box != null and is_instance_valid(box) and box.has_method("answer"):
		box.call("answer", ok)

@rpc("authority", "call_remote", "reliable")
func _lever_down(place_id: String, box_id: String, on: bool) -> void:
	_on_lever(place_id, box_id, on)

func _on_lever(place_id: String, box_id: String, on: bool) -> void:
	var box: Node = _lever_nodes.get(key_of(place_id, box_id))
	if box != null and is_instance_valid(box):
		box.call("set_live", on)

# ---- 2. dropping ----

## A piece of mine is about to be thrown on the floor: give it an id nobody else in the room has: "n<my id>_<launch>_<n>".
## The host's id is always 1 and his drops are saved, so the counter starts above the highest saved one of mine.
## Changes the entry in place (it is the very dictionary in my save's "dropped" list, so picking it up again finds it).
func claim_uid(entry: Dictionary) -> void:
	var prefix := "n%d_" % _net.my_id()
	if _uid_n < 0:
		_uid_n = 0
		for list in (get_node("/root/GameState").state["dropped"] as Dictionary).values():
			for e in list:
				var uid := String(e.get("uid", ""))
				if uid.begins_with(prefix):
					_uid_n = maxi(_uid_n, int(uid.get_slice("_", uid.get_slice_count("_") - 1)))
	_uid_n += 1
	entry["uid"] = "%s%s_%d" % [prefix, _salt, _uid_n]

## Tells the room about my drop (the entry already has its unique id).
func announce_drop(place_id: String, entry: Dictionary) -> void:
	if _net.is_host:
		_relay_drop(1, place_id, entry)
	else:
		_drop_up.rpc_id(1, place_id, entry)

@rpc("any_peer", "call_remote", "reliable")
func _drop_up(place_id: String, entry: Variant) -> void:
	if not _net.is_host:
		return
	var from := multiplayer.get_remote_sender_id()
	if _net.players.has(from) and _valid_drop(from, place_id, entry):
		_relay_drop(from, place_id, _clean(entry))

# A guest's drop must be a new piece with a number of his own, in the building the raid is in.
func _valid_drop(from: int, place_id: String, entry: Variant) -> bool:
	if not entry is Dictionary or not _valid_entry(entry):
		return false
	var uid: Variant = (entry as Dictionary)["uid"]
	return uid is String and (uid as String).begins_with("n%d_" % from) and (uid as String).length() <= 40 \
			and _net.raid != null and _net.raid.raid_place == place_id \
			and _find_drop(get_node("/root/GameState"), place_id, uid).is_empty()

# Only the three known fields travel on (nothing extra a guest tucked in).
static func _clean(entry: Dictionary) -> Dictionary:
	var pos: Array = entry["pos"]
	return {"uid": String(entry["uid"]), "item": String(entry["item"]), "pos": [float(pos[0]), float(pos[1]), float(pos[2])]}

func _relay_drop(from: int, place_id: String, entry: Dictionary) -> void:
	if not _valid_entry(entry):
		return
	if from != 1:
		_show_drop(place_id, entry)
	for other in _net.players:
		if other != from and other != 1:
			_drop_down.rpc_id(other, place_id, entry)

@rpc("authority", "call_remote", "reliable")
func _drop_down(place_id: String, entry: Variant) -> void:
	if entry is Dictionary and _valid_entry(entry):
		_show_drop(place_id, entry)

static func _valid_entry(entry: Dictionary) -> bool:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var pos: Variant = entry.get("pos")
	if not (entry.get("uid") is String and entry.get("item") is String and items.has(entry["item"]) \
			and pos is Array and (pos as Array).size() == 3):
		return false
	for c in pos:
		if not (c is float or c is int) or not is_finite(float(c)):
			return false
	return true

# A friend's drop lands in my save always, and on my floor only when I am standing in that building.
func _show_drop(place_id: String, entry: Dictionary) -> void:
	var gs := get_node("/root/GameState")
	# The spawner first: a fresh one puts my saved drops out in its _ready, and this one must not be there twice.
	var spawner: Node = spawner_fn.call(place_id)
	var d: Dictionary = gs.state["dropped"]
	if not d.has(place_id):
		d[place_id] = []
	if _find_drop(gs, place_id, String(entry["uid"])).is_empty():
		(d[place_id] as Array).append(entry)
	if spawner != null:
		spawner.spawn_dropped(entry, false)

func _here(place_id: String) -> bool:
	var places := get_node_or_null("/root/Places")
	return places != null and String(places.get("current")) == place_id

func _default_spawner(place_id: String) -> Node:
	var scene := get_tree().current_scene
	if scene == null or not _here(place_id):   # never a spawner of the raid's building inside another place
		return null
	var sp := scene.get_node_or_null("Pickups")
	if sp == null:   # a place without floor items yet (as bag_window.gd does)
		sp = PickupSpawnerScript.new()
		sp.name = "Pickups"
		sp.place_id = place_id
		scene.add_child(sp)
	return sp

# ---- 3. giving back ----
# A grant can come to nothing: the winner's piece is already gone from his floor, his bag refuses it, or he drops out
# of the room at that moment. Then the host clears it and the piece lies there again for everybody.

func _give_back_to_host(place_id: String, spot_id: String) -> void:
	if _net.is_host:
		_server_give_back(1, place_id, spot_id)
	else:
		_give_back.rpc_id(1, place_id, spot_id)

@rpc("any_peer", "call_remote", "reliable")
func _give_back(place_id: String, spot_id: String) -> void:
	if _net.is_host:
		_server_give_back(multiplayer.get_remote_sender_id(), place_id, spot_id)

func _server_give_back(id: int, place_id: String, spot_id: String) -> void:
	var k := key_of(place_id, spot_id)
	if _taken.get(k, -1) == id:   # only the one who was given it can give it back
		_release(place_id, spot_id)

# The piece is free again: forget the grant and put it back on every floor (the host's own save and floor too).
func _release(place_id: String, spot_id: String) -> void:
	var k := key_of(place_id, spot_id)
	var entry: Dictionary = (_grants.get(k, {}) as Dictionary).get("entry", {})
	_taken.erase(k)
	_grants.erase(k)
	_on_respawn(place_id, spot_id, entry)
	for other in _net.players:
		if other != 1:
			_respawn_rpc.rpc_id(other, place_id, spot_id, entry)

@rpc("authority", "call_remote", "reliable")
func _respawn_rpc(place_id: String, spot_id: String, entry: Variant) -> void:
	if entry is Dictionary and (entry.is_empty() or _valid_entry(entry)):
		_on_respawn(place_id, spot_id, entry)

# entry = {} for a spot of the building's list, otherwise the dropped piece itself.
func _on_respawn(place_id: String, spot_id: String, entry: Dictionary) -> void:
	var gs := get_node("/root/GameState")
	var live: Node = _items.get(key_of(place_id, spot_id))
	var on_floor: bool = live != null and is_instance_valid(live) and not live.is_queued_for_deletion()
	if entry.is_empty():
		var picked: Array = (gs.state["picked"] as Dictionary).get(place_id, [])
		picked.erase(spot_id)
		if not on_floor:
			respawn_fn.call(place_id, spot_id)
		return
	var spawner: Node = spawner_fn.call(place_id) if not on_floor else null   # before the save changes (see _show_drop)
	var d: Dictionary = gs.state["dropped"]
	if not d.has(place_id):
		d[place_id] = []
	if _find_drop(gs, place_id, String(entry["uid"])).is_empty():
		(d[place_id] as Array).append(entry)
	if spawner != null:
		spawner.spawn_dropped(entry, false)

func _default_respawn(place_id: String, spot_id: String) -> void:
	var scene := get_tree().current_scene
	if scene == null or not _here(place_id):
		return
	for ch in scene.get_children():
		if ch.has_method("respawn_spot") and ch.get("place_id") == place_id and ch.respawn_spot(spot_id):
			return

# A friend left right after being given a piece: it was probably lost on the way (the 1 s window is the host's guess).
func _on_player_left(id: int) -> void:
	if not _net.is_host:
		return
	_cart_let_go(id)
	for k: String in _holds.keys():   # the car he was under is free again (the scrap cart frees itself, scrap_cart.gd)
		if _holds[k] == id:
			_holds.erase(k)
			var at := k.split("|")
			_set_for_all(at[0], at[1], true)
	var now := Time.get_ticks_msec()
	for k in _taken.keys():
		if _taken[k] == id and now - int((_grants.get(k, {}) as Dictionary).get("t", 0)) < GRANT_WINDOW_MS:
			var parts := String(k).split("|")
			_release(parts[0], parts[1])

func _process(_delta: float) -> void:
	# A new raid starts with a clean list of what was taken.
	if _net != null and _net.is_host and not (_taken.is_empty() and _levers.is_empty()) and _net.raid != null and _net.raid.raid_place == "":
		_levers.clear()
		_holds.clear()
		_taken.clear()
		_grants.clear()

# ---- 4. the scrap cart (#850) ----
# The host's cart is the truth: guests send wishes (scrap_cart.gd net_op), the host answers with the whole cart (net_down).
# The same goes for the cart at home on the allotments (#1186): one cart for the room. Every message carries the place of the
# cart it is about. While the host is not on the allotments there is no cart node of his there: he answers from his save.

const HOME := "plots"   # the allotments: the only place outside a raid with a shared cart
const CartDims := preload("res://scripts/cart_dims.gd")

var cart: Node   # the cart in my scene (set by it)
var home := {"holder": 0, "hitched": false}   # host: what of the home cart is not in the save, kept while he is elsewhere

## The NetLoot the cart of `place_id` must use, or null for "behave as offline". A test gives the cart its own `net_loot`
## (or something that only looks like one).
static func for_cart(node: Node, place_id: String) -> Node:
	var own: Variant = node.get("net_loot")
	if own != null:
		return null if place_id == HOME and own is NetLoot and not (own as NetLoot)._net.online else own as Node
	if place_id != HOME:
		return shared(node)
	var net := node.get_node_or_null("/root/Net")
	if net == null or not net.online or net.loot == null:
		return null
	return net.loot as NetLoot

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
		_away_op(from, op, data)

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
			_away_roll_back()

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

# Host, not on the allotments himself: the same wishes (scrap_cart.gd net_op) worked on the cart as it is in his save.
func _away_op(from: int, op: String, data: Dictionary) -> void:
	var gs: Node = _net.state_sync.gs
	if not bool(gs.state["cart_repaired"]):
		return
	var e: Dictionary = ((gs.state["cart"] as Dictionary).get(HOME, {}) as Dictionary).duplicate(true)
	if e.is_empty():   # never moved: where the wreck stood (cart.json)
		var wreck: Dictionary = GameData.load_data("cart")["WRECK"]
		e = {"pos": [wreck["at"][0], 0.0, wreck["at"][1]], "yaw": deg_to_rad(float(wreck["yawDeg"])), "load": []}
	var holder := int(home["holder"])
	var id := String(data.get("item", ""))
	match op:
		"grab":
			if bool(home["hitched"]) or (holder != 0 and holder != from):
				cart_to(from, "busy", {"place": HOME})
				return
			holder = from
		"release", "pose":
			if holder != from and not (op == "pose" and bool(home["hitched"]) and bike_rider() == from):
				return
			var last: Array = e["pos"]
			if near_pose(data, Vector3(last[0], last[1], last[2]), HOME):
				_away_pose(e, data)
			else:   # as scrap_cart.gd _refuse
				holder = 0 if holder == from else holder
				if bike_rider() == from:
					home["hitched"] = false
				var no := e.duplicate(true)
				no.merge({"holder": holder, "hitched": home["hitched"], "place": HOME, "refused": true})
				cart_to(from, "sync", no)
			if op == "release":
				holder = 0
		"add":
			if (GameData.load_data("items")["ITEMS"] as Dictionary).has(id):
				(e["load"] as Array).append(id)
		"take":
			var i := (e["load"] as Array).rfind(id)
			if i >= 0:
				(e["load"] as Array).remove_at(i)
				cart_to(from, "give", {"item": id, "place": HOME})
		"lost", "caught":
			if op == "lost" or holder == from:
				(e["load"] as Array).clear()
				holder = 0
		"hitch", "unhitch":
			var was: Array = e["pos"]
			var on := op == "hitch"
			if may_hitch(from, on, Vector3(was[0], was[1], was[2]), float(e["yaw"]), data, holder, bool(home["hitched"])):
				_away_pose(e, data)
				home["hitched"] = on
				holder = 0 if on else holder
			var answer := e.duplicate(true)
			answer.merge({"holder": holder, "hitched": home["hitched"], "place": HOME})
			cart_to(from, "answer", answer)
		"hello":
			pass
		_:
			return
	home["holder"] = holder
	(gs.state["cart"] as Dictionary)[HOME] = e
	_away_tell(e)

func _away_roll_back() -> void:
	var e: Dictionary = (_net.state_sync.gs.state["cart"] as Dictionary).get(HOME, {})
	if e.is_empty():
		return
	var back := float(GameData.load_data("bike")["TOW"]["unhitchBackM"])
	var p: Array = e["pos"]
	var to := Vector3(p[0], p[1], p[2]) - Basis(Vector3.UP, float(e["yaw"])) * Vector3(0.0, 0.0, back)
	e["pos"] = [to.x, to.y, to.z]
	_away_tell(e)   # or a friend still there would go on seeing it on the hook, where it was

# Host away: the home cart as his save now has it, to everybody.
func _away_tell(e: Dictionary) -> void:
	var out := e.duplicate(true)
	out.merge({"holder": int(home["holder"]), "hitched": bool(home["hitched"]), "place": HOME})
	cart_broadcast(out)

func _away_pose(e: Dictionary, data: Dictionary) -> void:
	if sane_pose(data):
		e["pos"] = (data["pos"] as Array).duplicate()
		e["yaw"] = float(data["yaw"])

# ---- 5. thrown things (#759, thrown_stone.gd) ----
# The flight is plain maths, so only its beginning travels: kind, start, velocity, where the thrower stood, seed. Everybody flies
# a copy of his own. Guards and the dog act only on the host, so the host's copy carries the consequences, whoever threw. A copy
# with meta "from" is a friend's: it takes nothing from a bag and leaves no can behind (the thrower's does, as a drop).

## My thing has just left my hand (throwing.gd).
func send_throw(thing: ThrownStone, from: Vector3) -> void:
	var place_id: String = _net.raid.raid_place
	var start: Vector3 = thing.get_meta("start")
	if _net.is_host:
		_relay_throw(1, place_id, thing.what, start, thing.velocity, from, thing.flight_seed)
	else:
		_throw_up.rpc_id(1, place_id, thing.what, start, thing.velocity, from, thing.flight_seed)

@rpc("any_peer", "call_remote", "reliable")
func _throw_up(place_id: String, what: String, start: Vector3, velocity: Vector3, from: Vector3, flight_seed: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if _net.is_host and _net.players.has(id) and _net.raid != null and _net.raid.raid_place == place_id \
			and what in Throwing.ids() and start.is_finite() and from.is_finite() and velocity.is_finite() and velocity.length() < 80.0:
		_relay_throw(id, place_id, what, start, velocity, from, flight_seed)

func _relay_throw(id: int, place_id: String, what: String, start: Vector3, velocity: Vector3, from: Vector3, flight_seed: int) -> void:
	if id != 1:
		_fly_copy(place_id, what, start, velocity, from, flight_seed)
	for other in _net.players:
		if other != id and other != 1:
			_throw_down.rpc_id(other, place_id, what, start, velocity, from, flight_seed)

@rpc("authority", "call_remote", "reliable")
func _throw_down(place_id: String, what: String, start: Vector3, velocity: Vector3, from: Vector3, flight_seed: int) -> void:
	_fly_copy(place_id, what, start, velocity, from, flight_seed)

func _fly_copy(place_id: String, what: String, start: Vector3, velocity: Vector3, from: Vector3, flight_seed: int) -> void:
	var player := player_fn.call(place_id) as CollisionObject3D
	if player == null:
		return
	var thing := Throwing.body_of(what)
	thing.velocity = velocity
	thing.flight_seed = flight_seed
	thing.exclude = [player.get_rid()]   # as on his side, where my figure does not stop it
	thing.set_meta("start", start)
	thing.set_meta("from", from)
	player.get_parent().add_child(thing)
	thing.global_position = start
	thing.reset_physics_interpolation()

func _default_player(place_id: String) -> Node:
	return get_tree().get_first_node_in_group("player") if _here(place_id) else null

func _reset() -> void:
	_levers.clear()
	_holds.clear()
	_taken.clear()
	_grants.clear()
	_pending.clear()
