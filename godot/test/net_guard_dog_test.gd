# The host's dog and a guest (#913): a host and a guest in ONE process, each with a real player, a real RaidRun and its own save
# state; the host's guard has a real brain and dog, the guest's copy of him none (net_guards.gd mirrors it). Checks: a guest is
# smelt and barked at where a lone player is; a chasing guard lets the dog go at him; the hold and the bites land on HIS machine
# only; ladder, paused screen, cuffs, a late bite, sausage, stone, knock-out and leaving end them; the dog keeps its first quarry.
# Prints the lone / guest detection table.
#   godot --headless --path godot -s res://test/net_guard_dog_test.gd --fixed-fps 60
# Prints "NET GUARD DOG OK" (exit 0) or "NET GUARD DOG FAIL: <reasons>" (exit 1). Lag, two real machines, fairness and what the
# guest hears cannot be checked.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const KnockoutScript := preload("res://scripts/knockout.gd")
const FPS := 60
const FAR := Vector3(150.0, 0.0, 150.0)   # out of everybody's sight, hearing and smell

class Holder extends Node:
	var place_id := "depot"
	var guards: Array[GuardPatrol] = []
	func add_dog(i: int) -> DogBrain:
		return DogBrain.attach(guards[i])

# The guest's legs are saved on HIS computer: one process has only one /root/GameState.
class GuestHealth extends "res://scripts/player_health.gd":
	var save: Node
	func _state() -> Node:
		return save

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
	var old := _friend.get_node("Health")
	_friend.remove_child(old)
	old.free()
	var health := GuestHealth.new()
	health.save = _ggs
	health.name = "Health"
	_friend.add_child(health)
	_friend.health = health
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

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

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

func _legs(state: Node) -> float:
	return float((state.state["health"] as Dictionary).get("legs", 60.0))

func _hold_f() -> float:
	return _friend.health.hold_factor()

# The host's screen and save: never touched by what happens to the guest.
func _host_side() -> String:
	return var_to_str([_gs.state["bag"], _gs.state["health"], _me.health.hold_factor(), _me.health._caption_left, _me.health._bite_told])

# A new dog let go at the guest, who stands at `at`, fresh; returns once the first bite has landed on his machine.
func _bitten_guest(at := Vector3(0, 0, -12), health := {}) -> void:
	_friend.process_mode = Node.PROCESS_MODE_INHERIT
	_friend.set_physics_process(true)
	_ggs.state["health"] = health
	_friend.health._bite_told = false
	_show(_friend, at)
	await _frames(FPS)
	await _new_guard(false)
	await _frames(20)
	var before := _legs(_ggs)
	_check(_dog.let_go(_stand_in()), "let_go at the guest refused")
	_check(await _wait(func(): return _legs(_ggs) != before, 8.0) >= 0.0, "the dog never bit him (%s)" % _dog.state)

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
	var port := int(data["NET"]["port"]) + 97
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
		_friend.get_node("Throwing").set("net_loot", _c.loot)
		physics_frame.connect(_pose)
		await _smelt()
		await _table()
		await _released_and_bites()
		await _first_quarry()
		await _out_of_reach()
		await _thrown()
		await _knocked_out()
		await _leaves()
	_c.leave()
	_h.leave()
	await process_frame
	if _fails.is_empty():
		print("NET GUARD DOG OK")
		quit(0)
	else:
		print("NET GUARD DOG FAIL: %s" % "; ".join(_fails))
		quit(1)

# Crouched, still, dark, 5 m from the dog (his nose reaches 6 m there): first a lone player, then the guest.
func _smelt() -> void:
	for who in ["lone", "guest"]:
		_hide(_me)
		_hide(_friend)
		await _frames(FPS)
		await _new_guard(false)
		await _frames(30)
		var p := _me if who == "lone" else _friend
		_show(p, _dog.global_position + Vector3(0, 0, 5.0), 0.0, 0.0, "still", "crouch")
		var t := await _wait(func(): return _dog.state == "bark" and _dog.barks > 0, 6.0)
		print("%s crouched still 5 m from the dog: barking after %.2f s" % [who, t])
		_check(t >= 0.0, "%s at 5 m not barked at (%s)" % [who, _dog.state])
		if who == "guest":
			_check(_dog.best.get("player") == _stand_in(), "it barks at something else")
	var guest_dog := _copy.guards[0].get_node_or_null("Dog") as DogBrain
	_check(guest_dog != null and await _wait(func(): return guest_dog.state == "bark", 1.0) >= 0.0, "the guest does not see the dog bark")

