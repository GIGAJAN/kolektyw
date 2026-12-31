# The one folding bike in a room (#1186), a child of the Net autoload ("Net/NetBike"; RPCs need the same path on every peer).
# The HOST keeps who rides it and where it stands; a player who gets on or off tells the host, the host tells everybody.
# Every computer keeps the host's last word here, also while it is in another place, and hands it to the bike of the
# place (bike_remote.gd) when that is built. Messages go guest -> host -> everybody: _mount (a wish), _seat (the host's
# word, also the answer to a late arrival and to the one of two who pressed E at once and lost), _off (where it was left).
class_name NetBike
extends Node

const GameData := preload("res://scripts/game_data.gd")
const QUARTER := PI / 2.0    # the bike's model points +X while its rider looks -Z (ride_bike.gd)
const FAR := 10000.0         # metres: a guest's numbers further out than this are not a place

var rider := 0               # who rides it (a player id), 0 = nobody: the host's last word
var spot := Vector3.ZERO     # where it stands, or (ridden) where its rider last was
var yaw := 0.0               # ... and the way the bike's model points there
var known := false           # false: nothing has been said about it in this room, each sees the bike as his place built it

var _net: Node
var _here: Node = null       # the bike of the place I am in (bike_remote.gd)
var _ride_place := ""        # host: the place a guest rides in; a pose from elsewhere means he has left the bike behind
var _figures := {}           # host: guest id -> [place, pos] of his last pose: where he can be getting on from
var _since := 0.0            # host: seconds since `spot` was last taken from somebody
var _borrowed := false       # guest: the room has had its say about the bike, so on leaving it goes back where mine was

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	net.player_joined.connect(_on_joined)
	net.player_left.connect(_on_left)
	net.pose_received.connect(_on_pose)
	net.left_room.connect(_on_left_room)

func _process(delta: float) -> void:
	_since += delta

## The NetBike to use, or null for "offline". Tests give the bike its own `net_bike`.
static func shared(node: Node) -> NetBike:
	var own: Variant = node.get("net_bike")
	if own != null:
		return own as NetBike if (own as NetBike).online() else null
	var net := node.get_node_or_null("/root/Net")
	if net == null or not net.online or net.bike == null:
		return null
	return net.bike as NetBike

func online() -> bool:
	return _net.online

func my_id() -> int:
	return _net.my_id()

## The figure of player `id` on this computer, or null.
func avatar(id: int) -> NetAvatar:
	return _net.get_node("NetView").avatars.get(id) as NetAvatar

## The bike of a place is built, or I have just got into a room with it standing in front of me.
func arrived(here: Node) -> void:
	_here = here
	if not known and _net.is_host:   # the host's bike is where it is, for a friend who joins from now on
		var stands: Array = here.standing()
		spot = stands[0]
		yaw = stands[1]
		known = true
	if known:
		_show()

## This computer's player has got on. `pos`, `way`: where the bike stood.
func mount(here: Node, pos: Vector3, way: float) -> void:
	_here = here
	if _net.is_host:
		_decide(_net.my_id(), pos, way)
	else:
		_borrowed = true
		_mount.rpc_id(1, pos, way)

## This computer's player has got off (or left the place): the bike stands at `pos`.
func off(here: Node, pos: Vector3, way: float) -> void:
	_here = here
	if _net.is_host:
		if rider == _net.my_id():
			_free(pos, way)
		return
	if rider == 0 or rider == _net.my_id():   # not when I am put off because a friend was quicker
		rider = 0
		spot = pos
		yaw = way
		known = true
	_off.rpc_id(1, pos, way)

# ---- the host ----

func _decide(id: int, pos: Vector3, way: float) -> void:
	if rider != 0 and rider != id:   # taken: only the one who asked needs telling
		if id != _net.my_id():
			_seat.rpc_id(id, rider, spot, yaw)
		return
	rider = id
	spot = pos
	yaw = way
	known = true
	_since = 0.0
	_ride_place = ""
	_tell()

func _free(pos: Vector3, way: float) -> void:
	rider = 0
	spot = pos
	yaw = way
	known = true
	_tell()

func _tell() -> void:
	_show()
	for id in _net.players:
		if id != 1:
			_seat.rpc_id(id, rider, spot, yaw)

func _on_joined(id: int, _info: Dictionary) -> void:
	if _net.is_host and id != 1 and known:
		_seat.rpc_id(id, rider, spot, yaw)

