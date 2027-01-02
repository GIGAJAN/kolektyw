# Joint raids (#550), a child of the Net autoload ("Net/NetRaid"; RPCs need the same path on every peer).
# Online, nobody drives off alone:
#   1. Departure: a player picks a raid place on the cellar map -> propose(). The HOST owns the vote, one at a time:
#      the proposer counts as yes, everybody else answers T / N (one line on the screen, vote_line.gd; who said what is
#      in chalk on the cellar wall, chalk_board.gd); all yes = everybody travels at once
#      (the same trip card and world-clock minutes as offline, travel.gd), any N, a player leaving or 30 s of silence
#      (net.json VOTE.timeoutSeconds) = cancelled.
#   2. During the raid each player ends alone (raid_run.gd: car, time up, caught) and is paid / punished at that moment
#      as offline. finish() then either lets the caller go home (offline, or everyone else is done: no waiting
#      screen flash) or puts the player on the waiting screen and takes his body out of the raid (his figure
#      disappears for the others: place id "waiting").
#   3. The host tracks who is done (a player who disconnects counts as done). When all are done everybody goes to the
#      cellar together, and each sees his own pending note there.
#      The way home takes as long as the way out (#1304): the host works it out at departure (the vehicle may be changed
#      at home meanwhile) and moves the clock once, when nobody is left inside.
# The same vote also asks the room to sleep (#1038, kind "sleep", net_sleep.gd says what happens then).
# Offline (Net.online false) none of this runs and the game is exactly as before.
# Messages go guest -> host -> everybody, never guest to guest. Tests replace trip_fn / home_fn so no scene is loaded.
class_name NetRaid
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Travel := preload("res://scripts/travel.gd")
const WorldClock := preload("res://scripts/world_clock.gd")
const Entries := preload("res://scripts/depot6/depot6_entries.gd")
const ChalkWait := preload("res://scripts/chalk_wait.gd")
const VoteLine := preload("res://scripts/vote_line.gd")
const VehicleLogic := preload("res://scripts/vehicle_logic.gd")
const VOTE_LAYER := 47   # over the HUD, under the menu (50)
const WAIT_LAYER := 49   # the wall fills the screen, still under the menu so Esc works

signal vote_changed        # a vote began, somebody answered, or it is over (chalk_board.gd redraws)

var timeout := 30.0
var trip_fn: Callable      # (place: Dictionary) -> start the trip; default: travel.gd on the current scene
var home_fn: Callable      # () -> everybody back to the cellar; default: Places.go_home()

var raid_place := ""       # the joint raid I am part of ("" = none)
var way_home := -1         # its drive home in game minutes, the host's number from departure (#1304)
var raid_states := {}      # id -> "inside" | "clean" | "time" | "caught" | "gone" (copy of the host's list)
var waiting := false       # on the waiting screen: out of the raid, in no place
var vote_open := false     # a vote is running
var vote_kind := "raid"    # "raid" or "sleep"
var vote_place := ""       # raid: the place id; sleep: the hour they would sleep to, "07:00"
var vote_proposer := 0
var vote_yes: Array = []   # ids that said yes (the proposer from the start)
var vote_no := 0           # who said no and ended the last vote, 0 = nobody
var last_message := ""     # the latest line shown as a note (tests read it)

var _net: Node
var _vote := {}            # host only: {kind, place, proposer, yes, left} (a sleep vote also end, planned)
var _raid := {}            # host only: {place, states}
var _answered := false
var _vote_left := 0.0
var _vote_line: VoteLine
var _wait_wall: ChalkWait
var _wait_since := 0.0     # ticks (ms) when I went to wait
var _wait_remaining := 0.0 # my raid clock then (the friends' clocks started with mine)
var _refresh := 0.0

