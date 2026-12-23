# What a guest hears and sees of the host's guard and dog (#914): a host and a guest in ONE process, each with a real player and
# RaidRun; the host's guard has a real brain and dog, the guest's copy of him none. Checks: every bark, whine, growl and yelp and
# a guard's line reach the guest, on his copy; the tick on his eye and the guard's and dog's ticks on his bars are the ones the
# brains work out for him, the same as a lone player's at the same spot; the host's own HUD does not change because of him.
# Prints the bark delay (lone, guest), the mirrored loose dog's lag and the added bytes a second.
#   godot --headless --path godot -s res://test/net_guard_feedback_test.gd --fixed-fps 60
# Prints "NET GUARD FEEDBACK OK" (exit 0) or "NET GUARD FEEDBACK FAIL: <reasons>" (exit 1). How it sounds, two real machines and
# lag cannot be checked.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const DogSound := preload("res://scripts/npc/dog_sound.gd")
const FPS := 60
const FAR := Vector3(150.0, 0.0, 150.0)   # out of everybody's sight, hearing and smell

class Holder extends Node:
	var place_id := "depot"
	var guards: Array[GuardPatrol] = []
	func add_dog(i: int) -> DogBrain:
		return DogBrain.attach(guards[i])

var _fails: Array[String] = []
var _h: Node
var _c: Node
var _me: CharacterBody3D       # the host's player
var _friend: CharacterBody3D   # the guest's
var _gs: Node                  # the host's save (the real autoload)
var _ggs: Node                 # the guest's
var _hold := Holder.new()      # host guards
var _copy := Holder.new()      # the guest's copies
var _guard: GuardPatrol
var _brain: GuardBrain
var _dog: DogBrain
var _frame := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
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

# The guest's position goes the way the game sends it (10 a second).
func _pose() -> void:
	_frame += 1
	if _frame % 6 == 0 and _c != null and _c.online:
		_c.send_pose("", _friend.global_position, 0.0, false)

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

func _raid_run(side: Node, state: Node) -> void:
	var r := RaidRunScript.new()
	r.name = "RaidRun"
	r.set("place_id", "depot")
	r.set("vehicle_position", Vector3(30, 0, 30))
	side.add_child(r)
	r.set("_gs", state)
	r.set("running", false)   # no dawn in the middle of the test

func _player(parent: Node) -> CharacterBody3D:
	var p := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	parent.add_child(p)
	p.get_node("Stealth").set_physics_process(false)   # the test sets the levels itself
	p.get_node("Stealth").set_process(false)
	# The noise bar forgets a silent dog after `dogStale` seconds of WALL clock, the test steps game time: one stall of the
	# machine (0.6 s) emptied the host's bar just as it was read, and every later frame then "differed".
	var bar := p.get_node("NoiseBar")
	var n: Dictionary = (bar.get("_n") as Dictionary).duplicate()
	n["dogStale"] = INF
	bar.set("_n", n)
	p.collision_mask = 1   # two copies of one dog in one world: neither may stand in a player's way
	return p

func _world() -> void:
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.5, 0)
	root.add_child(floor_body)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-190, 0, -190), Vector3(190, 0, -190), Vector3(190, 0, 190), Vector3(-190, 0, 190)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	root.add_child(region)
	_h.get_parent().add_child(_hold)
	_c.get_parent().add_child(_copy)
	_raid_run(_h.get_parent(), _gs)
	_raid_run(_c.get_parent(), _ggs)
	_me = _player(_h.get_parent())
	_friend = _player(_c.get_parent())
	_friend.remove_from_group("player")   # on a real host he is not there
	_friend.collision_layer = 0           # nor is his body
	_me.set_physics_process(false)   # one keyboard: the walking test is the guest's alone
	_me.set_process_input(false)
	_hide(_me)
	_hide(_friend)
	var map := root.get_world_3d().navigation_map
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			break
		await physics_frame

# `p` at `at` with these numbers, as his own machine would have them.
func _show(p: Node3D, at: Vector3, vis := 0.0, noise := 0.0, move := "still", stance := "stand") -> void:
	p.global_position = at
	var st := p.get_node("Stealth")
	st.set("visibility", vis)
	st.set("light", vis)
	st.set("noise", noise)
	st.set("move", move)
	st.set("stance", stance)

