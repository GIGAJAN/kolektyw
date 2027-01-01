# The way home from a raid takes as long as the way out (#1304): the clock, the loading screen, friends.
# Solo: every vehicle from every raid place (hand-written minutes), real trips through a door with its hand push (the number
# set on E reaches the loading screen; New game started over it shows none), the dawn (only the moment of leaving counts), over midnight with the militia behind the picture, a knock-out (the night includes the way),
# closing the game mid-raid, and no old number on a later trip. Friends (the host is the game's own Net, one guest beside
# it): nobody's clock moves while one is inside, then the host's moves once and both see the same number; closing the room.
#   godot --headless --path godot -s res://test/return_trip_test.gd --fixed-fps 60        prints "RETURN TRIP OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Travel := preload("res://scripts/travel.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const RaidRun := preload("res://scripts/raid_run.gd")
const NetRaid := preload("res://scripts/net_raid.gd")
const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const Knockout := preload("res://scripts/knockout.gd")
const Door := preload("res://scripts/place_door.gd")

const LATE := 23 * 60.0
const HOME := "Działki (dom)"
const BAG := ["medal", "medal", "medal", "medal", "medal", "medal"]
# Worked out by hand from 14 / 55 / 45 km/h and 10 minutes of loading: [bicycle, lada, uaz].
const WANT := {"depot": [104, 34, 39], "kolkhoz": [44, 19, 21], "carpark": [66, 24, 27]}
const VEHICLES := ["bicycle", "lada", "uaz"]

var _bad := 0
var _gs: Node
var _places: Node
var _screen: Node
var _clock: Node
var _homes := {"host": [], "guest": []}   # places.way_home at each "go home" of a side

func _initialize() -> void:
	RaidRun.as_player = true   # this script is a tool, but it plays the player: the raid is marked in the save
	root.get_node("Places").autostart = false
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: " + what)