func setup(net: Node) -> void:
	_net = net
	process_mode = Node.PROCESS_MODE_ALWAYS
	timeout = float(GameData.load_data("net").get("VOTE", {}).get("timeoutSeconds", 30))
	trip_fn = _default_trip
	home_fn = _default_home
	net.player_left.connect(_on_player_left)
	net.left_room.connect(func(_r): _reset())

# ---- places ----

static func place_info(place_id: String) -> Dictionary:
	for p in (GameData.load_data("travel_places")["places"] as Array):
		if String(p["id"]) == place_id:
			return p
	return {}

static func is_raid_place(place_id: String) -> bool:
	return bool(place_info(place_id).get("raid", false))

static func place_name(place_id: String) -> String:
	return String(place_info(place_id).get("name", place_id))

## Game minutes from a raid place back home: what the way out takes with the vehicle in use (#1304). -1 = no such place.
static func home_minutes(place_id: String, gs: Node) -> int:
	var place := place_info(place_id)
	return -1 if place.is_empty() else Travel.minutes_for(place, gs)

func _name_of(id: int) -> String:
	return String(_net.players[id]["name"]) if _net.players.has(id) else "?"

## Am I on the raid (or waiting for its end)? raid_place alone is not enough: a late joiner hears the states too.
func in_raid() -> bool:
	return raid_place != "" and raid_states.has(_net.my_id())

## Host: is a joint raid on?
func raid_going() -> bool:
	return not _raid.is_empty()

# ---- 1. the vote ----

## Asks the host to start a vote to drive to a raid place. True when the request was sent or started.
func propose(place_id: String) -> bool:
	if not _net.online or not is_raid_place(place_id):
		return false
	if _net.is_host:
		_server_propose(1, place_id)
	else:
		_propose.rpc_id(1, place_id)
	return true

@rpc("any_peer", "call_remote", "reliable")
func _propose(place_id: String) -> void:
	if _net.is_host:
		_server_propose(multiplayer.get_remote_sender_id(), place_id)

func _server_propose(id: int, place_id: String) -> void:
	if is_raid_place(place_id):
		start_vote("raid", id, place_id)

## Host only: one vote at a time, none while a raid is on. `more` stays with the vote (net_sleep.gd).
func start_vote(kind: String, id: int, what: String, more := {}) -> void:
	if not _net.players.has(id):
		return
	if not _vote.is_empty():
		_tell(id, "voteBusy")
		return
	if not _raid.is_empty():
		_tell(id, "raidBusy")
		return
	var full := _seats_block() if kind == "raid" else ""
	if full != "":
		_tell(id, "raidSeats", full)
		return
	_vote = {"kind": kind, "place": what, "proposer": id, "yes": [id], "left": timeout}
	_vote.merge(more)
	_vote_start.rpc(what, id, timeout, kind)
	_check_vote()

## Host only: the open vote ends here, `key` says to everybody why.
func cancel_vote(key: String, arg := "", said_no := 0) -> void:
	if _vote.is_empty():
		return
	if String(_vote["kind"]) == "sleep" and key in ["voteSaidNo", "voteTimeout", "voteGone"]:
		key = "sleepNo"   # whatever the reason, the plain answer to "shall we sleep"
		arg = ""
	_vote = {}
	_vote_end.rpc(key, arg, said_no)

# The host has the last word on seats (#1291): why the room's vehicle can't take everybody, "" = it can.
func _seats_block() -> String:
	return VehicleLogic.seats_block(VehicleLogic.current_id(_net.state_sync.gs), _net.players.size())

# A one-line answer to one player (the host shows his own at once).
func _tell(id: int, key: String, arg := "") -> void:
	if id == 1:
		_note(key, arg)
	else:
		_note_rpc.rpc_id(id, key, arg)

@rpc("authority", "call_remote", "reliable")
func _note_rpc(key: String, arg: String) -> void:
	_note(key, arg)

func _note(key: String, arg := "") -> void:
	var t: String = _net.text(key)
	if arg != "":
		t = t % arg
	last_message = t
	var places := get_node_or_null("/root/Places")
	if places != null and places.has_method("show_note") and DisplayServer.get_name() != "headless":
		places.show_note(t, 4.0)