# How far the dog finds each, on its own maths (m): a lone player against a guest who came over the net.
func _table() -> void:
	var rows := [   # [name, noise, move, stance, what]
		["smelt crouched still", 0.0, "still", "crouch", "smell"],
		["smelt creeping crouched", 0.0, "walk", "crouch", "smell"],
		["smelt standing or walking", 0.0, "walk", "stand", "smell"],
		["smelt running", 0.0, "run", "stand", "smell"],
		["heard walking", 0.5, "walk", "stand", "hear"],
		["heard running", 1.0, "run", "stand", "hear"]]
	print("how far the dog finds you (m)          lone / guest")
	for row in rows:
		_show(_friend, Vector3(0, 0, 10), 0.0, row[1], row[2], row[3])
		await _frames(FPS)
		await _new_guard(false)
		await _frames(30)
		_dog.set_physics_process(false)
		_show(_me, FAR, 0.0, row[1], row[2], row[3])
		var lone := _reach(_me, row[4])
		var guest := _reach(_stand_in(), row[4])
		print("  %-34s %5.1f / %5.1f" % [row[0], lone, guest])
		_check(lone > 0.0 and absf(lone - guest) <= 0.01, "%s: lone %.1f m, guest %.1f m" % [row[0], lone, guest])
	_hide(_me)
	_hide(_friend)

func _reach(p: Node3D, what: String) -> float:
	var back := p.global_position
	var far := 0.0
	for i in range(2, 160):
		p.global_position = _dog.global_position + Vector3(0, -_dog.global_position.y, i * 0.5)
		if bool(_dog.perceive(p)[what]):
			far = i * 0.5
	p.global_position = back
	return far

# The whole way: the guard sees him, chases, lets the dog go; it bites him, holds him, bites again. The host stays whole.
func _released_and_bites() -> void:
	_gs.state["health"] = {}
	_gs.state["bag"] = ["medal"]
	_ggs.state["health"] = {}
	_show(_friend, Vector3(0, 0, -20), 1.0)
	await _frames(FPS)
	var before := _host_side()
	await _new_guard()
	var chase := await _wait(func(): return _brain.state == "chase" and _brain._target == _stand_in(), 6.0)
	_check(chase >= 0.0, "guard: no chase on the guest (%s)" % _brain.state)
	var t := await _wait(func(): return _dog.state == "loose", 8.0)
	var want := float(GameData.load_data("guard_brain")["BRAIN"]["releaseDogAfter"])
	print("guard chases the guest: dog let go after %.2f s of chase (data %.1f s), quarry is the guest %s" % [t, want, _dog.quarry == _stand_in()])
	_check(t >= 0.0 and absf(t - want) < 0.3 and _dog.quarry == _stand_in(), "release: %.2f s, state %s" % [t, _dog.state])
	_brain.set_physics_process(false)   # the man would cuff him: here only the dog goes on
	_guard.drive_enabled = false
	_show(_friend, _friend.global_position)
	t = await _wait(func(): return _legs(_ggs) < 60.0, 8.0)
	var cap: Node = _friend.health.get("_caption")
	print("dog reaches him after %.2f s: guest legs 60 -> %.0f, speed x%.2f, caption on his screen %s; host unchanged %s" % [
			t, _legs(_ggs), _hold_f(), cap != null and cap.visible, _host_side() == before])
	_check(t >= 0.0 and _legs(_ggs) == 50.0, "first bite: legs %.0f" % _legs(_ggs))
	_check(cap != null and cap.visible, "no caption for the guest")
	var bite: Dictionary = _dog.cfg["bite"]
	_check(is_equal_approx(_hold_f(), float(bite["slow"])), "held: x%.2f" % _hold_f())
	_check(_host_side() == before, "the host changed: %s -> %s" % [before, _host_side()])
	# held, he walks away: half speed, and the dog stays with him
	var away := _friend.global_position - _dog.global_position
	_friend.global_rotation.y = atan2(-away.x, -away.z)
	_key(KEY_W, true)
	var from := _friend.global_position
	var n := 0.0
	var speed := 0.0
	var second := -1.0
	for i in int(4.0 * FPS):
		await physics_frame
		n += 1.0 / FPS
		speed = maxf(speed, Vector2(_friend.velocity.x, _friend.velocity.z).length())
		if second < 0.0 and _legs(_ggs) <= 40.0:
			second = n
	_key(KEY_W, false)
	var walk := float((_friend.get("_cfg") as Dictionary)["walkSpeed"])
	print("held, walking: %.2f m/s (walk %.1f x %.2f), %.1f m in 4 s, second bite %.2f s after the first (data %.1f), legs %.0f" % [
			speed, walk, float(bite["slow"]), from.distance_to(_friend.global_position), second, bite["every"], _legs(_ggs)])
	_check(absf(speed - walk * float(bite["slow"])) < 0.15, "held speed %.2f m/s" % speed)
	_check(second >= 0.0 and absf(second - float(bite["every"])) < 0.35, "second bite after %.2f s" % second)
	_check(_host_side() == before, "the host changed after two bites")

