# Sleep in company (#1038, net_sleep.gd): a host and two guests in ONE process, each with his own GameState and his own
# legs and arms. All yes = the same new hour and day on all three and each mends; Heat cools once. One no, silence or a
# leave = nothing happens and the asker hears why. No vote during a raid, a raid vote or the elevator film. Then the real
# bed: with a friend in the room it asks first, alone in the room it works as ever.
#   godot --headless --path godot -s res://test/net_sleep_vote_test.gd
# Prints "NET SLEEP VOTE OK" (exit 0) or "NET SLEEP VOTE FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")

# A player's own legs and arms in this one process: his state, not the autoload's.
class SideHealth extends "res://scripts/player_health.gd":
	var side_gs: Node
	func _state() -> Node:
		return side_gs

var _fails: Array[String] = []
var host: Node
var g1: Node
var g2: Node
var port := 0

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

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
	var gs: Node = GameStateScript.new()
	gs.save_path = "user://save_%s.json" % label
	n.state_sync.bind(gs)
	n.state_sync.autosave = false
	n.state_sync.clock_every = 1000.0   # only the sleep may move a guest's clock here
	n.state_sync.flush_every = 0.1
	n.state_sync.away_fn = func() -> bool: return n.raid.raid_place != ""
	n.raid.trip_fn = func(_p: Dictionary): pass
	n.raid.home_fn = func(): pass
	var health := SideHealth.new()
	health.side_gs = gs
	health.process_mode = Node.PROCESS_MODE_DISABLED
	side.add_child(health)
	n.sleep.health_fn = func() -> Node: return health
	n.set_meta("gs", gs)
	n.set_meta("health", health)
	return n

func _gs(n: Node) -> Node:
	return n.get_meta("gs")

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _quiet(ms := 300) -> void:
	await _until(func(): return false, ms)

# The same hour, day and Heat on all three; everybody hurt the same.
func _night(hour: float, day: int, heat: float) -> void:
	_gs(host).state["minutes"] = hour * 60.0
	_gs(host).state["day"] = day
	_gs(host).state["heat"] = heat
	host.state_sync.flush()
	for n: Node in [host, g1, g2]:
		_gs(n).state["minutes"] = hour * 60.0
		_gs(n).state["health"] = {"legs": 20, "arms": 10, "splint": true}
		n.raid.last_message = ""
		n.sleep.last_note = ""
	await _quiet(200)

func _shot(n: Node) -> String:
	var s: Dictionary = _gs(n).state
	var h: Node = n.get_meta("health")
	return "day %d %.0f min, heat %.0f, legs %.0f arms %.0f" % [int(s["day"]), float(s["minutes"]), float(s["heat"]), h.hp("legs"), h.hp("arms")]

func _open_everywhere() -> bool:
	return await _until(func(): return host.raid.vote_open and g1.raid.vote_open and g2.raid.vote_open)

func _closed_everywhere() -> bool:
	return await _until(func(): return not (host.raid.vote_open or g1.raid.vote_open or g2.raid.vote_open))

func _nothing_happened(what: String, before: Array) -> void:
	var now := [_shot(host), _shot(g1), _shot(g2)]
	_check(now == before, "%s: somebody slept: %s -> %s" % [what, str(before), str(now)])

func _run() -> void:
	await process_frame
	await process_frame
	root.get_node("Places").autostart = false
	host = _make("HostSide")
	g1 = _make("Guest1")
	g2 = _make("Guest2")
	port = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 23
	_check(host.host("Janek", port) == OK, "host() failed")
	g1.join("127.0.0.1:%d" % port, "Ola")
	g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return _gs(g1).net_guest and _gs(g2).net_guest and host.players.size() == 3, 20000), "the room did not fill")

	await _all_yes()
	await _refusals()
	await _not_now()
	await _real_bed()

	if _fails.is_empty():
		print("NET SLEEP VOTE OK")
		quit(0)
	else:
		print("NET SLEEP VOTE FAIL: " + "; ".join(_fails))
		quit(1)