@rpc("authority", "call_local", "reliable")
func _vote_start(place_id: String, proposer: int, seconds: float, kind := "raid") -> void:
	vote_open = true
	vote_kind = kind
	vote_place = place_id
	vote_proposer = proposer
	vote_yes = [proposer]
	vote_no = 0
	_vote_left = seconds
	_answered = proposer == _net.my_id()   # the proposer already said yes by asking
	_refresh_vote()
	vote_changed.emit()

## My own answer to the open vote (T = true, N = false).
func answer(yes: bool) -> void:
	if not vote_open or _answered:
		return
	_answered = true
	if _net.is_host:
		_server_answer(1, yes)
	else:
		_answer.rpc_id(1, yes)
	_refresh_vote()

@rpc("any_peer", "call_remote", "reliable")
func _answer(yes: bool) -> void:
	if _net.is_host:
		_server_answer(multiplayer.get_remote_sender_id(), yes)

func _server_answer(id: int, yes: bool) -> void:
	if _vote.is_empty() or not _net.players.has(id) or (_vote["yes"] as Array).has(id):
		return
	if not yes:
		cancel_vote("voteSaidNo", _name_of(id), id)
		return
	(_vote["yes"] as Array).append(id)
	_vote_sync.rpc(_vote["yes"])
	_check_vote()

@rpc("authority", "call_local", "reliable")
func _vote_sync(yes: Array) -> void:
	vote_yes = yes.duplicate()
	_refresh_vote()
	vote_changed.emit()

# Everybody in the room has said yes: go, all together.
func _check_vote() -> void:
	if _vote.is_empty():
		return
	for id in _net.players:
		if not (_vote["yes"] as Array).has(id):
			return
	if String(_vote["kind"]) == "raid":
		var full := _seats_block()   # the vehicle may have changed, or somebody joined, since the vote began (#1291)
		if full != "":
			cancel_vote("raidSeats", full)
			return
	var passed := _vote
	var place: String = _vote["place"]
	_vote = {}
	if String(passed["kind"]) == "sleep":
		_net.sleep.passed(passed)
		return
	var states := {}
	for id in _net.players:
		states[id] = "inside"
	_raid = {"place": place, "states": states}
	var gs: Node = _net.state_sync.gs
	gs.state["lootDay"] = int(gs.state["day"])   # one roll day for the whole room, even if it turns midnight on the way (#1101)
	var entry := Entries.pick() if place == "depot" else ""   # one start for the whole room, drawn by the host (#1157)
	_net.state_sync.send_off()   # bags cut to the vehicle we leave with, before anybody is on a raid (#1303)
	_go.rpc(place, states, int(gs.state["lootDay"]), entry, home_minutes(place, gs))

@rpc("authority", "call_local", "reliable")
func _go(place_id: String, states: Dictionary, loot_day: int, entry: String, minutes: int) -> void:
	_close_vote()
	way_home = minutes
	Entries.next = entry
	_net.state_sync.gs.state["lootDay"] = loot_day
	raid_place = place_id
	raid_states = states.duplicate()
	waiting = false
	trip_fn.call(place_info(place_id))

@rpc("authority", "call_local", "reliable")
func _vote_end(key: String, arg: String, said_no := 0) -> void:
	vote_no = said_no
	_close_vote()
	_note(key, arg)

func _close_vote() -> void:
	if not vote_open:
		return
	vote_open = false
	if _vote_line != null:
		_vote_line.queue_free()
		_vote_line = null
	vote_changed.emit()

