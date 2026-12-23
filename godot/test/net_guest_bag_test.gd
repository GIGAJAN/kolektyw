# The guest's bag survives his game dying (#1038, guest_keep.gd): a host and a guest in ONE process, each with his own
# GameState and his own save file. The file must hold the bag from the last safe moment and never anything of the
# host's cellar; no piece may be both on the host's shelf and in that bag. A "crash" = the guest's hooks are cut and his
# line closed with no leave of any kind, then a fresh GameState loads the file and joins again.
#   godot --headless --path godot -s res://test/net_guest_bag_test.gd
# Prints "NET GUEST BAG OK" (exit 0) or "NET GUEST BAG FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const Proc := preload("res://scripts/cellar_processing.gd")

const FILE := "user://save_bag_guest.json"

var _fails: Array[String] = []
var _homes := 0
var host: Node
var hgs: Node
var g: Node
var gs: Node
var port := 0
var _sides := 0

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _make(label: String, save: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	var state: Node = GameStateScript.new()
	state.save_path = save
	n.state_sync.bind(state)
	n.state_sync.autosave = false
	n.state_sync.clock_every = 1000.0
	n.state_sync.flush_every = 0.1
	n.raid.trip_fn = func(_p: Dictionary): pass
	n.raid.home_fn = func(): _homes += 1
	n.set_meta("gs", state)
	return n

# The guest's game started again: a new process knows only what is in the file.
func _start_guest(away := false) -> void:
	_sides += 1
	g = _make("Guest%d" % _sides, FILE)
	gs = g.get_meta("gs")
	_check(gs.load_game(), "the guest's file does not load")
	if away:
		g.state_sync.away_fn = func() -> bool: return true
	g.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func(): return gs.net_guest and host.players.size() == 2), "the guest did not get in")

func _crash() -> void:
	g.state_sync.bind(null)   # nothing of the dying game writes or says anything more
	g._peer.close()
	_check(await _until(func(): return host.players.size() == 1), "the host did not notice the guest is gone")
	g.get_parent().free()

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _quiet(ms := 300) -> void:
	await _until(func(): return false, ms)

func _file() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return parsed if parsed is Dictionary else {}

func _shelf(id: String) -> int:
	return hgs.count_item(id)

# What is the guest's and not the room's must be exactly as before the room, whatever happened in it.
func _file_is(what: String, bag: Array) -> void:
	var f := _file()
	var own: bool = int(f.get("money", -1)) == 11 and int(f["elevator"]["stage"]) == 1 and is_equal_approx(float(f["metals"].get("steel", 0.0)), 3.0) \
		and f["metals"].size() == 1 and f["inventory"].size() == 1 and f["inventory"][0]["item"] == "coin" and int(f["inventory"][0]["count"]) == 4
	print("  %s: file bag %s, money %d, place %s | host shelf: %d medals" % [what, str(f.get("bag")), int(f.get("money", -1)), f.get("place"), _shelf("medal")])
	_check(own, "%s: the host's money / stash / elevator got into the guest's file: %s" % [what, str([f.get("money"), f.get("metals"), f.get("inventory"), f.get("elevator")])])
	_check(f.get("bag") == bag, "%s: bag in the file is %s, want %s" % [what, str(f.get("bag")), str(bag)])

func _run() -> void:
	await process_frame
	await process_frame
	root.get_node("Places").autostart = false
	port = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 29
	host = _make("HostSide", "user://save_bag_host.json")
	hgs = host.get_meta("gs")
	hgs.state["money"] = 1000
	hgs.state["inventory"] = [{"item": "medal", "count": 2}]
	hgs.state["metals"] = {"copper_bright": 5.0}
	hgs.state["elevator"]["stage"] = 2
	_check(host.host("Janek", port) == OK, "host() failed")

	# The guest's own game before the room.
	var mine: Node = GameStateScript.new()
	mine.save_path = FILE
	mine.state["money"] = 11
	mine.state["inventory"] = [{"item": "coin", "count": 4}]
	mine.state["metals"] = {"steel": 3.0}
	mine.state["elevator"]["stage"] = 1
	mine.state["bag"] = ["medal"]
	mine.save_game()
	mine.free()

	await _at_home()
	await _in_a_raid()
	await _lost_line()
	await _same_either_way()

	if _fails.is_empty():
		print("NET GUEST BAG OK")
		quit(0)
	else:
		print("NET GUEST BAG FAIL: " + "; ".join(_fails))
		quit(1)

