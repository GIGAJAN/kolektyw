# The host's guards see and hear a guest (#911): a host and a guest in ONE process, one guard with his real brain on a flat floor.
# The guest's numbers (a fake player) and his position go over the real network; the host senses a stand-in. Checks: a lit
# guest in front is chased within 3 s; behind a wall, or dark and crouched where a lone player is not seen, nothing; running
# behind him -> check; silence -> he is lost; he stays on the guest when the host steps nearer; at arm's reach no cuffs, no
# dog, the host's save untouched and his eye tick not fed; a guest's cuff rubbing is heard. Prints the same-distance table and
# the bytes a second.
#   godot --headless --path godot -s res://test/net_guard_sense_test.gd --fixed-fps 60
# Prints "NET GUARD SENSE OK" (exit 0) or "NET GUARD SENSE FAIL: <reasons>" (exit 1). Lag and two real machines cannot be checked.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const NetScript := preload("res://scripts/net.gd")
const FPS := 60
const FAR := Vector3(150.0, 0.0, 150.0)   # out of everybody's sight and hearing

class Stealth extends Node:
	var visibility := 0.0
	var noise := 0.0
	var light := 0.0
	var stance := "stand"
	var move := "still"
	func bump_noise(level: float, _hold: float) -> void:
		noise = maxf(noise, level)

class GuestPlayer extends Node3D:
	var stealth := Stealth.new()
	func head_world_position() -> Vector3:
		return global_position + Vector3(0.0, 1.6, 0.0)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			stealth.free()   # never in the tree

class HostPlayer extends Node3D:
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "still"

class FakeEye extends Node:
	var ticks := 0
	func set_tick(t: Dictionary) -> void:
		if not t.is_empty():
			ticks += 1

class FakeRaid extends Node:
	var calls := 0
	func cuffed(_p: Node) -> void:
		calls += 1

class Holder extends Node:
	var place_id := "depot"
	var guards: Array[GuardPatrol] = []

var _fails: Array[String] = []
var _h: Node
var _c: Node
var _me: HostPlayer
var _eye: FakeEye
var _friend: GuestPlayer
var _raid: FakeRaid
var _holder: Holder
var _wall: StaticBody3D
var _guard: GuardPatrol
var _brain: GuardBrain
var _seen: Array[String] = []
var _frame := 0
var _crouch := false

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

# Frames till cond holds, as seconds (-1: not within `secs`).
func _wait(cond: Callable, secs: float) -> float:
	for i in int(secs * FPS) + 1:
		if cond.call():
			return i / float(FPS)
		await physics_frame
	return -1.0

# His position goes the way the game sends it (10 a second).
func _pose() -> void:
	_frame += 1
	if _frame % 6 == 0 and _c != null and _c.online and is_instance_valid(_friend):
		_c.send_pose("", _friend.global_position, 0.0, _crouch)

func _make(label: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	return n

func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.position = at
	root.add_child(b)
	return b

func _world() -> void:
	_box(Vector3(400, 1, 400), Vector3(0, -0.5, 0))
	_wall = _box(Vector3(14, 4, 0.4), Vector3(100, 2, -4))   # parked away
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-190, 0, -190), Vector3(190, 0, -190), Vector3(190, 0, 190), Vector3(-190, 0, 190)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	root.add_child(region)
	_raid = FakeRaid.new()
	_raid.name = "RaidRun"
	root.add_child(_raid)
	_holder = Holder.new()
	root.add_child(_holder)
	_me = HostPlayer.new()
	_me.add_to_group("player")
	root.add_child(_me)
	_me.global_position = FAR
	_eye = FakeEye.new()
	_eye.name = "StealthEye"
	_me.add_child(_eye)
	_friend = GuestPlayer.new()   # not in the group "player": on a real host he is not there
	root.add_child(_friend)
	_friend.global_position = FAR
	var map := root.get_world_3d().navigation_map
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			break
		await physics_frame