func _on_player_left(id: int) -> void:
	if not _net.is_host:
		return
	if not _vote.is_empty():
		if int(_vote["proposer"]) == id or String(_vote["kind"]) == "sleep":
			cancel_vote("voteGone")
		else:
			(_vote["yes"] as Array).erase(id)
			_vote_sync.rpc(_vote["yes"])
			_check_vote()   # the one who left was the only one still thinking
	if not _raid.is_empty() and (_raid["states"] as Dictionary).has(id) and _raid["states"][id] == "inside":
		_raid["states"][id] = "gone"   # a player who disconnects counts as finished
		_raid_sync.rpc(_raid["place"], _raid["states"])
		_check_raid_done()

func _process(delta: float) -> void:
	if _net == null or not _net.online:
		return
	if _net.state_sync.film_on:
		_wait_since += delta   # the raid clock on the waiting wall stands still under the film (#1037)
	if not _vote.is_empty():
		_vote["left"] = float(_vote["left"]) - delta
		if float(_vote["left"]) <= 0.0:
			cancel_vote("voteTimeout")
	if vote_open:
		_vote_left -= delta
		_refresh += delta
		if _refresh >= 0.25:
			_refresh = 0.0
			_refresh_vote()
	elif waiting:
		_refresh += delta
		if _refresh >= 0.5:
			_refresh = 0.0
			_refresh_wait()

func _input(event: InputEvent) -> void:
	if not vote_open or _answered or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_T:
		answer(true)
		get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_N:
		answer(false)
		get_viewport().set_input_as_handled()

# ---- 2. the end of my raid ----

## Called by raid_run.gd when MY raid ends ("clean", "time" or "caught"). True = the waiting screen took over: the
## caller must not go home. False = go home as usual (offline, not a joint raid, or I was the last one).
func finish(outcome: String, remaining: float) -> bool:
	if _net == null or not _net.online or raid_place == "":
		return false
	var me: int = _net.my_id()
	raid_states[me] = outcome
	if _net.is_host:
		_server_finished(1, outcome)
	else:
		_finished.rpc_id(1, outcome)
	for id in raid_states:
		if id != me and raid_states[id] == "inside" and _net.players.has(id):
			_enter_waiting(remaining)
			return true
	raid_place = ""   # everybody else is done: straight home, no waiting screen
	_show_way_home()
	return false

@rpc("any_peer", "call_remote", "reliable")
func _finished(outcome: String) -> void:
	if _net.is_host:
		_server_finished(multiplayer.get_remote_sender_id(), outcome)

func _server_finished(id: int, outcome: String) -> void:
	if _raid.is_empty() or not (_raid["states"] as Dictionary).has(id) or _raid["states"][id] != "inside":
		return
	_raid["states"][id] = outcome
	_raid_sync.rpc(_raid["place"], _raid["states"])
	_check_raid_done()

@rpc("authority", "call_local", "reliable")
func _raid_sync(place_id: String, states: Dictionary) -> void:
	raid_place = place_id
	raid_states = states.duplicate()
	if waiting:
		_refresh_wait()

func _check_raid_done() -> void:
	for id in _raid["states"]:
		if _raid["states"][id] == "inside":
			return
	get_tree().call_group("scrap_cart", "raid_done", _raid["states"])  # a cart the host left behind pays out now (#852)
	_raid = {}
	_pay_way_home()
	_all_home.rpc()

# Host only, once per joint raid: everybody's drive home goes on the one clock, and the new hour goes out at once.
func _pay_way_home() -> void:
	var gs: Node = _net.state_sync.gs
	WorldClock.advance(gs, way_home)
	_net.state_sync._t_clock = _net.state_sync.clock_every
	if gs.owns_file or not gs.has_save():
		gs.save_game()   # at once, as a solo drive home: quitting during the fade is no shortcut

# The number for the loading screen home (places.gd).
func _show_way_home() -> void:
	var places := get_node_or_null("/root/Places") if is_inside_tree() else null   # the game is closing: no screen
	if places != null:
		places.way_home = way_home

@rpc("authority", "call_local", "reliable")
func _all_home() -> void:
	var was_waiting := waiting
	raid_place = ""
	raid_states = {}
	_net.state_sync.fit_to_room(was_waiting)   # a smaller vehicle was picked while we were out (#1303)
	_hide_wait()
	if was_waiting:
		_show_way_home()
		home_fn.call()

