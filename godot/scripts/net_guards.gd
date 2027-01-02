# Shared guards and dogs in a joint raid (#910), a child of the Net autoload ("Net/NetGuards"; RPCs need the same path on every
# peer). Only the HOST thinks and moves them. About `sendPerSecond` times a second (net.json "GUARDS") it sends one unreliable
# batch: per guard and dog where it is, which way it faces, the brain state and what its model needs to pose itself. One that
# has turned `turnDegrees` since the last batch sends the next at once (a dog spins 40 degrees between two ordinary ones). A change
# of brain or dog state (stagger, dog let go, called back) is also sent at once as a reliable message. A guest's guards and dogs
# have no brain: they slide from where they are to the newest sample, take its heading, and pose through the brains' model calls.
# Offline, or outside a joint raid, nothing is sent or applied.
# Heard and shown (#914): the host passes on every bark, whine, growl and yelp of a dog and every line a guard says, and the
# guest plays them on his copy, with the same sound and the same call a lone player gets. The eye's tick and the dog's figures
# for the noise bar are worked out on the stand-in by the brains themselves and sent to him `hudPerSecond` times a second.
# A guest caught (#912): the host's brain tells him (reliable), and his machine runs the cuffing scene on its own player
# against its copy of that guard, then takes its own bag and puts on the cuffs, as for a lone player (RaidRun.cuffed). While
# the scene runs, the copy is the scene's, not the host's samples.
# The other way (#911): a guest tells the host how visible, loud and lit he is (net.json "GUEST_SENSE"; the host takes his word
# for it), and the host keeps a StandIn per guest beside his figure, which the guards' brains sense like the local player.
# A guest silent for `staleSeconds` is not sensed.
# A bribe (#1117): the host's GuardBribe tells the guest of his offer and his peace (reliable); the guest's E sends only
# "pay" (reliable), and the host alone checks the offer and takes the money from the room's save.
# The depot's alert level (#1131, depot6_alertness.gd): the host sends it on every change; a guest asks for it when his
# guards are built (arriving late: lamps as they are, no sound). His own machine plays the signs.
# The dog at a guest (#913): the host's dog decides each hold and bite and tells him (reliable); HIS machine puts them on his own
# Health, unless he has meanwhile climbed, been cuffed, knocked out or paused. That much he reports back (reliable, on change),
# so the host's dog lets go by the same rules as alone.
class_name NetGuards
extends Node

const GameData := preload("res://scripts/game_data.gd")
const DogSound := preload("res://scripts/npc/dog_sound.gd")
const BribeHud := preload("res://scripts/npc/bribe_hud.gd")
const HudTicks := preload("res://scripts/npc/hud_ticks.gd")
const BRIBE_NEWS := ["offer", "offerOver", "peace", "peaceOver"]
const DOG_SOUNDS := ["bark", "whine", "growl", "yelp"]
const HAS_TICK := 1   # flags of one HUD message
const HAS_NOSE := 2
const SMELLS := 4
const HEARS := 8
const BRAIN_STATES := ["patrol", "suspicious", "check", "chase", "search", "return", "stagger", "caught", "join", "shakedown"]   # append only
const DOG_STATES := ["heel", "alert", "bark", "calm", "sausage", "loose", "return"]
const TORCH := 1
const LOOKS := 2
const HAS_DOG := 4
const CROUCH := 1   # flags of a guest's senses; the next two bits are how he moves
const LIT := 8      # and this one: his own torch is on (a guard tells it through a window, #1274)
const MOVES := ["still", "walk", "run"]
const SENSE_BYTES := 25
# what a guest reports of his body; any of them keeps the dog's teeth off him
const CLIMBING := 1
const CUFFED := 2
const GRABBED := 4
const FROZEN := 8    # a screen that stops his game
const OUT := 16      # knocked out, or out of the raid

signal voiced_here(what: String, at: Node3D)   # guest: a sound or a line of the host's has been played here