# A guard standing at the origin facing -Z, with his real brain running.
func _new_guard(torch := true) -> void:
	if _guard != null:
		_guard.queue_free()
		await physics_frame
	var cfg := GameData.load_data("depot6/guards")
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]}
	_guard = GuardPatrol.create(def, cfg["tuning"], true)
	_holder.guards = [_guard]
	root.add_child(_guard)
	_brain = GuardBrain.attach(_guard)
	_brain.cfg["arrivalGrace"] = 0.0
	_brain.cfg["coneSway"] = 0.0
	_seen = []
	_brain.state_changed.connect(func(_a, b): _seen.append(b))
	_guard.model.set_torch(torch)

# The guest stands at `at` with these numbers; waits till his figure and his words have reached the host.
func _guest(at: Vector3, vis: float, noise := 0.0, move := "still", stance := "stand") -> void:
	_friend.global_position = at
	var s := _friend.stealth
	s.visibility = vis
	s.light = vis
	s.noise = noise
	s.move = move
	s.stance = stance
	_crouch = stance == "crouch"

# A guard who only starts looking once the guest's figure has glided to its spot.
func _placed(at: Vector3, vis: float, noise := 0.0, move := "still", stance := "stand", torch := true) -> void:
	_guest(at, vis, noise, move, stance)
	await _frames(FPS)
	await _new_guard(torch)

func _stand_in() -> Node3D:
	return _h.guards_sync.stand_ins.get(_c.my_id())

func _run() -> void:
	await process_frame
	var data := GameData.load_data("net")
	_h = _make("H")
	_c = _make("G1")
	var port := int(data["NET"]["port"]) + 71
	_check(_h.host("Janek", port) == OK, "host() failed")
	_c.join("127.0.0.1:%d" % port, "Ola")
	var end := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < end and not (_h.players.size() == 2 and _c.players.size() == 2):
		await process_frame
	_check(_h.players.size() == 2 and _c.players.size() == 2, "room did not fill")
	if _fails.is_empty():
		for n in [_h, _c]:
			n.raid.raid_place = "depot"
		await _world()
		var copy := Holder.new()   # the guest's side of the same place
		root.add_child(copy)
		_h.guards_sync.arrived(_holder)
		_c.guards_sync.arrived(copy)
		_c.guards_sync.player_fn = func(): return _friend
		physics_frame.connect(_pose)
		await _seen_and_hidden()
		await _heard()
		await _silence()
		await _sticks()
		await _reaches()
		await _cuff_noise()
		await _table()
		await _bytes()
		await _leaves()
	_c.leave()
	_h.leave()
	await process_frame
	if _fails.is_empty():
		print("NET GUARD SENSE OK")
		quit(0)
	else:
		print("NET GUARD SENSE FAIL: %s" % "; ".join(_fails))
		quit(1)

func _seen_and_hidden() -> void:
	await _placed(Vector3(0, 0, -6), 0.6)
	var t := await _wait(func(): return _brain.state == "chase", 5.0)
	print("lit guest 6 m in front: chase after %.2f s, states %s" % [t, str(_seen)])
	_check(t >= 0.0 and t <= 3.0, "a lit guest 6 m in front: chase after %.2f s" % t)
	_check(_brain._target == _stand_in(), "he chases something else")

	_wall.position = Vector3(0, 2, -4)
	await _placed(Vector3(0, 0, -8), 0.6)
	await _frames(5 * FPS)
	_check(_seen.is_empty(), "behind a wall he still noticed the guest: %s" % str(_seen))
	_wall.position = Vector3(100, 2, -4)

	# Dark and crouched at 8 m, his torch off: first a lone player (the control), then the guest.
	_guest(FAR, 0.0)
	await _frames(FPS)
	await _new_guard(false)
	_me.global_position = Vector3(0, 0, -8)
	_me.stealth_visibility = 0.038
	_me.stealth_light = 0.038
	await _frames(5 * FPS)
	_check(_seen.is_empty(), "control: a lone dark player at 8 m was noticed: %s" % str(_seen))
	_me.global_position = FAR
	_me.stealth_visibility = 0.0
	_me.stealth_light = 0.0
	await _placed(Vector3(0, 0, -8), 0.038, 0.0, "still", "crouch", false)
	await _frames(5 * FPS)
	_check(_seen.is_empty(), "a dark crouching guest at 8 m was noticed: %s" % str(_seen))
	_check(_stand_in() != null and _stand_in().is_sensed() and _stand_in().stealth.stance == "crouch", "the stand-in does not crouch / is not there")
	print("guest behind a wall 5 s: nothing; dark crouch at 8 m 5 s: nothing (lone player the same)")

