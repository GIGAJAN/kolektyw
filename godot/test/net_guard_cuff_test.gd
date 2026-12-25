# The host's guard cuffs the guest (#912): a host and a guest in ONE process, each with a real player, a real RaidRun and its
# own save state; the host's guard has a real brain, the guest's copy of him none (net_guards.gd mirrors it). First a lone
# player is cuffed (the control), then the guest: same bag, same crate (the test's own), cuffs, "Spadaj."; the host's bag, health and cuffs
# untouched; both guards pose; peace for the guest only; while cuffed he is left alone (#957), the free one beside him is chased
# (and the reverse), and after freeing himself he is chased only after the grace; a silent or gone guest mid-scene drops it.
#   godot --headless --path godot -s res://test/net_guard_cuff_test.gd --fixed-fps 60
# Prints "NET GUARD CUFF OK" (exit 0) or "NET GUARD CUFF FAIL: <reasons>" (exit 1). Lag, two real machines and how the scene
# looks on the guest's screen cannot be checked.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const CuffPropsScript := preload("res://scripts/cuff_props.gd")
const FPS := 60
const FAR := Vector3(150.0, 0.0, 150.0)   # out of everybody's sight and hearing
const SPOT := Vector3(0.0, 0.0, -6.0)     # in front of the guard at his post
const LOOT := ["medal", "extension_cord", "stone"]

class Holder extends Node:
	var place_id := "depot"
	var guards: Array[GuardPatrol] = []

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
var _twin: GuardPatrol         # the guest's copy of _guard
var _frame := 0
var _says := ""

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
	r.set("place_id", "depot")
	r.set("vehicle_position", Vector3(30, 0, 30))
	side.add_child(r)
	r.set("_gs", state)
	r.set("running", false)   # no dawn in the middle of the test

func _player() -> CharacterBody3D:
	var p := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(p)
	p.get_node("Stealth").set_physics_process(false)   # the test sets the levels itself
	return p

func _show(p: Node3D, at: Vector3, vis := 0.8) -> void:
	p.global_position = at
	var st := p.get_node("Stealth")
	st.set("visibility", vis)
	st.set("light", vis)

func _hide(p: Node3D) -> void:
	_show(p, FAR + (Vector3(5, 0, 0) if p == _friend else Vector3.ZERO), 0.0)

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
	var props := CuffPropsScript.new()
	props.set("place_id", "test")
	props.set("data", {"crate": {"pos": [40, 0, 40], "yawDeg": 0}})
	root.add_child(props)
	_h.get_parent().add_child(_hold)
	_c.get_parent().add_child(_copy)
	_raid_run(_h.get_parent(), _gs)
	_raid_run(_c.get_parent(), _ggs)
	_me = _player()
	_friend = _player()
	_friend.remove_from_group("player")   # on a real host he is not there
	_friend.collision_layer = 0           # nor is his body
	_friend.collision_mask = 1
	_me.collision_mask = 1
	_hide(_me)
	_hide(_friend)
	var map := root.get_world_3d().navigation_map
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			break
		await physics_frame

func _make_guard(at_z: float, holder: Holder, host: bool) -> GuardPatrol:
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": 0, "z": at_z, "pause_s": 1000.0, "look_yaw": 0}]}
	var g := GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	g.drive_enabled = host
	holder.guards.append(g)
	holder.add_child(g)
	if not host:
		g.collision_layer = 0   # two copies of one man in one world: the guest's must not stand in the host's way
		g.collision_mask = 0
	return g

func _brain_of(g: GuardPatrol) -> GuardBrain:
	var b := GuardBrain.attach(g)
	b.cfg["arrivalGrace"] = 0.0
	b.cfg["coneSway"] = 0.0
	return b

# One fresh guard at his post facing -Z, and the guest's copy of him.
func _new_guards() -> void:
	for h: Holder in [_hold, _copy]:
		for g in h.guards:
			g.queue_free()
		h.guards.clear()
	await physics_frame
	_guard = _make_guard(0.0, _hold, true)
	_brain = _brain_of(_guard)
	_twin = _make_guard(0.0, _copy, false)
	_h.guards_sync.arrived(_hold)
	_c.guards_sync.arrived(_copy)

