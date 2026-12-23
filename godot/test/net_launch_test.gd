# The finale in a shared cellar (#868): a host and a guest in ONE process (the autoload Net is the host, its default multiplayer
# has the same paths as the guest's "G/Net"), each with his own copy of the allotments in his own viewport. Checks: the guest
# elsewhere gets only the flag and finds the launched elevator later; with both on the plots one pull starts the film for both,
# two pulls in one instant give one film each; the host's night passes once; Esc held skips only your own.
#   godot --headless --path godot -s res://test/net_launch_test.gd --fixed-fps 60      prints "NET LAUNCH OK"
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const GameData := preload("res://scripts/game_data.gd")

var _fails: Array[String] = []
var _h: Node        # the autoload Net
var _g: Node
var _hgs: Node      # the real GameState: both scenes read it
var _ggs: Node
var _launches := [0, 0]

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)
	root.get_node("Places").autostart = false
	root.get_node("Places").current = "plots"
	_run()

func _until(cond: Callable, ms := 6000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _plots() -> Node:
	var view := SubViewport.new()
	view.own_world_3d = true
	root.add_child(view)
	var place: Node = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	view.add_child(place)
	for i in 20:
		await physics_frame
	return place

func _films(place: Node) -> Array:
	return place.get_children().filter(func(n: Node) -> bool: return n.has_method("length") and not n.is_queued_for_deletion())

func _run() -> void:
	await process_frame
	_hgs = root.get_node("GameState")
	_hgs.reset_state()
	_hgs.state["elevator"]["stage"] = 6
	_hgs.state["minutes"] = 1000.0
	_ggs = GameStateScript.new()
	_h = root.get_node("Net")
	_h.skip_upnp = true
	_h.get_node("NetView").send_local = false
	_h.state_sync.autosave = false
	_h.state_sync.clock_every = 1000.0
	var side := Node.new()
	side.name = "G"
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/G"))
	_g = NetScript.new()
	_g.name = "Net"
	_g.skip_upnp = true
	side.add_child(_g)
	_g.get_node("NetView").send_local = false
	_g.state_sync.bind(_ggs)
	_h.state_sync.bind(_hgs)   # the new Net grabbed the real GameState: hand it back
	_g.state_sync.bind(_ggs)
	_hgs.on_commit = _h.state_sync.flush
	var port := int(GameData.load_data("net")["NET"]["port"]) + 37
	_check(_h.host("Janek", port) == OK, "host() failed")
	_g.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func(): return _h.players.size() == 2 and _ggs.net_guest), "room did not fill")
	_h.state_sync.launch_started.connect(func(): _launches[0] += 1)
	_g.state_sync.launch_started.connect(func(): _launches[1] += 1)

	# 1. The host is elsewhere (no scene of the plots), the guest pulls: the flag for both, the night does not jump.
	var day := int(_hgs.state["day"])
	_g.state_sync.ask_launch()
	_check(await _until(func(): return _ggs.state["elevator"]["launched"] and _launches[1] == 1), "the guest's pull did not come back")
	_check(_hgs.state["elevator"]["launched"] and int(_hgs.state["elevator"]["launchDay"]) == day + 1, "host: %s" % _hgs.state["elevator"])
	_check(int(_ggs.state["elevator"]["launchDay"]) == day + 1, "guest: %s" % _ggs.state["elevator"])
	_check(int(_hgs.state["day"]) == day and absf(_hgs.state["minutes"] - 1000.0) < 30.0, "nobody of the host's on the plots, yet the night passed")
	var later := await _plots()
	_check(_films(later).is_empty(), "a film for somebody who came later")
	_check(later.get_node("ElevatorSite").has_node("Flown") and later.get_node("ElevatorSite/Lever").is_down, "he finds it as before")
	later.get_parent().free()

	# 2. Both on the plots. The guest's copy hears the guest's Net.
	_hgs.state["elevator"] = {"stage": 6, "donated": {}, "launched": false, "launchDay": 0, "heard": 0, "heardDay": 0}
	_h.state_sync.flush()
	_check(await _until(func(): return not _ggs.state["elevator"]["launched"]), "reset did not reach the guest")
	_launches = [0, 0]
	var a := await _plots()
	var b := await _plots()
	var sa := a.get_node("ElevatorSite")
	var sb := b.get_node("ElevatorSite")
	_h.state_sync.launch_started.disconnect(sb.on_launch_started)
	_g.state_sync.launch_started.connect(sb.on_launch_started)
	sa.get_node("Lever")._on_used()   # both levers in the same instant
	_g.state_sync.ask_launch()
	_check(await _until(func(): return _films(a).size() == 1 and _films(b).size() == 1), "films: host %d, guest %d" % [_films(a).size(), _films(b).size()])
	for i in 30:
		await process_frame
	_check(_films(a).size() == 1 and _films(b).size() == 1 and _launches == [1, 1], "two pulls: films %d / %d, starts %s" % [_films(a).size(), _films(b).size(), _launches])
	if _films(a).size() == 1 and _films(b).size() == 1:
		var fa: Node = _films(a)[0]
		var fb: Node = _films(b)[0]
		_check(fa.phase == "pull" and fb.phase == "pull" and not paused, "phases %s / %s, paused %s" % [fa.phase, fb.phase, paused])
		_check(int(_hgs.state["day"]) == day + 1 and absf(_hgs.state["minutes"] - 360.0) < 30.0, "day %d, %.0f min" % [_hgs.state["day"], _hgs.state["minutes"]])
		_check(sa.get_node("Lever").is_down and sb.get_node("Lever").is_down, "a lever still up")
		for i in 400:
			await process_frame
		fb._esc = true   # only the guest holds Esc
		var ida := fa.get_instance_id()
		var idb := fb.get_instance_id()
		_check(await _until(func(): return not is_instance_id_valid(idb), 20000), "the guest's film does not skip")
		_check(is_instance_valid(fa) and fa.phase in ["pull", "liftoff", "lookdown"], "the host's film was skipped with it")
		_check(await _until(func(): return not is_instance_id_valid(ida), 120000), "the host's film does not end")
	for i in 5:
		await process_frame
	for site: Node in [sa, sb]:
		_check(site.has_node("Flown") and not site.get_node("Look/Stage6_Launch").visible, "a copy does not end launched")
	_check(_hgs.state["elevator"]["launched"] and _ggs.state["elevator"]["launched"], "flags %s %s" % [_hgs.state["elevator"], _ggs.state["elevator"]])
	_check(int(_hgs.state["day"]) == day + 1, "the night passed twice: day %d" % _hgs.state["day"])

	_g.leave()
	_h.leave()
	_check(not _ggs.state["elevator"]["launched"], "the guest's own save flew too")
	DirAccess.remove_absolute("user://save.json")
	_ggs.free()
	if _fails.is_empty():
		print("NET LAUNCH OK")
		quit(0)
	else:
		print("NET LAUNCH FAIL: " + "; ".join(_fails))
		quit(1)