func _until(cond: Callable, what: String, ms := 30000) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > ms:
			_check(false, "timeout: " + what)
			return false
		await process_frame
	return true

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	await process_frame
	_places = root.get_node("Places")
	_screen = _places.loading
	_gs = root.get_node("GameState")
	_clock = root.get_node("WorldClock")
	_clock.set_process(false)   # exact minutes: only trips move the clock
	await _frames(2)
	_gs.reset_state()
	_gs.save_game()
	await _every_way()
	await _real_way()
	await _new_game_over_the_way()
	await _dawn()
	await _knocked_out()
	await _quit_mid_raid()
	await _no_old_number()
	await _room()
	await _midnight_militia()   # last: the militia raid stops the world
	print("RETURN TRIP OK" if _bad == 0 else "RETURN TRIP FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# ---- helpers ----

# Not from inside process_frame: a HUD removed while that signal is running is still called once, without a window.
func _drop_scene() -> void:
	await physics_frame
	var old := current_scene
	if old != null:
		root.remove_child(old)
		old.queue_free()

# A raid with nothing but its RaidRun: loading the real place would only cost time.
func _raid(place: String) -> Node:
	await _drop_scene()
	var s := Node3D.new()
	s.name = "Bare"
	var body := Node3D.new()
	body.name = "Player"
	s.add_child(body)
	var run: Node = RaidRun.new()
	run.place_id = place
	s.add_child(run)
	_places.current = place
	root.add_child(s)
	current_scene = s
	await process_frame
	return run

func _at(day: int, minutes: float) -> void:
	_gs.state["day"] = day
	_gs.state["minutes"] = minutes

func _now() -> float:
	return NightGate.abs_now(_gs)

func _bag() -> int:
	return (_gs.state["bag"] as Array).size()

func _title() -> String:
	return String(_screen._title.get_meta("text", ""))

func _go_home() -> void:
	await physics_frame
	await _places.go_home()
	_clock.set_process(false)   # go() starts it again

func _arrive(what: String) -> bool:
	var ok := await _until(func() -> bool:
		return current_scene != null and current_scene.name == "Plots" and not _places.fading, what + ": home")
	_clock.set_process(false)
	return ok

# ---- (a) ----

func _every_way() -> void:
	_gs.state["ownedVehicles"] = VEHICLES.duplicate()
	for place: String in WANT:
		for i in 3:
			_gs.state["vehicle"] = VEHICLES[i]
			_gs.state["bag"] = BAG.duplicate()
			_at(1, LATE)
			var run: Node = await _raid(place)
			var before := _now()
			var waits: bool = run.leave_clean()
			var passed := _now() - before
			var want: int = WANT[place][i]
			var what := "%s by %s" % [place, VEHICLES[i]]
			_check(not waits and absf(passed - want) < 0.001, "%s: the clock moved %.3f min, want %d" % [what, passed, want])
			_check(_bag() == BAG.size() and _places.way_home == want, "%s: bag %d, way_home %d" % [what, _bag(), _places.way_home])
			await _go_home()
			_check(_title() == "%s · Droga: %d min" % [HOME, want], "%s: the loading screen says '%s'" % [what, _title()])
			_check(_places.way_home == -1, "%s: the number was not used up" % what)
			print("%s: out 23:00, home %s, '%s'" % [what, _hhmm(), _title()])

func _hhmm() -> String:
	var m := int(_gs.state["minutes"] + 0.001)
	return "%02d:%02d" % [m / 60, m % 60]

# From home by the map to the real PGR, and stand there with the hands ready, at `minutes` on day 1.
func _drive_to_pgr(minutes: float) -> bool:
	_gs.state["vehicle"] = "bicycle"
	_gs.state["bag"] = BAG.duplicate()
	_at(1, LATE)
	await _go_home()
	await physics_frame
	Travel.go(current_scene, NetRaid.place_info("kolkhoz"), 0.05)
	if not await _until(func() -> bool:
			return current_scene != null and current_scene.get_node_or_null("RaidRun") != null and not _places.fading, "PGR"):
		return false
	_clock.set_process(false)
	var arms: Node = current_scene.get_node("Player").get("_hands")
	await _until(func() -> bool: return arms != null and arms.get("_captured"), "PGR: the hands", 5000)
	_at(1, minutes)
	return true

# The real way out: E on the door. The drive is settled at once, the hand pushes for 0.6 s and only then we go (#1208).
func _e_on_the_door() -> bool:
	var doors := current_scene.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.get_script() == Door)
	_check(not doors.is_empty(), "PGR has no way out")
	if doors.is_empty():
		return false
	await physics_frame
	doors[0].use()
	_check(_places.fading and current_scene.name != "Plots", "PGR door: no hand push, the test proves nothing")
	return true

func _real_way() -> void:
	if not await _drive_to_pgr(LATE) or not await _e_on_the_door():
		return
	_screen._title.set_meta("text", "")
	await _frames(18)   # half way through the push
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	_check(_places.way_home == 44 and _title() == "", "PGR door, mid-push: way_home %d, screen '%s'" % [_places.way_home, _title()])
	_check(String(disk["raidOn"]) == "" and absf(float(disk["minutes"]) - (LATE + 44.0)) < 0.001, "PGR door, mid-push: a window closed now loses the drive (%s)" % disk["minutes"])
	if not await _arrive("PGR door"):
		return
	var late := float(_gs.state["minutes"]) - (LATE + 44.0)
	_check(late > -0.001 and late < 2.0, "PGR door: home at %s, want 23:44" % _hhmm())
	_check(_title() == HOME + " · Droga: 44 min", "PGR door: the loading screen says '%s'" % _title())
	_check(_bag() == BAG.size(), "PGR door: bag %d" % _bag())
	print("real way: left PGR 23:00, hand push, home %s, '%s'" % [_hhmm(), _title()])
	# E one minute before the dawn: the push and the fade run past it, nothing is lost.
	if not await _drive_to_pgr(LATE):
		return
	var run := current_scene.get_node("RaidRun")
	var deadline: float = run.dawn_deadline
	_at(int(deadline / 1440.0), fmod(deadline, 1440.0) - 1.0)
	if not await _e_on_the_door() or not await _arrive("PGR door at dawn"):
		return
	_check(_now() > deadline and _bag() == BAG.size() and not String(_places.last_note).begins_with("Świt"), "E a minute before dawn: bag %d, '%s'" % [_bag(), _places.last_note])
	_check(_title() == HOME + " · Droga: 44 min", "E a minute before dawn: the loading screen says '%s'" % _title())
	print("E 1 min before the deadline, home %.0f min after it: bag %d of %d" % [_now() - deadline, _bag(), BAG.size()])