# Both in view: the dog (and his man) keep the one they started on, either way round.
func _first_quarry() -> void:
	for first in ["guest", "host"]:
		_ggs.state["health"] = {}
		_gs.state["health"] = {}
		_hide(_me)
		_show(_friend, Vector3(0, 0, -20), 1.0 if first == "guest" else 0.0)
		if first == "host":
			_hide(_friend)
		await _frames(FPS)
		await _new_guard()
		var p: Node3D = null
		if first == "host":
			_show(_me, Vector3(0, 0, -20), 1.0)
		_check(await _wait(func(): return _dog.state == "loose", 12.0) >= 0.0, "%s first: dog never let go" % first)
		p = _dog.quarry
		_check(p == (_stand_in() if first == "guest" else _me), "%s first: quarry wrong" % first)
		_brain.set_physics_process(false)
		_guard.drive_enabled = false
		var other := _me if first == "guest" else _friend
		_show(other, _dog.global_position + Vector3(2.5, -_dog.global_position.y, 0.0), 1.0, 1.0, "run")
		var kept := true
		for i in int(3.0 * FPS):
			await physics_frame
			kept = kept and _dog.quarry == p and _dog.state == "loose"
		print("%s first, the other 2.5 m from the dog and lit: stays on the first %s; let_go at the other %s" % [
				first, kept, _dog.let_go(_me if first == "guest" else _stand_in())])
		_check(kept and _dog.quarry == p, "%s first: it switched" % first)
		_check((_gs.state["health"] as Dictionary).is_empty() if first == "guest" else (_ggs.state["health"] as Dictionary).is_empty(),
				"%s first: the other was bitten" % first)
		_hide(_me)
		_hide(_friend)
		_me.health._holds.clear()
		_me.health._bite_told = false
		_me.health._caption_left = 0.0
		_gs.state["health"] = {}

# Ladder, paused screen, cuffs: the hold ends and no bite lands. A bite that is late on the way is dropped by his machine.
func _out_of_reach() -> void:
	for how in ["ladder", "paused screen", "cuffed"]:
		await _bitten_guest()
		var legs := _legs(_ggs)
		var cuffs := _friend.get_node("Cuffs")
		if how == "ladder":
			_friend.set_physics_process(false)
			_friend.get("_ladder").set("active", true)
		elif how == "paused screen":
			_friend.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
		else:
			cuffs.put_on()
		var t := await _wait(func(): return _hold_f() == 1.0, 0.5)
		await _frames(6 * FPS)
		print("%s: hold ends after %.2f s, legs %.0f -> %.0f in 6 s, host's dog %s" % [how, t, legs, _legs(_ggs), _dog.state])
		_check(t >= 0.0 and _legs(_ggs) == legs, "%s: held x%.2f, legs %.0f" % [how, _hold_f(), _legs(_ggs)])
		if how == "cuffed":
			_check(_dog.state != "loose", "cuffed: the dog stayed loose")
			_check(not _dog.let_go(_stand_in()), "cuffed: sent after him again")
			cuffs.take_off()
		else:
			_check(_dog.state == "loose", "%s: it should wait, is %s" % [how, _dog.state])
			# the lag case: the host's bite was already on the way
			_c.guards_sync._bitten(10.0, "x")
			_check(_legs(_ggs) == legs, "%s: a late bite landed" % how)
			if how == "ladder":
				_friend.get("_ladder").set("active", false)
				_friend.set_physics_process(true)
			else:
				_friend.process_mode = Node.PROCESS_MODE_INHERIT
			_check(await _wait(func(): return _legs(_ggs) < legs, 4.0) >= 0.0, "%s over: it should bite again" % how)
		await _frames(30)