func _hide(p: Node3D) -> void:
	_show(p, FAR + (Vector3(8, 0, 0) if p == _friend else Vector3.ZERO))

# One fresh guard at the origin facing -Z with his dog, and the guest's copy. `thinking` false: the man stands, only the dog lives.
func _new_guard(thinking := true) -> void:
	for h: Holder in [_hold, _copy]:
		for g in h.guards:
			g.queue_free()
		h.guards.clear()
	await _frames(2)
	for host: bool in [true, false]:
		var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
			"route": [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]}
		var g := GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
		g.drive_enabled = host and thinking
		var holder := _hold if host else _copy
		holder.guards.append(g)
		holder.add_child(g)
		if not host:
			g.collision_layer = 0
			g.collision_mask = 0
	_guard = _hold.guards[0]
	_brain = null
	if thinking:
		_brain = GuardBrain.attach(_guard)
		_brain.cfg["arrivalGrace"] = 0.0
		_brain.cfg["coneSway"] = 0.0
	_dog = DogBrain.attach(_guard)
	_dog.cfg["arrivalGrace"] = 0.0
	_h.guards_sync.arrived(_hold)
	_c.guards_sync.arrived(_copy)

func _stand_in() -> Node3D:
	return _h.guards_sync.stand_ins.get(_c.my_id())

