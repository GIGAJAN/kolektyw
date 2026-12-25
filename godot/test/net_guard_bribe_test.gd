# The bribe of a friend in a joint raid (#1117): a host and a guest in ONE process, each with a real player and its own save
# state; the guard with a brain and the GuardBribe are the host's. The guest's E sends only "pay": the host checks its own
# offer and takes the room's money. Also: not paying, running away, and "pay" sent with no offer.
#   godot --headless --path godot -s res://test/net_guard_bribe_test.gd --fixed-fps 60
# Prints "NET GUARD BRIBE OK" (exit 0) or "NET GUARD BRIBE FAIL: <reasons>" (exit 1). Lag and two real machines are not checked.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const Controls := preload("res://scripts/controls.gd")
const FPS := 60
const POST := Vector3(0.0, 0.0, -30.0)    # by the station: nobody's ground (the bribe's rectangles are the depot's metres)
const SPOT := Vector3(0.0, 0.0, -36.0)    # in front of the guard at his post
const FAR := Vector3(150.0, 0.0, -150.0)
const LOOT := ["medal", "extension_cord", "stone"]

class Holder extends Node:
	var place_id := "depot"
	var guards: Array[GuardPatrol] = []
	var bribe: GuardBribe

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
	_me = _player()
	_friend = _player()
	_friend.remove_from_group("player")   # on a real host he is not there
	_friend.collision_layer = 0           # nor is his body
	_friend.collision_mask = 1
	_me.collision_mask = 1
	_show(_me, FAR, 0.0)
	_show(_friend, FAR, 0.0)
	var map := root.get_world_3d().navigation_map
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			break
		await physics_frame

func _make_guard(holder: Holder, host: bool) -> GuardPatrol:
	var def := {"id": "T", "variant": "kaban", "speed": 1.2, "runSpeed": 4.0, "start": 0,
		"route": [{"x": POST.x, "z": POST.z, "pause_s": 1000.0, "look_yaw": 0}]}
	var g := GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	g.drive_enabled = host
	holder.guards.append(g)
	holder.add_child(g)
	if not host:
		g.collision_layer = 0   # two copies of one man in one world: the guest's must not stand in the host's way
		g.collision_mask = 0
	return g

# A fresh guard and GuardBribe on the host, his copy on the guest; full bags, `money` in the room's till.
func _new(money := 100) -> void:
	_show(_friend, FAR, 0.0)
	for h: Holder in [_hold, _copy]:
		for g in h.guards:
			g.queue_free()
		h.guards.clear()
		if h.bribe != null:
			h.bribe.queue_free()
			h.bribe = null
	await _frames(3)
	_friend.get_node("Cuffs").take_off()
	for state in [_gs, _ggs]:
		state.state["bag"] = []
		state.state["confiscated"] = {}
		for id in LOOT:
			state.bag_add(id)
	_gs.state["money"] = money
	_gs.save_game()   # the room hears of the till
	_guard = _make_guard(_hold, true)
	_brain = GuardBrain.attach(_guard)
	_brain.cfg["arrivalGrace"] = 0.0
	_brain.cfg["coneSway"] = 0.0
	var brains: Array[GuardBrain] = [_brain]
	_hold.bribe = GuardBribe.create(GameData.load_data("depot6/guards")["bribe"], brains)
	_hold.add_child(_hold.bribe)
	_twin = _make_guard(_copy, false)
	_h.guards_sync.arrived(_hold)
	_c.guards_sync.arrived(_copy)
	await _frames(FPS)

func _show(p: Node3D, at: Vector3, vis := 0.8) -> void:
	p.global_position = at
	p.rotation = Vector3.ZERO
	var st := p.get_node("Stealth")
	st.set("visibility", vis)
	st.set("light", vis)

func _hud(p: Node) -> CanvasLayer:
	return p.get_node_or_null("BribeHud")

func _offer_up(p: Node) -> bool:
	return _hud(p) != null and _hud(p).offer_left > 0.0

func _press_e() -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = Controls.key_of("interact") as Key
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(4 if down else 2)

func _to_offer() -> void:
	_show(_friend, SPOT)
	_check(await _wait(func(): return _offer_up(_friend), 15.0) >= 0.0, "the guest got no offer (%s)" % _brain.state)

func _money() -> String:
	return "host %s, guest %s" % [_gs.state["money"], _ggs.state["money"]]