var sent_bytes := 0   # message bytes sent to EACH guest, and how many messages (the test prints the rate)
var sent_count := 0
var sense_bytes := 0      # guest: message bytes of his senses sent to the host, and how many messages
var sense_count := 0
var hud_bytes := 0        # host: message bytes of HUD figures sent to the guests
var voice_bytes := 0      # host: message bytes of sounds and lines sent to EACH guest
var player_fn := Callable()   # tests give a guest his own player; the game's is the group "player"
var stand_ins := {}       # host: guest id -> StandIn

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
var _sense_per_second := 10.0
var _stale := 1.0
var _sense_acc := 0.0
var _peak := 0.0         # guest: the loudest since the last send, so a short bump is not lost between two
var _scene: CuffScene    # guest: a guard is cuffing me
var _bubbles := {}       # guest: a copy's "Spadaj." -> how long it still shows
var _hud_per_second := 10.0
var _hud_acc := 0.0
var _hud_age := INF      # guest: seconds since the host's last figures
var _nose := -1          # guest: the guard whose dog is on my noise bar
var _grips := {}          # guest: guard index -> [holder, speed factor] of a dog that has hold of me
var _body_sent := -1      # guest: the body flags the host last heard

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

# A guest as the host's guards sense him: exactly what GuardBrain reads from a player, filled from his own machine.
class StandIn extends Node3D:
	class Posture extends RefCounted:
		var stance := "stand"
		var torch_on := false
	class Shackles extends RefCounted:
		var cuffed := false
		var grabbed := false
	var stealth := Posture.new()
	var stealth_visibility := 0.0   # 0..1
	var stealth_noise := 0.0        # 0..1 (the scrap cart may pass 1)
	var stealth_light := 0.0        # 0..1
	var stealth_move := "still"
	var head := Vector3(0.0, 1.6, 0.0)   # from his feet
	var age := INF                  # seconds since his last word
	var stale := 1.0
	var placed := false             # his figure has told us where he is
	var on_catch := Callable()      # takes the guard who caught him
	var on_bribe := Callable()      # (what, seconds, price): news of his offer or peace (#1117)
	var cuffs := Shackles.new()     # the rest is his body as the dog reads it (#913)
	var ladder_active := false
	var frozen := false

	func is_sensed() -> bool:
		return placed and age <= stale

	func head_world_position() -> Vector3:
		return global_position + head

	func bribe_news(what: String, seconds: float, price: int) -> void:
		if on_bribe.is_valid():
			on_bribe.call(what, seconds, price)

	func caught_by(g: Node3D) -> void:
		if on_catch.is_valid():
			on_catch.call(g)

# A stand-in's "StealthEye": the guards' brains write the tick here, as on the eye of a lone player.
class RemoteEye extends Node:
	var tick := {}
	func set_tick(t: Dictionary) -> void:
		tick = t

# A stand-in's "NoiseBar": the dogs tell it where their ears are, as they tell the bar of a lone player (noise_bar.gd).
class RemoteBar extends Node:
	var dogs := {}   # dog instance id -> {dist, noise, smell, hear, age}

	func wants_dog() -> bool:
		return (get_parent() as StandIn).stealth.stance == "crouch"

	func wants_heard_dog() -> bool:
		return true

	func set_dog(id: int, dist: float, data: Dictionary) -> void:
		var d := data.duplicate()
		d["dist"] = dist
		d["age"] = 0.0
		dogs[id] = d

	func clear_dog(id: int) -> void:
		dogs.erase(id)

# A stand-in's "Health": what the host's dog takes hold of and bites (the calls of player_health.gd), passed on to the guest.
class RemoteHealth extends Node:
	var on_grip := Callable()   # (the dog's guard, share of speed left; 0 = let go)
	var on_bite := Callable()   # (leg HP, caption)
	var _holds := {}            # dog instance id -> share: only a change is sent

	func held(holder: Object, factor: float) -> void:
		var id := holder.get_instance_id()
		if _holds.get(id) != factor:
			_holds[id] = factor
			on_grip.call((holder as Node).get_parent(), factor)

	func let_loose(holder: Object) -> void:
		if _holds.erase(holder.get_instance_id()):
			on_grip.call((holder as Node).get_parent(), 0.0)

	func bitten(amount: float, line: String) -> void:
		on_bite.call(amount, line)