# New game from the title while the door still holds: the old game's drive is neither on the clock nor on the screen.
func _new_game_over_the_way() -> void:
	if not await _drive_to_pgr(LATE) or not await _e_on_the_door():
		return
	var menu := root.get_node("Menu")
	menu.call("open_title")
	await _frames(5)
	_screen._title.set_meta("text", "")
	var seen := {}
	menu.call("_start_new")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000 and (_places.fading or current_scene.name != "Plots" or seen.size() == 0):
		seen[_title()] = true
		await process_frame
	await _frames(90)   # New game's own way home, after the door's
	await _until(func() -> bool: return not _places.fading, "new game: home")
	seen[_title()] = true
	_clock.set_process(false)
	var start_at := float(GameStateScript.new()._fresh_state()["minutes"])
	var late := float(_gs.state["minutes"]) - start_at
	_check(int(_gs.state["day"]) == 1 and late >= 0.0 and late < 3.0, "new game over the way home: day %d %s" % [_gs.state["day"], _hhmm()])
	_check(seen.keys().all(func(t: String) -> bool: return not t.contains("Droga")) and seen.has(HOME), "new game over the way home: the loading screens said %s" % [seen.keys()])
	_check(_places.way_home == -1 and not paused, "new game over the way home: way_home %d, paused %s" % [_places.way_home, paused])
	print("new game mid-push: day %d %s, loading screens %s" % [_gs.state["day"], _hhmm(), seen.keys()])

# ---- (b) ----

func _dawn() -> void:
	_gs.state["vehicle"] = "bicycle"
	_gs.state["bag"] = BAG.duplicate()
	_at(1, LATE)
	var run: Node = await _raid("depot")
	var deadline: float = run.dawn_deadline
	var sunrise := deadline + float(NightGate.rule_for("depot")["leaveBeforeSunrise"])
	_at(int(deadline / 1440.0), fmod(deadline, 1440.0) - 1.0)
	await _frames(5)
	_check(run.running and _bag() == BAG.size(), "a minute before the deadline the raid is over already")
	run.leave_clean()
	_check(_bag() == BAG.size() and _places.pending_note.begins_with("Przywiozłeś"), "a minute early: bag %d, '%s'" % [_bag(), _places.pending_note])
	_check(_now() > sunrise, "a minute early by bicycle: home %.0f min BEFORE sunrise, the test proves nothing" % (sunrise - _now()))
	print("left 1 min before the deadline (%s, sunrise %s): home %s, %.0f min after sunrise, bag %d of %d" % [
		_text(deadline), _text(sunrise), _hhmm(), _now() - sunrise, _bag(), BAG.size()])
	await _frames(5)
	await _go_home()
	_check(_bag() == BAG.size() and _title() == HOME + " · Droga: 104 min", "a minute early, at home: bag %d, '%s'" % [_bag(), _title()])
	# The dawn catches him inside.
	_gs.state["bag"] = BAG.duplicate()
	_at(1, LATE)
	run = await _raid("depot")
	deadline = run.dawn_deadline
	_at(int(deadline / 1440.0), fmod(deadline, 1440.0) + 0.5)
	if not await _arrive("dawn"):
		return
	var passed := _now() - (deadline + 0.5)
	_check(passed > 103.999 and passed < 106.0, "dawn inside: %.1f min passed, want 104" % passed)
	_check(_bag() == BAG.size() / 2 and String(_places.last_note).begins_with("Świt"), "dawn inside: bag %d, '%s'" % [_bag(), _places.last_note])
	_check(_title() == HOME + " · Droga: 104 min", "dawn inside: the loading screen says '%s'" % _title())
	print("dawn inside: bag %d -> %d, home %s" % [BAG.size(), _bag(), _hhmm()])

func _text(abs_min: float) -> String:
	var m := int(fmod(abs_min, 1440.0))
	return "%02d:%02d" % [m / 60, m % 60]

# ---- (d) ----

func _knock() -> bool:
	var run := current_scene.get_node("RaidRun")
	run.knocked_out(current_scene.get_node("Player"))
	return await _arrive("knock-out")

