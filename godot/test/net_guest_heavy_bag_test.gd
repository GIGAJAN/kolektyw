# A guest whose bag is more than the room's vehicle takes (#1303), with REAL processes and their own save files: the
# surplus of his OWN pieces goes into the wardrobe in HIS save, what he took off the host's shelves goes back to them,
# and however the game ends nothing is lost or doubled. Every case counts every kind of piece before and after.
# The children and the room are net_guest_quit_test.gd's.
#   godot --headless --path godot -s res://test/net_guest_heavy_bag_test.gd
# Prints "NET GUEST HEAVY BAG OK" (exit 0) or "NET GUEST HEAVY BAG FAIL: <reason>" (exit 1).
extends "res://test/net_guest_quit_test.gd"

const VehicleLogic := preload("res://scripts/vehicle_logic.gd")

const MOTOR := "traction_motor"   # 26 kg: one is already too much for the bicycle's 20
const HEAVY := ["medal", "medal", MOTOR, MOTOR]   # 52.1 kg; the last picked up leave first
const HOME_LINE := "Jedziecie: Rower. Nie zmieści się: silnik trakcyjny, silnik trakcyjny (czeka u ciebie w domu)."
const UAZ := {"vehicle": "uaz", "ownedVehicles": ["bicycle", "uaz"]}

# ---- in the child ----

func _snapshot() -> Dictionary:
	var out := super()
	var gs := root.get_node("GameState")
	out["inv"] = gs.state["inventory"]
	out["kg"] = gs.bag_weight()
	out["limit"] = gs.bag_capacity()
	out["left"] = str(root.get_node("Net").state_sync.get("last_left"))   # get(): also runs on older scripts
	return out

func _do(what: String, arg: Variant) -> bool:
	var gs := root.get_node("GameState")
	var net := root.get_node("Net")
	match what:
		"select":   # as the map's number keys do
			VehicleLogic.select(gs, String(arg))
			return gs.save_game()
		"take":   # one piece off the shared shelves: the host hands it over
			var had: int = (gs.state["bag"] as Array).count(arg)
			gs.stash_to_bag(String(arg))
			return await _wait(func(): return (gs.state["bag"] as Array).count(arg) == had + 1)
		"solo":   # out on a raid of my own, as after the map
			net.raid.trip_fn.call(net.raid.place_info(PLACE))
			return await _wait(func(): return _settled(PLACE) and gs.state["raidOn"] == PLACE)
		"line_gone":
			return await _wait(func(): return not net.online)
		"bag_size":
			return await _wait(func(): return (gs.state["bag"] as Array).size() == int(arg))
		"rides":
			return await _wait(func(): return gs.state["vehicle"] == arg)
	return await super(what, arg)

# net_guest_quit_test's computer, but `more` also replaces what it wrote (the bag, the version, the place).
func _computer(bag: Array, more := {}) -> String:
	var home := super(bag)
	var save := _file(home)
	save.merge(more, true)
	_write(_save_path(home), save)
	return home

# ---- counting ----

# Every kind of piece in these bags and wardrobes: { id: count }.
func _count_up(places: Array) -> Dictionary:
	var out := {}
	for p: Dictionary in places:
		for id: Variant in p.get("bag", []):
			out[id] = int(out.get(id, 0)) + 1
		for e: Dictionary in p.get("inv", p.get("inventory", [])):
			out[e["item"]] = int(out.get(e["item"], 0)) + int(e["count"])
	return out

func _in_wardrobe(file: Dictionary, id: String) -> int:
	for e: Dictionary in file.get("inventory", []):
		if e["item"] == id:
			return int(e["count"])
	return 0

func _kg(bag: Array) -> float:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	return bag.reduce(func(sum: float, id: String) -> float: return sum + float(items[id]["weightKg"]), 0.0)

func _motors_on_shelves(s: Dictionary) -> int:
	return _in_wardrobe({"inventory": s.get("inv", [])}, MOTOR)

# The file of a computer after its game ended, then the next launch: the same bag, wardrobe and money, no second share.
func _after(what: String, home: String, port: int) -> Dictionary:
	var f := _file(home)
	var got: Array = await _launch(home, "guest", port)
	var s: Dictionary = got[1]
	await _end(got[0], "quit")
	_check(_count_up([s]) == _count_up([f]) and s.get("bag") == f.get("bag"), "%s: the next launch has %s, the file %s" % [what, str(_count_up([s])), str(_count_up([f]))])
	_check(s.get("guest") == false and int(_file(home).get("money", -1)) == 11, "%s: the host's money in his file" % what)
	return f

