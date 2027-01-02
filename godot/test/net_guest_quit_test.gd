# What a guest's game costs him when it ends in the middle of a joint raid (#1266), with REAL processes: a host and a
# guest are separate Godots with their own save folders, and every "next launch" is a new one that goes the way the game
# starts (places.gd loads the save and settles it). Closing the window, the title menu's quit, a killed process and
# "leave the room" cost the share of the bag the host pays; a host who is gone or silent costs nothing.
#   godot --headless --path godot -s res://test/net_guest_quit_test.gd
# Prints "NET GUEST QUIT OK" (exit 0) or "NET GUEST QUIT FAIL: <reason>" (exit 1). The same script is also the host's and
# the guest's game (`-- role=...`): it does what the test writes into a command file and answers with what it sees.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const RaidRun := preload("res://scripts/raid_run.gd")

const BROUGHT := ["medal", "medal", "extension_cord", "telephone_cable", "medal"]
const NOTE := "Wyszedłeś w środku wyprawy."
const WARN := "Jesteś w środku wyprawy. Jeśli wyjdziesz, stracisz część torby."
const ANYWAY := "Wyjdź mimo to"
const PLACE := "carpark"          # a light raid place; the cart case needs the depot
const CHILD_LIFE_S := 280.0       # a child whose test died does not live on
const STEP_MS := 90000            # the longest one step may take (the depot loads slowly on a busy machine)

var _fails: Array[String] = []
var _all: Array = []              # every child started, so none is left behind
var _lanes_left := 0
var _root_dir := ""
var _port := 0
var _count := 0
var _kept := 0                    # pieces left of the five after walking out

# ---- one child, seen from the test ----

class Child:
	var pid := 0
	var home := ""   # its XDG_DATA_HOME / APPDATA
	var box := ""    # commands and answers
	var n := 0
	var dead := false

	# Asked once more after the end, Godot logs an error: remember the end.
	func running() -> bool:
		dead = dead or not OS.is_process_running(pid)
		return not dead

	func kill() -> void:
		if running():
			OS.kill(pid)
			dead = true

# ---- in the child ----

var _arg := {}
var _homes := 0