func _knocked_out() -> void:
	_gs.state["bag"] = BAG.duplicate()
	_at(1, LATE)
	await _raid("kolkhoz")
	var wake := Knockout.minutes_until_wake(LATE, GameData.load_data("health")["KNOCKOUT"])
	var before := _now()
	if not await _knock():
		return
	var passed := _now() - before
	_check(passed > wake - 0.001 and passed < wake + 2.0, "knocked out: %.1f min passed, want %.0f (the night alone)" % [passed, wake])
	_check(_title() == HOME and _places.way_home == -1, "knocked out: the loading screen says '%s'" % _title())
	print("knocked out at 23:00: woke %s (+%.0f min, no way home on top)" % [_hhmm(), wake])

# ---- (e) ----

func _quit_mid_raid() -> void:
	_gs.state["vehicle"] = "bicycle"
	_gs.state["bag"] = BAG.duplicate()
	_at(1, LATE)
	await _raid("carpark")
	_check(String(_gs.state["raidOn"]) == "carpark", "the raid is not marked")
	await _drop_scene()   # the game is closed: nothing of the raid runs any more
	var before := _now()
	var note := RaidRun.settle_quit(_gs)
	_check(note != "" and absf(_now() - before - 66.0) < 0.001, "quit mid-raid: %.1f min passed, want 66" % (_now() - before))
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	_check(String(disk["raidOn"]) == "" and absf(float(disk["minutes"]) - float(_gs.state["minutes"])) < 0.001, "quit mid-raid: not saved")
	before = _now()
	_check(RaidRun.settle_quit(_gs) == "" and _now() == before, "quit mid-raid: paid twice")
	print("quit mid-raid at the carpark: +66 min once, bag %d -> %d" % [BAG.size(), _bag()])

# ---- (g) ----

func _no_old_number() -> void:
	_at(1, LATE)
	var run: Node = await _raid("kolkhoz")
	run.leave_clean()
	await _go_home()
	await _go_home()
	_check(_title() == HOME, "a plain way home after a return shows '%s'" % _title())
	_places.way_home = 99   # a number that never got its loading screen
	await physics_frame
	Travel.go(current_scene, NetRaid.place_info("kolkhoz"), 0.05)
	if not await _until(func() -> bool:
			return current_scene != null and current_scene.get_node_or_null("RaidRun") != null and not _places.fading, "next trip"):
		return
	_clock.set_process(false)
	_check(_places.way_home == -1, "the next map trip kept %d" % _places.way_home)
	await _go_home()
	_check(_title() == HOME, "after the next trip a plain way home shows '%s'" % _title())

# ---- (f) ----

var _host: Node
var _guest: Node
var _guest_gs: Node

func _join(port: int) -> bool:
	_guest_gs.reset_state()
	_guest_gs.state["day"] = 70
	_guest_gs.state["minutes"] = 600.0
	_check(_host.host("Janek", port) == OK, "host() failed")
	_guest.join("127.0.0.1:%d" % port, "Ola")
	return await _until(func() -> bool: return _guest_gs.net_guest and _host.players.size() == 2, "the room")

# The host's clock, sent to the guest at once; then both say yes to `place`.
func _both_go(day: int, minutes: float, place: String) -> bool:
	_gs.state["day"] = day
	_gs.state["minutes"] = minutes
	_gs.state["vehicle"] = "lada"
	_gs.state["ownedVehicles"] = VEHICLES.duplicate()
	_host.state_sync.flush()
	_host.state_sync._t_clock = _host.state_sync.clock_every
	if not await _same_clock("before the raid"):
		return false
	_homes = {"host": [], "guest": []}
	_places.way_home = -1
	_host.raid.propose(place)
	if not await _until(func() -> bool: return _guest.raid.vote_open, "the vote"):
		return false
	_guest.raid.answer(true)
	return await _until(func() -> bool: return _guest.raid.raid_place == place and _host.raid.raid_place == place, "the raid")

func _same_clock(what: String) -> bool:
	return await _until(func() -> bool:
		return int(_guest_gs.state["day"]) == int(_gs.state["day"]) and absf(float(_guest_gs.state["minutes"]) - float(_gs.state["minutes"])) < 0.001, what + ": the guest's clock", 5000)