func _run() -> void:
	await process_frame
	root.get_node("Places").set("autostart", false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	var data := GameData.load_data("net")
	_h = _make("H")
	_c = _make("G1")
	_h.state_sync.bind(_gs)   # every new Net grabs the real GameState for itself first
	_h.state_sync.autosave = false
	_ggs = GameStateScript.new()
	root.add_child(_ggs)
	_c.state_sync.bind(_ggs)
	_ggs.reset_state()
	var port := int(data["NET"]["port"]) + 1117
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
		await _guest_pays()
		await _guest_does_not_pay()
		await _guest_runs()
		await _no_offer()
		physics_frame.disconnect(_pose)
	_c.leave()
	_h.leave()
	await process_frame
	if _fails.is_empty():
		print("NET GUARD BRIBE OK")
		quit(0)
	else:
		print("NET GUARD BRIBE FAIL: %s" % "; ".join(_fails))
		quit(1)

func _guest_pays() -> void:
	await _new()
	await _to_offer()
	await _frames(20)
	var line: String = _hud(_friend).offer_label.text if _hud(_friend) != null else ""
	_check(line == "[E] Daj w łapę: 40 rub.   5 s", "guest's line: '%s'" % line)
	_check(_twin.get_meta("brain_state") == "shakedown", "the guest's copy is in '%s'" % _twin.get_meta("brain_state"))
	_check(_hud(_me) == null and not _friend.get_node("Cuffs").grabbed, "the host got the line, or the guest is held")
	var say := _twin.get_node_or_null("Says") as Label3D
	var ru: String = say.text if say != null else ""
	await _press_e()
	await _wait(func(): return _ggs.state["money"] == 60, 2.0)
	var stand := _h.guards_sync.stand_ins[_c.my_id()] as Node3D
	var peace_line: String = _hud(_friend).peace_label.text
	print("guest pays: line '%s', he says '%s' on the guest; after E money %s, cuffed %s, line '%s'" % [
			line, ru, _money(), _friend.get_node("Cuffs").cuffed, peace_line])
	_check(_gs.state["money"] == 60 and _ggs.state["money"] == 60, "money after paying: %s" % _money())
	_check(not _friend.get_node("Cuffs").cuffed and (_ggs.state["bag"] as Array).size() == 3, "guest cuffed or bag touched")
	_check(not _offer_up(_friend) and peace_line.begins_with("Przymykają oko: "), "guest's peace line '%s'" % peace_line)
	_check(_brain.peace.has(stand.get_instance_id()) and not _brain.peace.has(_me.get_instance_id()), "the peace is not the guest's alone")
	_check(ru != "" and say.text != ru, "the bribed line did not reach the guest ('%s')" % say.text)
	# A second "pay" for the same offer does nothing.
	_c.guards_sync._send_pay()
	await _frames(30)
	_check(_gs.state["money"] == 60, "paid twice: %s" % _money())
	# Into the works: the host ends the peace, the guest's line goes.
	_show(_friend, Vector3(0.0, 0.0, 20.0), 0.0)
	var t := await _wait(func(): return _hud(_friend).peace_left <= 0.0, 2.0)
	_check(t >= 0.0 and not _brain.peace.has(stand.get_instance_id()), "into the works: the guest's peace stayed")

func _guest_does_not_pay() -> void:
	await _new()
	var host_bag := var_to_str(_gs.state["bag"])
	await _to_offer()
	var t := await _wait(func(): return _friend.get_node("Cuffs").cuffed, 15.0)
	print("guest does not pay: cuffed %.1f s after the offer, his bag %s, host bag %s, money %s, line gone %s" % [
			t, _ggs.state["bag"], _gs.state["bag"], _money(), not _offer_up(_friend)])
	_check(t > 5.0 and t < 12.0, "not paid: cuffed after %.1f s" % t)
	_check((_ggs.state["bag"] as Array).is_empty() and var_to_str(_gs.state["bag"]) == host_bag, "not paid: wrong bag taken")
	_check(_gs.state["money"] == 100 and not _offer_up(_friend) and not _me.get_node("Cuffs").cuffed, "not paid: money %s" % _money())

func _guest_runs() -> void:
	await _new()
	await _to_offer()
	await _frames(FPS)
	var drift := _guard.global_position.distance_to(_friend.global_position)
	_check(drift > 0.55 and drift < 1.3, "talking, the guard stands %.2f m from the guest" % drift)
	print("talking: the guard stands %.2f m from the guest" % drift)
	_show(_friend, _guard.global_position + Vector3(0.0, 0.0, -3.5))
	var t := await _wait(func(): return _brain.state == "chase" and not _offer_up(_friend), 2.0)
	_c.guards_sync._send_pay()
	var cuffed := await _wait(func(): return _friend.get_node("Cuffs").cuffed, 20.0)
	print("guest runs: chase after %.1f s, pay sent anyway: money %s, caught again: cuffed %s" % [t, _money(), cuffed >= 0.0])
	_check(t >= 0.0 and cuffed >= 0.0 and _gs.state["money"] == 100 and not _offer_up(_friend), "guest runs: %s, money %s" % [_brain.state, _money()])

func _no_offer() -> void:
	await _new()
	_c.guards_sync._send_pay()
	await _frames(30)
	print("guest sends 'pay' with no offer: money %s" % _money())
	_check(_gs.state["money"] == 100, "paid with no offer: %s" % _money())
	# The offer is the host's player's: the guest cannot pay it.
	_show(_me, SPOT)
	_check(await _wait(func(): return _offer_up(_me), 15.0) >= 0.0, "the host got no offer (%s)" % _brain.state)
	_c.guards_sync._send_pay()
	await _frames(30)
	print("guest sends 'pay' during the host's offer: money %s, offer still up %s" % [_money(), _offer_up(_me)])
	_check(_gs.state["money"] == 100 and _offer_up(_me), "the guest paid the host's offer: %s" % _money())
	_show(_me, FAR, 0.0)
	await _frames(FPS)
	# A poor till: cuffs at once, no offer.
	await _new(39)
	_show(_friend, SPOT)
	var offered := [false]
	var t := await _wait(func():
		offered[0] = offered[0] or _offer_up(_friend)
		return _friend.get_node("Cuffs").cuffed, 20.0)
	print("39 rubles in the till: guest cuffed %s, offered %s, money %s" % [t >= 0.0, offered[0], _money()])
	_check(t >= 0.0 and not offered[0] and _gs.state["money"] == 39, "poor: offered %s, money %s" % [offered[0], _money()])
