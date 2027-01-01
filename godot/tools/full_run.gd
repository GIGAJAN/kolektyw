# The full-run audit (#1080): one player, one save, from the title screen to the lever, played on the game's own keys and
# mouse look, segment after segment (each segment is one Godot run that loads the save the last one left). Watched by
# full_run_log.gd, walked by full_run_drive.gd. Headless it measures; with --write-movie it records.
#   REEL_HOME=<empty dir> XDG_DATA_HOME=<same> godot --headless --fixed-fps 60 --path godot -s res://tools/full_run.gd -- <segment> <out.json>
# Segments: start raid1 home day raid2 raid3 after finale (in that order). Never touches a real save (REEL_HOME).
#
# WHAT EACH STEP CHECKS. "CHECKED" = a game broken there gives RUN FAIL. Everything else is played but not verified.
# "(if X)" = checked only when the run has X; with none, the check is silently skipped.
# Every step fails on a script error, a push_error or not finishing.
# start  title    NOT: headless has no title screen; the new game is started by call.
#        wake     CHECKED: Tab opens and shuts the bag; F switches the torch, twice.
#        tour     CHECKED: the [E] line at Stash, Bed, Radio, Stove, ScrapStation, StripBench, Phone, CartWreck, Build,
#                 ElevatorSite (walked there, a teleport fails); the map's line. NOT: E is not pressed; ChalkBoard.
# raid1  trip1    CHECKED: E opens the map, a click on the depot takes you to the depot.
#        depot_in CHECKED: F torch; C crouches and stands; W or S moves you; Alt+A or Alt+D leans the view. NOT: X, V.
#        loot     CHECKED: at least one thing picked up, the bag gets heavier. NOT: which, how many.
#        climb    CHECKED: up to 2 stairs from the ground climbed up and down; a ladder: [E], W up and off, [E], S down;
#                 the doors tried show [E] and their line changes (at least one); the fuse box opens, Esc closes it.
#                 NOT: the wagon (Space and walking only logged), getting through a door, the switches.
#        guard    CHECKED: a guard cuffs you within 40 s of chasing (or catches you while you sneak up).
#                 NOT: sneaking, moon patch, running; the torch being what gives you away.
#        cuffs    CHECKED: E on the edge starts rubbing, A/D strokes free you; a thing can be picked up after; the bike
#                 takes you home.
# home   unload   CHECKED: E on the sack moves every piece from the bag to the shelves.
#        process  CHECKED: stash or metals change; strip bench (if cables) and stove (if cables left) use them
#                 and each leaves more kg of metal than before.
#                 NOT: the anvil (works only if scrap: a normal run has none, here and in "after").
#        sleep    CHECKED: you wake at the morning hour from cellar.json (BED.morningHour), not before.
# day    market   CHECKED: scrapyard, pawnshop, kiosk screens open; the scrapyard pays exactly what its price list quoted
#                 (more than 0) and the metals are gone; kiosk takes the price (if in stock and affordable).
#                 NOT: Kuzmicz's offer; selling valuables (checked if any: a normal run has none); what the kiosk hands over.
#        shed     CHECKED: the [E] line. NOT: nothing is bought or built.
# raid2  pgr      CHECKED: E at the wardrobe takes bandage and sausage (if in stash); the map takes you there; G uses up one
#                 thrown thing; H raises your health and uses a bandage; the bike takes you home.
#                 NOT: dog bite, the throw's noise or anyone's reaction, the buildings, pickups.
# raid3  carpark  CHECKED: E on the sack leaves the bag empty (if not empty); map; [E] at 2 cars, holding E cuts each converter
#                 and it is in the bag; the bike. NOT: the watchman and dog, crawling under a car.
# after  after    CHECKED: bag to the shelves (if not empty); pawnshop opens; 2 converters at home; selling one pays.
#                 NOT: the exact price; the anvil.
# finale elevator CHECKED: the board takes steel. NOT: the stage advancing.
#        ending   CHECKED: after the last delivery a lever is there, E on it starts the film and the film ends.
#                 NOT: what the film shows, where you end up.
# NEVER CHECKED: recording mode (--write-movie), sound, pictures; RUN event lines (camera jumps, stuck, lens in a wall,
# flickering [E]) are only written down. In the raids a teleport for "could not walk there" does NOT fail the step.
# PREPARED STATE (each prints RUN shortcut): new game and menu by call; view turned by player.look() / rotation.y; guards
# and dogs frozen or woken; 2 teleports set up the guard scene; strip-bench knife fed by call; a hacksaw given if none
# (raid3); a leg wound by call if not bitten (raid2); steel raised to 50 kg; stages 1-5 marked done, the last stage's
# needs put in and the tower set by call (finale); F6 captions hidden; the save written by the script after each segment.
extends SceneTree

const Log := preload("res://tools/full_run_log.gd")
const Drive := preload("res://tools/full_run_drive.gd")
const GameData := preload("res://scripts/game_data.gd")

var d: Drive
var log: Log
var gs: Node
var captions: Dictionary
var out_path := ""
var errors: Errors
var _errors_seen := 0   # how many of them a step has already answered for

# A script error only drops the coroutine it is in and the run goes on, and a push_error from the game changes nothing at
# all: keep both (everything but warnings), so that neither can end in RUN OK. May be called from any thread.
class Errors extends Logger:
	var list: Array[String] = []
	var _lock := Mutex.new()
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_lock.lock()
		list.append("%s (%s:%d)" % [rationale if rationale != "" else code, file, line])
		_lock.unlock()