func _cuffs(p: Node) -> Node:
	return p.get_node("Cuffs")

func _stand_in() -> Node3D:
	return _h.guards_sync.stand_ins.get(_c.my_id())

func _says_on(g: GuardPatrol) -> bool:
	var s := g.get_node_or_null("Says") as Label3D
	return s != null and s.visible and s.text == "Spadaj."

func _crate(state: Node) -> Array:
	return (state.state["confiscated"] as Dictionary).get("test", [])

func _loot(state: Node) -> void:
	state.state["bag"] = []
	state.state["confiscated"] = {}
	for id in LOOT:
		state.bag_add(id)
	_check((state.state["bag"] as Array).size() == 3, "the bag did not take 3 things: %s" % str(state.state["bag"]))

func _host_side() -> String:
	return var_to_str([_gs.state["bag"], _gs.state["confiscated"], _gs.state["health"], _cuffs(_me).cuffed, _cuffs(_me).grabbed])

func _run() -> void:
	await process_frame
	root.get_node("Places").set("autostart", false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	var data := GameData.load_data("net")
	_h = _make("H")
	_c = _make("G1")
	_h.state_sync.bind(_gs)   # every new Net grabs the real GameState for itself first
	_ggs = GameStateScript.new()
	root.add_child(_ggs)
	_c.state_sync.bind(_ggs)
	_ggs.reset_state()
	var port := int(data["NET"]["port"]) + 89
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
		physics_frame.connect(_pose)
		var lone := await _lone()
		await _guest_caught(lone)
		await _host_in_peace()
		await _one_cuffed_one_free(_friend, _me)
		await _one_cuffed_one_free(_me, _friend)
		await _silent()
		await _leaves()
	_c.leave()
	_h.leave()
	await process_frame
	if _fails.is_empty():
		print("NET GUARD CUFF OK")
		quit(0)
	else:
		print("NET GUARD CUFF FAIL: %s" % "; ".join(_fails))
		quit(1)

# The control: the host's own player, alone, caught by the same guard. {bag, crate}
func _lone() -> Dictionary:
	_loot(_gs)
	await _new_guards()
	_show(_me, SPOT)
	_check(await _wait(func(): return _brain.state == "caught", 15.0) >= 0.0, "lone: never caught (%s)" % _brain.state)
	var t := await _wait(func(): return _brain.state != "caught", 8.0)
	var res := {"bag": (_gs.state["bag"] as Array).duplicate(), "crate": _crate(_gs).duplicate()}
	_check(_cuffs(_me).cuffed and _says_on(_guard), "lone: not cuffed or no line")
	_show(_me, SPOT)
	var again := await _wait(func(): return _brain.state in ["chase", "caught"], 45.0)   # past the 30 s peace
	print("lone: cuffing %.1f s, bag %s, crate %s; standing in view 45 s (still cuffed): chased %s, state %s" % [
			t, str(res["bag"]), str(res["crate"]), again >= 0.0, _brain.state])
	_check(again < 0.0, "lone: chased again after %.1f s, still cuffed" % again)
	await _free(_me, "lone")
	_hide(_me)
	await _frames(FPS)
	return res

# He takes the cuffs off in view of the guard's post: chased, but only after the grace.
func _free(p: Node3D, who: String) -> void:
	await _wait(func(): return _brain.state in ["patrol", "return"], 10.0)
	_cuffs(p).take_off()
	var t := await _wait(func(): return _brain.state == "chase", 20.0)
	var grace := float(_brain.cfg["freeGrace"])
	print("%s: cuffs off in view, chased %.1f s later (grace %.0f s)" % [who, t, grace])
	_check(t >= grace and t < grace + 6.0, "%s: chased %.1f s after getting free" % [who, t])

# Both in view, one in cuffs (no peace left): the free one is chased, the cuffed one is not.
func _one_cuffed_one_free(bound: CharacterBody3D, free: CharacterBody3D) -> void:
	await _new_guards()
	_hide(_me)
	_hide(_friend)
	var who := "guest" if bound == _friend else "host"
	_cuffs(bound).put_on()
	await _frames(FPS)   # the guest's cuffs reach the host
	_show(bound, SPOT)
	_show(free, SPOT + Vector3(1.0, 0.0, -1.0))   # the free one is a little farther
	var bound_node: Node3D = _stand_in() if bound == _friend else _me
	var free_node: Node3D = _stand_in() if free == _friend else _me
	var t := await _wait(func(): return _brain.state == "chase", 6.0)
	print("%s cuffed, the other free, both in view: chase after %.1f s, at the free one %s" % [who, t, _brain._target == free_node])
	_check(t >= 0.0 and _brain._target == free_node, "%s cuffed: no chase of the free one (%s)" % [who, _brain.state])
	_hide(free)
	var other := await _wait(func(): return _brain.state in ["chase", "caught"] and _brain._target == bound_node, 30.0)
	_check(other < 0.0, "%s cuffed: chased after %.1f s" % [who, other])
	_hide(bound)
	_cuffs(bound).take_off()
	await _frames(2 * FPS)

func _guest_caught(lone: Dictionary) -> void:
	_gs.state["bag"] = []
	_gs.state["confiscated"] = {}
	_gs.bag_add("stone")   # the host's own things
	_gs.bag_add("medal")
	_loot(_ggs)
	await _new_guards()
	var other := _make_guard(60.0, _hold, true)   # a mate, far off for now
	var other_brain := _brain_of(other)
	_copy.guards.append(_make_guard(60.0, _copy, false))
	await _frames(FPS)
	var before := _host_side()
	_show(_friend, SPOT)
	var t := await _wait(func(): return _brain.state == "chase", 6.0)
	_check(t >= 0.0 and _brain._target == _stand_in(), "guest: no chase")
	_check(await _wait(func(): return _brain.state == "caught", 10.0) >= 0.0, "guest: never caught (%s)" % _brain.state)
	var apart := _guard.global_position.distance_to(_friend.global_position)
	_check(await _wait(func(): return _cuffs(_friend).grabbed, 1.0) >= 0.0, "the guest's machine started no scene")
	var sync: Node = _c.guards_sync
	var scene: CuffScene = sync._scene
	_check(scene != null and scene.guard == _twin and scene.player == _friend, "the scene is not on the guest's copy and player")
	_check(not _friend.is_physics_processing() and not _friend.is_processing_input(), "the guest is not held")
	_h.guards_sync._tell_caught(_guard, _c.my_id())   # a second word about the same catch
	await _frames(int(2.5 * FPS))
	var poses := [_guard.model.get_state(), _twin.model.get_state()]
	_check(poses == ["cuff", "cuff"], "cuffing pose host / guest: %s" % str(poses))
	_check(sync._scene == scene, "a second scene started")
	var off := _guard.global_position.distance_to(_twin.global_position)
	var near := _guard.global_position.distance_to(_friend.global_position)
	_check(near > 0.55 and near < 1.3 and off < 0.3, "cuffing: host guard %.2f m from the guest, copies %.2f m apart" % [near, off])
	other.global_position = _friend.global_position + Vector3(0.0, 0.0, 1.0)   # the mate at arm's reach, facing him
	_check(await _wait(func(): return not _cuffs(_friend).grabbed, 5.0) >= 0.0, "the guest's scene never ended")
	var told := _says_on(_twin)
	_check(await _wait(func(): return _brain.state != "caught", 2.0) >= 0.0, "the host's guard is stuck cuffing")
	print("guest: caught %.2f m off; poses host/guest %s, host guard %.2f m from him, %.2f m between the two copies" % [apart, str(poses), near, off])
	_check(told and _says_on(_guard), "no 'Spadaj.' (host %s, guest %s)" % [_says_on(_guard), told])
	_check(_cuffs(_friend).cuffed and not _cuffs(_friend).grabbed, "the guest is not cuffed")
	_check(_friend.is_physics_processing() and _friend.is_processing_input(), "the guest did not get control back")
	_check(_ggs.state["bag"] == lone["bag"] and _crate(_ggs) == lone["crate"], "guest bag %s crate %s, lone %s / %s" % [
			str(_ggs.state["bag"]), str(_crate(_ggs)), str(lone["bag"]), str(lone["crate"])])
	_check(_host_side() == before, "the host changed: %s -> %s" % [before, _host_side()])
	print("guest: bag %s -> %s, crate %s (lone the same), cuffed %s; host bag %s, health and cuffs unchanged %s" % [
			str(LOOT), str(_ggs.state["bag"]), str(_crate(_ggs)), _cuffs(_friend).cuffed, str(_gs.state["bag"]), _host_side() == before])
	# The mate at his side during the peace: nothing.
	_check(await _wait(func(): return other_brain.state in ["chase", "caught"], 3.0) < 0.0, "a second guard took him during the peace")
	_hold.guards.erase(other)
	other.queue_free()
	# He stands in view of the guard's post past the 30 s peace: left alone as long as he is cuffed, as alone.
	_show(_friend, SPOT)
	var again := await _wait(func(): return _brain.state in ["chase", "caught"], 45.0)
	print("guest: stands in view 45 s, still cuffed: chased %s, state %s" % [again >= 0.0, _brain.state])
	_check(again < 0.0, "guest chased again after %.1f s, still cuffed" % again)
	await _free(_friend, "guest")
	_hide(_friend)
	await _frames(2 * FPS)

# Peace is for the one caught: the host steps into view during the guest's.
func _host_in_peace() -> void:
	await _new_guards()
	await _frames(FPS)
	_show(_friend, SPOT)
	_check(await _wait(func(): return _brain.state == "caught", 15.0) >= 0.0, "second run: never caught")
	_check(await _wait(func(): return _brain.state != "caught", 8.0) >= 0.0, "second run: stuck cuffing")
	_show(_friend, SPOT)
	_show(_me, _guard.global_position + Vector3(0.5, 0.0, -5.0))
	_brain.guard.rotation.y = 0.0
	var t := await _wait(func(): return _brain.state == "chase" and _brain._target == _me, 12.0)
	print("host steps into view during the guest's peace: chased after %.1f s (guest ignored: %s)" % [t, _brain.peace.has(_stand_in().get_instance_id())])
	_check(t >= 0.0, "the host was not chased during the guest's peace (%s)" % _brain.state)
	_hide(_me)
	_hide(_friend)
	_cuffs(_friend).take_off()
	await _frames(2 * FPS)

func _start_cuffing() -> void:
	await _new_guards()
	await _frames(FPS)
	_show(_friend, SPOT)
	_check(await _wait(func(): return _brain.state == "caught", 15.0) >= 0.0, "never caught (%s)" % _brain.state)
	await _frames(FPS)

# Gone quiet but still connected (his raid ended): the host drops it.
func _silent() -> void:
	var before := _host_side()
	await _start_cuffing()
	_c.guards_sync.player_fn = func(): return null
	var t := await _wait(func(): return _brain.state in ["return", "patrol", "search"], 3.0)
	print("guest silent mid-scene: guard %s after %.1f s" % [_brain.state, t])
	_check(t >= 0.0 and t <= 2.0 and _brain._cuff == null, "silent guest: guard %s after %.1f s" % [_brain.state, t])
	_check(_host_side() == before, "the host changed (silent guest)")
	_c.guards_sync.player_fn = func(): return _friend
	await _frames(4 * FPS)
	_hide(_friend)
	_cuffs(_friend).take_off()
	await _frames(FPS)

func _leaves() -> void:
	var before := _host_side()
	await _start_cuffing()
	physics_frame.disconnect(_pose)
	_c.leave()
	var t := await _wait(func(): return _brain.state in ["return", "patrol", "search"], 3.0)
	print("guest disconnects mid-scene: guard %s after %.1f s, stand-ins %d" % [_brain.state, t, _h.guards_sync.stand_ins.size()])
	_check(t >= 0.0 and t <= 2.0 and _brain._cuff == null and _h.guards_sync.stand_ins.is_empty(), "guest left: guard %s after %.1f s" % [_brain.state, t])
	await _frames(5 * FPS)
	_check(_host_side() == before, "the host changed (guest left)")
