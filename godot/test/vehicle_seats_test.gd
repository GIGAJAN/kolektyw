# Seats in vehicles (#1291), with THREE REAL PROCESSES: this one hosts the room and starts itself twice more as guests, each with
# its own Net, GameState and save file. It steers them with small command files in a shared folder and reads what they answer.
# Bicycle = everybody on his own; the shared car takes the crew only if it has the seats: at the map, in the garage, and last of
# all at the host, who refuses the vote before it starts and again after the last yes. With today's numbers nobody is ever
# blocked, so the refusals are shown by changing the seats in the loaded data of all three processes.
#   godot --headless --path godot -s res://test/vehicle_seats_test.gd
# Prints "VEHICLE SEATS OK" (exit 0) or "VEHICLE SEATS FAILED: <n>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Vehicles := preload("res://scripts/vehicle_logic.gd")
const GaragePanel := preload("res://scripts/garage_panel.gd")

const PORT_OFFSET := 1450        # no other test uses it
const LATE := 23 * 60.0          # the depot gates are open: no waiting for the night
const WAIT_MS := 60000           # the longest wait for one thing
const SILENT_MS := 60000         # a guest whose parent stops beating goes home
const GUEST_LIMIT_MS := 280000   # ...and never lives longer than this
const NAMES := ["Janek", "Ola", "Kuba"]   # 0 = the host, 1 and 2 = the guests
const ALL := [0, 1, 2]

var _bad := 0
var _dir := ""
var _me := 0
var _net: Node
var _gs: Node
var _places: Node
var _trips: Array = []           # "<place> <vehicle>" for every time this process set off
var _pids: Array = []
var _seq := [0, 0, 0]
var _lost := false               # a guest stopped answering: nothing after this means anything
var _next_beat := 0

func _initialize() -> void:
	Engine.max_fps = 60   # three games on one machine: none of them should spin
	_run.call_deferred()

func _process(_delta: float) -> bool:
	if _me == 0 and _dir != "" and Time.get_ticks_msec() >= _next_beat:
		_next_beat = Time.get_ticks_msec() + 500
		_write(_dir + "/beat", str(_next_beat))
	return false

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL (%s): %s" % [NAMES[_me], what])