func _initialize() -> void:
	var home := OS.get_environment("REEL_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home):
		printerr("RUN: needs an isolated user folder (REEL_HOME), got %s" % OS.get_user_data_dir())
		quit(2)
		return
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var segment := a[0]
	out_path = a[1]
	Input.use_accumulated_input = false
	captions = JSON.parse_string(FileAccess.get_file_as_string("res://tools/full_run.json"))["captions"]
	errors = Errors.new()
	OS.add_logger(errors)
	log = Log.new(self)
	log.segment = segment
	d = Drive.new(self, log)
	gs = root.get_node("GameState")
	await process_frame
	if segment != "start":
		for i in 20:
			await process_frame
		var menu := root.get_node("Menu")
		if str(menu.get("_mode")) != "":
			log.shortcut("title menu closed by call after loading the save")
			menu.call("_close")
		await d.attach()
	d.cut_start()
	await call("_seg_" + segment)
	d.release_all()
	d.cut_end()
	log.shortcut("the script writes the save at the end of the segment, for the next one to load")
	gs.save_game()
	log.save(out_path)
	_state("end of " + segment)
	await process_frame
	var fails: Array = []
	for s: Dictionary in log.steps:
		if not s["ended"]:
			fails.append("%s: the step did not finish" % s["id"])
		elif not s["ok"]:
			fails.append("%s: %s" % [s["id"], "; ".join(PackedStringArray(s["causes"]))])
	if log.steps.is_empty():
		fails.append("-: no step ran")
	# the ones no step answered for: while loading, between steps, at the save
	if errors.list.size() > _errors_seen:
		fails.append("-: %s" % _error_cause())
	if not fails.is_empty():
		for line: String in fails:
			print("RUN FAIL %s: %s" % [segment, line])
		quit(1)
		return
	print("RUN OK " + segment)
	quit(0)

# The errors since the last look, as a cause: the first of them and how many there were.
func _error_cause() -> String:
	var fresh := errors.list.slice(_errors_seen)
	_errors_seen = errors.list.size()
	return "game error x%d: %s" % [fresh.size(), fresh[0]]

func _step(id: String) -> void:
	if errors.list.size() > _errors_seen:   # between the steps: the step about to start was not there yet
		var stray := _error_cause()
		log.step_begin("before " + id, stray)
		log.fail(stray)
		log.step_end(false)
	log.step_begin(id, captions[id])
	d.caption(captions[id])

# A place the map would not take us to: load it directly, so the rest can still be looked at (the step stays failed).
func _force_place(id: String, scene: String) -> void:
	log.shortcut("place '%s' loaded by script, the map did not take us there" % id)
	root.get_node("Places").set("current", id)
	change_scene_to_file("res://scenes/places/%s.tscn" % scene)
	await d.attach(2.0)

func _done(ok: bool = true, cause: String = "warunek kroku nie spełniony") -> void:
	d.release_all()
	if not ok:
		log.fail(cause)
	if errors.list.size() > _errors_seen:
		log.fail(_error_cause())
	log.step_end(ok)

func _mark(text: String) -> void:   # a problem: the step fails, on the picture too
	log.fail(text)
	d.caption("!! " + text.left(110))
	await d.wait(2.0)
	d.caption(captions[log.steps.back()["id"]])

func _state(when: String) -> void:
	var s: Dictionary = gs.state
	print("RUN health %s: %s" % [when, s["health"]])
	print("RUN state %s: day=%d min=%.0f money=%s bag=%s kg=%.1f metals=%s tools=%s stash=%s place=%s" % [when, int(s["day"]), float(s["minutes"]),
		s["money"], s["bag"], gs.bag_weight(), s["metals"], s["tools"], s["inventory"], s["place"]])

# Pieces on the wardrobe's shelves, all kinds together.
func _pieces() -> int:
	var n := 0
	for e: Dictionary in gs.state["inventory"]:
		n += int(e["count"])
	return n

# Things in the bag that G can throw (data/throwing.json).
func _throwables() -> int:
	var ids: Array = GameData.load_data("throwing")["ITEMS"].keys()
	return (gs.state["bag"] as Array).filter(func(i: String) -> bool: return ids.has(i)).size()

# Legs and arms together, as the game counts them.
func _hp() -> float:
	var h: Object = d.player.get("health")
	return float(h.call("hp", "legs")) + float(h.call("hp", "arms"))

func _n(path: String) -> Node:
	return d.place.get_node_or_null(path)

func _it(path: String) -> Area3D:
	return d.find_it(_n(path))

# Walk to a station, press E, and say whether its screen came up.
func _open(path: String, dist: float = 1.4) -> bool:
	var it := _it(path)
	if it == null:
		await _mark("nie ma rzeczy do użycia: " + path)
		return false
	if not await d.use(it, dist):
		await _mark("brak podpowiedzi [E] przy: " + path)
		return false
	return true

# The sack or a thing on the wardrobe's shelves: walk to it with the arrows, press E.
func _wardrobe(ids: Array) -> void:
	if not await _open("Stash", 1.6):
		return
	await d.wait(2.0)
	var view: Node = _n("Stash").get("view")
	for id: String in ids:
		for i in 40:
			if String(view.get("walk").get("focused")) == id:
				break
			await d.press(KEY_RIGHT)
			await d.wait(0.1)
		log.note("wardrobe: the light is on '%s'" % view.get("walk").get("focused"))
		var there: bool = id == "bag" or (gs.state["inventory"] as Array).any(func(e: Dictionary) -> bool: return e["item"] == id)
		if there and String(view.get("walk").get("focused")) != id:
			await _mark("szafa: strzałki nie doszły do '%s'" % id)
		var had: Array = (gs.state["bag"] as Array).duplicate()
		await d.press(KEY_E)
		await d.wait(2.0)
		var should: bool = not had.is_empty() if id == "bag" else there
		if should:
			if had == gs.state["bag"]:
				await _mark("szafa: [E] na '%s' nic nie przełożył" % id)
			elif id == "bag" and not (gs.state["bag"] as Array).is_empty():
				await _mark("szafa: po [E] na worku w torbie zostało: %s" % [gs.state["bag"]])
	await _leave_screen("szafa")

# Press Esc once; the screen should be gone and the game running again.
func _leave_screen(what: String) -> void:
	await d.esc()
	await d.wait(0.8)
	var cam := root.get_camera_3d()
	if paused or cam != d.player.get_node("Head/Camera3D"):
		await _mark("Esc nie wyszedł z ekranu: %s (pauza=%s)" % [what, paused])
		await d.esc()
	var menu := root.get_node("Menu")
	if str(menu.get("_mode")) != "":
		await _mark("Esc otworzył pauzę zamiast/po zamknięciu: " + what)
		log.shortcut("pause menu closed by call")
		menu.call("_close")

# ---- 1. the title and the allotments ----

func _seg_start() -> void:
	var menu := root.get_node("Menu")
	_step("title")
	for i in 30:
		await process_frame
	var fresh := false
	if str(menu.get("_mode")) == "title":
		await d.wait(4.0)
		await d.press(KEY_DOWN)
		await d.wait(1.0)
		await d.press(KEY_ENTER)
		await d.wait(1.5)
		fresh = str(menu.get("_mode")) == ""
		if not fresh:
			await _mark("Strzałka w dół + Enter nie zaczęły nowej gry (tryb %s)" % menu.get("_mode"))
			log.shortcut("new game started by call, the title keys did not work")
			menu.call("_on_thing", "newGame")
	else:
		log.shortcut("headless has no title screen: new game started by the same call the title makes")
		menu.call("_start_new")
	await d.attach(1.0)
	_done(str(menu.get("_mode")) == "")

	_step("wake")
	_state("wake")
	await d.sweep(120.0, 6.0, -0.15)
	var bag_window: Node = d.player.get_node("BagWindow")
	await d.press(KEY_TAB)
	await d.wait(2.0)
	if not bag_window.get("is_open"):
		await _mark("Tab nie otworzył torby")
	await d.press(KEY_TAB)
	await d.wait(0.5)
	if bag_window.get("is_open"):
		await _mark("Tab nie zamknął torby")
		await d.esc()
	await _torch_twice()
	await d.hold([KEY_V], 2.0)
	_done()

	_step("tour")
	for row: Array in [["Stash", 1.6], ["Bed", 1.4], ["Radio", 1.3], ["ChalkBoard", 0.0], ["Stove", 1.4], ["ScrapStation", 1.4], ["StripBench", 1.4], ["Phone", 1.4], ["CartWreck", 1.8], ["Build", 2.2], ["ElevatorSite", 3.0]]:
		var path: String = row[0]
		var it := _it(path)
		if it == null:
			var node := _n(path) as Node3D
			if node == null or row[1] > 0.0:
				await _mark("obchód: nie ma czego użyć przy " + path)
			else:
				log.note("tour: %s has no [E] (only to look at)" % path)
			if node != null:
				await d.go(node.global_position, 2.0)
				await d.aim(node.global_position + Vector3.UP)
		elif not await d.approach(it, row[1]):
			await _mark("brak podpowiedzi przy " + path)
		else:
			log.note("tour: %s says '%s'" % [path, it.get("prompt_text")])
		await d.wait(1.2)
	var board := _n("MapBoard") as Node3D
	await d.go(board.global_position + board.global_basis.z * 1.0, 0.4)
	await d.aim(board.global_position)
	await d.wait(1.5)
	if not board.call("can_use"):
		await _mark("obchód: przy mapie nie ma [E] Mapa")
	_done()

# F on and F off again: the torch must follow both.
func _torch_twice() -> void:
	var torch := d.player.get_node("Head/Camera3D/Flashlight") as Node3D
	for i in 2:
		var was := torch.visible
		await d.press(KEY_F)
		await d.wait(1.2)
		if torch.visible == was:
			await _mark("F nie przełączył latarki")

# ---- 2. the depot ----

# The map in the watchman's hut, then a click on the place.
func _travel(id: String) -> bool:
	var board: Node3D = _n("MapBoard")
	# well inside the hut: its stations wake only there
	var at: Vector3 = board.global_position + board.global_basis.z * 0.9
	at.y = d.player.global_position.y
	if not await d.go(at, 0.3):
		await d.walk_failed(at, "could not walk to the map")
	await d.aim(board.global_position)
	await d.wait(0.5)
	var eye: Vector3 = d.player.get_node("Head/Camera3D").global_position
	log.note("at the map: %.2f m from the eye, the line '[E] Mapa' %s" % [eye.distance_to(board.global_position), "shows" if board.call("can_use") else "does NOT show"])
	var cam := root.get_camera_3d()
	log.note("map at %s, eye %s, off the crosshair by %.0f deg" % [board.global_position, cam.global_position, rad_to_deg((-cam.global_basis.z).angle_to(board.global_position - cam.global_position))])
	await d.press(KEY_E)
	await d.wait(2.0)
	var view: Node = board.get("_view")
	if view == null or not view.call("is_open"):
		await _mark("E przy mapie nie otworzyło mapy")
		return false
	var screen: Node = view.get("screen")
	var scene := current_scene
	if not await d.click_control(screen, id):
		return false
	await d.wait(0.5)
	for i in 900:
		if current_scene != scene and current_scene != null:
			break
		await physics_frame
	if current_scene == scene:
		await _mark("mapa nie przeniosła do '%s': %s" % [id, board.call("_block", board.call("_place", id))])
		await d.esc()
		return false
	log.skip(20)
	await d.attach(2.0)
	_state("arrived " + id)
	if str(root.get_node("Places").get("current")) != id:
		await _mark("mapa zawiozła do '%s' zamiast '%s'" % [root.get_node("Places").get("current"), id])
		return false
	return true

func _no_path_guards() -> Array:
	var node := _n("Guards")
	if node == null:
		return []
	for i in 900:
		if node.get("done") != false:
			break
		await physics_frame
	return node.get("guards")

# Guards stand still and unseen while a step is not about them (else the run ends in cuffs at a random moment).
func _guards_off(off: bool) -> void:
	log.shortcut("guards %s by script" % ("frozen and hidden" if off else "woken again"))
	for g in get_nodes_in_group("guard"):
		g.process_mode = Node.PROCESS_MODE_DISABLED if off else Node.PROCESS_MODE_INHERIT
		(g as Node3D).visible = not off

func _pickups(most: int, floor_y: float = 0.0, max_far: float = 60.0) -> int:
	var got := 0
	var skipped: Array = []
	for n in most * 2:
		if got >= most:
			break
		var list := d.place.find_children("*", "Area3D", true, false).filter(func(a: Node) -> bool:
			return a.has_signal("used") and a.get("enabled") and String(a.get("prompt_text")).begins_with("Podnieś") and not skipped.has(a) and absf((a as Node3D).global_position.y - floor_y) < 1.2 and (a as Node3D).global_position.distance_to(d.player.global_position) < max_far)
		if list.is_empty():
			break
		list.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(d.player.global_position) < b.global_position.distance_squared_to(d.player.global_position))
		var it: Area3D = list[0]
		var text := String(it.get("prompt_text"))
		var before: int = (gs.state["bag"] as Array).size()
		if await d.use(it, 1.3):
			await d.wait(0.4)
		if (gs.state["bag"] as Array).size() > before or not is_instance_valid(it):
			got += 1
			log.note("picked: %s (bag %.1f kg)" % [text, gs.bag_weight()])
		else:
			skipped.append(it)
			log.note("could not pick up: %s" % text)
			if gs.bag_weight() > 14.0:
				break
	return got