func _at_home() -> void:
	await _start_guest()
	_file_is("joined", ["medal"])
	# Takes from the shared shelf, puts back: every change is on disk at once.
	gs.stash_to_bag("medal")
	_check(await _until(func(): return gs.state["bag"].size() == 2), "the piece did not come")
	_file_is("took a medal", ["medal", "medal"])
	Proc.unload_bag(gs)
	gs.save_game()
	_file_is("unloaded (before anything travels)", [])
	_check(await _until(func(): return _shelf("medal") == 3), "the host did not get the unloaded medals: %d" % _shelf("medal"))
	gs.stash_to_bag("medal")
	await _until(func(): return gs.state["bag"].size() == 1)
	gs.state["health"] = {"legs": 30}
	gs.save_game()
	_check(_file()["health"] == {"legs": 30.0}, "the wound is not in the file: %s" % str(_file()["health"]))
	hgs.state["money"] = 2000
	host.state_sync.flush()
	await _quiet()
	_check(int(gs.state["money"]) == 2000, "the guest does not see the host's money")
	_file_is("the host earned", ["medal"])
	# Unloads and dies in the same breath: whether the word got through or not, the medal is not in two places.
	Proc.unload_bag(gs)
	gs.save_game()
	await _crash()
	_file_is("crash right after unloading", [])
	_check(_shelf("medal") <= 3, "a medal was made out of nothing: %d" % _shelf("medal"))
	var shelf := _shelf("medal")
	await _start_guest()
	_check(gs.state["bag"] == [] and _shelf("medal") == shelf, "after the rejoin: bag %s, shelf %d (was %d)" % [str(gs.state["bag"]), _shelf("medal"), shelf])
	# Carrying one and dying: it comes back in his bag, and only there.
	gs.stash_to_bag("medal")
	await _until(func(): return gs.state["bag"].size() == 1)
	shelf = _shelf("medal")
	await _crash()
	_file_is("crash with a medal in the bag", ["medal"])
	await _start_guest()
	await _quiet()
	_check(gs.state["bag"] == ["medal"] and _shelf("medal") == shelf, "rejoin: bag %s, shelf %d (was %d)" % [str(gs.state["bag"]), _shelf("medal"), shelf])
	_check(gs.state["place"] == "plots", "he does not land at home: %s" % str(gs.state["place"]))

# Out on a joint raid: finds are not his until he is home, what leaves the bag leaves the file; the others go on.
func _in_a_raid() -> void:
	host.raid.propose("depot")
	_check(await _until(func(): return g.raid.vote_open), "no raid vote")
	g.raid.answer(true)
	_check(await _until(func(): return g.raid.raid_place == "depot"), "the raid did not start")
	gs.bag_add("extension_cord")
	gs.save_game()
	_file_is("found on the raid", ["medal"])
	gs.bag_remove_at(0)   # the medal he brought is thrown out (or taken from him): it must not stay in the file too
	gs.save_game()
	_file_is("lost on the raid", [])
	gs.bag_add("medal")   # another medal, found out there
	_file_is("found another", [])
	var shelf := _shelf("medal")
	await _crash()
	await _quiet()
	var states: Array = host.raid.raid_states.values()
	_check(host.raid.raid_place == "depot" and states.has("gone") and states.has("inside"), "the host's raid: %s %s" % [host.raid.raid_place, str(states)])
	_file_is("died on the raid", [])
	await _start_guest()
	await _quiet()
	_check(gs.state["bag"] == [] and gs.state["place"] == "plots" and g.raid.raid_place == "" and _shelf("medal") == shelf, "rejoin: bag %s place %s raid '%s'" % [str(gs.state["bag"]), gs.state["place"], g.raid.raid_place])
	_check(host.raid.raid_place == "depot", "the host's raid stopped for the one who came back")
	host.raid.finish("clean", 10.0)
	_check(host.raid.raid_place == "", "the host's raid did not end")