func setup(net: Node) -> void:
	_net = net
	net.player_left.connect(_drop_stand_in)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var c: Dictionary = GameData.load_data("net")["GUARDS"]
	_per_second = float(c["sendPerSecond"])
	_snap = float(c["snapMetres"])
	_turn = deg_to_rad(float(c["turnDegrees"]))
	_hud_per_second = float(c["hudPerSecond"])
	add_to_group(GuardBrain.HEARERS_GROUP)
	var s: Dictionary = GameData.load_data("net")["GUEST_SENSE"]
	_sense_per_second = float(s["sendPerSecond"])
	_stale = float(s["staleSeconds"])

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
	_scene = null   # it went with its place
	_bubbles.clear()
	_hud_age = INF
	_nose = -1
	_body_sent = -1
	_grips.clear()
	for s: StandIn in stand_ins.values():   # what he said in the last raid does not count in this one
		s.age = INF
		HudTicks.clear(s.get_node("StealthEye"))
		(s.get_node("NoiseBar") as RemoteBar).dogs.clear()
	if _in_raid():
		_ask_alert.rpc_id(1)

func _physics_process(dt: float) -> void:
	if _net.state_sync.film_on:
		return   # the room watches the finale (#1037): the raid stands still, nothing is sent, aged or reported
	_tick_cuffed(dt)
	_tick_grips()
	if _here == null or not is_instance_valid(_here) or not _here.is_inside_tree():
		return
	if _net.is_host:
		_tick_stand_ins(dt)
		_host_tick(dt)
		_hud_tick(dt)
	else:
		for s: Slide in _slides.values():
			s.step(dt, 1.0 / _per_second)
		_tell_body()
		_tick_bribe_gone()
		_guest_tick(dt)
		_tick_hud_stale(dt)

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

# ---- heard and shown (#914) ----

# The index of this guard in my place, or -1 when there is nobody to tell.
func _told_about(guard: Node) -> int:
	if _net.is_host and _net.online and _here != null and is_instance_valid(_here) and _net.raid != null \
			and _net.raid.raid_place == String(_here.place_id):
		return _here.guards.find(guard)
	return -1

# Host: his dog has made a sound (DogBrain._voice).
func dog_voiced(guard: Node, sound: String, volume: float) -> void:
	var i := _told_about(guard)
	var kind := DOG_SOUNDS.find(sound)
	if i < 0 or kind < 0 or _net.players.size() < 2:
		return
	voice_bytes += 6   # guard, sound, volume
	for id in _net.players:
		if id != 1:
			_dog_voice.rpc_id(id, i, kind, volume)

# Host: a guard has said his line (GuardBrain._say_line).
func guard_said(guard: Node, key := -1, n := 0) -> void:
	var i := _told_about(guard)
	if i < 0:
		return
	if _net.players.size() > 1:
		voice_bytes += 3   # guard, which line of which kind
	for id in _net.players:
		if id != 1:
			_said.rpc_id(id, i, key, n)

@rpc("authority", "call_remote", "reliable")
func _dog_voice(i: int, kind: int, volume: float) -> void:
	if not _in_raid() or i < 0 or i >= _here.guards.size() or kind < 0 or kind >= DOG_SOUNDS.size() or not is_finite(volume):
		return
	var g: Node3D = _here.guards[i]
	var dog := g.get_node_or_null("Dog") as DogBrain
	var at: Node3D = dog if dog != null else g
	var unit: float = float((GameData.load_data("dog")["DOG"] as Dictionary)["unitSize"])
	DogSound.play_on(at, DOG_SOUNDS[kind], clampf(volume, 0.0, 2.0), unit)
	voiced_here.emit(DOG_SOUNDS[kind], at)

