# Shared guards and dogs in a joint raid (#910), a child of the Net autoload ("Net/NetGuards"; RPCs need the same path on every
# peer). Only the HOST thinks and moves them. About `sendPerSecond` times a second (net.json "GUARDS") it sends one unreliable
# batch: per guard and dog where it is, which way it faces, the brain state and what its model needs to pose itself. One that
# has turned `turnDegrees` since the last batch sends the next at once (a dog spins 40 degrees between two ordinary ones). A change
# of brain or dog state (stagger, dog let go, called back) is also sent at once as a reliable message. A guest's guards and dogs
# have no brain: they slide from where they are to the newest sample, take its heading, and pose through the brains' model calls.
# Offline, or outside a joint raid, nothing is sent or applied. Not shared yet: sounds, noticing and catching a guest (#911-#914).
class_name NetGuards
extends Node

const GameData := preload("res://scripts/game_data.gd")
const BRAIN_STATES := ["patrol", "suspicious", "check", "chase", "search", "return", "stagger", "caught"]
const DOG_STATES := ["heel", "alert", "bark", "calm", "sausage", "loose", "return"]
const TORCH := 1
const LOOKS := 2
const HAS_DOG := 4

var sent_bytes := 0   # message bytes sent to EACH guest, and how many messages (the test prints the rate)
var sent_count := 0

var _net: Node
var _here: Node = null   # the guards of the place I am in (depot6_guards.gd)
var _per_second := 10.0
var _snap := 3.0         # metres: a copy further off than this jumps instead of sliding
var _turn := 0.1         # radians: a heading this far from the last sent one does not wait for the next batch
var _acc := 0.0
var _yaws := PackedFloat32Array()   # host: the headings in the last batch, guard and dog
var _seq := 0            # host: counts messages; guest: a sample older than the last one used for a guard is dropped
var _states: Array = []  # host: [brain state, dog state] per guard, to notice a change
var _seen := {}          # guest: guard index -> the newest seq applied
var _slides := {}        # guest: node instance id -> Slide

# One copy on its way from where it was to the newest sample, over one send interval.
class Slide:
	var node: Node3D
	var from: Vector3
	var to: Vector3
	var t := 1.0

	func step(dt: float, span: float) -> void:
		if t >= 1.0 or not is_instance_valid(node):
			return
		t = minf(1.0, t + dt / span)
		node.global_position = from.lerp(to, t)

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	var c: Dictionary = GameData.load_data("net")["GUARDS"]
	_per_second = float(c["sendPerSecond"])
	_snap = float(c["snapMetres"])
	_turn = deg_to_rad(float(c["turnDegrees"]))

## The NetGuards to use, or null for "offline". Tests give the guards node their own `net_guards`.
static func shared(node: Node) -> NetGuards:
	var own: Variant = node.get("net_guards")
	if own != null:
		return own as NetGuards
	var net := node.get_node_or_null("/root/Net")
	if net == null or not net.online or net.guards_sync == null or net.raid == null or net.raid.raid_place != String(node.get("place_id")):
		return null
	return net.guards_sync as NetGuards

## The guards of the raid place are spawned (host and guest alike).
func arrived(guards: Node) -> void:
	_here = guards
	_states.clear()
	_yaws.clear()
	_seen.clear()
	_slides.clear()

func _physics_process(dt: float) -> void:
	if _here == null or not is_instance_valid(_here) or not _here.is_inside_tree():
		return
	if _net.is_host:
		_host_tick(dt)
	else:
		for s: Slide in _slides.values():
			s.step(dt, 1.0 / _per_second)

# ---- host ----

func _host_tick(dt: float) -> void:
	if _net.raid == null or _net.raid.raid_place != String(_here.place_id) or _net.players.size() < 2:
		return
	var all: Array = range(_here.guards.size())
	var changed: Array = []
	for i in all:
		var now := [_brain_state(_here.guards[i]), _dog_state(_here.guards[i])]
		if i >= _states.size():
			_states.append(now)
		elif _states[i] != now:
			_states[i] = now
			changed.append(i)
	if not changed.is_empty():
		_send(changed, true)
	_acc += dt
	var yaws := PackedFloat32Array()
	for g: Node3D in _here.guards:
		var dog := g.get_node_or_null("Dog") as Node3D
		yaws.append(g.rotation.y)
		yaws.append(dog.rotation.y if dog != null else 0.0)
	var turned := yaws.size() != _yaws.size()
	for i in mini(yaws.size(), _yaws.size()):
		turned = turned or absf(angle_difference(_yaws[i], yaws[i])) >= _turn
	if turned or _acc >= 1.0 / _per_second - 0.001:
		_acc = 0.0
		_yaws = yaws
		_send(all, false)