# The line drops but his game lives: the haul of the unfinished raid is gone and he is home. And joining while out.
func _lost_line() -> void:
	await _go_raiding()
	gs.bag_add("extension_cord")
	_file_is("on the raid, line fine", [])
	_homes = 0
	host.leave()
	_check(await _until(func(): return not gs.net_guest), "the guest did not notice the host is gone")
	await _quiet(100)
	_file_is("line lost on a raid", [])
	_check(gs.state["bag"] == [] and _homes == 1, "he walked away with the haul: bag %s, taken home %d times" % [str(gs.state["bag"]), _homes])
	_check(g.state_sync.last_message == "Połączenie zerwane w trakcie wypadu: łup z tej wyprawy przepadł.", "the line: '%s'" % g.state_sync.last_message)
	_check(int(gs.state["money"]) == 11, "his own cellar did not come back")
	# At home a lost line changes nothing.
	g.get_parent().free()
	_check(host.host("Janek", port) == OK, "host() again failed")
	await _start_guest()
	gs.stash_to_bag("medal")
	await _until(func(): return gs.state["bag"].size() == 1)
	_homes = 0
	host.leave()
	await _until(func(): return not gs.net_guest)
	await _quiet(100)
	_file_is("line lost at home", ["medal"])
	_check(gs.state["bag"] == ["medal"] and _homes == 0, "at home: bag %s, homes %d" % [str(gs.state["bag"]), _homes])
	g.get_parent().free()
	_check(host.host("Janek", port) == OK, "host() again failed")
	_homes = 0
	await _start_guest(true)   # he joins while his game still has him out on a raid of his own
	await _quiet()
	_check(_homes == 1, "coming from a raid he is not taken home (%d)" % _homes)
	g.leave()
	_file_is("left the room", ["medal"])
	g.get_parent().free()

func _go_raiding() -> void:
	host.raid.propose("depot")
	await _until(func(): return g.raid.vote_open)
	g.raid.answer(true)
	_check(await _until(func(): return g.raid.raid_place == "depot" and host.raid.raid_place == "depot"), "the raid did not start")

# Same raid, three ends: the game dies, the line dies, the raid ends well.
func _same_either_way() -> void:
	var bags: Array = []
	for how: String in ["crash", "line", "clean"]:
		await _start_guest()
		gs.state["bag"] = ["medal"]
		gs.bag_changed.emit()
		await _go_raiding()
		gs.bag_add("extension_cord")   # the haul
		if how == "crash":
			await _crash()
			bags.append(_file()["bag"])
			host.raid.finish("clean", 10.0)
		elif how == "line":
			host.leave()
			await _until(func(): return not gs.net_guest)
			await _quiet(100)
			bags.append(_file()["bag"])
			_check(gs.state["bag"] == _file()["bag"], "line: live bag %s, file %s" % [str(gs.state["bag"]), str(_file()["bag"])])
			g.get_parent().free()
			_check(host.host("Janek", port) == OK, "host() again failed")
		else:
			# Out through the gate while the host is still inside: the haul is his, also if the line dies while he waits.
			_check(g.raid.finish("clean", 10.0), "he did not have to wait")
			await _quiet(300)
			_file_is("out, waiting for the others", ["medal", "extension_cord"])
			host.leave()
			await _until(func(): return not gs.net_guest)
			await _quiet(100)
			_file_is("line lost while waiting", ["medal", "extension_cord"])
			_check(gs.state["bag"] == ["medal", "extension_cord"], "a clean end lost the haul: %s" % str(gs.state["bag"]))
			g.get_parent().free()
	_check(bags.size() == 2 and bags[0] == ["medal"] and bags[1] == ["medal"], "crash and lost line differ: %s" % str(bags))