func _on_left(id: int) -> void:
	_figures.erase(id)
	if _net.is_host and id == rider:
		_free(spot, yaw)   # where he last was

# Host: keeps up with a guest who rides, for the day his line drops and for those who arrive.
func _on_pose(id: int, place: String, pos: Vector3, way: float, _crouch: bool) -> void:
	if not _net.is_host or id == _net.my_id() or not _sane(pos, way):
		return
	_figures[id] = [place, pos]
	if id != rider:
		return
	if _ride_place == "":
		_ride_place = place
	if place != _ride_place:
		_free(spot, yaw)
		return
	var back := float(GameData.load_data("bike")["BIKE"]["seatBackM"])
	var to := pos + Basis(Vector3.UP, way) * Vector3(0.0, 0.0, -back)
	if not _near(to):
		return
	spot = to
	yaw = way + QUARTER
	_since = 0.0

# Host: can the bike have got from `spot` to `to` since I last heard? (bike.json net.maxStepM)
func _near(to: Vector3) -> bool:
	var data := GameData.load_data("bike")
	return to.distance_to(spot) <= float(data["net"]["maxStepM"]) + float(data["BIKE"]["sprintSpeed"]) * _since

# Host: may guest `id` get on a bike he says stands at `pos`? By where I last saw his figure, never by his word alone: at
# home ("": a scene with no file, the tests') and within reach. And the spot he names must be the one I have, if I have one.
func _may_mount(id: int, pos: Vector3) -> bool:
	var figure: Array = _figures.get(id, [])
	if figure.is_empty() or not (String(figure[0]) in [NetLoot.HOME, ""]):
		return false
	var data := GameData.load_data("bike")
	if known and pos.distance_to(spot) > float(data["net"]["maxStepM"]):   # a standing bike does not move: no time allowance
		return false
	var off: Vector3 = (figure[1] as Vector3) - (spot if known else pos)
	return Vector2(off.x, off.z).length() <= float(data["BIKE"]["mountReach"]) + float(data["net"]["mountSpareM"])

# ---- everybody ----

func _on_left_room(_reason: String) -> void:
	rider = 0
	known = false
	_figures.clear()
	if _here != null and is_instance_valid(_here):
		_here.room_gone()
		if _borrowed:
			_here.ride.call("go_home")
	_borrowed = false

func _show() -> void:
	if _here != null and is_instance_valid(_here) and _here.is_inside_tree():
		_here.apply(rider, _net.my_id(), spot, yaw)

static func _sane(pos: Vector3, way: float) -> bool:
	return pos.is_finite() and is_finite(way) and pos.length() < FAR

@rpc("any_peer", "call_remote", "reliable")
func _mount(pos: Vector3, way: float) -> void:
	var id := multiplayer.get_remote_sender_id()   # taken from the connection, a guest cannot ride as another
	if not (_net.is_host and _net.players.has(id) and _sane(pos, way)):
		return
	if (rider == 0 or rider == id) and not _may_mount(id, pos):
		_refuse.rpc_id(id, rider, spot, yaw, known)
		return
	_decide(id, pos, way)

@rpc("any_peer", "call_remote", "reliable")
func _off(pos: Vector3, way: float) -> void:
	if not (_net.is_host and multiplayer.get_remote_sender_id() == rider):
		return
	if _sane(pos, way) and _near(pos):
		_free(pos, way)
	else:
		_free(spot, yaw)   # he is off, but the bike stays where I last had it: the word about that goes to him too

# Guest: the host will not have it that I got on. Off again, the bike as he has it (`has`: he knows where it is).
@rpc("authority", "call_remote", "reliable")
func _refuse(who: int, pos: Vector3, way: float, has: bool) -> void:
	if who < 0 or not _sane(pos, way):
		return
	if _here != null and is_instance_valid(_here) and _here.ride.get("rider") != null:
		_here.ride.call("dismount", true)   # before the lines below: getting off writes my own spot over them
	rider = who
	spot = pos
	yaw = way
	known = has
	if has:
		_show()
	if _net.loot != null:
		_net.loot.cart_send("hello", {})   # what I towed before this answer came is not where the room has the cart

@rpc("authority", "call_remote", "reliable")
func _seat(who: int, pos: Vector3, way: float) -> void:
	if who < 0 or not _sane(pos, way):
		return
	_borrowed = true
	rider = who
	spot = pos
	yaw = way
	known = true
	_show()