@rpc("authority", "call_remote", "reliable")
func _said(i: int, key: int, n: int) -> void:
	if not _in_raid() or i < 0 or i >= _here.guards.size() or key < -1:
		return
	var g: GuardPatrol = _here.guards[i]
	var line := {} if key == -1 else GuardDuo.line(g.variant, key, n)
	if key != -1 and line.is_empty():
		return
	if key == -1 and _scene != null and is_instance_valid(_scene) and _scene.guard == g:
		return   # he is still cuffing me: my own scene says it at its end
	_show_line(g, line)
	voiced_here.emit("say", g)

func _show_line(g: GuardPatrol, line := {}) -> void:
	_bubbles[GuardBrain.speech_bubble(g, line)] = float((GameData.load_data("cuffing")["CUFFED"] as Dictionary)["speech"]["seconds"])

# Host: what each guest's HUD should show, as the brains have just worked it out on his stand-in.
func _hud_tick(dt: float) -> void:
	_hud_acc += dt
	if _hud_acc < 1.0 / _hud_per_second - 0.001 or _net.raid == null or _net.raid.raid_place != String(_here.place_id):
		return
	_hud_acc = 0.0
	for id: int in stand_ins:
		var s: StandIn = stand_ins[id]
		if not s.is_sensed() or not _net.players.has(id):
			continue
		var data := _pack_hud(s)
		hud_bytes += data.size()
		_hud.rpc_id(id, data)

func _pack_hud(s: StandIn) -> PackedByteArray:
	var tick: Dictionary = (s.get_node("StealthEye") as RemoteEye).tick
	var here := {}   # the dogs of this place among those that told him
	var dogs: Dictionary = (s.get_node("NoiseBar") as RemoteBar).dogs
	for id: int in dogs:
		var dog := instance_from_id(id) as Node if is_instance_id_valid(id) else null
		if dog != null and _here.guards.find(dog.get_parent()) >= 0:
			here[id] = dogs[id]
	var nose := HudTicks.merge_dogs(here)   # one figure, as the bar makes it
	var nose_i: int = -1 if nose.is_empty() else _here.guards.find((instance_from_id(nose["id"]) as Node).get_parent())
	var b := StreamPeerBuffer.new()
	var flags := 0 if tick.is_empty() else HAS_TICK
	if nose_i >= 0:
		flags |= HAS_NOSE | (SMELLS if nose["smell"] else 0) | (HEARS if nose["hear"] else 0)
	b.put_u8(flags)
	if flags & HAS_TICK:
		b.put_float(float(tick["vis"]))
		b.put_float(float(tick["noise"]))
	if flags & HAS_NOSE:
		b.put_u8(nose_i)
		b.put_float(float(nose["dist"]))
		b.put_float(float(nose["noise"]))
	return b.data_array

# Guest: onto my own eye and noise bar, through the same calls the brains use on a lone machine.
@rpc("authority", "call_remote", "unreliable_ordered")
func _hud(data: PackedByteArray) -> void:
	if not _in_raid() or data.is_empty():
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var flags := b.get_u8()
	var tick := {}
	if flags & HAS_TICK:
		tick = {"vis": b.get_float(), "noise": b.get_float()}
	var nose := -1
	var figures := {}
	var dist := 0.0
	if flags & HAS_NOSE:
		nose = b.get_u8()
		dist = b.get_float()
		figures = {"noise": b.get_float(), "smell": bool(flags & SMELLS), "hear": bool(flags & HEARS)}
	_hud_age = 0.0
	_put_hud(tick, nose, dist, figures)