func _same_pieces(what: String, before: Dictionary, after: Dictionary) -> void:
	_check(before == after, "%s: pieces before %s, after %s" % [what, str(before), str(after)])

# A new computer, its game started, not in a room yet. [child, what it has: bag + wardrobe]
func _guest(bag: Array, port: int, more := {}) -> Array:
	var got: Array = await _launch(_computer(bag, more), "guest", port)
	return [got[0], got[1]]

# He has joined: light enough, both motors in his file's wardrobe, none on the host's shelves, and he read so.
func _joined(what: String, g: Child, s: Dictionary, host: Child, motors_home := 2) -> void:
	var f := _file(g.home)
	var h := await _ask(host, "state")
	print("%s: bag %.1f kg (limit %.0f), file bag %.1f kg, motors in his wardrobe %d, on the host's shelves %d, note '%s'" % [
		what, float(s.get("kg", -1.0)), float(s.get("limit", -1.0)), _kg(f.get("bag", [])), _in_wardrobe(f, MOTOR), _motors_on_shelves(h), s.get("note")])
	_check(float(s.get("kg", 99.0)) <= float(s.get("limit", 0.0)) and f.get("bag") == s.get("bag"), "%s: bag %s, file %s" % [what, str(s.get("bag")), str(f.get("bag"))])
	_check(_in_wardrobe(f, MOTOR) == motors_home and _motors_on_shelves(h) == 0, "%s: %d motors at home, %d on the host's shelves" % [what, _in_wardrobe(f, MOTOR), _motors_on_shelves(h)])
	_check(s.get("left") == HOME_LINE and s.get("note") == HOME_LINE, "%s: he read '%s' ('%s')" % [what, s.get("note"), s.get("left")])

# ---- the cases ----

# Joining a room that rides the bicycle, and every way his game can end after it.
func _join_and_end(port: int) -> void:
	var host := await _room(port, PLACE, {"bag": []})
	var shelves := await _ask(host, "state")

	var got: Array = await _guest(HEAVY, port)
	var g: Child = got[0]
	var before := _count_up([got[1], shelves])
	await _joined("join", g, await _ask(g, "join"), host)
	await _ask(g, "close_room")
	var left := _file(g.home)
	var again := await _ask(g, "join")
	print("left the room: file %s; joined again: bag %s, motors at home %d" % [str(_count_up([left])), str(again.get("bag")), _in_wardrobe(_file(g.home), MOTOR)])
	_check(again.get("bag") == left.get("bag") and _count_up([_file(g.home)]) == _count_up([left]), "joining again moved something: %s -> %s" % [str(left), str(_file(g.home))])
	await _end(g, "close")
	var f := await _after("window closed", g.home, port)
	_same_pieces("window closed", before, _count_up([f, await _ask(host, "state")]))

	got = await _guest(HEAVY, port)
	g = got[0]
	before = _count_up([got[1], shelves])
	await _ask(g, "join")
	await _kill(g)
	f = await _after("killed right after joining", g.home, port)
	_same_pieces("killed right after joining", before, _count_up([f, await _ask(host, "state")]))
	_check(_in_wardrobe(f, MOTOR) == 2, "killed after joining: %d motors at home" % _in_wardrobe(f, MOTOR))

	# An old save (version 1, none of the newer keys) with a motor in its wardrobe already.
	got = await _guest(HEAVY, port, {"version": 1, "place": "cellar", "inventory": [{"item": MOTOR, "count": 1}]})
	g = got[0]
	before = _count_up([got[1], shelves])
	await _joined("old save", g, await _ask(g, "join"), host, 3)
	await _end(g, "close")
	f = await _after("old save", g.home, port)
	_same_pieces("old save", before, _count_up([f, await _ask(host, "state")]))
	await _kill(host)

# The host's game is gone.
func _host_killed(port: int) -> void:
	var host := await _room(port, PLACE, {"bag": []})
	var shelves := await _ask(host, "state")
	var got: Array = await _guest(HEAVY, port)
	var g: Child = got[0]
	var before := _count_up([got[1], shelves])
	await _ask(g, "join")
	await _kill(host)
	await _ask(g, "line_gone")
	await _end(g, "close")
	var f := await _after("host killed", g.home, port)
	print("host killed: file bag %s, motors at home %d" % [str(f.get("bag")), _in_wardrobe(f, MOTOR)])
	_same_pieces("host killed", before, _count_up([f, shelves]))
	_check(_in_wardrobe(f, MOTOR) == 2, "host killed: %d motors at home" % _in_wardrobe(f, MOTOR))