func _all_yes() -> void:
	# 23:00, asked by a guest: up at 07:00, a new day, everybody rested.
	await _night(23.0, 1, 40.0)
	g1.sleep.propose("morning")
	_check(await _open_everywhere(), "no vote on all screens")
	_check(g2.raid.vote_kind == "sleep" and g2.raid.vote_place == "07:00" and g2.raid.vote_yes == [g1.my_id()], "wrong vote: %s %s %s" % [g2.raid.vote_kind, g2.raid.vote_place, str(g2.raid.vote_yes)])
	var line: String = g2.raid._vote_line.text
	print("  line: ", line)
	_check(line.begins_with("Ola chce spać do 07:00.") and line.contains("[T] tak") and line.contains("[N] nie"), "wrong line: " + line)
	host.raid.answer(true)
	await _quiet(200)
	_check(host.raid.vote_open and int(_gs(host).state["day"]) == 1, "slept before the last yes")
	g2.raid.answer(true)
	_check(await _until(func(): return g1.sleep.last_note != "" and g2.sleep.last_note != ""), "nobody woke up")
	await _quiet()
	for n: Node in [host, g1, g2]:
		print("  after a night: ", _shot(n), " | ", n.sleep.last_note.replace("\n", " / "))
		var h: Node = n.get_meta("health")
		_check(int(_gs(n).state["day"]) == 2 and absf(float(_gs(n).state["minutes"]) - 420.0) < 2.0, "not 07:00 of day 2: " + _shot(n))
		_check(h.hp("legs") == 60.0 and h.hp("arms") == 40.0 and not _gs(n).state["health"].has("splint"), "not rested: " + _shot(n))
		_check(n.sleep.last_note.begins_with("Obudziłeś się o 07:0"), "wake note: " + n.sleep.last_note)
		_check(float(_gs(n).state["heat"]) == float(_gs(host).state["heat"]), "Heat differs: " + _shot(n))
	# Before dawn there is no midnight on the way: Heat cools by the night's rest, once, not once per sleeper.
	await _night(1.0, 3, 40.0)
	host.sleep.propose("morning")
	await _open_everywhere()
	g1.raid.answer(true)
	g2.raid.answer(true)
	_check(await _until(func(): return g1.sleep.last_note != ""), "second night did not happen")
	await _quiet()
	print("  same day: ", _shot(host), " / ", _shot(g1), " / ", _shot(g2))
	for n: Node in [host, g1, g2]:
		_check(float(_gs(n).state["heat"]) == 25.0 and int(_gs(n).state["day"]) == 3, "Heat must cool once (25): " + _shot(n))
	# A nap moves the clock and mends nothing, as alone.
	await _night(10.0, 3, 25.0)
	host.sleep.propose("short")
	await _open_everywhere()
	g1.raid.answer(true)
	g2.raid.answer(true)
	await _until(func(): return g2.sleep.last_note != "")
	await _quiet()
	for n: Node in [host, g1, g2]:
		_check(absf(float(_gs(n).state["minutes"]) - 780.0) < 2.0 and (n.get_meta("health") as Node).hp("legs") == 20.0 and float(_gs(n).state["heat"]) == 25.0, "nap: " + _shot(n))

func _refusals() -> void:
	for what: String in ["no", "silence", "leave"]:
		await _night(23.0, 5, 40.0)
		var before := [_shot(host), _shot(g1), _shot(g2)]
		host.raid.timeout = 0.6 if what == "silence" else 30.0
		g1.sleep.propose("morning")
		_check(await _open_everywhere(), what + ": no vote")
		if what == "no":
			g2.raid.answer(false)
		elif what == "leave":
			before.resize(2)
			g2.leave()
		_check(await _until(func(): return not (host.raid.vote_open or g1.raid.vote_open)), what + ": the vote did not end")
		await _quiet()
		print("  %s: the asker reads '%s'" % [what, g1.raid.last_message])
		_check(g1.raid.last_message == "Nie wszyscy chcą spać.", "%s: the asker reads '%s'" % [what, g1.raid.last_message])
		if what == "leave":
			_check([_shot(host), _shot(g1)] == before, "leave: somebody slept")
			g2.join("127.0.0.1:%d" % port, "Kuba")
			_check(await _until(func(): return _gs(g2).net_guest and host.players.size() == 3), "guest 2 did not come back")
		else:
			_nothing_happened(what, before)
	host.raid.timeout = 30.0