func _initialize() -> void:
	Engine.max_fps = 30   # many games run side by side: none of them may spin a whole core
	for a in OS.get_cmdline_user_args():
		_arg[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if _arg.has("role"):
		RaidRun.as_player = true   # a script run with -s counts as a tool; this one plays a player
		_child()
	else:
		root.get_node("Places").autostart = false
		_test()

func _write(path: String, data: Variant) -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func _wait(cond: Callable, ms := STEP_MS) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _pause(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	await _wait(func(): return Time.get_ticks_msec() >= end)

func _settled(place: String) -> bool:
	var places := root.get_node("Places")
	return String(places.current) == place and current_scene != null and not places.fading \
			and (place == "plots" or current_scene.get_node_or_null("RaidRun") != null)

func _raid_run() -> Node:
	return current_scene.get_node_or_null("RaidRun") if current_scene != null else null

func _snapshot() -> Dictionary:
	var gs := root.get_node("GameState")
	var net := root.get_node("Net")
	var places := root.get_node("Places")
	var menu := root.get_node("Menu")
	var stair: Variant = menu.get("_stair")
	var status := ""
	var action := ""
	if stair != null and stair.at_mail():
		status = String(stair.get("_status")["text"])
		var c: Dictionary = stair.screen.control("leave")
		action = String(c["plate"]["text"]) if not c.is_empty() else ""
	var cart: Dictionary = (gs.state["cart"] as Dictionary).get(_arg.get("place", PLACE), {})
	return {"bag": gs.state["bag"], "raidOn": gs.state["raidOn"], "place": String(places.current), "note": String(places.last_note),
		"msg": String(net.state_sync.last_message), "homes": _homes, "guest": gs.net_guest, "online": net.online,
		"quietS": (Time.get_ticks_msec() - int(net.state_sync._heard_ms)) / 1000.0, "players": net.players.size(), "cart": cart.get("load", []), "status": status, "action": action}

func _child() -> void:
	var born := Time.get_ticks_msec()
	await process_frame
	# The launch, as in the game: places.gd loads the save, settles a mark and puts the saved place up.
	await _wait(func(): return _settled("plots"))
	await _pause(0.3)
	var net := root.get_node("Net")
	net.skip_upnp = true
	var home: Callable = net.raid.home_fn
	net.raid.home_fn = func() -> void:
		_homes += 1
		home.call()
	_write(_arg["box"].path_join("reply_0.json"), _snapshot())
	var done := 0
	while Time.get_ticks_msec() - born < CHILD_LIFE_S * 1000.0:
		await process_frame
		var cmd := _read(_arg["box"].path_join("cmd.json"))
		if cmd.is_empty() or int(cmd["n"]) <= done:
			continue
		done = int(cmd["n"])
		var ok := await _do(String(cmd["do"]), cmd["arg"])
		var reply := _snapshot()
		reply["ok"] = ok
		_write(_arg["box"].path_join("reply_%d.json" % done), reply)
		if String(cmd["do"]) in ["close", "quit"]:
			quit()
			return
	quit(1)

func _do(what: String, arg: Variant) -> bool:
	var net := root.get_node("Net")
	var gs := root.get_node("GameState")
	var menu := root.get_node("Menu")
	var place := String(_arg.get("place", PLACE))
	match what:
		"host":
			return net.host("Janek", int(_arg["port"])) == OK
		"join":
			net.join("127.0.0.1:%s" % _arg["port"], "Ola")
			return await _wait(func(): return gs.net_guest)
		"propose":
			return net.raid.propose(place)
		"answer":
			if not await _wait(func(): return net.raid.vote_open):
				return false
			net.raid.answer(true)
			return true
		"arrive":
			return await _wait(func(): return _settled(place))
		"add":
			for id: String in arg:
				if not gs.bag_add(id):
					return false
			return true
		"finish":   # out through the way home
			_raid_run().leave_clean()
			if not net.raid.waiting:
				root.get_node("Places").go_home()
			return true
		"home":
			return await _wait(func(): return _settled("plots"))
		"reset":   # the host, between two cases: a fresh room
			net.leave()
			if _raid_run() != null:
				_raid_run().leave_clean()
				root.get_node("Places").go_home()
			if not await _wait(func(): return _settled("plots")):
				return false
			return net.host("Janek", int(_arg["port"])) == OK
		"close_room":
			net.leave()
			return true
		"cart":   # one piece off his back and onto the cart
			gs.bag_remove_at(0)
			var cart := get_first_node_in_group("scrap_cart")
			return cart != null and cart.add_item("medal")
		"save":
			return gs.save_game()
		"clock":
			net.state_sync.clock_every = float(arg)
			return true
		"slow_line":   # this computer would give a quiet line up in 5 s; over the internet it may take 30
			for id: int in net.players:
				if id != net.my_id() and (id == 1 or net.is_host):
					(net.get("_peer") as ENetMultiplayerPeer).get_peer(id).set_timeout(32, 30000, 60000)
			return true
		"menu":
			menu.open_pause()
			menu._friends_screen()
			for i in 5:
				await process_frame
			return menu.get("_stair") != null
		"pick_leave":
			menu._on_thing("leave")
			for i in 5:
				await process_frame
			return true
		"menu_close":
			menu._close()
			return true
		"close":   # the window's X: the engine tells every node, then quits
			root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
			return true
		"quit", "state":
			return true
	return false

# ---- the test ----

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

# user:// of a child whose data folder is `home` (Linux, Windows).
func _save_path(home: String) -> String:
	return home.path_join("godot" if OS.get_name() != "Windows" else "Godot").path_join("app_userdata") \
			.path_join(str(ProjectSettings.get_setting("application/config/name"))).path_join("save.json")

func _file(home: String) -> Dictionary:
	return _read(_save_path(home))

# A player's computer with a save on it.
func _computer(bag: Array, more := {}) -> String:
	_count += 1
	var home := _root_dir.path_join("pc%d" % _count)
	DirAccess.make_dir_recursive_absolute(_save_path(home).get_base_dir())
	var save := {"version": 2, "place": "plots", "money": 11, "bag": bag}
	save.merge(more)
	_write(_save_path(home), save)
	return home

# The game started on that computer; returns when it stands at home. [child, what it sees]
func _launch(home: String, role: String, port: int, place := PLACE) -> Array:
	var c := Child.new()
	_count += 1
	c.home = home
	c.box = _root_dir.path_join("box%d" % _count)
	DirAccess.make_dir_recursive_absolute(c.box)
	# The child inherits these: no other process shares its user://.
	OS.set_environment("XDG_DATA_HOME", home)
	OS.set_environment("XDG_CONFIG_HOME", home)
	OS.set_environment("APPDATA", home)
	c.pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"-s", (get_script() as Script).resource_path, "--", "role=" + role, "box=" + c.box, "port=%d" % port, "place=" + place])
	_all.append(c)
	return [c, await _answer(c, 0)]

