# Shared doors in a joint raid, a child of the Net autoload ("Net/NetDoors"; RPCs need the same path on every peer).
# A player asks the HOST, the host tells everybody (himself too), so all see the same doors and the host's guards are blocked and
# warned by all of them. A guest who arrives later gets the doors that have moved. Messages go guest -> host -> everybody.
# Offline, or outside a joint raid, shared() is null and depot6_doors.gd moves the doors itself.
class_name NetDoors
extends Node

const MAX_DOORS := 500

var _net: Node
var _here: Node = null  # the doors of the place I am in (depot6_doors.gd or a fake in the test)
var _moved := {}        # host only: door number -> 0 shut, +1 / -1 open; since the start of this raid

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS

## The NetDoors to use, or null for "offline". Tests give the doors node their own `net_doors`.
static func shared(node: Node) -> NetDoors:
	var own: Variant = node.get("net_doors")
	if own != null:
		return own as NetDoors
	var net := node.get_node_or_null("/root/Net")
	if net == null or not net.online or net.doors == null or net.raid == null or net.raid.raid_place != String(node.get("place_id")):
		return null
	return net.doors as NetDoors

## The doors of the raid place are built: a guest asks how they stand now.
func arrived(doors: Node) -> void:
	_here = doors
	if _net.is_host:
		for i in _moved:
			doors.apply(i, _moved[i], true, false, true)
	else:
		_ask_all.rpc_id(1)

## A player (this computer's) uses door i.
func ask(doors: Node, i: int, to: int, quiet: bool) -> void:
	_here = doors
	if _net.is_host:
		_decide(i, to, quiet, true)
	else:
		_ask.rpc_id(1, i, to, quiet)

## The host's guard opens a door; on a guest's computer nothing happens (his guards are copies).
func host_set(doors: Node, i: int, to: int, quiet: bool) -> void:
	_here = doors
	if _net.is_host:
		_decide(i, to, quiet, false)

func _decide(i: int, to: int, quiet: bool, heard: bool) -> void:
	_moved[i] = to
	_show(i, to, quiet, heard)
	for id in _net.players:
		if id != 1:
			_tell.rpc_id(id, i, to, quiet)

func _show(i: int, to: int, quiet: bool, heard: bool, instant := false) -> void:
	if _here != null and is_instance_valid(_here) and _here.is_inside_tree():
		_here.apply(i, to, quiet, heard, instant)

static func _valid(i: int, to: int) -> bool:
	return i >= 0 and i < MAX_DOORS and to >= -1 and to <= 1

func _in_raid(id: int) -> bool:
	return _net.is_host and _net.players.has(id) and _net.raid != null and _net.raid.raid_place != ""

@rpc("any_peer", "call_remote", "reliable")
func _ask(i: int, to: int, quiet: bool) -> void:
	if _in_raid(multiplayer.get_remote_sender_id()) and _valid(i, to):
		_decide(i, to, quiet, true)

@rpc("any_peer", "call_remote", "reliable")
func _ask_all() -> void:
	var id := multiplayer.get_remote_sender_id()
	if _in_raid(id):
		_tell_all.rpc_id(id, _moved)

@rpc("authority", "call_remote", "reliable")
func _tell(i: int, to: int, quiet: bool) -> void:
	if _valid(i, to):
		_show(i, to, quiet, false)

@rpc("authority", "call_remote", "reliable")
func _tell_all(moved: Dictionary) -> void:
	for i in moved:
		if i is int and moved[i] is int and _valid(i, moved[i]):
			_show(i, moved[i], true, false, true)

func _process(_delta: float) -> void:
	if not _moved.is_empty() and (_net.raid == null or _net.raid.raid_place == ""):
		_moved.clear()  # the next raid starts with the doors as they were built
