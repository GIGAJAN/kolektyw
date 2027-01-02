# Headless test of #1208: from E on a raid's exit until home has faded in, Esc does nothing, the player cannot walk or
# open the bag, and closing the window costs nothing. Also the title menu's "New game" while a passage is still fading.
#   godot --headless --fixed-fps 60 --path godot -s res://test/exit_esc_test.gd
# Prints "EXIT ESC OK" (exit 0) or "EXIT ESC FAIL: <reason>" (exit 1).
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")
const RaidRun := preload("res://scripts/raid_run.gd")
const Controls := preload("res://scripts/controls.gd")
const GameData := preload("res://scripts/game_data.gd")
const BAG := ["medal", "medal", "extension_cord", "telephone_cable", "medal"]
const NOTE := "Wyszedłeś w środku wyprawy."
const OLD_NOTE := "STARA KARTKA"
const PLACES := [["carpark", "carpark"], ["pgr", "kolkhoz"], ["depot6", "depot"]]
const TIMEOUT_MS := 250000  # only a guard against hanging

# Stands in for NetRaid: a joint raid takes the ending over (the waiting screen), so the door must hold nothing.
class JointRaid extends Node:
	var finished := 0
	var waiting := false
	var raid_place := ""
	func finish(_outcome: String, _left: float) -> bool:
		finished += 1
		return true

var _gs: Node
var _places: Node
var _menu: Node
var _started_ms := 0
var _done := false
var _home_tips: Array = []

# Home has a loading screen (#1172), which a headless run passes in one step: without it home fades in as other places do.
func _home_fades_in(on: bool) -> void:
	var places: Dictionary = _places.loading.get("_cfg")["places"]
	if on:
		_home_tips = places["plots"]
		places.erase("plots")
	else:
		places["plots"] = _home_tips

func _initialize() -> void:
	Fixture.register()
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_places = root.get_node("Places")
	_places.autostart = false
	_gs = root.get_node("GameState")
	RaidRun.as_player = true
	_run()

func _process(_delta: float) -> bool:
	if not _done and Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		_fail("timed out")
	return false

func _fail(why: String) -> void:
	_done = true
	print("EXIT ESC FAIL: ", why)
	quit(1)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