static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)   # never read half written

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var guest := args.size() >= 3 and args[0] == "guest"
	if guest:
		_me = int(args[1])
		_dir = args[2]
	else:
		_dir = ProjectSettings.globalize_path("user://seats_%d" % OS.get_process_id())
		DirAccess.make_dir_recursive_absolute(_dir)
	await process_frame
	_places = root.get_node("Places")
	_places.autostart = false
	_gs = root.get_node("GameState")
	_gs.save_path = "%s/save_%d.json" % [_dir, _me]   # never the player's own save, never another process's
	_gs.reset_state()
	_net = root.get_node("Net")
	_net.skip_upnp = true
	_net.raid.trip_fn = func(p: Dictionary) -> void: _trips.append("%s %s" % [p["id"], Vehicles.current_id(_gs)])
	_net.raid.home_fn = func() -> void: pass
	if guest:
		await _serve()
		return
	_rules()
	if await _open_room():
		for part: Callable in [_case_bicycle, _case_lada, _case_one_seat, _case_two_seats, _case_changed_mid_vote, _case_garage, _case_solo]:
			if _lost:
				break
			await part.call()
	await _shut_down()
	print("VEHICLE SEATS OK" if _bad == 0 else "VEHICLE SEATS FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# ---- a guest: does what the command files say ----

func _serve() -> void:
	var born := Time.get_ticks_msec()
	var beat := ""
	var beat_at := born
	var seq := 1
	while Time.get_ticks_msec() - born < GUEST_LIMIT_MS and Time.get_ticks_msec() - beat_at < SILENT_MS:
		var path := "%s/cmd_%d_%d.json" % [_dir, _me, seq]
		if FileAccess.file_exists(path):
			var cmd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
			if cmd["do"] == "quit":
				break
			var answer: Dictionary = await _do(cmd)
			_write("%s/ans_%d_%d.json" % [_dir, _me, seq], JSON.stringify(answer))
			seq += 1
			beat_at = Time.get_ticks_msec()
		var now := FileAccess.get_file_as_string(_dir + "/beat") if FileAccess.file_exists(_dir + "/beat") else ""
		if now != beat:
			beat = now
			beat_at = Time.get_ticks_msec()
		await process_frame
	_net.leave()
	quit(0)

# One thing a player does (or looks at), the same in the host's process and in a guest's.
func _do(cmd: Dictionary) -> Dictionary:
	match String(cmd["do"]):
		"join":
			_check(_net.join(String(cmd["address"]), NAMES[_me]) == OK, "join() failed")
		"state":
			return {"crew": Vehicles.crew(_net), "guest": _gs.net_guest, "vehicle": Vehicles.current_id(_gs), "owned": _gs.state["ownedVehicles"],
				"trips": _trips, "vote": _net.raid.vote_open, "note": _net.raid.last_message, "raid": _net.raid.raid_place, "waiting": _net.raid.waiting}
		"clear":
			_net.raid.last_message = ""
			_trips = []
		"seats":
			GameData.load_data("vehicles")["VEHICLES"][cmd["id"]]["seats"] = int(cmd["n"])
		"map":
			await physics_frame   # not from inside process_frame (hud_pixel.gd)
			await _places.go("cellar", "", false)
			await process_frame
			var board := current_scene.get_node("MapBoard")
			board.call("open", true)
			await process_frame
			board.call("_show", String(cmd["place"]))
			return _look()
		"look":
			return _look()
		"key":
			var e := InputEventKey.new()
			e.physical_keycode = (KEY_0 + int(cmd["n"])) as Key
			e.keycode = e.physical_keycode
			e.pressed = true
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			return _look()
		"go":
			current_scene.get_node("MapBoard").call("_on_go")
		"close":
			current_scene.get_node("MapBoard").call("_close", true)
		"propose":
			_net.raid.propose(String(cmd["place"]))
		"answer":
			_net.raid.answer(true)
		"finish":
			_net.raid.finish("clean", 100.0)
		"buy":
			var r: Dictionary = Vehicles.buy(_gs, String(cmd["id"]))
			_check(bool(r["ok"]), "buying refused: %s" % r["message"])
		"garage":
			await physics_frame
			await _places.go("cellar", "", false)
			var panel := GaragePanel.open_in(current_scene)
			panel.select(String(cmd["id"]))
			var out := {"note": panel.note, "good": panel.note_good, "vehicle": Vehicles.current_id(_gs), "about": panel._about(String(cmd["id"]))}
			panel.close()
			return out
		"leave":
			_net.leave()
	return {}

# What the open map says and how the lit pin stands.
func _look() -> Dictionary:
	var board := current_scene.get_node("MapBoard")
	var id := String(board.get("_selected"))
	return {"said": board.get("_view").caption._said[1], "pin": board.call("state_of", board.call("_place", id)), "vehicle": Vehicles.current_id(_gs)}

# ---- the host: steering the three ----

func _tell(who: int, cmd: Dictionary) -> Dictionary:
	if who == 0:
		return await _do(cmd)
	if _lost:
		return {}
	_seq[who] += 1
	_write("%s/cmd_%d_%d.json" % [_dir, who, _seq[who]], JSON.stringify(cmd))
	var path := "%s/ans_%d_%d.json" % [_dir, who, _seq[who]]
	var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(path):
		if Time.get_ticks_msec() - t0 > WAIT_MS or not OS.is_process_running(_pids[who - 1]):
			_lost = true
			_check(false, "%s does not answer '%s'" % [NAMES[who], cmd["do"]])
			return {}
		await process_frame
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _each(who: Array, cmd: Dictionary) -> void:
	for w: int in who:
		await _tell(w, cmd)

# Waits until every one of `who` shows what `cond` asks for. Returns their last states, in the order of `who`.
func _until(who: Array, cond: Callable, what: String) -> Array:
	var t0 := Time.get_ticks_msec()
	while true:
		var states: Array = []
		for w: int in who:
			states.append(await _tell(w, {"do": "state"}))
		if _lost:
			return states
		if states.all(cond):
			return states
		if Time.get_ticks_msec() - t0 > WAIT_MS / 3:
			_check(false, "timeout: %s: %s" % [what, states])
			return states
		await process_frame
	return []

func _quiet(ms := 800) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame

func _open_room() -> bool:
	var port := int(GameData.load_data("net")["NET"]["port"]) + PORT_OFFSET
	_check(_net.host(NAMES[0], port) == OK, "host() failed")
	var keys := ["XDG_DATA_HOME", "XDG_CONFIG_HOME", "APPDATA"]
	var before := {}
	for k: String in keys:
		before[k] = OS.get_environment(k) if OS.has_environment(k) else null
	for n in [1, 2]:
		for k: String in keys:
			OS.set_environment(k, "%s/home_%d" % [_dir, n])   # its own user://
		_pids.append(OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "res://test/vehicle_seats_test.gd", "--", "guest", str(n), _dir]))
	for k: String in keys:
		if before[k] == null:
			OS.unset_environment(k)
		else:
			OS.set_environment(k, before[k])
	for n in [1, 2]:
		await _tell(n, {"do": "join", "address": "127.0.0.1:%d" % port})
	await _until(ALL, func(s: Dictionary) -> bool: return int(s["crew"]) == 3, "the room did not fill")
	await _until([1, 2], func(s: Dictionary) -> bool: return s["guest"], "no welcome")
	print("room: 3 processes (host %d, guests %s), port %d" % [OS.get_process_id(), _pids, port])
	return _bad == 0