func _heard() -> void:
	await _placed(Vector3(0, 0, 10), 0.05, 1.0, "run")
	var t := await _wait(func(): return _brain.state == "check", 8.0)
	var z0 := _guard.global_position.z
	await _frames(3 * FPS)
	print("guest running 10 m behind him: check after %.2f s, he walked %.1f m that way, states %s" % [t, _guard.global_position.z - z0, str(_seen)])
	_check(t >= 0.0 and _seen.slice(0, 2) == ["suspicious", "check"], "running behind him: %s" % str(_seen))
	_check(_guard.global_position.z > z0 + 2.0, "he did not go to look")

func _silence() -> void:
	await _placed(Vector3(0, 0, -14), 0.8)
	_check(await _wait(func(): return _brain.state == "chase", 6.0) >= 0.0, "no chase before the silence")
	_c.guards_sync.player_fn = func(): return null   # the line goes dead; his figure stays
	await _frames(int(1.3 * FPS))
	_check(not _stand_in().is_sensed(), "1.3 s of silence and he is still sensed")
	var t := await _wait(func(): return _brain.state == "search", 10.0)
	print("guest silent in a chase: search %.2f s later (unsensed after 1 s), then states %s" % [t + 1.3, str(_seen)])
	_check(t >= 0.0, "he never gave the silent guest up: %s" % str(_seen))
	_check(await _wait(func(): return _brain.state == "patrol", 60.0) >= 0.0, "he did not get back to his beat: %s" % str(_seen))
	_check(_seen == ["suspicious", "chase", "search", "return", "patrol"], "silent guest: states %s" % str(_seen))
	_c.guards_sync.player_fn = func(): return _friend

func _sticks() -> void:
	await _placed(Vector3(0, 0, -18), 1.0)
	_check(await _wait(func(): return _brain.state == "chase", 6.0) >= 0.0, "no chase on the guest")
	var target := _stand_in()
	_me.global_position = _guard.global_position + Vector3(0.5, 0.0, -3.0)   # right in front of him, lit
	_me.stealth_visibility = 1.0
	_me.stealth_light = 1.0
	var kept := true
	for i in int(2.0 * FPS):
		await physics_frame
		kept = kept and _brain.state == "chase" and _brain._target == target and _brain.best.get("player") != _me
	print("host steps 3 m in front during the chase: stays on the guest %s" % kept)
	_check(kept, "he switched to the nearer host")
	_check(_brain._last_seen_pos.distance_to(target.global_position) < 1.0, "his last-seen spot moved to the host")
	# The guest is lost by the normal rules; then the host is fair game.
	_c.guards_sync.player_fn = func(): return null
	_me.global_position = _guard.global_position + Vector3(0.0, 0.0, -10.0)
	var t := await _wait(func(): return _brain.state == "chase" and _brain._target == _me, 12.0)
	print("guest gone, host in view: chases the host after %.1f s, states %s" % [t, str(_seen)])
	_check(t >= 0.0, "with the guest lost he did not turn to the host: %s" % str(_seen))
	_me.global_position = FAR
	_me.stealth_visibility = 0.0
	_me.stealth_light = 0.0
	_c.guards_sync.player_fn = func(): return _friend

