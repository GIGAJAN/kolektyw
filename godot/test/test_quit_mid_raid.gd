# Headless test of #1207: closing the game in the middle of a raid costs what the dawn costs (raid_run.gd, places.gd).
# A "restart" here forgets the state in memory and lets Places read the file on disk, as it does at launch.
#   godot --headless --path godot -s res://test/test_quit_mid_raid.gd
# Prints "QUIT MID RAID OK" (exit 0) or "QUIT MID RAID FAIL: <reason>" (exit 1).
extends SceneTree

const Fixture := preload("res://test/fixtures/testBuilding/fixture.gd")
const RaidRun := preload("res://scripts/raid_run.gd")
const GameData := preload("res://scripts/game_data.gd")
const BAG := ["medal", "medal", "extension_cord", "telephone_cable", "medal"]
const NOTE := "Wyszedłeś w środku wyprawy."
const TIMEOUT_MS := 200000  # only a guard against hanging

var _gs: Node
var _places: Node
var _started_ms := 0
var _done := false

func _initialize() -> void:
	Fixture.register()
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_places = root.get_node("Places")
	_places.autostart = false
	_gs = root.get_node("GameState")
	RaidRun.as_player = true  # this script is a tool too, but (a)-(g) act as the player
	_run()

func _process(_delta: float) -> bool:
	if not _done and Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		_fail("timed out")
	return false

func _fail(why: String) -> void:
	_done = true
	print("QUIT MID RAID FAIL: ", why)
	quit(1)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

# Not from inside process_frame: a HUD removed while that signal is running is still called once, without a window.
func _drop_scene() -> void:
	await physics_frame
	var old := current_scene
	if old != null and is_instance_valid(old) and old.is_inside_tree():
		root.remove_child(old)
		old.queue_free()

# A trip to a raid place: the scene builds its RaidRun, which starts the raid.
func _raid(scene_name: String, id: String) -> Node:
	await _drop_scene()
	_places.current = id
	var s := (load("res://scenes/places/%s.tscn" % scene_name) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await _frames(3)
	return s

func _fill_bag() -> bool:
	(_gs.state["bag"] as Array).clear()
	for id in BAG:
		_gs.bag_add(id)
	return (_gs.state["bag"] as Array).size() == BAG.size()

# As "New game" does: the fresh state is the save from now on.
func _new_game() -> void:
	_gs.reset_state()
	_gs.save_game()

func _cart_on_disk(id: String) -> Array:
	return (_disk()["cart"] as Dictionary).get(id, {}).get("load", [])

# Depot with 5 pieces on the cart and 2 in the bag.
func _loaded_depot() -> Node:
	_new_game()
	_gs.state["cart_repaired"] = true  # or no cart goes on the raid
	var s: Node = await _raid("depot6", "depot")
	var cart := get_first_node_in_group("scrap_cart")
	for i in 5:
		cart.add_item("medal")
	(_gs.state["bag"] as Array).clear()
	_gs.bag_add("medal")
	_gs.bag_add("medal")
	_gs.save_game()
	return s

func _close_window() -> void:
	_gs.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

func _restart() -> void:
	# A way home may still be fading: in a real quit nothing of it happens any more, so the file stays as it is now.
	var file_now := FileAccess.get_file_as_string("user://save.json")
	var guard := 0
	while _places.fading and guard < 2000:
		await process_frame
		guard += 1
	var out := FileAccess.open("user://save.json", FileAccess.WRITE)
	out.store_string(file_now)
	out.close()
	await _drop_scene()
	_gs.reset_state()  # memory is gone, the file stays
	_places.current = "plots"
	_places.pending_note = ""
	_places.last_note = ""
	_places.autostart = true
	await _places._start()
	await _frames(2)

func _disk() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))

func _bag_size() -> int:
	return (_gs.state["bag"] as Array).size()