# The guest throws: the real Throwing on his side, only the host's copy of the thing lives on (his own is freed at once).
func _throw(what: String, down_deg: float) -> void:
	var bag: Array = (_gs.state["bag"] as Array).duplicate()
	_gs.state["bag"] = [what]   # one process: Throwing takes it from the one /root/GameState
	var throwing := _friend.get_node("Throwing")
	var to := _dog.global_position - _friend.global_position
	_friend.global_rotation.y = atan2(-to.x, -to.z)
	_friend.get("_head").rotation.x = deg_to_rad(-down_deg)
	await _frames(2)
	for d in _hold.guards:   # on his computer there is only the copy to aim at
		(d.get_node("Dog") as Node).remove_from_group("dog")
	_check(throwing.begin(what), "%s: begin" % what)
	var thing: Node3D = throwing.release()
	thing.free()
	for d in _hold.guards:
		(d.get_node("Dog") as Node).add_to_group("dog")
	_gs.state["bag"] = bag

func _thrown() -> void:
	for what in ["stone", "bottle"]:
		await _bitten_guest()
		await _frames(30)   # it stands at his leg; the copy on his screen has caught up
		var legs := _legs(_ggs)
		var t0 := 0.0
		await _throw(what, 45.0)
		var hit := await _wait(func(): return _dog._back > 0.0, 1.0)
		_check(hit >= 0.0, "%s: the guest's throw did not hit the host's dog" % what)
		_check(await _wait(func(): return _hold_f() == 1.0, 0.5) >= 0.0, "%s: the guest is still held" % what)
		var far := 0.0
		while t0 < 10.0 and _legs(_ggs) == legs:
			await physics_frame
			t0 += 1.0 / FPS
			far = maxf(far, Vector2(_dog.global_position.x - _friend.global_position.x, _dog.global_position.z - _friend.global_position.z).length())
		var back := float(_dog.cfg["bite"]["stoneBackOff"])
		print("guest throws a %s at the dog on his leg: hit, backs off to %.2f m, next bite %.1f s later (data %.0f s + the run in)" % [what, far, t0, back])
		_check(t0 >= back - 0.1 and t0 < back + 1.5 and far > 3.0, "%s: backed %.2f m for %.2f s" % [what, far, t0])
	await _bitten_guest()
	await _frames(30)
	var legs := _legs(_ggs)
	await _throw("sausage", 0.0)
	var t := await _wait(func(): return _dog.state == "sausage", 3.0)
	await _frames(6 * FPS)
	print("guest throws a sausage while held: dog at it after %.2f s, hold x%.2f, legs %.0f -> %.0f, dog %s %.1f m from the meat" % [
			t, _hold_f(), legs, _legs(_ggs), _dog.state, _dog.global_position.distance_to(_dog.lure_pos)])
	_check(t >= 0.0 and _hold_f() == 1.0 and _legs(_ggs) == legs and _dog.global_position.distance_to(_dog.lure_pos) < 1.0, "sausage")

# Both zones gone on HIS machine: the usual knock-out there; the host's dog lets go and goes back.
func _knocked_out() -> void:
	var before := _host_side()
	await _bitten_guest(Vector3(0, 0, -12), {"legs": 5.0, "arms": 5.0})
	var t := await _wait(func(): return _dog.state in ["return", "heel"], 2.0)
	var side := _c.get_parent()
	var outs := side.get_children().filter(func(n): return n.get_script() == KnockoutScript)
	print("guest knocked out (legs %.0f): knock-out on his side %s, host's dog %s after %.2f s, heel again after %.1f s; host unchanged %s" % [
			_legs(_ggs), outs.size() == 1, _dog.state, t, await _wait(func(): return _dog.state == "heel", 20.0), _host_side() == before])
	_check(outs.size() == 1 and side.get_node("RaidRun").get("_leaving"), "no knock-out on the guest's side")
	_check(t >= 0.0 and _dog.quarry == null and _hold_f() == 1.0, "the dog stayed on a knocked-out man (%s)" % _dog.state)
	_check(_host_side() == before, "the host changed (knock-out)")
	for n in outs:
		n.free()   # before he wakes up in a cellar this test does not have
	side.get_node("RaidRun").set("_leaving", false)

func _leaves() -> void:
	var before := _host_side()
	await _bitten_guest()
	_check(_hold_f() < 1.0, "not held before leaving")
	physics_frame.disconnect(_pose)
	_c.leave()
	var t := await _wait(func(): return _dog.state in ["return", "heel"], 3.0)
	print("guest disconnects while held: host's dog %s after %.2f s, stand-ins %d, guest's slow x%.2f" % [
			_dog.state, t, _h.guards_sync.stand_ins.size(), _hold_f()])
	_check(t >= 0.0 and t <= 2.0 and _dog.quarry == null and _h.guards_sync.stand_ins.is_empty(), "guest left: dog %s" % _dog.state)
	_check(_hold_f() == 1.0, "the guest who left is still slowed")
	await _frames(2 * FPS)
	_check(_host_side() == before, "the host changed (guest left)")
