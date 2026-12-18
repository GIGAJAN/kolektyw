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

var spawner_fn: Callable   # (place_id: String) -> the PickupSpawner of the building I am in (null = none); tests replace it
var last_message := ""     # the latest "too slow" note (tests read it)

var _net: Node
var _items := {}           # "place|spot" -> the floor node (pickup_item.gd / cable_run.gd) so the answers find it
var _taken := {}           # host only: "place|spot" -> id of the player who got it this raid
var _pending := {}         # keys I asked for and have no answer to yet: one piece at a time keeps the bag check honest
var _uid_n := 0

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	spawner_fn = _default_spawner
	net.left_room.connect(func(_r): _reset())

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
	if not get_node("/root/GameState").bag_fits(item_id):
		return false
	if not _pending.is_empty():
		return true   # still waiting for the last answer
	register(node)
	var place_id := String(node.get("place_id"))
	var spot_id := String(node.get("spot_id"))
	var dropped := bool(node.get("dropped"))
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

func _server_take(id: int, place_id: String, spot_id: String, dropped: bool) -> void:
	if not _net.players.has(id):
		return
	var k := key_of(place_id, spot_id)
	var gs := get_node("/root/GameState")
	# Taken this raid, or (a spot from the building's list) already picked in the host's world: not any more.
	var ok: bool = not _taken.has(k) and (dropped or id == 1 or not gs.is_picked(place_id, spot_id))
	if ok:
		_taken[k] = id
	_answer(id, place_id, spot_id, dropped, ok)
	if not ok:
		return
	for other in _net.players:
		if other != id:
			_answer(other, place_id, spot_id, dropped, false)   # for the others it is simply gone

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
	if node == null or not is_instance_valid(node):
		if not ok:
			_forget(place_id, spot_id, dropped)   # not on my floor: keep my save in line anyway
		return
	if ok:
		node.call("net_take")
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

# ---- 2. dropping ----

## A piece of mine is about to be thrown on the floor: give it an id nobody else in the room has. Changes the entry
## in place (it is the very dictionary in my save's "dropped" list, so picking it up again finds it).
func claim_uid(entry: Dictionary) -> void:
	_uid_n += 1
	entry["uid"] = "n%d_%d" % [_net.my_id(), _uid_n]

## Tells the room about my drop (the entry already has its unique id).
func announce_drop(place_id: String, entry: Dictionary) -> void:
	if _net.is_host:
		_relay_drop(1, place_id, entry)
	else:
		_drop_up.rpc_id(1, place_id, entry)

@rpc("any_peer", "call_remote", "reliable")
func _drop_up(place_id: String, entry: Dictionary) -> void:
	if _net.is_host and _net.players.has(multiplayer.get_remote_sender_id()):
		_relay_drop(multiplayer.get_remote_sender_id(), place_id, entry)

func _relay_drop(from: int, place_id: String, entry: Dictionary) -> void:
	if not _valid_entry(entry):
		return
	if from != 1:
		_show_drop(place_id, entry)
	for other in _net.players:
		if other != from and other != 1:
			_drop_down.rpc_id(other, place_id, entry)

@rpc("authority", "call_remote", "reliable")
func _drop_down(place_id: String, entry: Dictionary) -> void:
	if _valid_entry(entry):
		_show_drop(place_id, entry)

static func _valid_entry(entry: Dictionary) -> bool:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var pos: Variant = entry.get("pos")
	return entry.has("uid") and entry.has("item") and items.has(String(entry["item"])) \
			and pos is Array and (pos as Array).size() == 3

# A friend's drop lands on my floor and in my save (so picking it up clears it from both).
func _show_drop(place_id: String, entry: Dictionary) -> void:
	var gs := get_node("/root/GameState")
	var d: Dictionary = gs.state["dropped"]
	if not d.has(place_id):
		d[place_id] = []
	(d[place_id] as Array).append(entry)
	var spawner: Node = spawner_fn.call(place_id)
	if spawner != null:
		spawner.spawn_dropped(entry, false)

func _default_spawner(place_id: String) -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var sp := scene.get_node_or_null("Pickups")
	if sp == null:   # a place without floor items yet (as bag_window.gd does)
		sp = PickupSpawnerScript.new()
		sp.name = "Pickups"
		sp.place_id = place_id
		scene.add_child(sp)
	return sp

func _process(_delta: float) -> void:
	# A new raid starts with a clean list of what was taken.
	if _net != null and _net.is_host and not _taken.is_empty() and _net.raid != null and _net.raid.raid_place == "":
		_taken.clear()

func _reset() -> void:
	_taken.clear()
	_pending.clear()