func _run() -> void:
	await _frames(2)
	var share := float(GameData.load_data("raid")["RAID"]["failDropShare"])
	var kept := BAG.size() - roundi(BAG.size() * share)

	# Every real raid place marks the save the moment it starts (a killed game gets no chance to save later).
	for p in [["carpark", "carpark"], ["pgr", "kolkhoz"], ["depot6", "depot"]]:
		_new_game()
		await _raid(p[0], p[1])
		if String(_disk().get("raidOn", "")) != p[1]:
			return _fail("%s: the save on disk says raidOn '%s'" % [p[0], _disk().get("raidOn", "")])
	print("OK: parking, PGR and depot mark the save at the start")

	# (a) close the window mid-raid with a known bag, start again.
	_new_game()
	await _raid("testBuilding", "testBuilding")
	if not _fill_bag():
		return _fail("could not fill the bag")
	_close_window()
	await _restart()
	if _bag_size() != kept:
		return _fail("after closing mid-raid the bag has %d pieces, expected %d of %d" % [_bag_size(), kept, BAG.size()])
	if String(_gs.state["raidOn"]) != "" or String(_disk()["raidOn"]) != "" or (_disk()["bag"] as Array).size() != kept:
		return _fail("the flag or the bag was not saved after paying")
	if _places.current != "plots" or not String(_places.last_note).begins_with(NOTE + " Zgubiłeś po drodze: "):
		return _fail("at %s, note '%s'" % [_places.current, _places.last_note])
	print("OK (a): closed mid-raid, bag %d -> %d, note: %s" % [BAG.size(), _bag_size(), _places.last_note])

	# (b) once only.
	await _restart()
	if _bag_size() != kept or String(_places.last_note).begins_with(NOTE):
		return _fail("a second start lost more: %d pieces, note '%s'" % [_bag_size(), _places.last_note])
	print("OK (b): second start, bag still %d" % _bag_size())

	# The pause menu's way out ("to the menu", then quit from the title) is the same.
	_new_game()
	await _raid("testBuilding", "testBuilding")
	_fill_bag()
	var menu := root.get_node("Menu")
	menu._on_pause("toMenu")
	await _frames(2)
	menu._close()
	await _restart()
	if _bag_size() != kept:
		return _fail("quit through the pause menu: bag %d, expected %d" % [_bag_size(), kept])
	print("OK: through the pause menu, bag %d -> %d" % [BAG.size(), _bag_size()])

	# (c) home through the door: nothing is lost, also after a restart.
	_new_game()
	var scene: Node = await _raid("testBuilding", "testBuilding")
	_fill_bag()
	scene.get_node("PlaceDoor01").use()
	var guard := 0
	while (current_scene == null or current_scene.name != "Plots" or _places.fading) and guard < 2000:
		await process_frame
		guard += 1
	if current_scene == null or current_scene.name != "Plots":
		return _fail("the door did not take us home")
	await _restart()
	if _bag_size() != BAG.size() or String(_places.last_note).begins_with(NOTE):
		return _fail("after the door: bag %d of %d, note '%s'" % [_bag_size(), BAG.size(), _places.last_note])
	print("OK (c): home by the door, bag %d -> %d" % [BAG.size(), _bag_size()])

	# The dawn pays once: the flag is gone with the share already taken, even before home is reached.
	_new_game()
	scene = await _raid("testBuilding", "testBuilding")
	_fill_bag()
	scene.get_node("RaidRun").time_up("dawn")
	_close_window()
	await _restart()
	if _bag_size() != kept or String(_places.last_note).begins_with(NOTE):
		return _fail("dawn then close: bag %d, expected %d (paid once)" % [_bag_size(), kept])
	print("OK: dawn then close, bag %d -> %d once" % [BAG.size(), _bag_size()])

	# The same for a knock-out: closing during its fade takes no second share.
	_new_game()
	scene = await _raid("testBuilding", "testBuilding")
	_fill_bag()
	scene.get_node("RaidRun").knocked_out(scene.get_node("Player"))
	if String(_disk()["raidOn"]) != "":
		return _fail("knocked out, but the save still says a raid is on")
	var after_knockout := _bag_size()
	await _restart()
	if _bag_size() != after_knockout or String(_places.last_note).begins_with(NOTE):
		return _fail("knock-out then close: bag %d, was %d" % [_bag_size(), after_knockout])
	print("OK: knock-out then close, no second share (bag %d)" % _bag_size())

	# (d) a save from before this change has no such field.
	_gs.reset_state()
	_fill_bag()
	_gs.save_game()
	var old := _disk()
	old.erase("raidOn")
	var file := FileAccess.open("user://save.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	await _restart()
	if _bag_size() != BAG.size() or String(_gs.state["raidOn"]) != "" or String(_places.last_note).begins_with(NOTE):
		return _fail("old save: bag %d, raidOn '%s'" % [_bag_size(), _gs.state["raidOn"]])
	print("OK (d): old save loads, bag %d -> %d" % [BAG.size(), _bag_size()])

	# A guest in a friend's room has his own mark (#1266), and marking writes none of the room's state over his save
	# (net_state.gd writes his file; there is no room here).
	_gs.net_guest = true
	RaidRun.mark_raid(_gs, "depot")
	_gs.net_guest = false
	if String(_gs.state["raidOn"]) != "depot" or String(_disk()["raidOn"]) != "":
		return _fail("a guest's mark: '%s', on disk '%s'" % [_gs.state["raidOn"], _disk()["raidOn"]])
	RaidRun.mark_raid(_gs, "")
	print("OK: a guest marks his own state, save_game leaves his file to the room code")

	# (e) the cart goes the way the dawn takes it: its load is gone, the bag pays the share.
	var pair := 2 - roundi(2 * share)
	var depot: Node = await _loaded_depot()
	depot.get_node("RaidRun").time_up("dawn")
	var dawn_cart: Variant = (_gs.state["cart"] as Dictionary).get("depot")
	var dawn_bag := _bag_size()
	await _restart()
	await _loaded_depot()
	if _cart_on_disk("depot").size() != 5:
		return _fail("the cart is not on disk before the quit: %s" % [_cart_on_disk("depot")])
	_close_window()
	await _restart()
	if dawn_cart != null or (_gs.state["cart"] as Dictionary).has("depot") or not _cart_on_disk("depot").is_empty():
		return _fail("cart after dawn %s, after quit %s" % [dawn_cart, _cart_on_disk("depot")])
	if _bag_size() != pair or dawn_bag != pair:
		return _fail("bag of 2: after quit %d, after dawn %d, expected %d" % [_bag_size(), dawn_bag, pair])
	print("OK (e): quit with 5 on the cart and 2 in the bag: cart load 5 -> 0, bag 2 -> %d (dawn %d)" % [_bag_size(), dawn_bag])

	# (f) the tools start a raid scene without ever loading the save: the save stays as it was.
	_new_game()
	_gs.state["money"] = 999
	_gs.save_game()
	await _drop_scene()
	_gs.reset_state()  # a new process: nothing loaded
	_places.autostart = false
	var tool_scene: Node = await _raid("carpark", "carpark")
	tool_scene.get_node("RaidRun").leave_clean()
	await _frames(2)
	var money := int(_disk()["money"])
	if money != 999:
		return _fail("a scene started without loading overwrote the save: money 999 -> %d" % money)
	print("OK (f): scene started with autostart off, money still %d" % money)
	await _restart()

	# (g) solo raid, to the main menu, then join a friend: paid once, there and then.
	_new_game()
	await _raid("testBuilding", "testBuilding")
	_fill_bag()
	menu._on_pause("toMenu")
	await _frames(2)
	menu._close()
	var sync: Node = root.get_node("Net").state_sync
	var went_home := [0]
	var home_was: Callable = root.get_node("Net").raid.home_fn
	root.get_node("Net").raid.home_fn = func() -> void: went_home[0] += 1
	var host: Dictionary = _gs.state.duplicate(true)
	host["raidOn"] = ""
	sync._welcome(host)
	sync._welcome(host)  # a second welcome (the host started over) charges nothing
	await _frames(2)
	if _bag_size() != kept or went_home[0] != 1 or String(_disk()["raidOn"]) != "" or (_disk()["bag"] as Array).size() != kept:
		return _fail("joined mid-raid: bag %d, home %d, disk raidOn '%s'" % [_bag_size(), went_home[0], _disk()["raidOn"]])
	sync._on_left()
	root.get_node("Net").raid.home_fn = home_was
	if String(_gs.state["raidOn"]) != "" or _bag_size() != kept:
		return _fail("left the room: bag %d, raidOn '%s'" % [_bag_size(), _gs.state["raidOn"]])
	await _restart()
	if _bag_size() != kept or String(_places.last_note).begins_with(NOTE):
		return _fail("launch after the room: bag %d, note '%s'" % [_bag_size(), _places.last_note])
	print("OK (g): to the menu and join: bag %d -> %d once, later launch loses nothing" % [BAG.size(), _bag_size()])

	# (h) a tool with autostart on loads the real save, starts a raid scene as menu_shot.gd does and just quits.
	RaidRun.as_player = false
	_new_game()
	_gs.state["money"] = 999
	_fill_bag()
	_gs.save_game()
	await _drop_scene()
	_gs.reset_state()  # a new process
	_places.current = "plots"
	_places.autostart = true
	await _places._start()
	await _frames(10)  # home finishes building first, as in the tool
	if not _gs.owns_file or not RaidRun.tool_run():
		return _fail("(h) setup: save loaded %s, tool run %s" % [_gs.owns_file, RaidRun.tool_run()])
	_places.current = "carpark"
	change_scene_to_file("res://scenes/places/carpark.tscn")
	await _frames(5)
	if current_scene == null or current_scene.get_node_or_null("RaidRun") == null:
		return _fail("(h) no raid started")
	_gs.save_game()  # any later save of the tool (a pickup, a setting) must not carry the mark either
	var left := _disk()
	if String(left["raidOn"]) != "" or (left["bag"] as Array).size() != BAG.size() or int(left["money"]) != 999:
		return _fail("(h) tool run left raidOn '%s', bag %d, money %d" % [left["raidOn"], (left["bag"] as Array).size(), int(left["money"])])
	print("OK (h): tool run in a raid scene: raidOn '', bag %d, money %d" % [(left["bag"] as Array).size(), int(left["money"])])

	_done = true
	print("QUIT MID RAID OK")
	quit(0)