func _reset() -> void:
	var was_waiting := waiting
	# The host closing the room from the wall drives home too (only a host has `_raid`). A guest whose host left does
	# not: he gets his own game and clock back. A host still inside pays when he leaves, as alone.
	if was_waiting and not _raid.is_empty():
		_pay_way_home()
		_show_way_home()
	_vote = {}
	_raid = {}
	raid_place = ""
	raid_states = {}
	_close_vote()
	_hide_wait()
	if was_waiting:
		home_fn.call()   # the room is gone: nobody is left to wait for

func _default_trip(place: Dictionary) -> void:
	var scene := get_tree().current_scene
	if scene != null and not place.is_empty():
		Travel.go(scene, place)

func _default_home() -> void:
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.go_home()

# ---- looks: the vote line and the waiting screen ----

## Who is in the vote and what he said so far: "yes", "no" or "".
func vote_rows() -> Array:
	var out := []
	for id in _net.players:
		out.append({"name": _name_of(id), "answer": "yes" if vote_yes.has(id) else ("no" if id == vote_no else "")})
	return out

func _refresh_vote() -> void:
	if not vote_open:
		return
	if _vote_line == null:
		_vote_line = VoteLine.new()
		_vote_line.layer = VOTE_LAYER
		add_child(_vote_line)
	var w: Dictionary = GameData.load_data("chalk_board")["WORDS"]
	var line := String(w["answered"] if _answered else w["keys"]) % maxi(0, ceili(_vote_left))
	if vote_kind == "sleep":   # who and until when is always on the line: nobody has to find the wall
		_vote_line.say("%s   %s" % [String(w["sleepLine"]) % [_name_of(vote_proposer), vote_place], line])
		return
	var board := get_tree().get_first_node_in_group("chalk_board") as Node3D
	var cam := get_viewport().get_camera_3d()
	# no wall to read it from, or it is too far off (the allotments are big, #836)
	if board == null or cam != null and cam.global_position.distance_to(board.global_position) > float(GameData.load_data("chalk_board")["LINE"]["readM"]):
		line = "%s %s   %s" % [w["ask"], String(w["place"]) % place_name(vote_place), line]
	_vote_line.say(line)

func _enter_waiting(remaining: float) -> void:
	waiting = true
	_wait_since = Time.get_ticks_msec() / 1000.0
	_wait_remaining = remaining
	# Out of the raid: no walking, and far away, so guards and friends no longer see this body.
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		player.set_physics_process(false)
		player.set_process_input(false)
		player.global_position = Vector3(0.0, -400.0, 0.0)
	_wait_wall = ChalkWait.new()   # names in chalk on a brick wall (#954)
	_wait_wall.layer = WAIT_LAYER
	add_child(_wait_wall)
	_refresh_wait()

## The friends I wait for and how each of them stands ("inside", "clean", "time", "caught", "gone").
func wait_rows() -> Array:
	var out := []
	for id in raid_states:
		if id != _net.my_id() and _net.players.has(id):
			out.append({"name": _name_of(id), "state": String(raid_states[id])})
	return out

func _refresh_wait() -> void:
	if _wait_wall == null:
		return
	var left := maxf(0.0, _wait_remaining - (Time.get_ticks_msec() / 1000.0 - _wait_since))
	_wait_wall.say(_net.text("waitTitle"), wait_rows(), _clock(left), _net.text("waitHome"))

# "3:12" like the raid clock (raid_run.gd clock_text without loading that script).
static func _clock(seconds: float) -> String:
	var s := maxi(0, ceili(seconds))
	return "%d:%02d" % [s / 60, s % 60]

func _hide_wait() -> void:
	waiting = false
	if _wait_wall != null:
		_wait_wall.queue_free()
		_wait_wall = null