# The room changes to a smaller vehicle while he holds one motor of his own and one off the host's shelves.
func _smaller_vehicle(port: int) -> void:
	var more := UAZ.merged({"bag": [], "inventory": [{"item": MOTOR, "count": 1}]})
	var host := await _room(port, PLACE, more)
	var shelves := await _ask(host, "state")
	var got: Array = await _guest([MOTOR], port)
	var g: Child = got[0]
	var before := _count_up([got[1], shelves])
	await _ask(g, "join")
	var took := await _ask(g, "take", MOTOR)
	_check(took.get("bag") == [MOTOR, MOTOR], "he holds %s" % str(took.get("bag")))
	await _ask(host, "select", "bicycle")
	var s := await _ask(g, "bag_size", 0)
	var h := await _ask(host, "state")
	await _wait(func(): return _in_wardrobe(_file(g.home), MOTOR) == 1, 10000)
	print("UAZ -> bicycle: bag %.0f kg, motors in his wardrobe %d, on the host's shelves %d, note '%s'" % [
		float(s.get("kg", -1.0)), _in_wardrobe(_file(g.home), MOTOR), _motors_on_shelves(h), s.get("note")])
	_check(_in_wardrobe(_file(g.home), MOTOR) == 1 and _motors_on_shelves(h) == 1, "one motor each was wanted")
	_check(String(s.get("note")) == "Jedziecie: Rower. Nie zmieści się: silnik trakcyjny (czeka u ciebie w domu). Nie zmieści się: silnik trakcyjny (zostaje w domu).",
			"he read '%s'" % s.get("note"))
	await _kill(g)
	var f := await _after("smaller vehicle", g.home, port)
	_same_pieces("smaller vehicle", before, _count_up([f, await _ask(host, "state")]))
	await _kill(host)

# Somebody who came late and stayed at home takes the bicycle while the others are out in the UAZ.
func _switched_while_out(port: int) -> void:
	var host := await _room(port, PLACE, UAZ.merged({"bag": ["medal", MOTOR]}))
	var shelves := await _ask(host, "state")
	var bag := [MOTOR, MOTOR]
	var g := await _raid(host, port, bag, PLACE)
	var before := _count_up([{"bag": bag}, {"inv": _file(g.home).get("inventory", [])}, shelves])
	var late: Array = await _guest([], port)
	await _ask(late[0], "join")
	await _ask(late[0], "select", "bicycle")
	var out := await _ask(g, "rides", "bicycle")
	var at := await _ask(host, "rides", "bicycle")
	_check((out.get("bag", []) as Array) == bag and (at.get("bag", []) as Array).size() == 2, "a bag shrank in the middle of the raid")
	await _ask(g, "finish")
	await _ask(host, "finish")
	await _ask(g, "home")
	await _pause(1.0)
	var s := await _ask(g, "state")
	var h := await _ask(host, "state")
	print("switched while out: guest %.1f kg, host %.2f kg (limit %.0f); guest read '%s'; host read '%s'" % [float(s.get("kg", -1.0)), float(h.get("kg", -1.0)),
		float(s.get("limit", -1.0)), String(s.get("note")).replace("\n", " | "), String(h.get("note")).replace("\n", " | ")])
	_check(float(s.get("kg", 99.0)) <= 20.0 and float(h.get("kg", 99.0)) <= 20.0, "switched while out: a bag over the limit")
	_check(String(s.get("note")).begins_with("Przywiozłeś") and String(s.get("note")).ends_with("\n" + HOME_LINE), "switched while out: the guest read '%s'" % s.get("note"))
	_check(String(h.get("note")).begins_with("Przywiozłeś") and String(h.get("note")).ends_with("\nJedziecie: Rower. Nie zmieści się: silnik trakcyjny (zostaje w domu)."),
			"switched while out: the host read '%s'" % h.get("note"))
	await _end(g, "close")
	var f := await _after("switched while out", g.home, port)
	_same_pieces("switched while out", before, _count_up([f, await _ask(host, "state")]))
	_check(_in_wardrobe(f, MOTOR) == 2, "switched while out: %d motors at home" % _in_wardrobe(f, MOTOR))
	await _kill(late[0])
	await _kill(host)