func _put_hud(tick: Dictionary, nose: int, dist: float, figures: Dictionary) -> void:
	var player := _my_player()
	if player == null:
		return
	var eye := player.get_node_or_null("StealthEye")
	if eye != null and eye.has_method("set_tick"):
		eye.call("set_tick", tick)
	var bar := player.get_node_or_null("NoiseBar")
	if bar != null and bar.has_method("set_dog"):
		if _nose >= 0 and _nose != nose:
			bar.call("clear_dog", _nose)
		if nose >= 0:
			bar.call("set_dog", nose, dist, figures)
	_nose = nose

# Guest: the host has gone quiet (or I am out of the raid): no guard's tick stays on my eye.
func _tick_hud_stale(dt: float) -> void:
	if _hud_age == INF:
		return
	_hud_age += dt
	if _hud_age > _stale or not _in_raid():
		_hud_age = INF
		_put_hud({}, -1, 0.0, {})

# ---- the depot's alert level (#1131) ----

# The place's watch, or null (no depot here, or a test's bare guards).
func _watch() -> Depot6Alertness:
	return _here.get("alertness") as Depot6Alertness if _here != null and is_instance_valid(_here) else null

# Host: it has just changed (Depot6Alertness).
func alert_changed(level: int) -> void:
	if not _net.is_host or not _net.online or _here == null or not is_instance_valid(_here) or _net.raid == null \
			or _net.raid.raid_place != String(_here.place_id):
		return
	for id in _net.players:
		if id != 1:
			_alert.rpc_id(id, level, false)

@rpc("authority", "call_remote", "reliable")
func _alert(level: int, instant: bool) -> void:
	var watch := _watch()
	if not _in_raid() or level < 1 or level > 3 or watch == null:
		return
	watch.apply_remote(level, instant)

@rpc("any_peer", "call_remote", "reliable")
func _ask_alert() -> void:
	var id := multiplayer.get_remote_sender_id()
	var watch := _watch()
	if not _net.is_host or not _net.players.has(id) or watch == null:
		return
	_alert.rpc_id(id, watch.level, true)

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
		g.set_meta("brain_state", BRAIN_STATES[brain])
		if _scene == null or not is_instance_valid(_scene) or _scene.guard != g:   # cuffing me: the scene drives him
			_move(g, pos, yaw)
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

# ---- what a guest shows the guards (#911) ----

# Guest: am I in the raid whose guards the host runs?
func _in_raid() -> bool:
	return _net.online and not _net.is_host and _here != null and is_instance_valid(_here) and _net.raid != null \
			and _net.raid.raid_place == String(_here.place_id) and not _net.raid.waiting

func _guest_tick(dt: float) -> void:
	if not _in_raid():
		return
	var player := _my_player()
	var st: Object = player.get("stealth") if player != null else null
	if st == null:
		return
	_peak = maxf(_peak, float(st.get("noise")))
	_sense_acc += dt
	if _sense_acc < 1.0 / _sense_per_second - 0.001:
		return
	_sense_acc = 0.0
	var kind := String(st.get("move"))
	var move := 0 if kind == "still" else (2 if kind == "run" else 1)
	var head: Vector3 = player.call("head_world_position") - player.global_position if player.has_method("head_world_position") else Vector3(0.0, 1.6, 0.0)
	var b := StreamPeerBuffer.new()
	b.put_float(float(st.get("visibility")))
	b.put_float(_peak)
	b.put_float(float(st.get("light")))
	b.put_u8((CROUCH if String(st.get("stance")) == "crouch" else 0) | (move << 1) | (LIT if st.get("torch_on") else 0))
	_put_vec(b, head)
	_peak = 0.0
	sense_bytes += b.data_array.size()
	sense_count += 1
	_senses.rpc_id(1, b.data_array)

func _my_player() -> Node3D:
	return (player_fn.call() if player_fn.is_valid() else get_tree().get_first_node_in_group("player")) as Node3D

# ---- cuffed (#912) ----

# Host: a brain has caught this guest's stand-in.
func _tell_caught(g: Node3D, id: int) -> void:
	var i: int = _here.guards.find(g) if _here != null and is_instance_valid(_here) else -1
	if i >= 0 and _net.players.has(id):
		_caught.rpc_id(id, i, g.global_position, g.rotation.y)