func _shut_down() -> void:
	for n in range(1, _pids.size() + 1):
		_seq[n] += 1
		_write("%s/cmd_%d_%d.json" % [_dir, n, _seq[n]], JSON.stringify({"do": "quit"}))
	var t0 := Time.get_ticks_msec()
	while _pids.any(func(p: int) -> bool: return OS.is_process_running(p)) and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	for p: int in _pids:
		if OS.is_process_running(p):
			OS.kill(p)
			_check(false, "guest process %d had to be killed" % p)
	_net.leave()
	_wipe(_dir)

static func _wipe(dir: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_wipe(dir + "/" + sub)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)

# The room's vehicle and what is in the garage, as the host has them; waits until the guests have heard.
func _room_has(owned: Array, id: String) -> void:
	_gs.state["ownedVehicles"] = owned.duplicate()
	_gs.state["vehicle"] = id
	_gs.state["minutes"] = LATE
	_gs.save_game()
	await _until([1, 2], func(s: Dictionary) -> bool: return not s["guest"] or s["vehicle"] == id and (s["owned"] as Array).size() == owned.size(), "the guests did not hear about " + id)

func _seats(who: Array, id: String, n: int) -> void:
	await _each(who, {"do": "seats", "id": id, "n": n})

# The proposer has asked: the other two (or one) say yes, everybody in `who` sets off in `vehicle`.
func _yes_and_off(label: String, who: Array, proposer: int, vehicle: String) -> void:
	await _until(who, func(s: Dictionary) -> bool: return s["vote"], label + ": no vote")
	for w: int in who:
		if w != proposer:
			await _tell(w, {"do": "answer"})
	var states := await _until(who, func(s: Dictionary) -> bool: return not (s["trips"] as Array).is_empty(), label + ": nobody set off")
	var said: Array = []
	for i in who.size():
		var trips: Array = states[i].get("trips", [])
		_check(trips == ["depot " + vehicle], "%s: %s set off %s, want depot %s" % [label, NAMES[who[i]], trips, vehicle])
		said.append("%s %s" % [NAMES[who[i]], trips])
	print("%s: %d processes set off: %s" % [label, who.size(), ", ".join(said)])

# The raid is over for all of them, so the next vote can start.
func _home(who: Array) -> void:
	await _each(who, {"do": "finish"})
	await _until(who, func(s: Dictionary) -> bool: return s["raid"] == "" and not s["waiting"], "the raid did not end")
	await _each(who, {"do": "clear"})