func _clocks() -> String:
	return "host %.0f, guest %.0f" % [NightGate.abs_now(_gs), NightGate.abs_now(_guest_gs)]

func _quiet() -> void:
	var end := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < end:
		await process_frame

func _room() -> void:
	_host = root.get_node("Net")
	_host.skip_upnp = true
	_host.get_node("NetView").send_local = false
	var side := Node.new()
	side.name = "Guest"
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/Guest"))
	_guest = NetScript.new()
	_guest.name = "Net"
	_guest.skip_upnp = true
	side.add_child(_guest)
	_guest.get_node("NetView").send_local = false
	_guest_gs = GameStateScript.new()
	_guest_gs.save_path = "user://save_guest.json"
	_guest.state_sync.bind(_guest_gs)
	_guest.state_sync.away_fn = func() -> bool: return _guest.raid.raid_place != ""
	for n: Node in [_host, _guest]:
		n.state_sync.autosave = false
		n.state_sync.clock_every = 1000.0   # only a way home may move the guest's clock here
		n.state_sync.flush_every = 0.1
		n.raid.trip_fn = func(_p: Dictionary) -> void: pass
	_host.raid.home_fn = func() -> void: _homes["host"].append(_places.way_home)
	_guest.raid.home_fn = func() -> void: _homes["guest"].append(_places.way_home)
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 113
	if not await _join(port):
		return

	# The guest is out first, the host last (his real RaidRun), over midnight. The vehicle is changed while one is inside.
	if not await _both_go(100, LATE + 50.0, "depot"):
		return
	var run: Node = await _raid("depot")
	_check(_guest.raid.finish("clean", 100.0), "the guest did not wait")
	await _quiet()
	var start := 100 * 1440.0 + LATE + 50.0
	_check(NightGate.abs_now(_gs) == start and NightGate.abs_now(_guest_gs) == start, "the clock moved with one still inside: " + _clocks())
	_gs.state["vehicle"] = "uaz"
	_check(not run.leave_clean(), "the host was last but had to wait")
	_check(_places.way_home == 34, "host last: his loading screen has %d, want 34" % _places.way_home)
	_check(NightGate.abs_now(_gs) == start + 34.0 and int(_gs.state["day"]) == 101, "host last: " + _clocks())
	await _until(func() -> bool: return _homes["guest"].size() == 1, "host last: the guest goes home")
	await _same_clock("host last")
	await _quiet()
	_check(NightGate.abs_now(_gs) == start + 34.0 and _homes["guest"] == [34] and _homes["host"] == [], "host last: %s, %s" % [_clocks(), _homes])
	print("room, host last: both %s min home, %s" % [_homes["guest"], _clocks()])

	# The host is out first (his real RaidRun), the guest last.
	if not await _both_go(110, LATE, "kolkhoz"):
		return
	run = await _raid("kolkhoz")
	start = 110 * 1440.0 + LATE
	_check(run.leave_clean(), "the host did not wait")
	await _quiet()
	_check(NightGate.abs_now(_gs) == start and NightGate.abs_now(_guest_gs) == start, "host out, guest inside: a clock moved: " + _clocks())
	_places.way_home = -1
	_check(not _guest.raid.finish("clean", 100.0), "the guest was last but had to wait")
	_check(_places.way_home == 19, "guest last: his loading screen has %d, want 19" % _places.way_home)
	await _until(func() -> bool: return _homes["host"].size() == 1, "guest last: the host goes home")
	await _same_clock("guest last")
	await _quiet()
	_check(NightGate.abs_now(_gs) == start + 19.0 and _homes["host"] == [19] and _homes["guest"] == [], "guest last: %s, %s" % [_clocks(), _homes])
	print("room, guest last: both %s min home, %s" % [_homes["host"], _clocks()])

	# The last one is knocked out: no wake-up hour with friends, but the way home and its number.
	if not await _both_go(120, LATE, "carpark"):
		return
	await _raid("carpark")
	_check(_guest.raid.finish("clean", 100.0), "the guest did not wait")
	await _quiet()
	start = 120 * 1440.0 + LATE
	if await _knock():
		_check(NightGate.abs_now(_gs) - start >= 23.999 and NightGate.abs_now(_gs) - start < 26.0, "knocked out last: " + _clocks())
		_check(_title() == HOME + " · Droga: 24 min", "knocked out last: the loading screen says '%s'" % _title())

	# The host closes the room from the waiting wall: he drives home all the same. The guest inside gets his own clock back.
	if not await _both_go(130, LATE, "kolkhoz"):
		return
	run = await _raid("kolkhoz")
	_check(run.leave_clean(), "the host did not wait")
	start = 130 * 1440.0 + LATE
	_host.leave()
	_check(NightGate.abs_now(_gs) == start + 19.0 and _homes["host"] == [19], "room closed by the waiting host: %s, %s" % [_clocks(), _homes])
	await _until(func() -> bool: return not _guest.online, "the guest loses the room")
	await _quiet()
	_check(int(_guest_gs.state["day"]) == 70 and float(_guest_gs.state["minutes"]) == 600.0, "the guest inside: his own clock is " + _clocks())

	# The guest waits and the host, still inside, closes the room: nothing for the guest; the host pays by his door.
	if not await _join(port):
		return
	if not await _both_go(140, LATE, "kolkhoz"):
		return
	run = await _raid("kolkhoz")
	_check(_guest.raid.finish("clean", 100.0), "the guest did not wait")
	await _quiet()
	start = 140 * 1440.0 + LATE
	_places.way_home = -1
	_host.leave()
	_check(NightGate.abs_now(_gs) == start and _places.way_home == -1, "the host inside closed the room and paid already: " + _clocks())
	await _until(func() -> bool: return not _guest.online and not _homes["guest"].is_empty(), "the waiting guest is sent home")
	await _quiet()
	_check(int(_guest_gs.state["day"]) == 70 and float(_guest_gs.state["minutes"]) == 600.0, "the waiting guest: his own clock is " + _clocks())
	_check(_homes["guest"].all(func(m: int) -> bool: return m == -1), "the waiting guest got a number: %s" % [_homes["guest"]])
	run.leave_clean()
	_check(NightGate.abs_now(_gs) == start + 19.0 and _places.way_home == 19, "the host alone again: " + _clocks())
	_places.way_home = -1
	print("room closed: waiting host paid 19, guest inside and waiting guest kept their own day 70 10:00")

	# The host quits the game from the waiting wall (Net leaves the tree, and the room with it): the drive is on disk.
	if not await _join(port):
		return
	if not await _both_go(150, LATE, "kolkhoz"):
		return
	run = await _raid("kolkhoz")
	_check(run.leave_clean(), "the host did not wait")
	await physics_frame
	root.remove_child(_host)
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	_check(int(disk["day"]) == 150 and float(disk["minutes"]) == LATE + 19.0, "quit from the waiting wall: day %d, %.0f min on disk" % [disk["day"], disk["minutes"]])
	await _quiet()
	root.add_child(_host)
	print("quit from the waiting wall: the 19 min are in the save")