# The nearest `count` things whose "[E]" line has this in it, anywhere on the ground floor.
func _named(part: String, count: int) -> int:
	var got := 0
	var skipped: Array = []
	while got < count and skipped.size() < 2:
		var list := d.place.find_children("*", "Area3D", true, false).filter(func(a: Node) -> bool:
			return a.has_signal("used") and a.get("enabled") and String(a.get("prompt_text")).contains(part) and (a as Node3D).global_position.y < 1.5 and not skipped.has(a))
		if list.is_empty():
			break
		list.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(d.player.global_position) < b.global_position.distance_squared_to(d.player.global_position))
		var it: Area3D = list[0]
		var text := String(it.get("prompt_text"))
		var before: float = gs.bag_weight()
		if await d.use(it, 1.2, 0.1 if it.get("hold_seconds") == 0.0 else float(it.get("hold_seconds")) + 0.3):
			await d.wait(1.0)
		if gs.bag_weight() > before:
			got += 1
			log.note("picked: %s (bag %.1f kg)" % [text, gs.bag_weight()])
		else:
			skipped.append(it if is_instance_valid(it) else null)
			log.note("did not get: %s (bag %.1f kg)" % [text, gs.bag_weight()])
	return got

# Cables first (the bench and the stove need them), then other scrap, until the bag is heavy enough.
func _wanted() -> int:
	var got := 0
	for want: Array in [["Zerwij: Przedłużacz", 3], ["Zerwij: Kabel antenowy", 2], ["Zerwij: Gruby", 1], ["Płyta z układami", 2], ["Pręt", 1], ["radio", 1], ["Przekaźnik", 1]]:
		got += await _named(want[0], want[1])
		if gs.bag_weight() > 14.0:
			break
	return got

func _seg_raid1() -> void:
	_step("trip1")
	var ok := await _travel("depot")
	_done(ok, "mapa nie zawiozła do zajezdni")
	if not ok:
		_step("depot_in")
		await _mark("BLOCKED: nie da się dojechać mapą; przenoszę do zajezdni")
		await _force_place("depot", "depot6")
		_done(false)
	await _no_path_guards()
	_guards_off(true)

	_step("depot_in")
	await d.wait(1.0)
	await d.sweep(100.0, 4.0)
	await _torch_twice()
	await d.press(KEY_C)
	await d.wait(0.6)
	if not d.player.get("_crouched"):
		await _mark("C nie kucnął")
	# the start point is random: with a wall ahead, back is as good a proof
	var p0 := d.player.global_position
	await d.hold([KEY_W], 1.5)
	if d.player.global_position.distance_to(p0) < 0.3:
		p0 = d.player.global_position
		await d.hold([KEY_S], 1.5)
		if d.player.global_position.distance_to(p0) < 0.3:
			await _mark("W ani S nie ruszyły kucającego gracza")
	await d.press(KEY_C)
	await d.wait(0.6)
	if d.player.get("_crouched"):
		await _mark("C nie wstał")
	var leaned := 0.0
	for side: Key in [KEY_A, KEY_D]:
		var cam: Camera3D = d.player.get_node("Head/Camera3D")
		var x0 := d.player.to_local(cam.global_position).x
		d.key(KEY_ALT, true)
		d.key(side, true)
		await d.wait(1.2)
		leaned = maxf(leaned, absf(d.player.to_local(cam.global_position).x - x0))
		d.key(side, false)
		d.key(KEY_ALT, false)
		await d.wait(0.4)
	if leaned < 0.1:   # both ways: one side may have a wall
		await _mark("Alt+A / Alt+D nie wychylił (%.2f m)" % leaned)
	await d.hold([KEY_ALT, KEY_W], 1.0)
	await d.hold([KEY_X], 1.5)
	await d.hold([KEY_V], 2.0)
	_done()

	_step("loot")
	var kg0: float = gs.bag_weight()
	var got := await _pickups(5)
	got += await _wanted()
	log.note("picked %d things, %.1f of 20 kg" % [got, gs.bag_weight()])
	await d.press(KEY_TAB)
	await d.wait(3.0)
	await d.press(KEY_TAB)
	await d.wait(0.5)
	_done(got > 0 and gs.bag_weight() > kg0, "nie udało się nic podnieść (torba %.1f -> %.1f kg)" % [kg0, gs.bag_weight()])

	_step("climb")
	await _climb_tour()
	_state("after the climbing")
	_done()

	await _guard_play()

