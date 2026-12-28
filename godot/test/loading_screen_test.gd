# The loading screen between places (#1172, loading_screen.gd).
#   godot --headless --path godot -s res://test/loading_screen_test.gd
# Prints "LOADING SCREEN OK" (exit 0) or "LOADING SCREEN FAILED: n" (exit 1).
extends SceneTree

const Travel := preload("res://scripts/travel.gd")
const GameData := preload("res://scripts/game_data.gd")

var _bad := 0
var _places: Node
var _screen: Node
var _gs: Node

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

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _space(pressed: bool, echo := false) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = pressed
	e.echo = echo
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _in(scene_name: String) -> bool:
	return current_scene != null and current_scene.scene_file_path.get_file().get_basename() == scene_name

func _run() -> void:
	await process_frame
	_places = root.get_node("Places")
	_places.autostart = false
	await _frames(10)  # the launch scene (cellar.tscn here) finishes waking before we take it away
	_screen = _places.loading
	_check(not _screen.waits, "headless must not wait for Space unless asked")
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_tips_fit()
	_screen.waits = true
	await _trip()
	await _home()
	await _room()
	await _left_out()
	print("LOADING SCREEN OK" if _bad == 0 else "LOADING SCREEN FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# Map trip to the car park: a raid place, so its clock can be watched.
func _trip() -> void:
	await _places.go("plots", "", false)
	_check(not _screen.up, "no screen without a fade (launch)")
	var owner := current_scene
	Travel.go(owner, root.get_node("Net").raid.place_info("carpark"), 0.05, 0.05)
	if not await _until(func() -> bool: return _screen.up, "trip: screen"):
		return
	_check(String(_screen._title.get_meta("text")).contains("Parking · Droga: "), "title: %s" % _screen._title.get_meta("text"))
	_check(_screen._status.text == "Wczytywanie...", "status while loading: %s" % _screen._status.text)
	_check(_screen._tip.text != "", "no tip")
	_space(true)  # too early, and then held
	if not await _until(func() -> bool: return _screen.offering, "trip: Space offered"):
		return
	_space(true, true)
	await _frames(20)
	_check(_screen.offering and _screen.up, "an early or held Space started the game")
	_space(false)
	_check(_in("carpark") and paused and _places.fading, "waiting: scene, pause, fading")
	_check(_screen._status.text == "[Spacja] Zaczynamy", "status when ready: %s" % _screen._status.text)
	var run := current_scene.get_node("RaidRun")
	var left := float(run.get("remaining"))
	var minutes := float(_gs.state["minutes"])
	for i in 60:
		await physics_frame
		await process_frame
	_check(float(run.get("remaining")) == left, "the raid clock moved: %f -> %f" % [left, run.get("remaining")])
	_check(float(_gs.state["minutes"]) == minutes, "the world clock moved")
	var first: String = _screen._tip.text
	_screen.next_tip()
	_check(_screen._tip.text != first, "the same tip twice in a row")
	var player := current_scene.get_node("Player") as CharacterBody3D
	var y := player.global_position.y
	_space(true)
	await _until(func() -> bool: return not _places.fading, "trip: start")
	_check(not _screen.up and not paused, "screen gone and world running")
	_check(player.is_physics_processing() and player.is_processing_input(), "player not active")
	var top := y
	for i in 30:
		await physics_frame
		top = maxf(top, player.global_position.y)
	_check(top - y < 0.05 and player.velocity.y <= 0.01, "the starting Space made him jump: %.3f m" % (top - y))
	_space(false)

# The way home, with a picture that is not there and a note waiting.
func _home() -> void:
	_screen.art_dir = "res://materials/loading/nothing_here/"
	_places.last_note = ""
	_places.pending_note = "Przywiozłeś: nic"
	_places.go_home()
	if not await _until(func() -> bool: return _screen.offering, "home: Space offered"):
		return
	_check(_screen._picture.texture == null, "a picture from nowhere")
	_check(not String(_screen._title.get_meta("text")).contains("Droga"), "go_home is not a map trip")
	_check(_in("plots") and paused and _places.last_note == "", "the note came behind the screen")
	_space(true)
	await _until(func() -> bool: return not _places.fading, "home: start")
	_space(false)
	_check(_places.last_note == "Przywiozłeś: nic", "no note after the screen")
	_screen.art_dir = "res://materials/loading/"

# A room open: nothing pauses, and it leaves by itself.
func _room() -> void:
	var net := root.get_node("Net")
	for child: Node in net.get_children():
		child.set_process(false)  # "online" with nobody there: nothing must be sent
	net.online = true
	_places.go_home()
	if await _until(func() -> bool: return _screen.offering, "room: offered"):
		_check(not paused, "a room was paused")
		var t0 := Time.get_ticks_msec()
		var minutes := float(_gs.state["minutes"])
		await _until(func() -> bool: return not _places.fading, "room: leaves by itself")
		var took := (Time.get_ticks_msec() - t0) / 1000.0
		var want := float(GameData.load_data("loading")["roomSeconds"])
		print("room: left after %.1f s (roomSeconds %.0f)" % [took, want])
		_check(took > want * 0.8 and took < want + 4.0, "room time %.1f" % took)
		_check(float(_gs.state["minutes"]) > minutes, "the world stood still in a room")
		var player := current_scene.get_node("Player")
		_check(player.is_physics_processing() and player.is_processing_input() and not _screen.up, "player not active after the room screen")
	# a second move while the picture waits is not lost
	_places.go_home()
	if await _until(func() -> bool: return _screen.offering, "room: offered again"):
		var before := current_scene.get_instance_id()
		_places.go_home()
		await _until(func() -> bool: return _screen.offering and current_scene.get_instance_id() != before, "room: the next move")
		await _until(func() -> bool: return not _places.fading, "room: done")
	net.online = false

func _left_out() -> void:
	await _places.go("cellar")
	_check(not _screen.up and not paused and _in("cellar"), "the cellar got a screen")

# Every tip on a 1280x720 window, and every place on the map that has a scene has its own.
func _tips_fit() -> void:
	var cfg := GameData.load_data("loading")
	for p: Dictionary in GameData.load_data("travel_places")["places"]:
		if p.get("scene") != null:
			_check(_screen.wants(p["scene"]) and not (cfg["places"].get(p["scene"], []) as Array).is_empty(), "no tips for %s" % p["scene"])
	_screen._build()
	var words: Node = _screen._words
	words.fit(Vector2(1280, 720), true)
	var pic: Vector2i = words.pic
	var all: Array = (cfg["tips"] as Array).duplicate()
	for id: String in cfg["places"]:
		all.append_array(cfg["places"][id])
	var longest := 0
	var highest := float(pic.y)
	_screen._title.set_meta("text", "Zajezdnia (noc) · Droga: 104 min")
	_screen._status.set_meta("text", "[Spacja] Zaczynamy")
	for raw: String in all:
		var text: String = _screen.tip_text(raw)
		longest = maxi(longest, text.length())
		_screen._tip.set_meta("text", text)
		_screen._lay()
		for l: Label in [_screen._title, _screen._tip, _screen._status]:
			var r := Rect2(l.position, l.size)
			_check(r.position.x >= 0 and r.end.x <= pic.x and r.end.y <= pic.y, "off screen %s: %s" % [r, l.text])
			highest = minf(highest, r.position.y)
		_check(not text.contains("{") and text.length() <= 110, "key or length (%d): %s" % [text.length(), text])
		_check(_screen._tip.text.count("\n") <= 1, "more than two lines: %s" % text)
		_check(_screen._tip.position.y >= _screen._title.position.y + _screen._title.size.y, "tip over the name: %s" % text)
	# the words keep off the frame of junk, on a wide, a normal and a narrow window
	for win: Vector2 in [Vector2(2560, 1080), Vector2(1920, 1080), Vector2(1280, 720), Vector2(1024, 768)]:
		words.fit(win, true)
		_screen._lay()
		var rim: float = _screen._frame.reach(win)
		for l: Label in [_screen._title, _screen._tip, _screen._status]:
			var at: Vector2 = l.position * words.scale
			var end: Vector2 = (l.position + l.size) * words.scale
			_check(at.x >= rim * 0.85 and end.x <= win.x - rim * 0.85 and end.y <= win.y - rim + 1.0, "on the frame at %s: %s %s: %s" % [win, at, end, l.text])
	words.fit(Vector2(1280, 720), true)
	print("tips %d, longest %d, picture %s, words from y %.0f (%.0f%% from the bottom)" % [all.size(), longest, pic, highest, 100.0 * (pic.y - highest) / pic.y])