func _reaches() -> void:
	var gs := root.get_node("GameState")
	(gs.state["bag"] as Array).append_array(["stone", "stone"])
	await _placed(Vector3(0, 0, -18), 1.0)
	var dog := DogBrain.attach(_guard)
	var before: Dictionary = gs.state.duplicate(true)
	_eye.ticks = 0
	_check(await _wait(func(): return _brain.state == "chase", 6.0) >= 0.0, "no chase to the guest")
	var t := await _wait(func(): return _guard.get_state() == "hold" and _guard.global_position.distance_to(_friend.global_position) < 1.6, 10.0)
	_check(t >= 0.0, "he never reached the guest (%.1f m off, %s)" % [_guard.global_position.distance_to(_friend.global_position), str(_seen)])
	await _frames(FPS)   # the braking is over
	var at := _guard.global_position
	await _frames(10 * FPS)
	var apart := _guard.global_position.distance_to(_friend.global_position)
	print("reached the guest after %.1f s; 10 s later %.2f m from him, moved %.2f m, state %s; cuffed calls %d, dog %s, host eye ticks %d" % [
			t, apart, at.distance_to(_guard.global_position), _brain.state, _raid.calls, dog.state, _eye.ticks])
	_check(_brain.state == "chase" and at.distance_to(_guard.global_position) < 0.1 and apart > 0.9 and apart < 1.5, "he does not stand by him (%.2f m, %s)" % [apart, str(_seen)])
	_check(_seen == ["suspicious", "chase"], "states at the guest: %s" % str(_seen))
	_check(_raid.calls == 0 and _brain._cuff == null and _brain.caught_count == 0, "a cuff scene started on a guest")
	var changed: Array = []
	for k in gs.state:
		if var_to_str(gs.state[k]) != var_to_str(before.get(k)):
			changed.append(k)
	print("save keys changed while he stood by the guest: %s; bag %s, health %s" % [str(changed), str(gs.state.get("bag")), str(gs.state.get("health"))])
	_check(var_to_str(gs.state.get("bag")) == var_to_str(before.get("bag")) and var_to_str(gs.state.get("health")) == var_to_str(before.get("health")), "the host's bag or health changed")
	_check(not dog.is_off_lead() and dog.state != "loose", "the dog was let go at a guest (%s)" % dog.state)
	_check(_eye.ticks == 0, "the host's eye tick was fed %d times by a guest" % _eye.ticks)
	_friend.global_position += Vector3(0.0, 0.0, -5.0)
	await _frames(int(1.5 * FPS))
	_check(_guard.global_position.distance_to(at) > 2.0, "the guest walked off and he did not follow (%.2f m)" % _guard.global_position.distance_to(at))

# Rubbing the cuffs through on an edge behind him: the stroke itself, sent by the guest's cuffs.
func _cuff_noise() -> void:
	_guest(FAR, 0.0)
	await _frames(FPS)
	await _new_guard()
	await _frames(FPS)
	var cuffs := Cuffs.new()
	cuffs.player = _friend
	cuffs.net_guards = _c.guards_sync
	root.add_child(cuffs)
	var edge := Node3D.new()
	root.add_child(edge)
	edge.global_position = Vector3(0, 0, 9)
	cuffs._edge = edge
	var brain := _brain
	brain.set_physics_process(false)   # only the noise message can move him: in one process the direct call would too
	for g in [_guard]:
		g.remove_from_group("guard")
	cuffs._on_stroke(true)
	_guard.add_to_group("guard")
	var t := await _wait(func(): return brain.state == "check", 1.0)
	print("guest rubs his cuffs 9 m behind him: host's guard checks after %.2f s" % t)
	_check(t >= 0.0, "the guest's cuff noise never reached the host's guard")
	cuffs.queue_free()
	edge.queue_free()