func _climb_tour() -> void:
	var here := d.player.global_position
	var stairs: Array = d.place.get("levels")["stairs"]
	var list := stairs.filter(func(s: Dictionary) -> bool: return absf((s["lo"] as Vector3).y) < 0.1 and (s["hi"] as Vector3).y > 0.5)   # from the ground: the walker cannot get onto a roof
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["lo"] as Vector3).distance_to(here) < (b["lo"] as Vector3).distance_to(here))
	if list.is_empty():
		await _mark("nie ma schodów od ziemi")
	for st: Dictionary in list.slice(0, 2):
		var lo: Vector3 = st["lo"]
		var hi: Vector3 = st["hi"]
		var u := Vector3(hi.x - lo.x, 0, hi.z - lo.z).normalized()
		var from := lo - u * 0.7
		# go() only counts metres on the ground and may stop a metre short: it can arrive under the spot, in the cellar, or
		# beside the flight, and the straight walk up then runs into its side
		if not await d.go(from, 0.25) or d.player.global_position.distance_to(from) > 0.4:
			await d.jump_to(from + Vector3.UP * 0.05, "could not walk to stairs " + str(st["id"]))
		for leg: Array in [[lo - u * 0.7, hi + u * 0.5, "up"], [hi + u * 0.5, lo - u * 0.7, "down"]]:
			var to: Vector3 = leg[1]
			await d.aim(Vector3(to.x, d.player.global_position.y + 1.6, to.z))
			log.tracing = true
			var first := log.trace.size()
			await d.walk_to(to, 0.35, 10.0)
			log.tracing = false
			_stairs_report(str(st["id"]) + " " + str(leg[2]), first)
			var climbed := (d.player.global_position.y - lo.y) if leg[2] == "up" else (hi.y - d.player.global_position.y)
			if climbed < (hi.y - lo.y) * 0.7:
				await _mark("schody %s (%s): tylko %.2f m z %.2f m" % [st["id"], leg[2], climbed, hi.y - lo.y])
			await d.wait(0.5)
	# a ladder
	var spots := d.place.find_children("ClimbSpot", "Area3D", true, false)
	spots = spots.filter(func(s: Node3D) -> bool: return s.global_position.y < 0.5)
	spots.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(d.player.global_position) < b.global_position.distance_to(d.player.global_position))
	if spots.is_empty():
		await _mark("nie ma drabiny")
	else:
		if await d.use(spots[0], 1.0):
			var y0 := d.player.global_position.y
			await _on_ladder(KEY_W)
			await d.wait(1.0)
			log.note("ladder: climbed %.1f m, still on it: %s" % [d.player.global_position.y - y0, d.player.get("ladder_active")])
			if d.player.global_position.y - y0 < 1.0:
				await _mark("drabina: W nie wciągnęło na górę (%.1f m)" % (d.player.global_position.y - y0))
			await d.turn(d.player.rotation_degrees.y + 90, -20, 1.0)
			await d.turn(d.player.rotation_degrees.y - 90, -20, 1.0)
			if d.player.get("ladder_active"):
				await _mark("drabina: W nie wyniosło na górę, gracz dalej wisi na drabinie")
				await _on_ladder(KEY_S)
			else:
				var back: Area3D = spots[0]
				# the ladder's rails stand a little above the floor you came out on: look at them
				# Looking round for the line, as a player would: by some ladders the walkway's edge covers the lower rails.
				for up: float in [0.5, 0.9, 0.0, -0.4]:
					await d.aim(Vector3(back.global_position.x, d.player.global_position.y + up, back.global_position.z))
					await d.wait(0.3)
					if d.player.aimed == back:
						break
				log.note("at the top, looking down at the ladder: [E] = %s" % ("nothing" if d.player.aimed == null else String(d.player.aimed.prompt_text)))
				if d.player.aimed == back:
					await d.press(KEY_E)
					await d.wait(0.5)
					await _on_ladder(KEY_S)
				else:
					await _mark("na górze drabiny nie ma [E] żeby zejść")
					await d.jump_to(Vector3(back.global_position.x, 0.05, back.global_position.z), "down from the ladder")
			await d.wait(1.0)
			if d.player.get("ladder_active") or d.player.global_position.y - y0 > 0.5:
				await _mark("drabina: S nie sprowadziło na dół (%.1f m nad startem)" % (d.player.global_position.y - y0))
		else:
			await _mark("drabina: brak podpowiedzi")
	# a wagon: walk to the nearest rolling stock and try to get on
	await _wagon()
	# a door
	var doors := d.place.find_children("Interactable", "Area3D", true, false).filter(func(n: Node3D) -> bool:
		return String(n.get_parent().get_path()).contains("Doors") and n.global_position.y < 2.0)
	doors.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(d.player.global_position) < b.global_position.distance_to(d.player.global_position))
	var opened := 0
	if doors.is_empty():
		await _mark("nie ma drzwi")
	for door: Area3D in doors.slice(0, 4):
		if opened >= 2:
			break
		var leaf := door.get_parent().get_parent() as SwingDoor
		if leaf == null or (leaf.only_from != 0 and leaf.is_open()):
			continue   # a bolted door once opened has no [E] any more
		var text := String(door.get("prompt_text"))
		if not await d.use(door, 1.2):
			await _mark("drzwi: brak podpowiedzi [E] (%s)" % door.get_parent().get_parent().name)
		else:
			await d.wait(1.5)
			log.note("door '%s' -> '%s'" % [text, door.get("prompt_text")])
			# bolted from the other side: it rightly stays; every other one must change
			if leaf.bolted_for(d.player.global_position):
				continue
			if String(door.get("prompt_text")) == text:
				await _mark("drzwi: [E] ich nie przestawił ('%s')" % text)
				continue
			opened += 1
			var through: Vector3 = door.global_position * 2.0 - d.player.global_position
			await d.walk_to(Vector3(through.x, d.player.global_position.y, through.z), 0.3, 2.5)
			await d.sweep(80.0, 2.0)
	if opened == 0:
		await _mark("żadne drzwi się nie przestawiły")
	# a fuse box
	var boxes := d.place.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("FuseBox"))
	boxes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return d.find_it(a).global_position.distance_to(d.player.global_position) < d.find_it(b).global_position.distance_to(d.player.global_position))
	if boxes.is_empty():
		await _mark("nie ma skrzynki z bezpiecznikami")
	else:
		var box := boxes[0] as Node3D
		var it := d.find_it(box)
		# A box hangs on a wall: stand in front of its door, not at whatever side is nearest.
		var front := box.global_position + box.global_basis.z * 1.0
		await d.go(Vector3(front.x, d.player.global_position.y, front.z), 0.2)
		await d.aim(d.middle(it))
		log.note("fuse box at %s, from %s: [E] = %s" % [box.global_position.snapped(Vector3.ONE * 0.1), d.player.global_position.snapped(Vector3.ONE * 0.1), "nothing" if d.player.aimed == null else String(d.player.aimed.prompt_text)])
		if await d.use(it, 1.1, 1.6):
			await d.wait(3.0)
			log.note("fuse box: paused=%s camera=%s, open=%s" % [paused, root.get_camera_3d().name, box.call("is_open")])
			if not box.call("is_open"):
				await _mark("skrzynka z bezpiecznikami: [E] jej nie otworzył")
			await _leave_screen("skrzynka")
		else:
			await _mark("skrzynka z bezpiecznikami: brak podpowiedzi")

# Hold W or S only while on the ladder: held longer, the walk carries on over the top and away from the way down.
func _on_ladder(key: Key) -> void:
	d.key(key, true)
	for i in 1800:
		await physics_frame
		if not d.player.get("ladder_active"):
			break
	d.key(key, false)

func _stairs_report(what: String, first: int) -> void:
	var rows: Array = log.trace.slice(first)
	if rows.size() < 5:
		return
	var biggest := 0.0
	var back := 0.0
	var up: bool = rows.back()[2] > rows[0][2]
	for i in range(1, rows.size()):
		var dy: float = rows[i][1] - rows[i - 1][1]
		biggest = maxf(biggest, absf(dy))
		if (up and dy < 0) or (not up and dy > 0):
			back += absf(dy)
	log.note("stairs %s: rose %.2f m in %d frames, biggest camera step %.3f m/frame, against the slope %.3f m, body %.2f m" % [what, rows.back()[1] - rows[0][1], rows.size(), biggest, back, rows.back()[2] - rows[0][2]])

func _wagon() -> void:
	var rolling := _n("rolling")
	var wagon: MeshInstance3D = null
	for n in rolling.get_children():
		if n is MeshInstance3D and String(n.name).begins_with("BoxWagon") and (wagon == null or (n as Node3D).global_position.distance_to(d.player.global_position) < wagon.global_position.distance_to(d.player.global_position)):
			wagon = n
	if wagon == null:
		await _mark("nie ma wagonu")
		return
	var box := wagon.global_transform * wagon.get_aabb()
	var c := box.get_center()
	var along_x := box.size.x > box.size.z
	var side := Vector3(0, 0, box.size.z * 0.5) if along_x else Vector3(box.size.x * 0.5, 0, 0)
	for s: float in [1.0, -1.0]:
		var at := Vector3(c.x, 0.0, c.z) + side * s + side.normalized() * s * 0.55
		if not await d.go(at, 0.3):
			continue
		await d.aim(Vector3(c.x, 1.3, c.z))
		var y0 := d.player.global_position.y
		await d.press(KEY_SPACE)
		await d.wait(1.5)
		log.note("wagon %s: Space at its side %s: rose %.2f m" % [wagon.name, d.player.global_position.snapped(Vector3.ONE * 0.1), d.player.global_position.y - y0])
		await d.sweep(120.0, 3.0)
		await d.walk_to(d.player.global_position - side.normalized() * s * 1.5, 0.3, 2.0)
		await d.wait(1.0)
		log.note("inside / on the wagon: eye at %.2f m over the rail floor" % d.player.get_node("Head/Camera3D").global_position.y)
		await d.walk_to(at + side.normalized() * s * 1.0, 0.3, 4.0)
		await d.wait(0.8)
		return
	log.note("wagon %s: could not walk up to it" % wagon.name)