func _answer(c: Child, n: int) -> Dictionary:
	var path := c.box.path_join("reply_%d.json" % n)
	await _wait(func(): return FileAccess.file_exists(path) or not c.running())
	await process_frame
	var got := _read(path)
	_check(not got.is_empty(), "no answer from a child (step %d, %s)" % [n, c.box.get_file()])
	return got

func _ask(c: Child, what: String, arg: Variant = null) -> Dictionary:
	c.n += 1
	_write(c.box.path_join("cmd.json"), {"n": c.n, "do": what, "arg": arg})
	var got := await _answer(c, c.n)
	_check(bool(got.get("ok", false)), "'%s' did not work in %s: %s" % [what, c.box.get_file(), str(got)])
	return got

func _kill(c: Child) -> void:
	c.kill()
	await _pause(0.3)

# Closing by the window or the menu, or a killed process; returns when the process is gone.
func _end(c: Child, how: String) -> void:
	if how == "kill":
		await _kill(c)
		return
	await _ask(c, how)
	_check(await _wait(func(): return not c.running(), 30000), "the game did not end after '%s'" % how)
	await _kill(c)

# The host's game, its room open.
func _room(port: int, place := PLACE, more := {}) -> Child:
	var got: Array = await _launch(_computer(BROUGHT, more), "host", port, place)
	await _ask(got[0], "host")
	return got[0]

# A guest joins and both drive to the raid.
func _raid(host: Child, port: int, bag: Array, place := PLACE, more := {}) -> Child:
	var got: Array = await _launch(_computer(bag, more), "guest", port, place)
	var g: Child = got[0]
	await _ask(g, "join")
	if place == "depot":   # its build stops a game for 10-20 s: neither side may drop the line over that
		await _ask(g, "slow_line")
		await _ask(host, "slow_line")
	await _ask(host, "propose")
	await _ask(g, "answer")
	await _ask(host, "arrive")
	await _ask(g, "arrive")
	await _marked(g, place)
	var f := _file(g.home)
	_check(f.get("raidOn") == place and f.get("bag") == bag, "in the raid the guest's file is %s %s" % [f.get("raidOn"), str(f.get("bag"))])
	_check(int(f.get("money", -1)) == 11, "the host's money in the guest's file: %s" % str(f.get("money")))
	return g

# A host who is busy building a big place sends no clock, and for that moment the guest's file holds no mark (by
# design, #1266). It is back once the host is heard: wait for that.
func _marked(g: Child, place: String) -> void:
	await _wait(func(): return _file(g.home).get("raidOn") == place, 60000)