# Nobody sets off and no vote stays open.
func _stays(label: String, who: Array) -> void:
	await _quiet()
	for w: int in who:
		var s := await _tell(w, {"do": "state"})
		_check((s.get("trips", [""]) as Array).is_empty() and not s.get("vote", true) and s.get("raid", "?") == "", "%s: %s: %s" % [label, NAMES[w], s])
	print("%s: %d processes, nobody set off" % [label, who.size()])

# ---- the cases ----

func _rules() -> void:
	for id: String in Vehicles.order():
		for crew in [1, 2, 3]:
			print("%s, crew %d: '%s' / '%s'" % [id, crew, Vehicles.seats_text(id, crew), Vehicles.seats_block(id, crew)])
			_check(Vehicles.seats_block(id, crew) == "", "today's numbers block %s with %d" % [id, crew])
	_check(Vehicles.seats_text("bicycle", 1) == "1 miejsce" and Vehicles.seats_text("bicycle", 3) == "każdy na swoim", "bicycle text")
	var lada: Dictionary = GameData.load_data("vehicles")["VEHICLES"]["lada"]
	for n: Array in [[1, "1 miejsce"], [2, "2 miejsca"], [3, "3 miejsca"], [5, "5 miejsc"], [12, "12 miejsc"], [22, "22 miejsca"]]:
		lada["seats"] = n[0]
		_check(Vehicles.seats_text("lada", 1) == n[1], "%d seats read '%s'" % [n[0], Vehicles.seats_text("lada", 1)])
	lada["seats"] = 2
	var why := Vehicles.seats_block("lada", 3)
	_check(why == "za mało miejsc: Łada 2105 ma 2 miejsca, a was jest 3", "reason: " + why)
	_check(Vehicles.seats_block("lada", 2) == "" and Vehicles.seats_block("lada", 1) == "", "a car with enough seats blocks")
	print("lada with 2 seats, crew 3: '%s'" % why)
	lada["seats"] = 3

func _case_bicycle() -> void:
	await _room_has(["bicycle"], "bicycle")
	var seen := await _tell(1, {"do": "map", "place": "depot"})
	var said := String(seen.get("said", ""))
	_check(said.contains("\nJedziecie: Rower, każdy na swoim.") and not said.contains("[1]") and seen.get("pin") == "open", "case 1 map: %s %s" % [seen.get("pin"), said])
	print("case 1: Ola's map: '%s'" % said.replace("\n", " / "))
	await _tell(1, {"do": "go"})
	await _yes_and_off("case 1 (bicycle)", ALL, 1, "bicycle")
	await _home(ALL)

func _case_lada() -> void:
	await _room_has(["bicycle", "lada"], "lada")
	var seen := await _tell(1, {"do": "map", "place": "depot"})
	var said := String(seen.get("said", ""))
	_check(said.contains("[2] Łada 2105: 34 min") and said.contains("3 miejsca  < jedziesz tym") and said.contains("każdy na swoim"), "case 2 map: " + said)
	print("case 2: Ola's map: '%s'" % said.replace("\n", " / "))
	await _tell(1, {"do": "go"})
	await _yes_and_off("case 2 (Łada)", ALL, 1, "lada")
	await _home(ALL)