func _bars() -> String:
	return "widoczność %.2f, hałas %.2f, światło %.2f" % [d.player.get("stealth_visibility"), d.player.get("stealth_noise"), d.player.get("stealth_light")]

# A spot he can see: 7 m straight ahead may be behind a wall or inside one (the start point is random).
func _in_sight(g: Node3D) -> Vector3:
	var space := d.player.get_world_3d().direct_space_state
	for dist: float in [7.0, 5.0, 3.5]:
		for side: float in [0.0, 0.4, -0.4, 0.8, -0.8]:
			var p := g.global_position + (-g.global_basis.z).rotated(Vector3.UP, side) * dist
			var y := d._floor(p.x, p.z, g.global_position.y)
			if y == INF or not d._fits(Vector3(p.x, y, p.z)):
				continue
			var ray := PhysicsRayQueryParameters3D.create(g.global_position + Vector3.UP * 1.6, Vector3(p.x, y + 1.4, p.z), 1, [d.player.get_rid()])
			if space.intersect_ray(ray).is_empty():
				return Vector3(p.x, y, p.z)
	log.note("no clear spot in front of the guard")
	return g.global_position - g.global_basis.z * 3.5

func _guard_play() -> void:
	_step("guard")
	_guards_off(false)
	var guards: Array = await _no_path_guards()
	if guards.is_empty():
		await _mark("brak strażników")
		_done(false, "brak strażników")
		return
	var g := guards[0] as Node3D
	var brain: Node = _n("Guards").get("brains")[0]
	var a := g.global_position
	await d.wait(1.0)
	var way := g.global_position - a
	way.y = 0.0
	way = way.normalized() if way.length() > 0.2 else -g.global_basis.z
	await d.jump_to(g.global_position - way * 12.0 + Vector3.UP * 0.05, "start of the sneak, behind the first guard (the walk there is not the test)")
	if (d.player.get_node("Head/Camera3D/Flashlight") as Node3D).visible:
		await d.press(KEY_F)
	await d.press(KEY_C)
	var seen_max := 0.0
	for i in 600:
		if float(brain.get("spot")) > 0.6:
			log.note("he began to see me after %.1f s: stopped and froze" % (i / 60.0))
			break
		var target := g.global_position + Vector3.UP * 1.2
		var ang := d._angles_to(target)
		d.steer(ang.x, ang.y, 0.04)
		d.key(KEY_W, g.global_position.distance_to(d.player.global_position) > 9.0)
		seen_max = maxf(seen_max, float(brain.get("spot")))
		await physics_frame
	d.key(KEY_W, false)
	log.note("sneak behind, crouched, 10 s: guard's sureness max %.2f, state %s, %s, distance %.1f" % [seen_max, brain.get("state"), _bars(), g.global_position.distance_to(d.player.global_position)])
	var moon: Variant = load("res://scripts/depot6/depot6_moon_patches.gd")
	var here := d.player.global_position
	var best := Vector3.INF
	for ix in range(-30, 31):
		for iz in range(-30, 31):
			var p := here + Vector3(ix * 0.5, 0.0, iz * 0.5)
			if moon.at(p + Vector3.UP * 0.2) > 0.6 and (best == Vector3.INF or p.distance_to(here) < best.distance_to(here)) and d._fits(p):
				best = p
	if best != Vector3.INF:
		await d.go(best, 0.3)
		await d.aim(g.global_position + Vector3.UP * 1.2)
		await d.wait(1.0)
		log.note("in a moon patch, crouched: %s" % _bars())
	await d.press(KEY_C)
	await d.wait(0.3)
	# he may have caught you already, during the sneak or in the moon patch: then there is nothing left to show him
	var cuffs: Node = d.player.get_node("Cuffs")
	if cuffs.get("cuffed") or cuffs.get("grabbed"):
		log.note("he caught me while sneaking")
	else:
		# let him notice: stand up, torch on, in front of him
		await d.jump_to(_in_sight(g) + Vector3.UP * 0.05, "in front of the guard, to be noticed")
		await d.press(KEY_F)
		var t := 0
		while String(brain.get("state")) != "chase" and t < 600:
			var ang2 := d._angles_to(g.global_position + Vector3.UP * 1.3)
			d.steer(ang2.x, ang2.y)
			await physics_frame
			t += 1
		if String(brain.get("state")) != "chase":
			await _mark("strażnik nie zauważył gracza stojącego przed nim z latarką (stan %s)" % brain.get("state"))
		log.note("noticed: state %s after %.1f s standing in front with the torch (on: %s), %s" % [brain.get("state"), t / 60.0, (d.player.get_node("Head/Camera3D/Flashlight") as Node3D).visible, _bars()])
		# run for it
		await d.turn(d.player.rotation_degrees.y + 180, -5, 0.5)
		var p0 := d.player.global_position
		await d.hold([KEY_W, KEY_SHIFT], 3.0)
		log.note("ran 3 s: %.1f m, guard %.1f m behind, %s" % [p0.distance_to(d.player.global_position), g.global_position.distance_to(d.player.global_position), _bars()])
	for i in 2400:
		if cuffs.get("cuffed"):
			break
		var ang3 := d._angles_to(g.global_position + Vector3.UP * 1.4)
		d.steer(ang3.x, ang3.y)
		if i == 1500:
			log.note("he has not come for 25 s: walking up to him")
		d.key(KEY_W, i > 1500 and g.global_position.distance_to(d.player.global_position) > 1.0)
		await physics_frame
	d.key(KEY_W, false)
	if not cuffs.get("cuffed"):
		await _mark("strażnik nie zakuł w 40 s (stan %s)" % brain.get("state"))
		log.shortcut("cuffed by call, the guard did not do it")
		cuffs.call("put_on")
	await d.wait(7.0)
	_state("cuffed")
	_done(cuffs.get("cuffed"), "gracz nie jest skuty")

	_step("cuffs")
	_guards_off(true)
	var edge: Node3D = null
	for props in get_nodes_in_group("cuff_props"):
		var n: int = (props.get("data") as Dictionary).get("edges", []).size()
		for i in n:
			var e: Node3D = props.call("edge_node", i)
			if edge == null or e.global_position.distance_to(d.player.global_position) < edge.global_position.distance_to(d.player.global_position):
				edge = e
	var spot := d.find_it(edge)
	if spot == null and edge != null:
		for s in d.place.find_children("Spot", "Area3D", true, false):
			if (s as Node3D).global_position.distance_to(edge.global_position) < 1.0:
				spot = s
	log.note("nearest sharp edge is %.0f m away" % edge.global_position.distance_to(d.player.global_position))
	if spot != null and await d.approach(spot, 1.1):
		log.note("edge prompt: '%s'" % spot.get("prompt_text"))
		await d.press(KEY_E)
		await d.wait(1.0)
		if cuffs.get("rubbing") == null:
			await _mark("E przy pniaku nie zaczęło przecierania")
			log.shortcut("rubbing started by call, [E] did not start it")
			cuffs.call("start_rub", edge)
		var strokes := 0
		while cuffs.get("cuffed") and strokes < 80:
			# press as the link drops into the groove, as the bar tells the player to
			var rub: Node = cuffs.get("rubbing")
			if rub == null:
				break
			while cuffs.get("rubbing") != null and not (rub.call("on_beat") and int(floor(rub.get("time") / rub.call("beat"))) != int(rub.get("_used_beat"))):
				await physics_frame
			await d.press(KEY_A if strokes % 2 == 0 else KEY_D)
			strokes += 1
		log.note("cuffs off after %d strokes: %s" % [strokes, not cuffs.get("cuffed")])
	else:
		await _mark("nie doszedłem do ostrej krawędzi")
	var free: bool = not cuffs.get("cuffed")
	if not free:
		log.shortcut("cuffs taken off by call")
		cuffs.call("take_off")
	await d.wait(1.0)
	# Since #1117 what a guard takes is gone for good (no crate to get it back from): collect again before the ride home.
	var again := await _wanted()
	log.note("after the cuffs: picked %d things again, %.1f kg" % [again, gs.bag_weight()])
	_state("before the ride home")
	await _go_home("cuffs")
	_done(free and again > 0 and _at_home(), "po kajdankach: wolny=%s, podniesione=%d, w domu=%s" % [free, again, _at_home()])