# The next start of the game on that computer. Returns [pieces, mark, the latest note on the screen].
func _relaunch(home: String, port: int) -> Array:
	var got: Array = await _launch(home, "guest", port)
	var s: Dictionary = got[1]
	await _end(got[0], "quit")
	var f := _file(home)
	var bag: Array = s.get("bag", [])
	_check(f.get("bag") == bag and f.get("raidOn") == s.get("raidOn"), "after the launch the file is %s, the game %s" % [str(f.get("bag")), str(bag)])
	return [bag.size(), String(s.get("raidOn", "?")), String(s.get("note", "?"))]

# A walk-out: the share is taken once, with the note. `again`: the start after that takes nothing (a start is slow, so
# not every case asks).
func _paid(what: String, home: String, port: int, had: int, again := false) -> void:
	var first: Array = await _relaunch(home, port)
	print("%s: bag %d -> %d at the next launch, note '%s'" % [what, had, first[0], first[2]])
	_check(first[0] == _kept and first[1] == "" and first[2].begins_with(NOTE), "%s: first launch %s, want %d" % [what, str(first), _kept])
	if not again:
		return
	var second: Array = await _relaunch(home, port)
	print("%s: the launch after: %d, note '%s'" % [what, second[0], second[2]])
	_check(second[0] == _kept and not second[2].begins_with(NOTE), "%s: second launch %s" % [what, str(second)])

# Nothing is owed: everything is there, no note.
func _free(what: String, home: String, port: int, want: int) -> void:
	var f := _file(home)
	_check((f.get("bag", []) as Array).size() == want and f.get("raidOn") == "" and f.get("place") == "plots",
			"%s: file %s '%s' at %s, want %d" % [what, str(f.get("bag")), f.get("raidOn"), f.get("place"), want])
	var first: Array = await _relaunch(home, port)
	print("%s: file bag %d, next launch %d, note '%s'" % [what, (f.get("bag", []) as Array).size(), first[0], first[2]])
	_check(first[0] == want and not first[2].begins_with(NOTE), "%s: launch %s, want %d" % [what, str(first), want])

# a, b, c, d: the ways a guest's own game ends, and the host's for the same numbers.
func _own_ways(port: int) -> void:
	var host := await _room(port)
	var n := BROUGHT.size()
	for way: Array in [["a (window closed)", "close", n], ["b (menu quit, no close request)", "quit", n],
			["c+d (process killed; 3 brought + 2 found)", "kill", 3]]:
		var g := await _raid(host, port, BROUGHT.slice(0, int(way[2])))
		if int(way[2]) < n:
			await _ask(g, "add", BROUGHT.slice(int(way[2])))
		await _end(g, way[1])
		await _paid(way[0], g.home, port, n, way[1] == "close")
		await _ask(host, "reset")
	await _ask(host, "propose")
	await _ask(host, "arrive")
	await _end(host, "close")
	await _paid("the host, for comparison", host.home, port, n)