func _run() -> void:
	await process_frame
	root.get_node("Places").set("autostart", false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	var data := GameData.load_data("net")
	_h = _make("H")
	_c = _make("G1")
	_h.state_sync.bind(_gs)
	_ggs = GameStateScript.new()
	root.add_child(_ggs)
	_c.state_sync.bind(_ggs)
	_ggs.reset_state()
	var port := int(data["NET"]["port"]) + 103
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
		_c.guards_sync.player_fn = func(): return _friend
		_h.loot.player_fn = func(_p): return _me
		physics_frame.connect(_pose)
		await _heard()
		await _line()
		await _ticks()
		await _bark_delay()
		await _dog_lag()
	_c.leave()
	_h.leave()
	await process_frame
	if _fails.is_empty():
		print("NET GUARD FEEDBACK OK")
		quit(0)
	else:
		print("NET GUARD FEEDBACK FAIL: %s" % "; ".join(_fails))
		quit(1)

# The host's dog barks at the host; the guest hears each bark from his copy of it.
func _heard() -> void:
	for i in 3:
		_check((DogSound.bark(i).data.size() > 1000), "no bark stream %d" % i)
	_check(DogSound.whine().data.size() > 1000 and DogSound.growl().data.size() > 1000, "no whine or growl stream")
	_hide(_me)
	_hide(_friend)
	await _frames(FPS)
	await _new_guard(false)
	await _frames(30)
	var at_host: Array = []   # [frame, host dog position]
	var at_guest: Array = []  # [what, frame, distance to the copy, distance to the host's dog]
	var copy_dog := func() -> Node3D: return _copy.guards[0].get_node_or_null("Dog")
	var host_bark := func(pos: Vector3): at_host.append([_frame, pos])
	var players: Array = []   # in a run with a window: the 3D sound that really started on the copy
	var guest_heard := func(what: String, at: Node3D):
		players.append_array(at.get_children().filter(func(n): return n is AudioStreamPlayer3D and n.playing and not players.has(n)))
		at_guest.append([what, _frame, at.global_position.distance_to((copy_dog.call() as Node3D).global_position), at.global_position.distance_to(_dog.global_position)])
	_dog.barked.connect(host_bark)
	_c.guards_sync.voiced_here.connect(guest_heard)
	var sent: int = _h.guards_sync.voice_bytes
	_show(_me, _dog.global_position + Vector3(0, 0, 5.0), 0.0, 0.0, "still", "crouch")
	_check(await _wait(func(): return _dog.barks >= 5, 12.0) >= 0.0, "the dog did not bark 5 times (%d)" % _dog.barks)
	_dog.set_physics_process(false)
	await _frames(20)
	var barks := at_guest.filter(func(e): return e[0] == "bark")
	var late := 0.0
	var off := 0.0
	var off_host := 0.0
	for i in mini(barks.size(), at_host.size()):
		late = maxf(late, (barks[i][1] - at_host[i][0]) / float(FPS))
		off = maxf(off, barks[i][2])
		off_host = maxf(off_host, barks[i][3])
	print("barks on the host %d, played on the guest %d: at most %.2f s late, %.2f m from the mirrored dog, %.2f m from the host's; whines %d" % [
			at_host.size(), barks.size(), late, off, off_host, at_guest.filter(func(e): return e[0] == "whine").size()])
	_check(at_host.size() >= 5 and barks.size() == at_host.size(), "barks %d, on the guest %d" % [at_host.size(), barks.size()])
	_check(late <= 0.3 and off <= 1.0 and off_host <= 1.0, "late %.2f s, %.2f / %.2f m" % [late, off, off_host])
	_check(at_guest.any(func(e): return e[0] == "whine"), "the whine did not reach him")
	at_guest.clear()
	_dog._voice("growl", 0.8)
	_dog._voice("yelp", 0.8)
	await _frames(10)
	_check(at_guest.map(func(e): return e[0]) == ["growl", "yelp"], "growl and yelp: %s" % [at_guest])
	print("growl and yelp reach him; sound messages %d bytes (6 a sound)" % [_h.guards_sync.voice_bytes - sent])
	if DisplayServer.get_name() != "headless":
		print("3D players started on his copy: %d" % players.size())
		_check(players.size() >= barks.size() + 2, "no 3D player started on the guest (%d)" % players.size())
	_dog.barked.disconnect(host_bark)
	_c.guards_sync.voiced_here.disconnect(guest_heard)

# The host is cuffed: the guard's "Spadaj." shows over the guest's copy of him, and goes away again.
func _line() -> void:
	_hide(_me)
	_hide(_friend)
	await _frames(FPS)
	await _new_guard()
	_dog.set_physics_process(false)
	var said := [-1]
	var heard := func(what: String, _at: Node3D):
		if what == "say":
			said[0] = _frame
	_c.guards_sync.voiced_here.connect(heard)
	_show(_me, Vector3(0, 0, -1.2))
	_brain._catch(_me)
	_check(await _wait(func(): return _guard.get_node_or_null("Says") != null, 15.0) >= 0.0, "the host's guard never spoke")
	var from := _frame
	var copy := _copy.guards[0]
	_check(await _wait(func(): return said[0] >= 0, 1.0) >= 0.0, "the line did not reach the guest")
	var say := copy.get_node_or_null("Says") as Label3D
	var shown := say != null and say.visible
	var gone := await _wait(func(): return say != null and not say.visible, 6.0)
	print("guard says \"%s\" on the host: over the guest's copy %s after %.2f s, gone %.1f s later" % [
			say.text if say != null else "", shown, (said[0] - from) / float(FPS), gone])
	_check(shown and say.text == "Spadaj." and gone > 3.0 and gone < 4.0, "bubble: shown %s, gone after %.2f" % [shown, gone])
	_c.guards_sync.voiced_here.disconnect(heard)
	_me.get_node("Cuffs").take_off()

func _eye(p: Node) -> Dictionary:
	return p.get_node("StealthEye").get("tick")

static func _diff(a: Dictionary, b: Dictionary, key: String) -> float:
	if a.is_empty() or b.is_empty():
		return 0.0 if a.is_empty() == b.is_empty() else INF
	return absf(float(a[key]) - float(b[key]))

# The guest creeps up on a guard with a dog for 10 s; the host stands still 20 m from him all along.
func _ticks() -> void:
	_hide(_me)
	_hide(_friend)
	await _frames(FPS)
	await _new_guard()
	_dog.cfg["noticeTime"] = 999.0   # it smells him, but no fit: the figures are what is measured
	_brain.cfg["reactionDelay"] = 999.0
	_guard.model.set_torch(false)   # his beam would light them and turn his head: both are to stand in the dark
	var host_spot := Vector3(12, 0, -16)
	_show(_me, host_spot, 0.0, 0.0, "still", "crouch")
	await _frames(FPS)
	OS.delay_msec(700)   # longer than dogStale: a slow machine must not change what is compared
	await physics_frame
	var host_before := var_to_str([_eye(_me), _bar(_me)])
	_check(not _eye(_me).is_empty() and not _bar(_me).is_empty(), "nothing on the host's HUD to compare: %s" % host_before)
	var from := Vector3(0, 0, -28)
	_show(_friend, from, 0.0, 0.0, "walk", "crouch")
	await _frames(FPS)
	var sent: int = _h.guards_sync.hud_bytes
	var worst := {"vis": 0.0, "noise": 0.0, "dog": 0.0}   # against the host's figure of the same frame
	var stale := {"vis": 0.0, "noise": 0.0, "dog": 0.0}   # against the nearest of the host's figures of the last 0.15 s (the wire)
	var past: Array = []
	var host_changed := 0
	var first := {}
	var last := {}
	for i in 10 * FPS:
		_show(_friend, from.lerp(Vector3(0, 0, -6), i / float(10 * FPS)), 0.0, 0.0, "walk", "crouch")
		await physics_frame
		var want := _figures(_eye(_stand_in()), _stand_in().get_node("NoiseBar").dogs)
		var got := _figures(_eye(_friend), _friend.get_node("NoiseBar").get("_dogs"))
		past.append(want)
		if past.size() > 9:
			past.pop_front()
		for k: String in worst:
			if want[k] <= 100.0 and got[k] <= 100.0:   # a tick that appears is one message late: the second figure covers it
				worst[k] = maxf(worst[k], absf(want[k] - got[k]))
			var near := INF
			for w: Dictionary in past:
				near = minf(near, absf(w[k] - got[k]))
			if past.size() == 9:
				stale[k] = maxf(stale[k], near)
		host_changed += 0 if var_to_str([_eye(_me), _bar(_me)]) == host_before else 1
		if i == 30:
			first = _eye(_friend).duplicate()
		last = _eye(_friend)
	var secs := 10.0
	print("10 s approach 30 -> 6 m: guest's eye tick %s -> %s" % [first, last])
	print("max difference guest screen / host's figure for him, same frame: eyes %.2f, ears %.2f, dog's ears %.2f points (the wire allowed for, 0.15 s: %.2f, %.2f, %.2f); host's own HUD changed on %d frames; HUD %.0f bytes/s" % [
			worst["vis"], worst["noise"], worst["dog"], stale["vis"], stale["noise"], stale["dog"], host_changed, (_h.guards_sync.hud_bytes - sent) / secs])
	_check(not first.is_empty() and not last.is_empty() and float(last["noise"]) < float(first["noise"]), "no tick on his eye")
	# the dog's figure moves in steps (5 sniffs a second), so for one wire delay the guest still shows the step before
	_check(stale["vis"] <= 1.0 and stale["noise"] <= 1.0 and stale["dog"] <= 1.0 and worst["vis"] <= 1.5 and worst["noise"] <= 1.5 and worst["dog"] <= 2.0, "guest's figures off: %s / %s" % [worst, stale])
	_check(host_changed == 0, "the host's HUD changed with the guest about")
	var vis_bar := _friend.get_node("VisibilityBar")
	var noise_bar := _friend.get_node("NoiseBar")
	_check(absf(float(vis_bar.get("guard_tick")) - float(_eye(_friend)["vis"])) < 0.01 or float(_eye(_friend)["vis"]) > 100.0, "visibility bar tick %s" % vis_bar.get("guard_tick"))
	_check(absf(float(noise_bar.get("guard_tick")) - float(_eye(_friend)["noise"])) < 0.01 and float(noise_bar.get("dog_tick")) > 0.0, "noise bar ticks %s %s" % [noise_bar.get("guard_tick"), noise_bar.get("dog_tick")])
	print("guest's bars: guard's eyes %.1f, guard's ears %.1f, dog's ears %.1f" % [vis_bar.get("guard_tick"), noise_bar.get("guard_tick"), noise_bar.get("dog_tick")])
	# the same spot, mirrored left to right: a lone player's figures and the guest's
	_show(_me, Vector3(3, 0, -12), 0.0, 0.0, "still", "crouch")
	_show(_friend, Vector3(-3, 0, -12), 0.0, 0.0, "still", "crouch")
	await _frames(2 * FPS)
	var lone := _eye(_me)
	var guest := _eye(_friend)
	print("standing 12 m off, lone / guest: eyes %.1f / %.1f, ears %.1f / %.1f" % [lone["vis"], guest["vis"], lone["noise"], guest["noise"]])
	_check(_diff(lone, guest, "vis") <= 1.0 and _diff(lone, guest, "noise") <= 1.0, "lone %s guest %s" % [lone, guest])
	_c.raid.waiting = true   # out of the raid: nothing stays on his eye
	await _frames(FPS)
	_check(_eye(_friend).is_empty() and _friend.get_node("NoiseBar").get("_dogs").is_empty(), "figures left after the raid: %s" % [_eye(_friend)])
	_c.raid.waiting = false
	await _frames(20)

# The three ticks as numbers (101 = none): the guard's eyes and ears, the dog's ears.
func _figures(tick: Dictionary, dogs: Dictionary) -> Dictionary:
	return {"vis": float(tick.get("vis", 101.0)), "noise": minf(101.0, float(tick.get("noise", 101.0))),
			"dog": float(dogs.values()[0]["noise"]) if not dogs.is_empty() else 101.0}

func _bar(p: Node) -> Array:
	var out: Array = []
	for d: Dictionary in p.get_node("NoiseBar").get("_dogs").values():
		out.append([d["noise"], d["smell"], d["hear"]])
	return out

# Crouched and still 5 m from a dog that has only just appeared: how long to the first bark. "gliding" = the guest is put there
# from across the map, so his figure (and the stand-in with it) is still on its way; "settled" = he has been there a while.
func _bark_delay() -> void:
	var t := {}
	var spot := Vector3.ZERO
	for who in ["lone", "guest gliding in", "guest settled"]:
		_hide(_me)
		_hide(_friend)
		await _frames(FPS)
		var p := _me if who == "lone" else _friend
		if who == "guest settled":
			_show(p, spot, 0.0, 0.0, "still", "crouch")
			await _frames(2 * FPS)
		await _new_guard(false)
		if who != "guest settled":
			spot = _dog.global_position + Vector3(0, -_dog.global_position.y, 5.0)
			_show(p, spot, 0.0, 0.0, "still", "crouch")
		t[who] = await _wait(func(): return _dog.state == "bark" and _dog.barks > 0, 8.0)
	print("first bark after: lone %.2f s, guest gliding in %.2f s, guest settled %.2f s" % [t["lone"], t["guest gliding in"], t["guest settled"]])
	_check(t["lone"] >= 0.0 and t["guest settled"] >= 0.0 and t["guest settled"] - t["lone"] <= 0.21, "a settled guest is barked at later: %s" % [t])

# The loose dog runs at the guest from 25 m: how far the copy on his screen is behind the host's.
func _dog_lag() -> void:
	_hide(_me)
	_show(_friend, Vector3(0, 0, -25))
	await _frames(FPS)
	await _new_guard(false)
	await _frames(20)
	_check(_dog.let_go(_stand_in()), "let_go refused")
	var copy := _copy.guards[0].get_node("Dog") as Node3D
	var running := 0.0
	var fastest := 0.0
	for i in 6 * FPS:
		await physics_frame
		running = maxf(running, copy.global_position.distance_to(_dog.global_position))
		fastest = maxf(fastest, _dog.speed_now)
	var rest := copy.global_position.distance_to(_dog.global_position)
	print("loose dog at %.1f m/s: the guest's copy at most %.2f m behind, %.2f m once it stands at him" % [fastest, running, rest])
	_check(fastest > 5.0 and running <= 1.0 and rest <= 0.05, "copy lag %.2f m, at rest %.2f" % [running, rest])