func _case_one_seat() -> void:
	await _seats(ALL, "lada", 1)
	await _room_has(["bicycle", "lada"], "bicycle")
	var reason := "za mało miejsc: Łada 2105 ma 1 miejsce, a was jest 3"
	await _tell(1, {"do": "map", "place": "depot"})
	var seen := await _tell(1, {"do": "key", "n": 2})
	await _quiet()
	var host := await _tell(0, {"do": "state"})
	_check(seen.get("vehicle") == "bicycle" and host.get("vehicle") == "bicycle", "case 3: key 2 took the Łada: %s / %s" % [seen, host])
	_check(String(seen.get("said", "")).contains("Za mało miejsc: Łada 2105 ma 1 miejsce, a was jest 3."), "case 3: the map does not say why: %s" % seen)
	print("case 3: key 2 leaves the room on %s, map: '%s'" % [host.get("vehicle"), String(seen.get("said", "")).replace("\n", " / ")])
	await _tell(1, {"do": "close"})
	await _room_has(["bicycle", "lada"], "lada")
	seen = await _tell(1, {"do": "map", "place": "depot"})
	_check(seen.get("pin") == "shut" and String(seen.get("said", "")).contains("Zamknięte: " + reason), "case 3: the pin is not shut: %s" % seen)
	print("case 3: pin %s, map: '%s'" % [seen.get("pin"), String(seen.get("said", "")).replace("\n", " / ")])
	await _tell(1, {"do": "go"})
	await _stays("case 3 (map's go on a shut pin)", ALL)
	await _tell(1, {"do": "close"})
	for w: int in [1, 0]:   # past the map: the host himself says no
		await _tell(w, {"do": "propose", "place": "depot"})
		var s: Array = await _until([w], func(st: Dictionary) -> bool: return st["note"] != "", "case 3: no answer from the host")
		_check(s[0].get("note") == "Nie pojedziecie: %s." % reason, "case 3: %s reads '%s'" % [NAMES[w], s[0].get("note")])
		print("case 3: %s asks directly and reads '%s'" % [NAMES[w], s[0].get("note")])
	await _stays("case 3 (direct propose)", ALL)
	await _each(ALL, {"do": "clear"})

func _case_two_seats() -> void:
	await _seats(ALL, "lada", 2)
	await _tell(1, {"do": "propose", "place": "depot"})
	var s: Array = await _until([1], func(st: Dictionary) -> bool: return st["note"] != "", "case 4: no answer")
	_check(s[0].get("note") == "Nie pojedziecie: za mało miejsc: Łada 2105 ma 2 miejsca, a was jest 3.", "case 4: '%s'" % s[0].get("note"))
	await _stays("case 4 (2 seats, 3 players: '%s')" % s[0].get("note"), ALL)
	await _each(ALL, {"do": "clear"})
	var seen := await _tell(1, {"do": "map", "place": "depot"})
	_check(seen.get("pin") == "shut", "case 4: open with 3: %s" % seen)
	await _tell(2, {"do": "leave"})
	await _until([0, 1], func(st: Dictionary) -> bool: return int(st["crew"]) == 2, "case 4: Kuba did not leave")
	seen = await _tell(1, {"do": "look"})
	_check(seen.get("pin") == "open" and not String(seen.get("said", "")).contains("za mało"), "case 4: the open map did not follow the leaver: %s" % seen)
	print("case 4: after Kuba leaves, Ola's open map: pin %s" % seen.get("pin"))
	await _tell(1, {"do": "go"})
	await _yes_and_off("case 4 (2 seats, 2 players)", [0, 1], 1, "lada")
	_check((await _tell(2, {"do": "state"})).get("trips") == [], "case 4: Kuba set off from outside the room")
	await _home([0, 1])
	# and the other way round: a joiner shuts the pin under your eyes
	seen = await _tell(1, {"do": "map", "place": "depot"})
	_check(seen.get("pin") == "open", "case 4: 2 seats, 2 players, pin %s" % seen.get("pin"))
	await _tell(2, {"do": "join", "address": "127.0.0.1:%d" % _net.port})
	await _until(ALL, func(st: Dictionary) -> bool: return int(st["crew"]) == 3, "case 4: Kuba did not come back")
	await _until([2], func(st: Dictionary) -> bool: return st["guest"], "case 4: no second welcome")
	seen = await _tell(1, {"do": "look"})
	_check(seen.get("pin") == "shut", "case 4: the open map did not follow the joiner: %s" % seen)
	print("case 4: after Kuba joins again, Ola's open map: pin %s" % seen.get("pin"))
	await _tell(1, {"do": "close"})
	await _each(ALL, {"do": "clear"})