# A real key press and release, through the same road as the keyboard.
func _tap(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func _drop_scene() -> void:
	await physics_frame  # not from inside process_frame (see test_quit_mid_raid.gd)
	var old := current_scene
	if old != null and is_instance_valid(old) and old.is_inside_tree():
		root.remove_child(old)
		old.queue_free()

func _raid(scene_name: String, id: String) -> Node:
	await _drop_scene()
	_places.current = id
	var s := (load("res://scenes/places/%s.tscn" % scene_name) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await _frames(3)
	return s

func _new_game() -> void:
	_places.pending_note = ""
	_places.last_note = ""
	_gs.reset_state()
	_gs.save_game()

func _fill_bag(ids: Array) -> void:
	(_gs.state["bag"] as Array).clear()
	for id in ids:
		_gs.bag_add(id)

func _bag_size() -> int:
	return (_gs.state["bag"] as Array).size()

func _doors(scene: Node) -> Array:
	return scene.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool:
		return n.get_script() != null and String(n.get_script().resource_path).ends_with("/place_door.gd"))

func _at_home() -> bool:
	return current_scene != null and current_scene.name == "Plots" and not _places.fading

func _until_home(what: String) -> bool:
	var guard := 0
	while not _at_home() and guard < 900:
		await process_frame
		guard += 1
	if not _at_home():
		_fail("%s: home was not reached (scene %s, fading %s)" % [what, current_scene.name if current_scene != null else &"none", _places.fading])
		return false
	return true

# Holds "forward" for some frames and says how far the player got over the ground.
func _walked(player: Node3D, frames: int) -> float:
	var from := player.global_position
	Input.action_press("move_forward")
	await _frames(frames)
	Input.action_release("move_forward")
	return Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length()

# What must be true in the middle of the way home, at any moment. "" = fine.
func _poke() -> String:
	_tap(KEY_ESCAPE)
	if str(_menu.get("_mode")) != "" or paused:
		return "Esc opened the menu (mode '%s', paused %s)" % [_menu.get("_mode"), paused]
	_tap(Controls.key_of("inventory") as Key)
	if current_scene != null and _bag_open():
		return "Tab opened the bag"
	return ""

# (a) one exit: E, then Esc / Tab / walking at a few moments inside the 0.6 s push, then home.
func _exit(scene: Node, door: Node, what: String) -> bool:
	var player := scene.get_node("Player") as Node3D
	var arms: Node = player.get("_hands")
	var guard := 0
	while arms != null and not arms.get("_captured") and guard < 300:
		await process_frame
		guard += 1
	door.call("use")
	var moved := 0.0
	var pose := 0.0
	var times: Array = []
	var frame := 0
	for at: int in [0, 6, 18, 30]:  # frames after E; the push is 36 frames long
		await _frames(at - frame)
		frame = at
		var bad := _poke()
		if bad != "":
			_fail("%s, %.2f s after E: %s" % [what, at / 60.0, bad])
			return false
		times.append("%.2f" % (at / 60.0))
		if at == 6:
			pose = _push_pose(arms)
			moved = await _walked(player, 8)
			frame += 8
		if at == 18 and is_equal_approx(_push_pose(arms), pose):
			_fail("%s: the hand push stands still (%.3f)" % [what, pose])
			return false
	if moved > 0.001:
		_fail("%s: the player walked %.3f m during the push" % [what, moved])
		return false
	var pushed := _push_pose(arms)
	if not await _until_home(what):
		return false
	var home := current_scene.get_node("Player") as Node3D
	if not home.is_physics_processing() or not home.is_processing_input():
		_fail("%s: at home the player is still held" % what)
		return false
	var home_walk := await _walked(home, 20)
	if home_walk < 0.2:
		_fail("%s: at home the player walked only %.3f m" % [what, home_walk])
		return false
	if _bag_size() != BAG.size():
		_fail("%s: bag %d of %d" % [what, _bag_size(), BAG.size()])
		return false
	print("OK (a) %s: Esc+Tab at %s s did nothing, walked %.3f m (home %.2f m), hand push %.2f -> %.2f, bag %d" % [what, ", ".join(times), moved, home_walk, pose, pushed, _bag_size()])
	return true

func _push_pose(arms: Node) -> float:
	if arms == null:
		return 0.0
	if arms.get("_push_left") != null:
		return float(arms.get("_push_left"))  # fp_arms.gd: seconds of the clip still to go
	return float(arms.get("_push_t"))

func _bag_open() -> bool:
	for w: Node in current_scene.find_children("*", "", true, false):
		if w.get_script() != null and String(w.get_script().resource_path).ends_with("/bag_window.gd") and w.get("is_open"):
			return true
	return false

# (c) before E, Esc pauses as ever and Tab opens the bag; at home they do again.
func _esc_works(what: String) -> bool:
	var tab := Controls.key_of("inventory") as Key
	_tap(tab)
	await _frames(2)
	if not _bag_open():
		_fail("%s: Tab does not open the bag" % what)
		return false
	_tap(tab)
	await _frames(2)
	if _bag_open():
		_fail("%s: Tab does not close the bag" % what)
		return false
	_tap(KEY_ESCAPE)
	if str(_menu.get("_mode")) != "pause" or not paused:
		_fail("%s: Esc does not pause (mode '%s')" % [what, _menu.get("_mode")])
		return false
	_tap(KEY_ESCAPE)
	await _frames(2)
	if str(_menu.get("_mode")) != "" or paused:
		_fail("%s: Esc does not close the pause" % what)
		return false
	return true

func _close_window() -> void:
	_gs.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

# As test_quit_mid_raid.gd: nothing of the way home happens after a real quit, so the file is put back as it was then.
func _restart() -> void:
	var file_now := FileAccess.get_file_as_string("user://save.json")
	var guard := 0
	await _frames(1)
	while (_places.fading or (current_scene != null and current_scene.name != "Plots")) and guard < 900:
		await process_frame
		guard += 1
	var out := FileAccess.open("user://save.json", FileAccess.WRITE)
	out.store_string(file_now)
	out.close()
	await _drop_scene()
	_gs.reset_state()
	_places.current = "plots"
	_places.pending_note = ""
	_places.last_note = ""
	_places.autostart = true
	await _places._start()
	_places.autostart = false
	await _frames(2)

# Waits for a moment of the way home: "at once", "mid-push", "fade-out" or "fade-in" (the home scene already stands).
func _until_moment(moment: String, raid_scene: Node) -> void:
	var guard := 0
	match moment:
		"mid-push":
			await _frames(18)
		"fade-out":
			await _frames(46)
		"fade-in":
			while current_scene == raid_scene and guard < 600:
				await process_frame
				guard += 1
			await _frames(3)

# (b) close the window at that moment. Returns false on failure.
func _quit_at(moment: String) -> bool:
	_new_game()
	var scene: Node = await _raid("testBuilding", "testBuilding")
	_fill_bag(BAG)
	_gs.save_game()
	_doors(scene)[0].call("use")
	var start := Engine.get_process_frames()
	await _until_moment(moment, scene)
	var after := Engine.get_process_frames() - start
	var fading: bool = _places.fading
	var where := str(current_scene.name)
	if moment != "at once" and (not fading or (moment == "fade-in") != (current_scene != scene)):
		_fail("(b) setup: %s is not where it should be (in %s, fading %s)" % [moment, where, fading])
		return false
	_close_window()
	await _restart()
	if _bag_size() != BAG.size() or String(_places.last_note).begins_with(NOTE):
		_fail("close %s (%d frames after E): bag %d -> %d, note '%s'" % [moment, after, BAG.size(), _bag_size(), _places.last_note])
		return false
	print("OK (b) close %s (%.2f s after E, in %s, fading %s): bag %d -> %d, no note" % [moment, after / 60.0, where, fading, BAG.size(), _bag_size()])
	return true

# (b) a cart standing at the exit: its load comes home once.
func _cart_once() -> bool:
	_new_game()
	_gs.state["cart_repaired"] = true
	var scene: Node = await _raid("depot6", "depot")  # the one place that has the cart
	var cart := get_first_node_in_group("scrap_cart") as Node3D
	if cart == null:
		_fail("no cart in the depot")
		return false
	cart.global_position = scene.get_node("RaidRun").get("vehicle_position")
	for i in 5:
		cart.call("add_item", "medal")
	_fill_bag(["medal", "medal"])
	_gs.save_game()
	_doors(scene)[0].call("use")
	await _frames(12)
	var on_push := _bag_size()
	_close_window()
	await _restart()
	var left: Array = (_gs.state["cart"] as Dictionary).get("depot", {}).get("load", [])
	if on_push != 7 or _bag_size() != 7 or not left.is_empty():
		_fail("cart at the exit: bag mid-push %d, after restart %d (expected 7), left on the cart %d" % [on_push, _bag_size(), left.size()])
		return false
	print("OK (b) cart at the exit: bag 2 + 5 on the cart -> %d after closing mid-push, cart load %d" % [_bag_size(), left.size()])
	return true

# (d) the pause was already open when the way home started (a room), then "Do menu": the passage stands half done.
func _menu_mid_fade(half: String, new_game: bool) -> bool:
	_new_game()
	await _raid("testBuilding", "testBuilding")
	_gs.state["money"] = 999
	_fill_bag(BAG)
	_gs.save_game()
	_places.pending_note = OLD_NOTE
	var raid_scene := current_scene
	_places.go_home()
	if half == "fade-out":
		await _frames(5)
	else:
		await _until_moment("fade-in", raid_scene)
	var built: Node = null if current_scene == raid_scene else current_scene
	if not _places.fading or (half == "fade-in") != (built != null):
		_fail("(d) setup: this is not the %s half" % half)
		return false
	var built_id := 0 if built == null else built.get_instance_id()
	_menu.call("open_title")
	await _frames(40)
	if not _places.fading:
		_fail("(d) setup: the fade did not stand still under the title")
		return false
	if new_game:
		_menu.call("_start_new")
	else:
		_menu.call("_on_continue")
	await _frames(120)
	if not await _until_home("(d) %s" % half):
		return false
	var player := current_scene.get_node("Player")
	if paused or str(_menu.get("_mode")) != "" or not player.is_physics_processing() or not player.is_processing_input():
		_fail("(d) %s: not playing after it (paused %s, mode '%s')" % [half, paused, _menu.get("_mode")])
		return false
	if new_game:
		var stale: bool = current_scene.get_instance_id() == built_id
		if stale or _places.last_note == OLD_NOTE or int(_gs.state["money"]) == 999 or _bag_size() != 0:
			_fail("(d) New game in the %s half: home from the old state %s, note '%s', money %d, bag %d" % [half, stale, _places.last_note, int(_gs.state["money"]), _bag_size()])
			return false
		print("OK (d) New game in the %s half: fresh home, no old note, money %d, bag %d" % [half, int(_gs.state["money"]), _bag_size()])
	else:
		if _places.last_note != OLD_NOTE or _bag_size() != BAG.size():
			_fail("(d) continue in the %s half: note '%s', bag %d" % [half, _places.last_note, _bag_size()])
			return false
		print("OK (d) continue in the %s half: the passage finished, note shown, bag %d" % [half, _bag_size()])
	return true

# (e) the door goes away while it holds the game.
func _door_gone(how: String) -> bool:
	_new_game()
	var scene: Node = await _raid("testBuilding", "testBuilding")
	_fill_bag(BAG)
	var door: Node = _doors(scene)[0]
	door.call("use")
	await _frames(10)
	if not _places.fading:
		_fail("(e) %s setup: nothing is held 10 frames after E" % how)
		return false
	match how:
		"freed":
			door.queue_free()
		"go_home":
			_places.go_home()  # as net_raid.gd when everybody is home
		"trip":
			_places.arrived("plots")
			_places.enter_trip("res://scenes/places/plots.tscn", 5)  # as travel.gd
	await _frames(60)
	if how == "freed":
		var player := current_scene.get_node("Player")
		if _places.fading or current_scene != scene or not player.is_physics_processing() or not player.is_processing_input():
			_fail("(e) door freed: fading %s, player held %s" % [_places.fading, not player.is_physics_processing()])
			return false
		if not await _esc_works("(e) door freed"):
			return false
	else:
		if not await _until_home("(e) %s" % how):
			return false
		await _frames(60)
		var player := current_scene.get_node("Player")
		if not _at_home() or not player.is_physics_processing() or not player.is_processing_input():
			_fail("(e) %s while held: fading %s, scene %s" % [how, _places.fading, current_scene.name])
			return false
	print("OK (e) %s while held: nothing stuck (fading %s, in %s)" % [how, _places.fading, current_scene.name])
	return true

# A joint raid takes the ending over: the door holds nothing, the waiting screen comes at once.
func _joint() -> bool:
	_new_game()
	var scene: Node = await _raid("testBuilding", "testBuilding")
	var net := root.get_node("Net")
	var real: Node = net.raid
	var fake := JointRaid.new()
	net.raid = fake
	net.online = true
	_doors(scene)[0].call("use")
	var asked := fake.finished  # no frame has passed
	var held: bool = _places.fading
	net.online = false  # only for the press: there is no real room to send anything to
	await _frames(60)
	var still: bool = current_scene == scene and not _places.fading
	net.raid = real
	fake.free()
	if asked != 1 or held or not still:
		_fail("joint raid: finish called %d times at E, held %s, stayed %s" % [asked, held, still])
		return false
	print("OK joint raid (faked): finish() at once on E, nothing held, no trip of its own")
	return true

func _run() -> void:
	await _frames(2)
	_menu = root.get_node("Menu")

	# (a) + (c): every exit of every real raid place.
	for p: Array in PLACES:
		_new_game()
		var scene: Node = await _raid(p[0], p[1])
		var names: Array = _doors(scene).map(func(d: Node) -> String: return String(scene.get_path_to(d)))
		print("%s exits: %s" % [p[0], ", ".join(names)])
		if names.is_empty():
			return _fail("%s has no exit" % p[0])
		for i in names.size():
			if i > 0:
				_new_game()
				scene = await _raid(p[0], p[1])
			_fill_bag(BAG)
			if not await _esc_works("(c) %s before E" % p[0]):
				return
			if not await _exit(scene, scene.get_node(NodePath(names[i])), "%s %s" % [p[0], names[i]]):
				return
			if not await _esc_works("(c) home after %s" % p[0]):
				return
	print("OK (c): Esc pauses and Tab opens the bag before E and again at home")

	# (b) closing the window.
	for moment: String in ["at once", "mid-push", "fade-out", "fade-in"]:
		if moment == "fade-in":
			_home_fades_in(true)
		if not await _quit_at(moment):
			return
	_home_fades_in(false)
	if not await _cart_once():
		return

	# (d) the title menu over a passage that is half done.
	_home_fades_in(true)
	for half: String in ["fade-out", "fade-in"]:
		for new_game: bool in [false, true]:
			if not await _menu_mid_fade(half, new_game):
				return
	_home_fades_in(false)

	for how: String in ["freed", "go_home", "trip"]:
		if not await _door_gone(how):
			return
	if not await _joint():
		return

	_done = true
	print("EXIT ESC OK")
	quit(0)