func _not_now() -> void:
	await _night(23.0, 7, 40.0)
	var before := [_shot(host), _shot(g1), _shot(g2)]
	# A guest, then the host, watching the film (found the real way: a node "Ending" in the scene).
	g2.sleep.busy_fn = func() -> String: return "sleepFilm"
	g1.sleep.propose("morning")
	await _quiet(500)
	_check(g1.raid.last_message == g1.text("sleepFilm") and not host.raid.vote_open and not g1.raid.vote_open, "guest in the film: '%s'" % g1.raid.last_message)
	g2.sleep.busy_fn = Callable()
	var scene := Node.new()
	var film := Node.new()
	film.name = "Ending"
	scene.add_child(film)
	root.add_child(scene)
	current_scene = scene
	g1.raid.last_message = ""
	g1.sleep.busy_fn = func() -> String: return ""
	g1.sleep.propose("morning")
	await _quiet(500)
	_check(g1.raid.last_message == g1.text("sleepFilm") and not g1.raid.vote_open, "host in the film: '%s'" % g1.raid.last_message)
	g1.sleep.busy_fn = Callable()
	scene.free()
	# A raid vote is open.
	host.raid.propose("depot")
	await _open_everywhere()
	g1.sleep.propose("morning")
	await _quiet()
	_check(g1.raid.last_message == g1.text("voteBusy") and host.raid.vote_kind == "raid", "during a raid vote: '%s'" % g1.raid.last_message)
	# The raid is on: nobody sleeps, neither the one already home nor anybody else.
	g1.raid.answer(true)
	g2.raid.answer(true)
	await _closed_everywhere()
	g1.sleep.propose("morning")
	await _quiet()
	_check(g1.raid.last_message == g1.text("raidBusy") and not host.raid.vote_open, "during a raid: '%s'" % g1.raid.last_message)
	_nothing_happened("film / raid", before)
	for n: Node in [g1, g2, host]:
		n.raid.finish("clean", 10.0)
		await _quiet(200)
	await _quiet()
	_check(host.raid.raid_place == "" and g1.raid.raid_place == "", "the raid did not end")

# The bed in the cellar scene, the real Net autoload as host: it asks with a friend in the room, not without one.
func _real_bed() -> void:
	for n: Node in [host, g1, g2]:
		n.leave()
	var net: Node = root.get_node("Net")
	var gs: Node = root.get_node("GameState")
	net.skip_upnp = true
	net.get_node("NetView").send_local = false
	gs.reset_state()
	var place: Node = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	await _quiet(300)
	var bed := place.find_child("Bed", true, false)
	_check(net.host("Janek", port + 1) == OK, "the autoload could not host")
	gs.state["minutes"] = 23.0 * 60.0
	bed.sleep("morning")
	_check(int(gs.state["day"]) == 2 and not net.raid.vote_open, "alone in a room the bed must work as ever")
	g1.join("127.0.0.1:%d" % (port + 1), "Ola")
	_check(await _until(func(): return net.players.size() == 2 and _gs(g1).net_guest), "the friend did not get in")
	gs.state["minutes"] = 23.0 * 60.0
	gs.state["health"] = {"legs": 20, "arms": 10}
	bed.open(true)
	_check(paused, "the bed screen did not open")
	bed.sleep("morning")
	_check(await _until(func(): return g1.raid.vote_open), "the bed did not ask the friend")
	_check(not paused and not bed.is_open and int(gs.state["day"]) == 2, "the asker is left on the bed screen, or slept at once")
	g1.raid.answer(true)
	_check(await _until(func(): return net.sleep.last_note != ""), "the real bed: nobody woke up")
	var health: Node = place.get_node("Player/Health")
	print("  real bed: day %d, %.0f min, legs %.0f arms %.0f" % [int(gs.state["day"]), float(gs.state["minutes"]), health.hp("legs"), health.hp("arms")])
	_check(int(gs.state["day"]) == 3 and health.hp("legs") == 60.0, "the real bed: day or health wrong")
	net.leave()