# Buying stays allowed, so the room can end up on a car too small while a vote is open.
func _case_changed_mid_vote() -> void:
	await _seats(ALL, "lada", 3)
	await _seats(ALL, "uaz", 1)
	_gs.state["money"] = 9000
	await _room_has(["bicycle", "lada"], "lada")
	await _tell(1, {"do": "propose", "place": "depot"})
	await _until(ALL, func(s: Dictionary) -> bool: return s["vote"], "case 5: no vote")
	await _tell(2, {"do": "buy", "id": "uaz"})
	await _until(ALL, func(s: Dictionary) -> bool: return s["vehicle"] == "uaz", "case 5: the UAZ did not reach everybody")
	await _tell(0, {"do": "answer"})
	_check((await _tell(0, {"do": "state"})).get("vote") == true, "case 5: the vote ended before the last yes")
	await _tell(2, {"do": "answer"})
	var want := "Nie pojedziecie: za mało miejsc: Furgon UAZ ma 1 miejsce, a was jest 3."
	var states := await _until(ALL, func(s: Dictionary) -> bool: return s["note"] != "" and not s["vote"], "case 5: no word from the host")
	for i in states.size():
		_check(states[i].get("note") == want, "case 5: %s reads '%s'" % [NAMES[i], states[i].get("note")])
	await _stays("case 5 (UAZ bought mid-vote, all three read '%s')" % want, ALL)
	await _each(ALL, {"do": "clear"})

func _case_garage() -> void:
	await _room_has(["bicycle", "lada", "uaz"], "lada")
	for w: int in [1, 0]:
		var r := await _tell(w, {"do": "garage", "id": "uaz"})
		_check(r.get("note") == "Za mało miejsc: Furgon UAZ ma 1 miejsce, a was jest 3." and r.get("good") == false and r.get("vehicle") == "lada", "case 6: %s: %s" % [NAMES[w], r])
		_check(String(r.get("about", "")).contains("kg, 1 miejsce, 45 km/h"), "case 6: the garage does not say the seats: %s" % r.get("about"))
		print("case 6: %s takes the UAZ in the garage: '%s', stays on %s" % [NAMES[w], r.get("note"), r.get("vehicle")])
	await _each([1, 2], {"do": "leave"})
	await _until([0], func(s: Dictionary) -> bool: return int(s["crew"]) == 1, "case 6: the guests did not leave")
	_net.leave()
	var alone := await _tell(0, {"do": "garage", "id": "uaz"})
	_check(alone.get("good") == true and alone.get("vehicle") == "uaz" and String(alone.get("note")) == "Jedziesz: Furgon UAZ.", "case 6: alone: %s" % alone)
	print("case 6: alone (offline) the same: '%s'" % alone.get("note"))

func _case_solo() -> void:
	await _seats([0], "lada", 1)
	await _seats([0], "bicycle", 1)
	await _do({"do": "clear"})
	_gs.state["ownedVehicles"] = ["bicycle"]
	_gs.state["vehicle"] = "bicycle"
	_gs.state["minutes"] = LATE
	var seen := await _do({"do": "map", "place": "kolkhoz"})
	_check(not String(seen["said"]).contains("[1]") and not String(seen["said"]).contains("Jedziecie") and seen["pin"] == "open", "case 7: one vehicle: %s" % seen)
	print("case 7: one vehicle, map: '%s'" % String(seen["said"]).replace("\n", " / "))
	await _do({"do": "close"})
	_gs.state["ownedVehicles"] = ["bicycle", "lada"]
	_gs.state["vehicle"] = "lada"
	seen = await _do({"do": "map", "place": "kolkhoz"})
	_check(seen["pin"] == "open" and not String(seen["said"]).contains("za mało"), "case 7: 1 seat blocks a man alone: %s" % seen)
	var screen: Node = _places.loading
	await _do({"do": "go"})
	var t0 := Time.get_ticks_msec()
	while not (screen.up or _places.fading) and Time.get_ticks_msec() - t0 < WAIT_MS:
		await process_frame
	_check(screen.up or _places.fading, "case 7: no trip started")
	_check(not _net.raid.vote_open and _trips.is_empty(), "case 7: a vote alone")
	var there := func() -> String: return current_scene.scene_file_path.get_file() if current_scene != null else ""
	while (_places.fading or there.call() != "pgr.tscn") and Time.get_ticks_msec() - t0 < WAIT_MS:
		await process_frame
	_check(there.call() == "pgr.tscn" and Vehicles.current_id(_gs) == "lada", "case 7: did not arrive: " + there.call())
	print("case 7: alone, 1 seat: arrived at %s by %s with no vote" % [there.call(), Vehicles.current_id(_gs)])