# The farthest he notices each, on the guard's own maths: a lone player against a guest who came over the net.
func _table() -> void:
	var rows := [   # [name, vis, noise, move, stance, torch, what]
		["seen lit (lamp, standing)", 0.3, 0.0, "still", "stand", false, "sight"],
		["seen dark (crouched)", 0.038, 0.0, "still", "crouch", false, "sight"],
		["seen dark, in his torch beam", 0.064, 0.0, "still", "stand", true, "sight"],
		["heard walking", 0.0, 0.5, "walk", "stand", false, "hear"],
		["heard running", 0.0, 1.0, "run", "stand", false, "hear"]]
	print("how far he notices you (m, straight ahead)   lone / guest")
	for row in rows:
		_guest(Vector3(0, 0, -10), row[1], row[2], row[3], row[4])
		await _frames(FPS)
		await _new_guard(row[5])
		_brain.set_physics_process(false)
		if row[5]:
			_brain._looking = true   # the torch aimed ahead at chest height
			_brain._look_point = Vector3(0, 1.0, -10)
			_guard.model.look_at_point(_brain._look_point)
		await _frames(90)
		_me.stealth_visibility = row[1]
		_me.stealth_light = row[1]
		_me.stealth_noise = row[2]
		_me.stealth_move = row[3]
		var lone := _reach(_me, row[6])
		var guest := _reach(_stand_in(), row[6])
		print("  %-30s %5.1f / %5.1f" % [row[0], lone, guest])
		# The one difference: a crouched stand-in's chest is where the guest says he crouches; the lone fake has no stance.
		_check(absf(lone - guest) <= (0.5 if row[4] == "crouch" else 0.01), "%s: lone %.1f m, guest %.1f m" % [row[0], lone, guest])
		_me.global_position = FAR
	_me.stealth_visibility = 0.0
	_me.stealth_light = 0.0
	_me.stealth_noise = 0.0

func _reach(p: Node3D, what: String) -> float:
	var back := p.global_position
	var far := 0.0
	for i in range(2, 100):
		p.global_position = Vector3(0, 0, -i * 0.5)
		if float(_brain._perceive_player(p)[what]) >= 1.0:
			far = i * 0.5
	p.global_position = back
	return far

func _bytes() -> void:
	_guest(Vector3(20, 0, 20), 0.2, 0.5, "walk")
	await _new_guard()
	var sync: Node = _c.guards_sync
	var peer := _c.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	await _frames(FPS)
	var b0: int = sync.sense_bytes
	var n0: int = sync.sense_count
	peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	await _frames(10 * FPS)
	var wire := peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	print("guest -> host: %.1f messages/s of %d B = %d B/s (%d B/s on the wire with his pose and everything)" % [
			(sync.sense_count - n0) / 10.0, (sync.sense_bytes - b0) / maxi(1, sync.sense_count - n0), (sync.sense_bytes - b0) / 10, int(wire / 10.0)])
	_check(sync.sense_count - n0 >= 95 and sync.sense_count - n0 <= 105, "not about 10 a second: %d in 10 s" % (sync.sense_count - n0))
	# A bump shorter than a send interval is not lost.
	_c.guards_sync.player_fn = func(): return _friend
	_friend.stealth.noise = 0.9
	await physics_frame
	_friend.stealth.noise = 0.0
	var heard := await _wait(func(): return _stand_in().stealth_noise > 0.89, 0.5)
	_check(heard >= 0.0, "a one-frame bump was lost")

# The guest quits in the middle of a chase: no crash, he is lost.
func _leaves() -> void:
	await _placed(Vector3(0, 0, -14), 0.8)
	_check(await _wait(func(): return _brain.state == "chase", 6.0) >= 0.0, "no chase before he leaves")
	physics_frame.disconnect(_pose)
	_c.leave()
	var t := await _wait(func(): return _brain.state == "search", 10.0)
	_check(t >= 0.0 and _h.guards_sync.stand_ins.is_empty(), "guest left: state %s, stand-ins %d" % [_brain.state, _h.guards_sync.stand_ins.size()])
	print("guest leaves mid-chase: search after %.1f s" % t)