# ---- (c) ----

func _midnight_militia() -> void:
	await _go_home()
	_gs.state["vehicle"] = "bicycle"
	_gs.state["heat"] = 100.0
	_gs.state["policeDue"] = false
	_at(200, 23 * 60.0 + 40.0)
	var run: Node = await _raid("kolkhoz")
	run.leave_clean()
	_check(int(_gs.state["day"]) == 201 and absf(float(_gs.state["minutes"]) - 24.0) < 0.001, "over midnight: day %d %s, want 201 00:24" % [_gs.state["day"], _hhmm()])
	_check(bool(_gs.state["policeDue"]), "over midnight with Heat %.0f: the militia are not due" % float(_gs.state["heat"]))
	_screen.waits = true
	await physics_frame
	_places.go_home()
	if not await _until(func() -> bool: return _screen.offering, "militia: Space offered"):
		return
	await _frames(300)
	var police := current_scene.get_node("PoliceRaid")
	_check(_title() == HOME + " · Droga: 44 min" and not police.running, "militia: '%s', running %s behind the picture" % [_title(), police.running])
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await _until(func() -> bool: return police.running, "militia: the raid after the picture")
	_check(not _screen.up, "militia: the raid began under the picture")
	print("over midnight: day 201 00:24, militia due, raid after the loading screen")