func _at_home() -> bool:
	return d.place.scene_file_path.ends_with("plots.tscn")

func _go_home(from: String) -> void:
	var bike := _n("BikeDoor/Interactable") as Area3D
	var scene := current_scene
	if await d.approach(bike, 1.6):
		log.note("way out says '%s'" % bike.get("prompt_text"))
		await d.press(KEY_E)
	else:
		await _mark("brak [E] przy rowerze; wracam na skróty")
		log.shortcut("the bike's 'used' signal sent by script, no [E] on it")
		bike.emit_signal("used")
	for i in 600:
		if current_scene != scene and current_scene != null:
			break
		await physics_frame
	log.skip(20)
	await d.attach(3.0)
	_state("home after " + from)
	log.note("note on arrival: " + String(root.get_node("Places").get("last_note")))

# ---- 3. at home ----

# The arrow keys walk the shelves; on the sack, E empties it.
func _stash_bag(view: Node) -> void:
	for i in 30:
		if String(view.get("walk").get("focused")) == "bag":
			break
		await d.press(KEY_RIGHT)
		await d.wait(0.1)
	log.note("stash: the light is on '%s'" % view.get("walk").get("focused"))
	await d.press(KEY_E)
	await d.wait(3.0)

func _seg_home() -> void:
	_step("unload")
	if await _open("Stash", 1.6):
		var stash := _n("Stash")
		await d.wait(2.5)
		var view: Node = stash.get("view")
		var before: int = (gs.state["bag"] as Array).size()
		var pieces := _pieces()
		if view != null:
			await _stash_bag(view)
		if before > 0 and (gs.state["bag"] as Array).size() == before:
			await _mark("kliknięcie w torbę nie rozpakowało jej")
			log.shortcut("bag unloaded by call, E on the sack did not")
			stash.call("unload")
		if before == 0 or _pieces() != pieces + before:
			await _mark("szafa: z %d rzeczy w torbie na półki trafiło %d" % [before, _pieces() - pieces])
		await d.wait(2.0)
		await _leave_screen("szafa")
	_state("unloaded")
	_done((gs.state["bag"] as Array).is_empty(), "torba nie jest pusta po rozpakowaniu")

	_step("process")
	var had := var_to_str([gs.state["metals"], gs.state["inventory"]])
	await _strip()
	await _stove()
	await _anvil()
	_state("processed")
	_done(had != var_to_str([gs.state["metals"], gs.state["inventory"]]), "stół, piec i kowadło nic nie przerobiły")

	_step("sleep")
	var rested := false
	if await _open("Bed", 1.4):
		var bed := _n("Bed")
		await d.wait(2.0)
		var view2: Node = bed.get("_view")
		var day0: int = gs.state["day"]
		var min0: float = gs.state["minutes"]
		# the clock also ticks by itself: a sleep must cover all the way to the morning hour
		var morning := float(int(GameData.load_data("cellar")["BED"]["morningHour"]) * 60)
		await d.click_control(view2.get("screen"), "morning")
		await d.wait(6.0)
		log.note("slept: day %d %.0f -> day %d %.0f min" % [day0, min0, gs.state["day"], gs.state["minutes"]])
		var passed := int(gs.state["day"]) * 1440.0 + float(gs.state["minutes"]) - (day0 * 1440.0 + min0)
		# you wake at the morning hour (the clock ticks on a little while the screen fades)
		rested = passed >= 1.0 and float(gs.state["minutes"]) >= morning - 1.0 and float(gs.state["minutes"]) <= morning + 30.0
		if paused:
			await _leave_screen("łóżko")
	_state("slept")
	_done(rested, "sen do rana nie skończył się o porannej godzinie (zegar: %.0f min)" % float(gs.state["minutes"]))

func _strip() -> void:
	if not await _open("StripBench"):
		return
	var bench := _n("StripBench")
	await d.wait(2.0)
	var had: bool = _proc().has_cables(gs)
	var before := var_to_str(gs.state["inventory"])
	var kg0 := _metal_kg()
	var done := 0
	for cable in 2:
		var g: Node = bench.get("_game")
		if g == null or not is_instance_valid(g):
			break
		# The knife is the mouse pointer on a drawn bench; here its own function is fed (the hand is not the test).
		log.shortcut("strip bench: the knife is fed by calling the game (held, set_pointer), no mouse")
		g.set_process_input(false)
		g.held = true
		for i in 900:
			if not is_instance_valid(g) or g.ended:
				break
			var along: float = (g.knife_x - g.X0) / (g.X1 - g.X0)
			var depth: float = clampf(g.centre(along) + 0.04 * sin(i * 0.11), 0.0, 1.0)
			g.set_pointer(g.X0 + (g.X1 - g.X0) * minf(1.0, along + 0.15), g.Y_MIN + depth * (g.Y_MAX - g.Y_MIN))
			await physics_frame
		done += 1
		await d.wait(2.0)
	if done == 0:
		log.note("strip bench: no cable to strip (message on screen)")
	await d.wait(1.0)
	if paused:
		await _leave_screen("stół do izolacji")
	if had and (done == 0 or before == var_to_str(gs.state["inventory"])):
		await _mark("stół do izolacji: są kable, a nic nie odizolował")
	elif had and _metal_kg() <= kg0:
		await _mark("stół do izolacji: kabel zniknął, a metalu nie przybyło (%.1f -> %.1f kg)" % [kg0, _metal_kg()])

func _stove() -> void:
	if not await _open("Stove"):
		return
	var stove := _n("Stove")
	var had: bool = _proc().has_cables(gs)
	var kg0 := _metal_kg()
	var t := 0.0
	await d.wait(2.0)
	while stove.get("burning") and t < 60.0:
		await d.wait(1.0)
		t += 1.0
	log.note("stove: burned %.0f s, no screen, you stand and wait or walk off" % (t + 2.0))
	await d.wait(2.0)
	if had and _proc().has_cables(gs):
		await _mark("piec: nie spalił kabli")
	elif had and _metal_kg() <= kg0:
		await _mark("piec: kable spalone, a metalu nie przybyło (%.1f -> %.1f kg)" % [kg0, _metal_kg()])

func _anvil() -> void:
	if not await _open("ScrapStation"):
		return
	var station := _n("ScrapStation")
	await d.wait(1.5)
	var scrap: int = _proc().scrap_options(gs).size()
	var metals := var_to_str(gs.state["metals"])
	if scrap > 0 and station.get("_game") == null:
		await _mark("kowadło: jest złom, a [E] nie zaczęło roboty")
	for round_n in 3:
		var g: Node = station.get("_game")
		if g == null or not is_instance_valid(g) or (g.options as Array).is_empty():
			break
		var view: Control = g.get("_view")
		var at := _option_point(view)
		if at == Vector2.INF:
			await _mark("kowadło: nie ma czego kliknąć na ekranie")
			log.shortcut("anvil: first pile pressed by call, not found on screen")
			g.press(0)
		else:
			d.mouse(at)
			await d.tick(10)
			d.mouse(at, 1)
		for i in 1200:
			await physics_frame
			if not is_instance_valid(g) or g.phase != "pick":
				break
		if at != Vector2.INF:
			d.mouse(at, 0)
		if is_instance_valid(g) and g.phase == "pick" and var_to_str(gs.state["metals"]) == metals:
			await _mark("kowadło: kliknięcie w złom nic nie zrobiło")
		if not is_instance_valid(g) or g.phase == "pick":
			break
		for i in 1800:
			await physics_frame
			if not is_instance_valid(g) or g.phase == "pick":
				break
		await d.wait(1.0)
	if station.get("_game") == null:
		log.note("anvil: no scrap to work")
	elif station.get("_game") != null:
		await _leave_screen("kowadło")
	await d.wait(1.0)
	if scrap > 0 and metals == var_to_str(gs.state["metals"]):
		await _mark("kowadło: nic nie przerobiło")

# All sorted metal at home, in kg.
func _metal_kg() -> float:
	var kg := 0.0
	for id: String in (gs.state["metals"] as Dictionary):
		kg += float(gs.state["metals"][id])
	return kg

func _proc() -> GDScript:
	return load("res://scripts/cellar_processing.gd")