# e, i: a clean end and leaving after it, then leaving in the middle.
func _leaving(port: int) -> void:
	var host := await _room(port)

	var g := await _raid(host, port, BROUGHT)
	await _ask(g, "finish")
	await _ask(host, "finish")
	await _ask(g, "home")
	await _ask(g, "menu")
	var gone := await _ask(g, "pick_leave")
	print("i after the raid: one pick, online %s, bag %d, '%s'" % [str(gone.get("online")), (gone.get("bag", []) as Array).size(), gone.get("msg")])
	_check(gone.get("online") == false and (gone.get("bag", []) as Array).size() == BROUGHT.size() and gone.get("msg") == "",
			"i after the raid: %s" % str(gone))
	await _end(g, "close")
	await _free("e (out the normal way, left, closed)", g.home, port, BROUGHT.size())
	await _ask(host, "reset")

	g = await _raid(host, port, BROUGHT)
	await _ask(g, "menu")
	var warned := await _ask(g, "pick_leave")
	print("i first pick: still in the room %s, '%s', button '%s'" % [str(warned.get("guest")), warned.get("status"), warned.get("action")])
	_check(warned.get("guest") == true and warned.get("online") == true and warned.get("status") == WARN and warned.get("action") == ANYWAY
			and (warned.get("bag", []) as Array).size() == BROUGHT.size(), "i first pick: %s" % str(warned))
	var left := await _ask(g, "pick_leave")
	await _ask(g, "menu_close")
	await _ask(g, "home")
	await _pause(1.0)
	var home := await _ask(g, "state")
	print("i second pick: online %s, bag %d, home %d time(s), '%s'" % [str(left.get("online")), (home.get("bag", []) as Array).size(), int(home.get("homes", -1)), home.get("msg")])
	_check(left.get("online") == false and (home.get("bag", []) as Array).size() == _kept and int(home.get("homes", -1)) == 1
			and String(home.get("msg")).begins_with(NOTE) and home.get("raidOn") == "", "i second pick: %s" % str(home))
	await _end(g, "close")
	await _free("i (left the room mid-raid)", g.home, port, _kept)
	await _kill(host)

# h3, f: a host who goes quiet and comes back, then a closed room.
func _host_goes(port: int) -> void:
	var host := await _room(port)
	var g := await _raid(host, port, BROUGHT)
	await _pause(2.5)   # the host's clock has been heard
	await _ask(host, "clock", 1000.0)
	await _wait(func(): return _file(g.home).get("raidOn") == "", 40000)
	var quiet := _file(g.home)
	var age := float((await _ask(g, "state")).get("quietS", -1.0))
	await _ask(host, "clock", 2.0)
	await _wait(func(): return _file(g.home).get("raidOn") == PLACE, 40000)
	var back := _file(g.home)
	print("h3 the host's clock stops (heard %.1f s ago), then returns: mark in the file '%s' -> '%s'" % [age, quiet.get("raidOn"), back.get("raidOn")])
	_check(age >= _silent_s(), "h3: the mark left the file after only %.1f s" % age)
	_check(quiet.get("raidOn") == "" and quiet.get("bag") == BROUGHT and back.get("raidOn") == PLACE,
			"h3: silent %s, heard again %s" % [str(quiet.get("raidOn")), str(back.get("raidOn"))])

	await _ask(host, "close_room")
	await _ask(g, "home")
	var after := await _ask(g, "state")
	print("f host closes the room: bag %d, mark '%s', '%s'" % [(after.get("bag", []) as Array).size(), after.get("raidOn"), after.get("msg")])
	_check(after.get("guest") == false and after.get("raidOn") == "" and int(after.get("homes", -1)) == 1, "f: %s" % str(after))
	await _end(g, "close")
	await _free("f (host closed the room)", g.home, port, BROUGHT.size())
	await _kill(host)

# h1, h2: the host's game is gone without a goodbye and the line not given up yet. Two guests in one room: one closes
# the window, the other's game is killed.
func _dead_line(port: int) -> void:
	var host := await _room(port)
	var guests: Array[Child] = []
	for i in 2:
		var got: Array = await _launch(_computer(BROUGHT), "guest", port)
		await _ask(got[0], "join")
		guests.append(got[0])
	await _ask(host, "propose")
	for g in guests:
		await _ask(g, "answer")
	await _ask(host, "arrive")
	for g in guests:
		await _ask(g, "arrive")
		await _marked(g, PLACE)
		await _ask(g, "slow_line")
	await _pause(2.5)
	await _kill(host)
	var ways := [["h1 (silent host, window closed)", "close"], ["h2 (silent host, process killed)", "kill"]]
	for i in 2:
		var g := guests[i]
		await _wait(func(): return _file(g.home).get("raidOn") == "", 40000)   # the file follows, before anything is closed
		var s := await _ask(g, "state")
		print("%s: host unheard %.1f s, still in the room %s, mark in the file '%s'" % [ways[i][0], float(s.get("quietS", -1.0)), str(s.get("guest")), _file(g.home).get("raidOn")])
		_check(s.get("guest") == true and float(s.get("quietS", 0.0)) >= _silent_s(), "%s: the line was given up too early for the check" % ways[i][0])
	for i in 2:
		await _end(guests[i], ways[i][1])
	for i in 2:
		await _free(ways[i][0], guests[i].home, port, BROUGHT.size())