# #1266's share is taken from the bag, never from what already waits at home.
func _penalty(port: int) -> void:
	var host := await _room(port, PLACE, {"bag": []})
	var bag := ["medal", "medal", "medal", "medal", MOTOR, MOTOR]
	var got: Array = await _guest(bag, port)
	var g: Child = got[0]
	await _ask(g, "join")
	await _ask(host, "propose")
	await _ask(g, "answer")
	await _ask(host, "arrive")
	await _ask(g, "arrive")
	await _marked(g, PLACE)
	await _kill(g)
	var wardrobe: Array = _file(g.home).get("inventory", [])
	var launched: Array = await _relaunch(g.home, port)
	var f := _file(g.home)
	print("killed mid-raid after a heavy join: bag 4 -> %d at the next launch, motors at home %d" % [launched[0], _in_wardrobe(f, MOTOR)])
	_check(launched[0] == 2 and f.get("bag") == ["medal", "medal"] and f.get("inventory") == wardrobe and _in_wardrobe(f, MOTOR) == 2,
			"penalty after a heavy join: %s, wardrobe %s" % [str(f.get("bag")), str(f.get("inventory"))])

	# A raid of his own left unfinished, then joining: paid from the full bag first, then the surplus goes home.
	got = await _guest([MOTOR, MOTOR], port, UAZ)
	g = got[0]
	await _ask(g, "solo")
	await _ask(g, "join")
	await _ask(g, "home")
	var s := await _ask(g, "state")
	f = _file(g.home)
	print("joined out of his own raid: bag 2 -> %d, motors at home %d, note '%s'" % [(s.get("bag", []) as Array).size(), _in_wardrobe(f, MOTOR), String(s.get("msg"))])
	_check((s.get("bag", []) as Array).is_empty() and _in_wardrobe(f, MOTOR) == 1 and f.get("raidOn") == "" and String(s.get("msg")).begins_with(NOTE),
			"own raid then join: bag %s, %d at home, '%s'" % [str(s.get("bag")), _in_wardrobe(f, MOTOR), s.get("msg")])
	_check(s.get("left") == "Jedziecie: Rower. Nie zmieści się: silnik trakcyjny (czeka u ciebie w domu).", "own raid then join: the surplus line is '%s'" % s.get("left"))
	await _end(g, "close")
	await _kill(host)

# The vehicle shrank during the raid: a game killed out there still pays the share of the whole bag.
func _penalty_over_limit(port: int) -> void:
	var host := await _room(port, PLACE, UAZ.merged({"bag": []}))
	var g := await _raid(host, port, HEAVY, PLACE)
	var wardrobe: Array = _file(g.home).get("inventory", [])
	await _ask(host, "select", "bicycle")
	await _ask(g, "rides", "bicycle")
	await _kill(g)
	var launched: Array = await _relaunch(g.home, port)
	var f := _file(g.home)
	print("killed mid-raid over the limit: bag 4 -> %d (%.1f kg) at the next launch, motors at home %d" % [launched[0], _kg(f.get("bag", [])), _in_wardrobe(f, MOTOR)])
	_check(launched[0] == 2 and f.get("inventory") == wardrobe and _in_wardrobe(f, MOTOR) == 0, "over the limit mid-raid: bag %s, wardrobe %s" % [str(f.get("bag")), str(f.get("inventory"))])
	await _kill(host)

func _test() -> void:
	await process_frame
	_root_dir = OS.get_user_data_dir().path_join("heavy_bag_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_root_dir)
	var port := int(GameData.load_data("net")["NET"]["port"]) + 1500 + OS.get_process_id() % 200
	var started := Time.get_ticks_msec()
	# Independent rooms side by side, each on its own port.
	var lanes: Array[Callable] = [_join_and_end.bind(port), _host_killed.bind(port + 1), _smaller_vehicle.bind(port + 2),
		_switched_while_out.bind(port + 3), _penalty.bind(port + 4), _penalty_over_limit.bind(port + 5)]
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
		print("NET GUEST HEAVY BAG OK")
		quit(0)
	else:
		print("NET GUEST HEAVY BAG FAIL: " + "; ".join(_fails))
		quit(1)