func _send(indices: Array, sure: bool) -> void:
	_seq += 1
	var data := _pack(indices)
	sent_bytes += data.size()
	sent_count += 1
	for id in _net.players:
		if id != 1:
			if sure:
				_event.rpc_id(id, data)
			else:
				_state.rpc_id(id, data)

static func _brain_state(g: Node) -> String:
	var brain := g.get_node_or_null("Brain")
	return String(brain.state) if brain != null else "patrol"

static func _dog_state(g: Node) -> String:
	var dog := g.get_node_or_null("Dog")
	return String(dog.state) if dog != null else ""

func _pack(indices: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(_seq)
	b.put_u8(indices.size())
	for i: int in indices:
		var g: GuardPatrol = _here.guards[i]
		var dog := g.get_node_or_null("Dog") as DogBrain
		var look: Variant = g.model.look_target()
		b.put_u8(i)
		_put_vec(b, g.global_position)
		b.put_float(g.rotation.y)
		b.put_u8(maxi(0, BRAIN_STATES.find(_brain_state(g))))
		b.put_u8(maxi(0, GuardPose.STATE_WEIGHTS.keys().find(g.model.get_state())))
		b.put_float(g.model.speed_scale)
		b.put_u8((TORCH if g.model.is_torch_on() else 0) | (LOOKS if look != null else 0) | (HAS_DOG if dog != null else 0))
		if look != null:
			_put_vec(b, look)
		if dog != null:
			_put_vec(b, dog.global_position)
			b.put_float(dog.rotation.y)
			b.put_u8(maxi(0, DOG_STATES.find(dog.state)))
			b.put_u8(maxi(0, DogModel.MODES.find(dog.model.mode)))
			b.put_float(dog.model.speed_scale)
			b.put_u8(1 if dog.at_player else 0)
	return b.data_array

static func _put_vec(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)

static func _get_vec(b: StreamPeerBuffer) -> Vector3:
	var x := b.get_float()
	var y := b.get_float()
	return Vector3(x, y, b.get_float())

# ---- guest ----

@rpc("authority", "call_remote", "unreliable")
func _state(data: PackedByteArray) -> void:
	_apply(data)

@rpc("authority", "call_remote", "reliable")
func _event(data: PackedByteArray) -> void:
	_apply(data)

func _apply(data: PackedByteArray) -> void:
	if _net.is_host or _here == null or not is_instance_valid(_here) or not _here.is_inside_tree():
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var seq := b.get_u32()
	for n in b.get_u8():
		var i := b.get_u8()
		var pos := _get_vec(b)
		var yaw := b.get_float()
		var brain := b.get_u8()
		var pose := b.get_u8()
		var speed := b.get_float()
		var flags := b.get_u8()
		var look := _get_vec(b) if flags & LOOKS else Vector3.ZERO
		var dog_rec: Array = []   # pos, yaw, state, mode, speed, at_player
		if flags & HAS_DOG:
			dog_rec = [_get_vec(b), b.get_float(), b.get_u8(), b.get_u8(), b.get_float(), b.get_u8()]
		if i >= _here.guards.size() or seq <= int(_seen.get(i, 0)):
			continue
		_seen[i] = seq
		var g: GuardPatrol = _here.guards[i]
		_move(g, pos, yaw)
		g.set_meta("brain_state", BRAIN_STATES[brain])
		g.model.play(GuardPose.STATE_WEIGHTS.keys()[pose])
		g.model.speed_scale = speed
		if g.model.is_torch_on() != bool(flags & TORCH):
			g.model.set_torch(bool(flags & TORCH))
		if flags & LOOKS:
			g.model.look_at_point(look)
		else:
			g.model.clear_look()
		if not dog_rec.is_empty():
			var dog := g.get_node_or_null("Dog") as DogBrain
			if dog == null:
				dog = _here.add_dog(i)   # the host's dogs, not this computer's dice
			_move(dog, dog_rec[0], dog_rec[1])
			dog.state = DOG_STATES[dog_rec[2]]   # the lead shows or hides by it
			dog.model.play(DogModel.MODES[dog_rec[3]])
			dog.model.speed_scale = dog_rec[4]
			dog.at_player = bool(dog_rec[5])

func _move(node: Node3D, pos: Vector3, yaw: float) -> void:
	var s: Slide = _slides.get(node.get_instance_id())
	if s == null:
		s = Slide.new()
		s.node = node
		_slides[node.get_instance_id()] = s
	node.rotation.y = yaw   # at once: a heading slid over a whole interval trails a turning dog by 45 degrees
	if node.global_position.distance_to(pos) > _snap:
		s.t = 1.0
		node.global_position = pos
		node.reset_physics_interpolation()
		return
	s.from = node.global_position
	s.to = pos
	s.t = 0.0