# Where on the screen the anvil's first choice lies, found by asking the view what is under each point.
func _option_point(view: Control) -> Vector2:
	if view == null:
		return Vector2.INF
	for y in range(20, 100, 3):
		for x in range(2, 100, 3):
			var p := Vector2(x / 100.0, y / 100.0)
			if view.option_at(p) == 0:
				return view.get_global_transform() * (p * view.size)
	return Vector2.INF

# ---- 4. buying and selling ----

func _phone(digit: int, what: String) -> Node:
	if not await _open("Phone"):
		return null
	var phone := _n("Phone")
	await d.wait(2.0)
	await d.press(KEY_1 + digit)
	for i in 900:
		var s: Node = phone.get(what) if what != "" else null
		if s != null and s.get("is_open"):
			await d.wait(1.5)
			return s
		await physics_frame
		if what == "" and i > 360:
			break
	if what != "":
		await _mark("telefon: numer %d nie otworzył %s" % [digit + 1, what])
		return null
	return phone.get("view")

func _seg_day() -> void:
	_step("market")
	_state("before the market")
	var calls := 0
	var yard: Node = await _phone(0, "scrapyard")
	if yard != null:
		calls += 1
		var money: int = gs.state["money"]
		# What the game's own price list offers for the lot, asked before the click: the money must rise by exactly that.
		var market: GDScript = load("res://scripts/market_logic.gd")
		var expected := 0
		for id: String in (gs.state["metals"] as Dictionary):
			expected += int(market.value_of(gs, id, float(gs.state["metals"][id])))
		await d.click_bench(yard.get("view"), "all")
		await d.wait(3.0)
		if int(gs.state["money"]) == money and not (gs.state["metals"] as Dictionary).is_empty():
			await _mark("skup: klik w 'wszystko' nie sprzedał")
			log.shortcut("scrapyard: sold by call")
			yard.call("sell_everything")
		log.note("scrapyard paid %d rub" % (int(gs.state["money"]) - money))
		if expected <= 0 or int(gs.state["money"]) - money != expected or not (gs.state["metals"] as Dictionary).is_empty():
			await _mark("skup: zapłacił %d rub, cennik dawał %d, zostało metali: %s" % [int(gs.state["money"]) - money, expected, gs.state["metals"]])
		await _leave_screen("skup")
	var lomb: Node = await _phone(1, "lombard")
	if lomb != null:
		calls += 1
		var money2: int = gs.state["money"]
		for e: Dictionary in load("res://scripts/lombard_logic.gd").valuables(gs):
			var before_sale: int = gs.state["money"]
			var held: int = gs.count_item(String(e["item"]))
			await d.click_bench(lomb.get("view"), String(e["item"]))
			await d.wait(1.5)
			if int(gs.state["money"]) <= before_sale or gs.count_item(String(e["item"])) != held - 1:
				await _mark("lombard: klik w '%s' nie sprzedał" % e["item"])
		log.note("pawnshop paid %d rub for valuables" % (int(gs.state["money"]) - money2))
		await _leave_screen("lombard")
	var shop: Node = await _phone(4, "shop")
	if shop != null:
		calls += 1
		for id: String in ["bandage", "sausage", "hacksaw"]:
			var money3: int = gs.state["money"]
			var kiosk: GDScript = load("res://scripts/shop_logic.gd")
			var can_buy: bool = kiosk.stock(gs, id) > 0 and money3 >= kiosk.price(id)
			await d.click_bench(shop.get("view"), id)
			await d.wait(0.5)
			if can_buy and money3 - int(gs.state["money"]) != int(kiosk.price(id)):
				await _mark("kiosk: klik w '%s' nie sprzedał, choć stać" % id)
			log.note("kiosk: clicked %s, paid %d rub (had %d)" % [id, money3 - int(gs.state["money"]), money3])
			await d.wait(2.0)
		await _leave_screen("kiosk")
	var talk: Node = await _phone(5, "")
	if talk != null:
		calls += 1
		await d.wait(5.0)
		var money4: int = gs.state["money"]
		await d.press(KEY_E)
		await d.wait(4.0)
		log.note("Kuźmicz: first offer taken for %d rub (money left %s)" % [money4 - int(gs.state["money"]), gs.state["money"]])
		await _leave_screen("Kuźmicz")
	_state("after the market")
	_done(calls == 4, "nie wszystkie telefony otworzyły swój ekran (%d z 4)" % calls)

	_step("shed")
	var it := _it("Build")
	var seen: bool = await d.approach(it, 2.2)
	if seen:
		log.note("shed says '%s'" % it.get("prompt_text"))
		var money5: int = gs.state["money"]
		await d.press(KEY_E)
		await d.wait(3.0)
		log.note("shed: paid %d rub" % (money5 - int(gs.state["money"])))
		if paused:
			await _leave_screen("tablica szopy")
		await d.wait(2.0)
	_done(seen, "szopa: brak podpowiedzi [E]")

# ---- 5. the PGR ----

func _seg_raid2() -> void:
	_step("pgr")
	await _wardrobe(["bandage", "sausage"])
	_state("before PGR")
	if not await _travel("kolkhoz"):
		await _mark("BLOCKED: PGR niedostępny z mapy; przenoszę (przygotowany stan)")
		await _force_place("kolkhoz", "pgr")
		log.steps.back()["ok"] = false
	var watch := _n("Guards")
	for i in 900:
		if watch == null or not (watch.get("dogs") as Array).is_empty():
			break
		await physics_frame
	await d.press(KEY_F)
	await d.sweep(100.0, 4.0)
	_guards_off(true)
	for spot: Array in [["B_cowshed_a", "obora"], ["B_workshop", "warsztat z kanałem"]]:
		var b := _n(spot[0]) as Node3D
		var aimed := b.global_position
		if not await d.go(aimed, 4.0):
			log.note("could not walk into %s (%s)" % [spot[1], aimed.snapped(Vector3.ONE * 0.1)])
		await d.sweep(150.0, 5.0)
		await _pickups(2, 0.0, 14.0)
	# a throw to distract: hold G with what the bag has (a stone or a sausage)
	_guards_off(false)
	var bag: Array = gs.state["bag"]
	log.note("bag before the throw: %s" % [bag])
	if not bag.has("sausage") and not bag.has("stone"):
		var stones := d.place.find_children("*", "Area3D", true, false).filter(func(a: Node) -> bool: return String(a.get("prompt_text")).containsn("kamie"))
		if stones.is_empty():
			log.note("no stone to pick up on the PGR and no sausage bought")
		else:
			await d.use(stones[0], 1.2)
	var ammo := _throwables()
	await d.hold([KEY_G], 1.2)
	await d.wait(2.5)
	log.note("throw: throwable things in the bag %d -> %d" % [ammo, _throwables()])
	if ammo == 0 or _throwables() != ammo - 1:
		await _mark("rzut (G): z torby nic nie ubyło (%d -> %d)" % [ammo, _throwables()])
	# a bite, then the bandage
	var dogs: Array = [] if watch == null else watch.get("dogs")
	if not dogs.is_empty():
		var body: Node3D = dogs[0].get("model")
		if body != null:
			var at := body.global_position
			log.note("dog at %.0f m" % at.distance_to(d.player.global_position))
			await d.go(at, 2.5, false, -0.2, 1)
			var hurt0: Dictionary = (gs.state.get("health", {}) as Dictionary).duplicate()
			for i in 900:
				var ang := d._angles_to(body.global_position + Vector3.UP * 0.3)
				d.steer(ang.x, ang.y)
				await physics_frame
			log.note("15 s by the dog: health %s -> %s" % [hurt0, gs.state.get("health")])
	else:
		log.note("no dog came to the PGR this night")
	_guards_off(true)
	var health: Dictionary = gs.state.get("health", {})
	if float(health.get("legs", 100.0)) >= 100.0 and float(health.get("arms", 100.0)) >= 100.0:
		log.shortcut("not bitten: a leg wound asked for by call, to show the bandage")
		d.player.get("health").call("hurt", "legs", 40.0) if d.player.get("health").has_method("hurt") else null
	if not (gs.state["bag"] as Array).has("bandage"):
		log.note("no bandage in the bag (bought ones lie in the stash, not in the bag)")
	var hp0 := _hp()
	var rolls: int = (gs.state["bag"] as Array).count("bandage")
	await d.press(KEY_H)
	await d.wait(6.0)
	log.note("bandage: hp %.0f -> %.0f, bandages in the bag %d -> %d" % [hp0, _hp(), rolls, (gs.state["bag"] as Array).count("bandage")])
	if _hp() <= hp0 or (gs.state["bag"] as Array).count("bandage") != rolls - 1:
		await _mark("H nie opatrzył: zdrowie %.0f -> %.0f, bandaży w torbie %d" % [hp0, _hp(), rolls])
	await _go_home("pgr")
	_done(_at_home(), "nie wrócił do domu z PGR")

