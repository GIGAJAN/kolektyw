# A militia raid due after a sleep past midnight waits for the black screen of that sleep (#1297, police_raid.gd +
# bed_station.gd): it begins when the room is fully visible again, from its first knock, and you stand still until it is
# over. Alone the sleep also used to leave the game paused for good, so nobody came at all. Alone, with a room open as the host, and as a guest (never a raid). The midnight check itself puts the raid in line.
#   godot --headless --path godot --fixed-fps 60 -s res://test/raid_after_sleep_test.gd
# The headless game skips the black screen, so here it is started by hand; with a window (tools/quiet.py) the test goes
# through bed.sleep() and net_sleep.passed() themselves.
# Prints "RAID AFTER SLEEP OK" (exit 0) or "RAID AFTER SLEEP FAILED: n" (exit 1).
extends SceneTree

const Bed := preload("res://scripts/bed_station.gd")
const Clock := preload("res://scripts/world_clock.gd")
const GameData := preload("res://scripts/game_data.gd")
const PLANNED := 480.0   # 23:00 -> 07:00

var _bad := 0
var _gs: Node
var _net: Node
var _bed: Node
var _raid: Node
var _windowed := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _run() -> void:
	await process_frame
	var places := root.get_node("Places")
	places.autostart = false
	for i in 10:
		await process_frame
	_gs = root.get_node("GameState")
	_net = root.get_node("Net")
	_gs.reset_state()
	await places.go("plots", "", false)
	if _windowed:
		root.get_node("Menu").call("_close")  # the title screen, which the headless game does not open
	_bed = get_first_node_in_group("bed")
	_raid = current_scene.get_node("PoliceRaid")
	await _case("alone", _alone, true)
	for child: Node in _net.get_children():
		child.set_process(false)  # "online" with nobody there: nothing must be sent
	_net.online = true
	_net.is_host = true
	await _case("host", _host, true)
	_net.is_host = false
	_net.online = false  # a guest's save goes to the host, and there is none here
	_gs.net_guest = true
	await _case("guest", _guest, false)
	await _again()
	_gs.net_guest = false
	print("RAID AFTER SLEEP OK" if _bad == 0 else "RAID AFTER SLEEP FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _alone() -> void:
	_bed.open(true)
	if _windowed:
		_bed.sleep("morning")
		return
	_bed.busy = true  # what sleep() does when there is a screen
	_bed.is_open = false
	_bed._through_black(func() -> String:
		_bed._view.leave(true)
		return _bed.apply("morning"), _bed._release)

func _host() -> void:
	if _windowed:
		_net.sleep.passed({"end": 420.0, "planned": PLANNED})
		return
	var day := int(_gs.state["day"])
	Clock.advance(_gs, PLANNED)
	Bed.cool(_gs, PLANNED, day, GameData.load_data("cellar")["BED"])
	_bed.room_sleep(_net.sleep._wake.bind(PLANNED))

func _guest() -> void:
	if _windowed:
		_net.sleep._go(420.0, int(_gs.state["day"]) + 1, PLANNED)
		return
	_gs.state["day"] = int(_gs.state["day"]) + 1
	_gs.state["minutes"] = 420.0
	_bed.room_sleep(_net.sleep._wake.bind(PLANNED))

# How black the sleep screen is now: 0 = nothing in front of the room.
func _dark() -> float:
	var fade := _bed.get("_fade") as ColorRect
	return fade.modulate.a if fade != null else 0.0

func _case(who: String, sleep: Callable, raided: bool) -> void:
	_gs.state["minutes"] = 23.0 * 60.0
	_gs.state["heat"] = 100.0
	_gs.state["policeDue"] = false
	_gs.state.erase("raidProtocol")
	paused = false  # a failure of the case before must not colour this one
	var day := int(_gs.state["day"])
	sleep.call()
	var frames := 0
	var darkest := 0.0
	var began_dark := -1.0
	var began_at := -1
	while frames < 600 and (_bed.get("_fade") != null or frames == 0):
		await process_frame
		frames += 1
		darkest = maxf(darkest, _dark())
		if _raid.running and began_at < 0:
			began_at = frames
			began_dark = _dark()
	var ahead := float(_raid.get("_t")) if _raid.running else 0.0
	print("%s: black screen %d frames (darkest %.2f); raid began at frame %d (black %.2f), %.2f s played before the room was clear" % [who, frames, darkest, began_at, began_dark, ahead])
	_check(darkest > 0.99 and _bed.get("_fade") == null, who + ": the screen never went black and back")
	_check(int(_gs.state["day"]) == day + 1, who + ": not past midnight")
	_check(began_at < 0 or began_dark == 0.0, "%s: the raid began behind the black screen (black %.2f, %.2f s of it missed)" % [who, began_dark, ahead])
	if raided:
		await _watch(who)
		return
	for i in 60:
		await process_frame
	_check(not _raid.running and not paused, who + ": a raid for a guest")

# A second sleep while the first one's screen is still fading: the bed does not open yet, and a room's sleep that comes then
# keeps its own black screen to the end (the first one used to take it away, and the bed stayed busy for good).
func _again() -> void:
	var woke := [0]
	var wake := func() -> String:
		woke[0] += 1
		return "x"
	paused = false
	_bed.room_sleep(wake)
	var frames := 0
	while frames < 600 and (_bed.busy or _dark() > 0.5):
		await process_frame
		frames += 1
	_check(_dark() > 0.0, "again: not in the middle of the fade")
	_bed.open(true)
	_check(not _bed.is_open and not paused, "again: the bed opened behind the black screen")
	_bed.close(true)
	_bed.room_sleep(wake)
	frames = 0
	while frames < 600 and (_bed.busy or _bed.get("_fade") != null):
		await process_frame
		frames += 1
	print("again: %d sleeps, the second took %d frames, busy %s" % [woke[0], frames, _bed.busy])
	_check(woke[0] == 2 and not _bed.busy and _bed.get("_fade") == null and not paused, "again: the second sleep got stuck")
	_check(_bed.find_children("*", "ColorRect", true, false).filter(func(r: Node) -> bool: return r.get_parent() == _bed._layer and not r.is_queued_for_deletion()).is_empty(), "again: a black screen was left behind")

# The whole raid with W held: it starts from the knocking and he does not move.
func _watch(who: String) -> void:
	_key(KEY_W, true)
	for i in 3:
		await process_frame
	_check(_raid.running and _raid.phase == 0 and float(_raid.get("_t")) < 0.2, "%s: not from the start: running %s, phase %d, %.2f s" % [who, _raid.running, _raid.phase, float(_raid.get("_t"))])
	var player := current_scene.get_node("Player") as Node3D
	var from := player.global_position
	var far := 0.0
	var frames := 0
	var loose := 0
	while _raid.running and frames < 3600:
		far = maxf(far, player.global_position.distance_to(from))
		loose += 0 if paused else 1
		frames += 1
		await physics_frame
		await process_frame
	_key(KEY_W, false)
	print("%s: raid %d frames, moved %.2f m, world running in %d of them" % [who, frames, far, loose])
	_check(frames > 300 and not _raid.running, "%s: the raid did not run to its end (%d frames)" % [who, frames])
	_check(far < 0.01 and loose == 0, "%s: he walked %.2f m, unpaused in %d frames" % [who, far, loose])
	_check(not bool(_gs.state["policeDue"]) and not paused, who + ": still due, or the game stands still afterwards")

func _key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()
