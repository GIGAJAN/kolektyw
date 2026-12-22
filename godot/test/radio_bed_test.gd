# Headless test of the radio and the bed used as things (#681): no sheet, no system font, no button over the picture; the radio's
# knobs do what the old sheet did (on = the sweep, the whole bulletin can be heard, off = silence); the clock's hands show the
# game's time; all three sleeps can be picked by mouse and by keys and do exactly what apply() does; Esc and E give you back.
#   godot --headless --path godot -s res://test/radio_bed_test.gd
# Prints "RADIO BED OK" (exit 0) or "RADIO BED FAIL: <reason>" (exit 1).
extends SceneTree

const Clock := preload("res://scripts/world_clock.gd")
const SETS := [preload("res://scripts/radio_set_art.gd"), preload("res://scripts/bed_clock_art.gd")]

var _failed := false
var _gs: Node
var _place: Node
var _player: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "cellar"
	_run()

func _check(ok: bool, reason: String) -> void:
	if not ok:
		print("RADIO BED FAIL: %s" % reason)
		_failed = true

func _run() -> void:
	await process_frame
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_player = _place.get_node("Player")
	for i in 4:
		await process_frame
	root.size = Vector2i(1280, 720)
	_pictures()
	await _radio()
	await _hands()
	await _bed()
	if not _failed:
		print("RADIO BED OK")
	quit(1 if _failed else 0)

func _pictures() -> void:  # the baked picture = what the painter paints today
	for art: GDScript in SETS:
		for n: String in art.NAMES:
			var baked := (load(art.DIR + n + ".png") as Texture2D).get_image()
			baked.clear_mipmaps()
			baked.convert(Image.FORMAT_RGBA8)
			var fresh: Image = art.paint(n)
			var off := 0
			if baked.get_size() == fresh.get_size():
				for y in range(0, fresh.get_height(), 7):
					for x in range(0, fresh.get_width(), 5):
						var c := fresh.get_pixel(x, y)
						var b := baked.get_pixel(x, y)
						if c.a > 0.5 and maxf(absf(c.r - b.r), maxf(absf(c.g - b.g), absf(c.b - b.b))) > 0.02:
							off += 1
			_check(baked.get_size() == fresh.get_size() and off == 0, "%s%s.png is not a fresh bake (%d pixels differ)" % [art.DIR, n, off])

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e)

func _mouse(p: Vector2, click := false) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	root.push_input(m, true)
	if click:
		for down: bool in [true, false]:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = down
			b.position = p
			root.push_input(b, true)

func _wheel(p: Vector2, up: bool) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	b.pressed = true
	b.position = p
	root.push_input(b, true)

func _walk(station: Node, open: bool) -> void:
	var view: Node = station.get("_view")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000:
		if open and view.screen != null and view.screen.k >= 1.0:
			break
		if not open and view.screen == null:
			break
		await process_frame
	_check((view.screen != null) == open, "%s: the walk %s did not end" % [station.name, "in" if open else "out"])

func _nothing_over(station: Node) -> void:
	for n in station.find_children("*", "", true, false):
		_check(not (n is BaseButton or n is Container or n is Panel or n is ColorRect), "%s: an overlay is back: %s" % [station.name, n.get_path()])
		if n is Control:
			_check(not (n as Control).get_theme_font("font") is SystemFont, "%s: a system font is back" % station.name)

func _back(station: Node, code: Key) -> void:
	_key(code)
	_check(not station.is_open, "%s: the key %s does not step back" % [station.name, OS.get_keycode_string(code)])
	await _walk(station, false)
	_check(not paused, "%s: the game stays paused" % station.name)
	_check(root.get_camera_3d() == _player.get_node("Head/Camera3D"), "%s: you did not get your eyes back" % station.name)

# ---- the radio ----

