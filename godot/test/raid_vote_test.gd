# Joint raids (#550): a host and two guests in ONE process (like net_test.gd). Checks: the vote (all yes = all travel;
# one N, a timeout or a player leaving = nobody moves; a second vote while one runs is refused), the ending
# (the first finishers wait, the last one goes straight home, then everybody gets home together; a disconnect counts
# as finished) and that offline nothing changes.
#   godot --headless --path godot -s res://test/raid_vote_test.gd
# Prints "RAID VOTE OK" (exit 0) or "RAID VOTE FAIL: <reason>" (exit 1). No scenes are loaded: the trip and the way
# home are replaced by recorders.
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")

const NetScript := preload("res://scripts/net.gd")

var _fails: Array[String] = []
var _trips := {}   # Net name -> [place ids]
var _homes := {}   # Net name -> count

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	Fixture.register()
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
	_trips[label] = []
	_homes[label] = 0
	n.raid.trip_fn = func(p: Dictionary): _trips[label].append(String(p["id"]))
	n.raid.home_fn = func(): _homes[label] += 1
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _quiet(ms := 400) -> void:
	await _until(func(): return false, ms)

func _run() -> void:
	await process_frame
	var h := _make("H")
	var g1 := _make("G1")
	var g2 := _make("G2")
	var all := [h, g1, g2]
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 7
	_check(h.host("Janek", port) == OK, "host() failed")
	g1.join("127.0.0.1:%d" % port, "Ola")
	g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func(): return h.players.size() == 3 and g1.players.size() == 3 and g2.players.size() == 3), "room did not fill")

	# Offline: nothing is taken over.
	var lone := NetScript.new()
	lone.skip_upnp = true
	root.add_child(lone)
	_check(not lone.raid.propose("depot"), "offline propose() did something")
	_check(not lone.raid.finish("clean", 10.0), "offline finish() took over the way home")
	_check(not NetRaid.is_raid_place("cellar") and NetRaid.is_raid_place("depot"), "raid places flag wrong in travel_places.json")

	# 1. Everybody says yes -> everybody travels, all at once.
	_check(g1.raid.propose("depot"), "propose() was not sent")
	_check(await _until(func(): return h.raid.vote_open and g2.raid.vote_open and g1.raid.vote_open), "vote panel not open everywhere")
	_check(g2.raid.vote_yes == [g1.my_id()], "the proposer does not count as yes: %s" % str(g2.raid.vote_yes))
	_check(_trips["H"].is_empty() and _trips["G2"].is_empty(), "somebody travelled before the votes were in")
	# What the chalk on the wall and the line on the screen say (#953).
	var said := func(n: Node) -> Dictionary:
		var out := {}
		for r: Dictionary in n.raid.vote_rows():
			out[r["name"]] = r["answer"]
		return out
	_check(said.call(g2) == {"Janek": "", "Ola": "yes", "Kuba": ""}, "wrong answers to write on the wall: %s" % str(said.call(g2)))
	_check(g2.raid._vote_line.text.contains("[T] tak") and g2.raid._vote_line.text.contains("Zajezdnia") and g2.raid._vote_line.text.ends_with(" s"), "no line with the keys, the place and the seconds: '%s'" % g2.raid._vote_line.text)
	_check(not g1.raid._vote_line.text.contains("[T]"), "the proposer is asked again")
	h.raid.answer(true)
	await _quiet(200)
	_check(said.call(g1) == {"Janek": "yes", "Ola": "yes", "Kuba": ""}, "a yes was not written down: %s" % str(said.call(g1)))
	_check(_trips["G1"].is_empty(), "left before the last yes")
	g2.raid.answer(true)
	_check(await _until(func(): return _trips["H"].size() == 1 and _trips["G1"].size() == 1 and _trips["G2"].size() == 1), "not everybody travelled after all yes: %s" % str(_trips))
	_check(_trips["H"] == ["depot"], "wrong place: %s" % str(_trips["H"]))
	_check(not h.raid.vote_open and not g1.raid.vote_open and not g2.raid.vote_open, "the vote panel stayed open")
	_check(g1.raid.raid_place == "depot" and g2.raid.raid_states.size() == 3, "raid state not shared")

	# A new vote during the raid is refused.
	g1.raid.propose("building")
	await _quiet(400)
	_check(not h.raid.vote_open and g1.raid.last_message == g1.text("raidBusy"), "a vote was allowed during the raid: '%s'" % g1.raid.last_message)

	# 2. The end: first two wait, the last goes straight home, then all are home together.
	_check(g1.raid.finish("clean", 300.0), "the first finisher did not wait")
	_check(g1.raid.waiting, "no waiting screen for the first finisher")
	_check(g1.raid._wait_wall != null and g1.raid._wait_wall.written.contains("Janek inside") and g1.raid._wait_wall.written.contains("Kuba inside"), "the wall does not name the friends still inside")
	_check(g1.raid._wait_wall.written.ends_with("5:00"), "the wall does not show the time left: " + g1.raid._wait_wall.written)
	_check(h.raid.finish("caught", 120.0), "the second finisher did not wait")
	_check(await _until(func(): return g2.raid.raid_states.get(g1.my_id(), "") == "clean" and g2.raid.raid_states.get(1, "") == "caught"), "finish states did not reach the third player")
	_check(await _until(func(): return g1.raid._wait_wall.written.contains("Janek caught")), "the caught friend is not struck out: " + g1.raid._wait_wall.written)
	_check(h.raid.wait_rows() == [{"name": "Ola", "state": "clean"}, {"name": "Kuba", "state": "inside"}], "wrong friends on the wall: %s" % str(h.raid.wait_rows()))
	_check(_homes["G1"] == 0 and _homes["H"] == 0, "waiting players went home early")
	_check(not g2.raid.finish("time", 5.0), "the last finisher was kept waiting")
	_check(not g2.raid.waiting, "the last finisher shows the waiting screen")
	_check(await _until(func(): return _homes["G1"] == 1 and _homes["H"] == 1), "the waiting players did not all go home: %s" % str(_homes))
	_check(g1.raid._wait_wall == null, "the wall stayed after going home")
	await _quiet(300)
	_check(_homes["G2"] == 0, "the last finisher was sent home a second time")
	_check(not g1.raid.waiting and g1.raid.raid_place == "" and h.raid.raid_place == "", "raid state not cleared")

	# 3. One N: nobody moves.
	var before := str(_trips)
	h.raid.propose("building")
	_check(await _until(func(): return g1.raid.vote_open and g2.raid.vote_open), "second vote did not open")
	g1.raid.answer(true)
	g2.raid.answer(false)
	_check(await _until(func(): return not h.raid.vote_open and not g1.raid.vote_open and not g2.raid.vote_open), "vote did not close after a no")
	await _quiet(200)
	_check(str(_trips) == before, "somebody travelled after a no")
	_check(said.call(h) == {"Janek": "yes", "Ola": "yes", "Kuba": "no"}, "the no was not written down: %s" % str(said.call(h)))
	_check(h.raid._vote_line == null, "the line stayed on the screen after the vote")
	_check(g1.raid.last_message == g1.text("voteSaidNo") % "Kuba", "the no was not announced: '%s'" % g1.raid.last_message)

	# 4. Silence: cancelled after the timeout. And a second vote while one runs is refused.
	h.raid.timeout = 0.8
	g1.raid.propose("depot")
	_check(await _until(func(): return h.raid.vote_open and g2.raid.vote_open), "third vote did not open")
	g2.raid.propose("depot")
	_check(await _until(func(): return g2.raid.last_message == g2.text("voteBusy")), "a second vote at the same time was not refused: '%s'" % g2.raid.last_message)
	_check(await _until(func(): return not h.raid.vote_open and not g2.raid.vote_open, 3000), "the vote did not time out")
	_check(said.call(g2)["Kuba"] == "", "an old no stayed on the wall in the next vote")
	_check(g2.raid.last_message == g2.text("voteTimeout"), "no timeout message: '%s'" % g2.raid.last_message)
	_check(str(_trips) == before, "somebody travelled after a timeout")
	h.raid.timeout = 30.0

	# 5. A disconnect counts as finished.
	g1.raid.propose("depot")
	await _until(func(): return h.raid.vote_open and g2.raid.vote_open)
	h.raid.answer(true)
	g2.raid.answer(true)
	_check(await _until(func(): return g1.raid.raid_place == "depot" and _trips["G2"].size() == 2), "second raid did not start")
	var homes_h: int = _homes["H"]
	var g2_id: int = g2.my_id()
	g2.leave()
	_check(await _until(func(): return h.raid.raid_states.get(g1.my_id(), "") == "inside" and h.players.size() == 2), "host did not notice the disconnect")
	_check(g1.raid.finish("time", 50.0), "g1 should wait for the host")
	_check(await _until(func(): return g1.raid.waiting and h.raid.raid_states.get(g1.my_id(), "") == "time" and h.raid.raid_states.get(g2_id, "") == "gone"), "g1 not waiting or the host's list is stale")
	_check(not h.raid.finish("clean", 40.0), "the host was last (g2 left) but had to wait")
	_check(await _until(func(): return _homes["G1"] == 2), "g1 was not sent home after the last one finished")
	_check(_homes["H"] == homes_h, "the host, who finished last, was sent home twice")

	# The proposer leaving cancels an open vote.
	g1.raid.timeout = 30.0
	g2.join("127.0.0.1:%d" % port, "Kuba")
	await _until(func(): return g2.online and h.players.size() == 3)
	g2.raid.propose("depot")
	await _until(func(): return h.raid.vote_open and g1.raid.vote_open)
	g2.leave()
	_check(await _until(func(): return not h.raid.vote_open and not g1.raid.vote_open), "the vote stayed open after the proposer left")
	_check(h.raid.last_message == h.text("voteGone"), "no 'proposer left' message: '%s'" % h.raid.last_message)
	for n in all:
		if n.online:
			n.leave()
	if _fails.is_empty():
		print("RAID VOTE OK")
		quit(0)
	else:
		print("RAID VOTE FAIL: " + "; ".join(_fails))
		quit(1)