@rpc("authority", "call_remote", "reliable")
func _caught(i: int, pos: Vector3, yaw: float) -> void:
	if not _in_raid() or _scene != null or i < 0 or i >= _here.guards.size():
		return
	var player := _my_player()
	var raid := _find_raid()
	if player == null or raid == null or bool(raid.get("_leaving")):
		return   # on my way out already (knocked out, dawn)
	var g: GuardPatrol = _here.guards[i]
	var s: Slide = _slides.get(g.get_instance_id())
	if s != null:
		s.t = 1.0
	g.global_position = pos
	g.rotation.y = yaw
	g.reset_physics_interpolation()
	g.model.speed_scale = 1.0
	_scene = CuffScene.start(g, player, _here)
	_scene.finished.connect(_on_cuffed)

func _tick_cuffed(dt: float) -> void:
	for say: Variant in _bubbles.keys():
		if not is_instance_valid(say):
			_bubbles.erase(say)
			continue
		_bubbles[say] -= dt
		(say as Label3D).visible = _bubbles[say] > 0.0
		if _bubbles[say] <= 0.0:
			_bubbles.erase(say)
	if _scene == null or not is_instance_valid(_scene):
		_scene = null
		return
	if _net.raid != null and _net.raid.waiting:   # my raid ended mid-scene: the waiting screen holds me now
		_scene.player = null
		_scene.queue_free()
		_scene = null
	elif _scene.can_process():
		_scene.advance(dt)

# The same as for a lone player: RaidRun takes MY bag and puts the cuffs on MY player.
func _on_cuffed() -> void:
	var raid := _find_raid()
	if raid != null:
		raid.call("cuffed", _scene.player if is_instance_valid(_scene.player) else null)
	_show_line(_scene.guard)
	_scene.release()
	_scene = null

func _find_raid() -> Node:
	var n: Node = _here
	while n != null and not n.has_node("RaidRun"):
		n = n.get_parent()
	return null if n == null else n.get_node("RaidRun")

# ---- the bribe (#1117) ----

# Host: an offer or a bought peace of this guest's has begun or ended.
func _tell_bribe(what: String, seconds: float, price: int, id: int) -> void:
	if _net.players.has(id):
		_bribe.rpc_id(id, BRIBE_NEWS.find(what), seconds, price)

@rpc("authority", "call_remote", "reliable")
func _bribe(what: int, seconds: float, price: int) -> void:
	if not _in_raid() or what < 0 or what >= BRIBE_NEWS.size() or not is_finite(seconds):
		return
	var player := _my_player()
	if player == null:
		return
	var hud := BribeHud.of(player)
	hud.on_pay = _send_pay
	hud.news(BRIBE_NEWS[what], seconds, price)

func _send_pay() -> void:
	if _in_raid():
		_pay.rpc_id(1)

# Host: nothing of his is taken on trust, not even which guard: GuardBribe checks the offer it holds and the money.
@rpc("any_peer", "call_remote", "reliable")
func _pay() -> void:
	var id := multiplayer.get_remote_sender_id()
	if not _net.is_host or not _net.players.has(id) or not stand_ins.has(id) or _here == null or not is_instance_valid(_here):
		return
	var bribe: Variant = _here.get("bribe")
	if bribe != null:
		(bribe as GuardBribe).pay(stand_ins[id])

# Guest: out of the raid (or the host is gone): no offer and no peace stay on my screen.
func _tick_bribe_gone() -> void:
	if _in_raid():
		return
	var player := _my_player() if is_inside_tree() else null
	var hud := player.get_node_or_null("BribeHud") if player != null else null
	if hud != null and (hud.offer_left > 0.0 or hud.peace_left > 0.0):
		hud.news("offerOver", 0.0, 0)
		hud.news("peaceOver", 0.0, 0)

# ---- the dog at a guest (#913) ----