# ---- 6. the car park ----

func _seg_raid3() -> void:
	_step("carpark")
	if (gs.state["bag"] as Array).size() > 0:
		await _wardrobe(["bag"])
	if (gs.state["tools"] as Array).is_empty():
		log.shortcut("prepared save: the run could not pay for a tool, a hacksaw is put into it")
		gs.state["tools"] = ["hacksaw"]
		gs.save_game()
	_state("before the car park")
	if not await _travel("carpark"):
		await _mark("BLOCKED: parking niedostępny z mapy; przenoszę")
		await _force_place("carpark", "carpark")
		log.steps.back()["ok"] = false
	await d.press(KEY_F)
	await d.sweep(100.0, 4.0)
	_guards_off(false)
	var watch := _n("Guards")
	for i in 120:
		await physics_frame
	await d.sweep(120.0, 3.0)
	log.note("watchman: %s" % ("none" if watch == null else "present"))
	_guards_off(true)
	var cars := d.place.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Cat_"))
	cars.sort_custom(func(a: Node3D, b: Node3D) -> bool: return d.find_it(a).global_position.distance_to(d.player.global_position) < d.find_it(b).global_position.distance_to(d.player.global_position))
	var cuts := 0
	for n in 2:
		var car: Node3D = cars[n]
		var it := d.find_it(car)
		if await d.approach(it, 1.0):
			log.note("car %d says '%s'" % [n + 1, it.get("prompt_text")])
			var held: int = (gs.state["bag"] as Array).count("catalytic_converter")
			await d.press(KEY_E)
			await d.wait(2.5)
			log.note("under the car: state %s" % car.get("state"))
			d.key(KEY_E, true)
			var t := 0.0
			while t < 40.0 and not car.get("cut_done"):
				await d.wait(1.0)
				t += 1.0
			d.key(KEY_E, false)
			await d.wait(2.0)
			cuts += 1 if car.get("cut_done") else 0
			if not car.get("cut_done"):
				await _mark("auto %d: nie udało się odciąć katalizatora" % (n + 1))
			if (gs.state["bag"] as Array).count("catalytic_converter") != held + 1:
				await _mark("auto %d: katalizator nie trafił do torby" % (n + 1))
			log.note("cut done: %s after %.0f s of holding E, state %s, bag %.1f kg" % [car.get("cut_done"), t, car.get("state"), gs.bag_weight()])
			if String(car.get("state")) != "idle":
				await d.esc()
				await d.wait(1.5)
			if n == 0:   # crouch and try to get under a car on foot
				await d.press(KEY_C)
				var p0 := d.player.global_position
				var toward: Vector3 = car.global_position - p0
				await d.walk_to(Vector3(p0.x + toward.x * 1.2, p0.y, p0.z + toward.z * 1.2), 0.2, 2.5)
				log.note("crouch-walk at the car: moved %.2f m of %.2f m to its middle (no crawl)" % [d.player.global_position.distance_to(p0), Vector2(toward.x, toward.z).length()])
				await d.press(KEY_C)
		else:
			await _mark("auto: brak podpowiedzi")
	_state("after the cut")
	await _go_home("carpark")
	_done(cuts > 0 and _at_home(), "parking: wycięte %d, w domu=%s" % [cuts, _at_home()])

# ---- after: the anvil, the pawnshop ----

func _seg_after() -> void:
	_step("after")
	if (gs.state["bag"] as Array).size() > 0:
		if await _open("Stash", 1.6):
			await d.wait(2.0)
			var pieces := _pieces()
			var carried: int = (gs.state["bag"] as Array).size()
			await _stash_bag(_n("Stash").get("view"))
			if not (gs.state["bag"] as Array).is_empty() or _pieces() != pieces + carried:
				await _mark("szafa: torba (%d szt.) nie trafiła na półki (%d -> %d)" % [carried, pieces, _pieces()])
			await _leave_screen("szafa")
	_state("converter at home")
	var lomb: Node = await _phone(1, "lombard")
	if lomb != null:
		var money: int = gs.state["money"]
		var cats: int = gs.count_item("catalytic_converter")
		if cats < 2:   # the two cut at the car park
			await _mark("w domu jest %d katalizatorów zamiast 2" % cats)
		if cats > 0:
			await d.click_bench(lomb.get("view"), "catalytic_converter")
			await d.wait(2.0)
			if int(gs.state["money"]) <= money or gs.count_item("catalytic_converter") != cats - 1:
				await _mark("lombard: klik w katalizator nie sprzedał")
		log.note("pawnshop: a converter for %d rub" % (int(gs.state["money"]) - money))
		await _leave_screen("lombard")
	await _anvil()
	_state("after anvil")
	_done(lomb != null, "lombard się nie otworzył")

# ---- 7. the elevator and the ending ----

func _board() -> Node:
	if not await _open("ElevatorSite", 3.0):
		return null
	await d.wait(3.0)
	return _n("ElevatorSite").get("panel")

func _seg_finale() -> void:
	_step("elevator")
	_state("before the elevator")
	if float((gs.state["metals"] as Dictionary).get("steel", 0.0)) < 50.0:
		log.shortcut("prepared save: steel raised to 50 kg for the stage-1 delivery (the run had %.1f)" % float((gs.state["metals"] as Dictionary).get("steel", 0.0)))
		gs.state["metals"]["steel"] = 50.0
	var panel: Node = await _board()
	var steel0 := float(gs.state["metals"]["steel"])
	if panel != null:
		await d.click_bench(panel.get("view"), "steel")
		await d.wait(5.0)
		if paused:
			await _leave_screen("tablica windy")
		await d.sweep(40.0, 6.0, 0.2)
	_state("stage 1 given")
	_done(float(gs.state["metals"].get("steel", 0.0)) < steel0, "tablica windy nie przyjęła stali")

	_step("ending")
	log.shortcut("prepared save: stages 1-5 marked done, everything for the last stage put in, the tower set to it by call")
	var stages: Array = load("res://scripts/elevator_logic.gd").stages()
	gs.state["elevator"] = {"stage": stages.size() - 1, "donated": {}}
	for k: String in (stages.back()["needs"] as Dictionary):
		if k == "money":
			gs.state["money"] = int(stages.back()["needs"][k])
		else:
			gs.state["metals"][k] = float(stages.back()["needs"][k])
	gs.save_game()
	_n("ElevatorSite").call("set_stage", stages.size() - 1)
	await d.wait(2.0)
	panel = await _board()
	if panel != null:
		for k: String in (stages.back()["needs"] as Dictionary):
			if panel.get("view") != null:
				await d.click_bench(panel.get("view"), k)
				await d.wait(1.5)
		await d.wait(5.0)
		if paused:
			await _leave_screen("tablica windy")
		await d.wait(8.0)
	_state("tower built")
	var lever: Area3D = null
	for n in d.place.find_children("*", "Area3D", true, false):
		if n.has_signal("used") and n.get("enabled") and (String(n.get_path()).containsn("lever") or String(n.get("prompt_text")).containsn("dźwig")):
			lever = n
	if lever == null:
		await _mark("nie ma dźwigni po ukończeniu wieży")
		_done(false, "nie ma dźwigni po ukończeniu wieży")
		return
	var over := false
	if await d.use(lever, 1.5, 3.0):
		log.note("lever pulled: '%s'" % lever.get("prompt_text") if is_instance_valid(lever) else "lever pulled")
		log.skip(60)
		# The film (#867) ends under the lean-to and you play on: wait for it to come and to go, watching it to the end.
		var film := false
		for i in 240:
			await d.wait(1.0)
			var running: bool = d.place.has_node("Ending")
			film = film or running
			if film and not running:
				over = true
				break
		_state("after the ending")
		await d.attach(2.0)
		await d.sweep(120.0, 6.0)
	_done(over, "po dźwigni film końcowy nie przyszedł albo się nie skończył")
