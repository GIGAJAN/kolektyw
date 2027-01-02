# A due militia raid waits for the loading screen (#1206, police_raid.gd + loading_screen.gd): while the picture hangs it does
# not begin; after Space it runs from its first knock and you stand still until it is over. Alone at dawn, and with a room
# open as the host (also with the pause menu left open) and as a guest (never a raid: it is not his cellar).
#   godot --headless --path godot --fixed-fps 60 -s res://test/raid_after_loading_test.gd
# Prints "RAID AFTER LOADING OK" (exit 0) or "RAID AFTER LOADING FAILED: n" (exit 1).
extends SceneTree

const Travel := preload("res://scripts/travel.gd")
const HANG_FRAMES := 300   # 5 s: longer than the knocking (police.json "burst")

var _bad := 0
var _places: Node
var _screen: Node
var _gs: Node
var _net: Node

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _until(cond: Callable, what: String) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > 90000:
			_check(false, "timeout: " + what)
			return false
		await process_frame
	return true

func _key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _raid() -> Node:
	return current_scene.get_node("PoliceRaid")

func _run() -> void:
	await process_frame
	_places = root.get_node("Places")
	_places.autostart = false
	for i in 10:
		await process_frame
	_screen = _places.loading
	_gs = root.get_node("GameState")
	_net = root.get_node("Net")
	_gs.reset_state()
	_screen.waits = true
	await _dawn()
	for child: Node in _net.get_children():
		child.set_process(false)  # "online" with nobody there: nothing must be sent
	_net.online = true
	await _host()
	await _host_with_pause_open()
	await _guest()
	_net.online = false
	print("RAID AFTER LOADING OK" if _bad == 0 else "RAID AFTER LOADING FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _hot() -> void:
	_gs.state["heat"] = 75.0
	_gs.state["policeDue"] = true
	_gs.state.erase("raidProtocol")

# The picture hangs for a while: nobody knocks behind it.
func _hang(who: String) -> bool:
	if not await _until(func() -> bool: return _screen.offering, who + ": Space offered"):
		return false
	for i in HANG_FRAMES:
		await process_frame
	_check(_screen.up and current_scene.name.to_lower().contains("plots"), who + ": not waiting at home")
	_check(not _raid().running and bool(_gs.state["policeDue"]), "%s: the raid began behind the picture (%.1f s in)" % [who, float(_raid().get("_t"))])
	return true

# Space, then the whole raid with W held: it starts from the knocking and he does not move.
func _space_and_watch(who: String) -> void:
	_key(KEY_SPACE, true)
	await _until(func() -> bool: return not _places.fading, who + ": the picture leaves")
	_key(KEY_SPACE, false)
	await _watch(who)

func _watch(who: String) -> void:
	_key(KEY_W, true)
	for i in 3:
		await process_frame
	var raid := _raid()
	_check(raid.running and raid.phase == 0 and float(raid.get("_t")) < 0.2, "%s: not from the start: running %s, phase %d, %.1f s" % [who, raid.running, raid.phase, float(raid.get("_t"))])
	var player := current_scene.get_node("Player") as Node3D
	var from := player.global_position
	var far := 0.0
	var frames := 0
	var loose := 0
	while raid.running and frames < 3600:
		far = maxf(far, player.global_position.distance_to(from))
		loose += 0 if paused else 1
		frames += 1
		await physics_frame
		await process_frame
	_key(KEY_W, false)
	print("%s: raid %d frames, moved %.2f m, world running in %d of them" % [who, frames, far, loose])
	_check(frames > 300 and not raid.running, "%s: the raid did not run to its end (%d frames)" % [who, frames])
	_check(far < 0.01 and loose == 0, "%s: he walked %.2f m, unpaused in %d frames" % [who, far, loose])
	_check(not bool(_gs.state["policeDue"]) and not paused, who + ": still due, or the game stands still afterwards")

# The ordinary way: dawn ends the trip, you come home with something to say about it.
func _dawn() -> void:
	await _places.go("plots", "", false)
	Travel.go(current_scene, _net.raid.place_info("carpark"), 0.05, 0.05)
	if not await _until(func() -> bool: return _screen.offering, "dawn: first picture"):
		return
	_key(KEY_SPACE, true)
	await _until(func() -> bool: return not _places.fading, "dawn: first place")
	_key(KEY_SPACE, false)
	_hot()
	current_scene.get_node("RaidRun").time_up("dawn")
	if not await _hang("dawn"):
		return
	_key(KEY_SPACE, true)
	await _until(func() -> bool: return not _places.fading, "dawn: the picture leaves")
	_key(KEY_SPACE, false)
	for i in 3:
		await process_frame
	_check(_raid().running and not _places._words.visible, "dawn: the note hangs over the raid")
	await _watch("dawn")
	_check(_places._words.visible and _places._note.modulate.a == 1.0 and String(_places.last_note).begins_with("Świt"), "dawn: the note is lost after the raid")

func _host() -> void:
	_hot()
	_places.go_home()
	if await _hang("host"):
		_check(not paused, "host: the room was paused behind the picture")
		await _space_and_watch("host")

# In a room the pause menu lets the world go on, so it may still be open when the picture leaves: closing it ends any pause.
func _host_with_pause_open() -> void:
	var menu := root.get_node("Menu")
	_hot()
	menu.open_pause()
	_places.go_home()
	if not await _hang("host, menu"):
		return
	# no Space: that would pick "back to the game" on the watch. The picture leaves by itself (loading.json "roomSeconds").
	await _until(func() -> bool: return not _places.fading, "host, menu: the picture leaves")
	_check(str(menu.get("_mode")) == "pause", "host, menu: the pause menu is gone")
	for i in 30:
		await process_frame
	_check(not _raid().running, "host, menu: the raid began under the pause menu")
	menu.call("_close")
	await _watch("host, menu")

func _guest() -> void:
	_gs.net_guest = true
	_gs.state["policeDue"] = false  # what net_state.gd gives every guest
	_places.go_home()
	if await _until(func() -> bool: return _screen.offering, "guest: Space offered"):
		_key(KEY_SPACE, true)
		await _until(func() -> bool: return not _places.fading, "guest: the picture leaves")
		_key(KEY_SPACE, false)
		for i in 60:
			await process_frame
		_check(not _raid().running and not paused, "guest: a raid for a guest")
	_gs.net_guest = false