# g: the load on the cart is the host's, whatever the guest's game does.
func _cart(port: int) -> void:
	var mended := {"cart_repaired": true}
	var host := await _room(port, "depot", mended)
	var g := await _raid(host, port, BROUGHT, "depot", mended)
	await _ask(g, "cart")
	var end := Time.get_ticks_msec() + STEP_MS
	var before := await _ask(host, "state")
	while before.get("ok", false) and before.get("cart") != ["medal"] and Time.get_ticks_msec() < end:
		await _pause(0.3)
		before = await _ask(host, "state")
	await _ask(host, "save")
	var file_before: Array = ((_file(host.home).get("cart", {}) as Dictionary).get("depot", {}) as Dictionary).get("load", [])
	await _marked(g, "depot")   # the depot's build has stopped the host for longer than the line may be quiet
	await _end(g, "close")
	var after := await _ask(host, "state")
	while after.get("ok", false) and int(after.get("players", 0)) != 1 and Time.get_ticks_msec() < end:
		await _pause(0.3)
		after = await _ask(host, "state")
	await _ask(host, "save")
	var file_after: Array = ((_file(host.home).get("cart", {}) as Dictionary).get("depot", {}) as Dictionary).get("load", [])
	print("g cart load: host state %s -> %s, host save %s -> %s" % [str(before.get("cart")), str(after.get("cart")), str(file_before), str(file_after)])
	_check(before.get("cart") == ["medal"] and after.get("cart") == ["medal"] and file_before == ["medal"] and file_after == ["medal"],
			"g: the cart changed")
	# One piece is on the cart, four in the bag: the launch takes half of the four, and his own file only.
	var next: Array = await _relaunch(g.home, port)
	print("g the guest's next launch: bag 4 -> %d" % next[0])
	_check(next[0] == 2 and next[2].begins_with(NOTE), "g relaunch: %s" % str(next))
	await _kill(host)

func _silent_s() -> float:
	return float(GameData.load_data("net")["GUEST_KEEP"]["hostSilentS"])

func _lane(work: Callable) -> void:
	await work.call()
	_lanes_left -= 1

func _test() -> void:
	await process_frame
	_root_dir = OS.get_user_data_dir().path_join("guest_quit_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_root_dir)
	_port = int(GameData.load_data("net")["NET"]["port"]) + 400 + OS.get_process_id() % 300
	_kept = BROUGHT.size() - roundi(BROUGHT.size() * float(GameData.load_data("raid")["RAID"]["failDropShare"]))
	var started := Time.get_ticks_msec()
	# Independent rooms side by side, each on its own port.
	var lanes: Array[Callable] = [_own_ways.bind(_port), _leaving.bind(_port + 1), _host_goes.bind(_port + 2),
		_dead_line.bind(_port + 3), _cart.bind(_port + 4)]
	_lanes_left = lanes.size()
	for work in lanes:
		_lane(work)
	if not await _wait(func(): return _lanes_left == 0, 270000):
		_fails.append("a case did not finish")
	for c: Child in _all:
		c.kill()
	print("%d game starts, %.0f s" % [_all.size(), (Time.get_ticks_msec() - started) / 1000.0])
	if _fails.is_empty():
		_remove(_root_dir)
		print("NET GUEST QUIT OK")
		quit(0)
	else:
		print("NET GUEST QUIT FAIL: " + "; ".join(_fails))
		quit(1)

func _remove(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_remove(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