func _radio() -> void:
	var r := _place.get_node("Radio")
	var sound: AudioStreamPlayer3D = r.get("_player")
	_gs.state["heat"] = 95.0   # adds the militia's warning: three items
	_gs.state["news"] = {"active": [{"id": "chile_strike", "left": 3, "days": 3, "real": true}, {"id": "militia_crackdown", "left": 2, "days": 3, "real": true}], "today": {"kind": "event", "id": "chile_strike"}}
	r.open()
	_check(paused and r.is_open and r.is_on and sound.playing, "E does not switch the radio on with its sweep")
	await _walk(r, true)
	_nothing_over(r)
	var s: Node = r.get("_view").screen
	var frame := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for c: Dictionary in s.controls:
		_check(frame.has_point(s.on_picture(c["id"])), "the %s is off the picture" % c["id"])
		_check(s.pick_at(s.on_picture(c["id"])) == c["id"], "pointing at the %s picks '%s'" % [c["id"], s.pick_at(s.on_picture(c["id"]))])
	# Every item of the old sheet is somewhere on the scale, by keys
	var parts: Array = []
	var marks: int = r.get("_set").marks
	s.focus("scale")
	for i in marks:
		_check(r.tuned == i, "the right arrow left the needle at %d, not %d" % [r.tuned, i])
		if r.heard() != "":
			parts.append(r.heard())
			var said := String(r.get("_view").caption.lines[1].text).replace("\n", " ")
			_check(said == String(r.heard()).replace("\n", " "), "the words are not what is tuned: %s" % said)
		_key(KEY_RIGHT)
	_check(r.tuned == marks - 1, "the needle ran off the scale")
	_check(parts.size() == 3 and "\n\n".join(parts) == r.shown_text, "the scale does not hold the whole bulletin: %d parts" % parts.size())
	# The same by mouse: a place on the glass, the wheel on the knob
	_mouse(s.track_point("scale", 1), true)
	_check(r.tuned == 1, "a click on the second mark tuned to %d" % r.tuned)
	_wheel(s.on_picture("knob"), true)
	_check(r.tuned == 2, "the wheel on the knob tuned to %d" % r.tuned)
	_mouse(s.track_point("knob", 0), true)
	_check(r.tuned == 0, "turning the knob back tuned to %d" % r.tuned)
	for i in 90:
		await process_frame
	var set: Node = r.get("_set")
	_check(absf(set.get("_needle").position.x - set.needle_x(0)) < 0.002, "the needle does not follow")
	# The switch: off = quiet and dark, on = the sweep again
	_mouse(s.on_picture("power"), true)
	_check(not r.is_on and not sound.playing and r.heard() == "", "the switch does not switch it off")
	_key(KEY_ENTER)
	_check(r.is_on and sound.playing, "Enter does not switch it on again")
	await _back(r, KEY_ESCAPE)
	_check(not r.is_on and not sound.playing, "the radio plays on after you left")
	r.open()
	await _walk(r, true)
	await _back(r, KEY_E)
	_gs.state["heat"] = 0.0

# ---- the bed ----

func _hands() -> void:
	var bed := _place.get_node("Bed")
	for m: float in [0.0, 61.0, 435.0, 725.0, 1080.0, 1439.0]:
		_gs.state["minutes"] = m
		await process_frame
		var now := float(_gs.state["minutes"])
		var got: Vector2 = bed.get_node("BedClock").reads()
		var want := Vector2(fposmod(now / 60.0, 12.0), fposmod(now, 60.0))
		print("  %s -> hands %.2f h %.1f min" % [Clock.time_text(now), got.x, got.y])
		_check(absf(angle_difference(got.x / 12.0 * TAU, want.x / 12.0 * TAU)) < 0.02 and absf(angle_difference(got.y / 60.0 * TAU, want.y / 60.0 * TAU)) < 0.12, "the clock shows %s at %s" % [got, Clock.time_text(now)])

func _at(minutes: float) -> void:
	_gs.state["minutes"] = minutes
	_gs.state["day"] = 1
	_gs.state["heat"] = 40.0
	_gs.state["news"] = {"active": [], "today": null}

func _result() -> Array:
	return [int(_gs.state["day"]), roundi(float(_gs.state["minutes"])), roundi(float(_gs.state["heat"]))]

func _bed() -> void:
	var bed := _place.get_node("Bed")
	var alarm := {"morning": 7.0, "evening": 8.0}
	for start: float in [600.0, 1295.0]:
		for id: String in ["morning", "evening", "short"]:
			_at(start)
			bed.apply(id)
			var want := _result()
			var words: String = bed.last_text
			for by: String in ["mouse", "keys"]:
				_at(start)
				paused = true   # as in the game: the clock must not move on the walk
				bed.open()
				await _walk(bed, true)
				_nothing_over(bed)
				_at(start)
				var s: Node = bed.get("_view").screen
				if by == "mouse":
					_mouse(s.on_picture(id))
				else:
					for i in ["morning", "evening", "short"].find(id):
						_key(KEY_DOWN)
				_check(s.focused == id, "%s: %s is not reached (%s)" % [by, id, s.focused])
				if alarm.has(id):
					_check(absf(bed.get_node("BedClock").alarm_reads() - alarm[id]) < 0.01, "the alarm hand is not on %s" % id)
				_check(bed.get_node("BedClock").get("_flame").visible == (id == "short"), "the candle is wrong for %s" % id)
				var woken: String = Clock.time_text(want[1])
				_check(("Pobudka o %s" % woken) in String(bed.get("_view").caption.lines[1].text).replace("\n", " "), "the words do not say you wake at %s" % woken)
				if by == "mouse":
					_mouse(s.on_picture(id), true)
				else:
					_key(KEY_ENTER)
				_check(_result() == want and bed.last_text == words, "%s, %s from %s: %s, not %s" % [by, id, Clock.time_text(start), _result(), want])
				_check(not bed.is_open and not bed.busy and not paused and bed.get("_view").screen == null, "you did not get up after %s" % id)
			print("  from %s, %s: day %d, %s, heat %d" % [Clock.time_text(start), id, want[0], Clock.time_text(want[1]), want[2]])
	for code: Key in [KEY_ESCAPE, KEY_E]:
		_at(600.0)
		bed.open()
		await _walk(bed, true)
		await _back(bed, code)
		_check(int(_gs.state["day"]) == 1 and float(_gs.state["minutes"]) < 605.0, "stepping back slept")