# Guest: what of my state the host cannot see.
func _body_of(player: Node3D) -> int:
	var cuffs: Variant = player.get("cuffs")
	var out: bool = player.process_mode == Node.PROCESS_MODE_DISABLED or (_net.raid != null and _net.raid.waiting)
	return (CLIMBING if DogBrain._climbing(player) else 0) \
			| (CUFFED if cuffs != null and bool(cuffs.cuffed) else 0) \
			| (GRABBED if cuffs != null and bool(cuffs.grabbed) else 0) \
			| (0 if player.can_process() else FROZEN) \
			| (OUT if out else 0)

# Guest: at once on a change, also the last one (knocked out, on the way to the waiting screen).
func _tell_body() -> void:
	if not _net.online or _net.raid == null or _net.raid.raid_place != String(_here.place_id):
		return
	var player := _my_player()
	if player == null:
		return
	var flags := _body_of(player)
	if flags != _body_sent:
		_body_sent = flags
		_guest_body.rpc_id(1, flags)

@rpc("any_peer", "call_remote", "reliable")
func _guest_body(flags: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not _net.is_host or not _net.players.has(id):
		return
	var s := _stand_in(id)
	s.ladder_active = bool(flags & CLIMBING)
	s.cuffs.cuffed = bool(flags & CUFFED)
	s.cuffs.grabbed = bool(flags & GRABBED)
	s.frozen = bool(flags & FROZEN)
	s.process_mode = Node.PROCESS_MODE_DISABLED if flags & OUT else Node.PROCESS_MODE_INHERIT   # how DogBrain knows "out"

# Host: a dog has taken hold of this guest's stand-in, or let it go (factor 0).
func _tell_grip(g: Node, factor: float, id: int) -> void:
	var i: int = _here.guards.find(g) if _here != null and is_instance_valid(_here) else -1
	if i >= 0 and _net.players.has(id):
		_grip.rpc_id(id, i, factor)

func _tell_bite(legs: float, line: String, id: int) -> void:
	if _net.players.has(id):
		_bitten.rpc_id(id, legs, line)

@rpc("authority", "call_remote", "reliable")
func _grip(i: int, factor: float) -> void:
	if _net.is_host or _here == null or not is_instance_valid(_here) or i < 0 or i >= _here.guards.size() or not is_finite(factor):
		return
	var player := _my_player()
	var health: Node = player.get_node_or_null("Health") if player != null else null
	if factor <= 0.0:
		if _grips.has(i) and health != null and is_instance_valid(_grips[i][0]):
			health.call("let_loose", _grips[i][0])
		_grips.erase(i)
		return
	var g: Node = _here.guards[i]
	var dog := g.get_node_or_null("Dog")
	_grips[i] = [dog if dog != null else g, clampf(factor, 0.0, 1.0)]
	_tick_grips()

# Guest: the slow lasts only while the dog can have him: a ladder or a paused screen shakes it off here at once, and a host
# who is gone holds nobody.
func _tick_grips() -> void:
	if _grips.is_empty():
		return
	var player := _my_player()
	var health: Node = player.get_node_or_null("Health") if player != null else null
	var in_raid := _in_raid()
	if health != null:
		var free := in_raid and _body_of(player) == 0
		for i: int in _grips:
			var holder: Variant = _grips[i][0]
			if is_instance_valid(holder):
				if free:
					health.call("held", holder, _grips[i][1])
				else:
					health.call("let_loose", holder)
	if not in_raid:
		_grips.clear()

# Guest: one bite. The host did not know yet that I am up the ladder (lag): my word counts, no bite.
@rpc("authority", "call_remote", "reliable")
func _bitten(legs: float, line: String) -> void:
	if not _in_raid() or not is_finite(legs) or legs <= 0.0:
		return
	var player := _my_player()
	var health: Node = player.get_node_or_null("Health") if player != null else null
	if health != null and _body_of(player) == 0:
		health.call("bitten", legs, line)

# ---- what the guards are told (#911) ----

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _senses(data: PackedByteArray) -> void:
	var id := multiplayer.get_remote_sender_id()   # taken from the connection: a guest speaks only for himself
	if not _net.is_host or data.size() != SENSE_BYTES or not _net.players.has(id):
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var vis := b.get_float()
	var noise := b.get_float()
	var light := b.get_float()
	var flags := b.get_u8()
	var head := _get_vec(b)
	if not (is_finite(vis) and is_finite(noise) and is_finite(light) and head.is_finite()):
		return
	var s := _stand_in(id)
	s.stealth_visibility = clampf(vis, 0.0, 1.0)
	s.stealth_noise = clampf(noise, 0.0, 3.0)
	s.stealth_light = clampf(light, 0.0, 1.0)
	s.stealth.stance = "crouch" if flags & CROUCH else "stand"
	s.stealth_move = MOVES[mini((flags >> 1) & 3, 2)]
	s.stealth.torch_on = bool(flags & LIT)
	s.head = head.limit_length(2.5)
	s.age = 0.0

func _stand_in(id: int) -> StandIn:
	if not stand_ins.has(id):
		var s := StandIn.new()
		s.name = "StandIn%d" % id
		s.stale = _stale
		s.on_catch = _tell_caught.bind(id)
		s.on_bribe = _tell_bribe.bind(id)
		s.add_to_group(GuardBrain.STAND_IN_GROUP)
		var health := RemoteHealth.new()
		health.name = "Health"
		health.on_grip = _tell_grip.bind(id)
		health.on_bite = _tell_bite.bind(id)
		s.add_child(health)
		var eye := RemoteEye.new()
		eye.name = "StealthEye"
		s.add_child(eye)
		var bar := RemoteBar.new()
		bar.name = "NoiseBar"
		s.add_child(bar)
		add_child(s)
		stand_ins[id] = s
		_follow_figure(id, s)
	return stand_ins[id]

# Where he is comes from his figure (the avatar sync), shown to me or not: the guards run on while I wait outside.
func _follow_figure(id: int, s: StandIn) -> void:
	var figure: NetAvatar = _net.get_node("NetView").avatars.get(id)
	s.placed = figure != null and bool(figure.get("_have_pose")) and not figure.is_lost()
	if s.placed:
		s.global_position = figure.global_position

func _tick_stand_ins(dt: float) -> void:
	for id: int in stand_ins:
		var s: StandIn = stand_ins[id]
		s.age += dt
		_follow_figure(id, s)
		var bar := s.get_node("NoiseBar") as RemoteBar
		var keep := float(GameData.load_data("stealth")["NOISE_BAR"]["dogStale"])
		for dog: int in bar.dogs.keys():   # a dog that stopped telling (freed, or he stood up)
			bar.dogs[dog]["age"] += dt
			if float(bar.dogs[dog]["age"]) > keep:
				bar.dogs.erase(dog)

func _drop_stand_in(id: int) -> void:
	if stand_ins.has(id):
		(stand_ins[id] as StandIn).placed = false   # unsensed at once, not after the frame
		(stand_ins[id] as Node).queue_free()
		stand_ins.erase(id)

# A one-off noise of a guest at a spot (his cuffs on an edge), heard as the host's own would be (Throwing.make_noise).
func report_noise(pos: Vector3, level: float) -> void:
	if _in_raid():
		_noise.rpc_id(1, pos, level)

@rpc("any_peer", "call_remote", "reliable")
func _noise(pos: Vector3, level: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not _net.is_host or not _net.players.has(id) or not pos.is_finite() or not is_finite(level):
		return
	for g in get_tree().get_nodes_in_group("guard"):
		var brain := (g as Node).get_node_or_null("Brain") as GuardBrain
		if brain != null and not (stand_ins.has(id) and brain.peace.has((stand_ins[id] as Node).get_instance_id())):
			brain.hear_point(pos, clampf(level, 0.0, 1.0))
