# Headless test of the settings inside the fuse cabinet (#671): picking the cabinet walks up to it (no paper sheet), mouse and
# keys change all four settings, the values are saved and survive a reload, Esc walks back to the six things of the stairwell.
#   godot --headless --path godot -s res://test/settings_cabinet.gd
# Prints "SETTINGS CABINET OK" (exit 0) or "SETTINGS CABINET FAIL: <reason>" (exit 1).
extends SceneTree

const WorldInk := preload("res://scripts/world_ink.gd")
const FILE := "user://settings.json"
const ASIDE := "user://settings.json.cabinet_test"

var _failed := false
var _menu: Node
var _s: Control   # the stairwell
var _w: Node      # its world_screen.gd

func _initialize() -> void:
	root.get_node("Places").autostart = false
	_run()

func _fail(reason: String) -> void:
	print("SETTINGS CABINET FAIL: %s" % reason)
	_failed = true

func _check(ok: bool, reason: String) -> void:
	if not ok:
		_fail(reason)

func _run() -> void:
	await process_frame
	# The player's own settings are only put aside, never lost
	var had := FileAccess.file_exists(FILE)
	if had:
		DirAccess.rename_absolute(FILE, ASIDE)
	_menu = root.get_node("Menu")
	_menu.call("_load_settings")
	await _from_title()
	await _from_pause()
	DirAccess.remove_absolute(FILE)
	if had:
		DirAccess.rename_absolute(ASIDE, FILE)
	_menu.call("_load_settings")
	_menu.call("_apply_settings")
	if not _failed:
		print("SETTINGS CABINET OK")
	quit(1 if _failed else 0)

func _setting(id: String) -> Variant:
	return (_menu.get("_settings") as Dictionary)[id]

func _on_disk(id: String) -> Variant:
	return (JSON.parse_string(FileAccess.get_file_as_string(FILE)) as Dictionary)[id]

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e)

func _mouse(p: Vector2, button := MOUSE_BUTTON_NONE, down := true) -> void:
	var e: InputEventMouse
	if button == MOUSE_BUTTON_NONE:
		e = InputEventMouseMotion.new()
	else:
		e = InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
	e.position = p / Vector2(_s.vp.size) * _s.size
	root.push_input(e)

func _arrive(open: bool) -> void:
	var t0 := Time.get_ticks_msec()
	while _w.is_moving() and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	_check(_w.k == (1.0 if open else 0.0), "the walk %s stopped at %.2f" % ["in" if open else "out", _w.k])

func _no_paper(where: String) -> void:
	_check((_menu.get("_box") as Control).get_child_count() == 0, "%s: a sheet or scrap lies over the cabinet" % where)

func _picture() -> void:  # --headless has a tiny window: check the picture of a 1280 x 720 one
	_s.vp.size = Vector2i(768, 432)
	_w.place()

func _from_title() -> void:
	_menu.call("open_title")
	await process_frame
	_s = _menu.get("_stair")
	_w = _s.screen
	_s.vp.size = Vector2i(768, 432)
	var home: Vector3 = _s.camera.position
	_s.focus("settings")
	_s.activate()
	_check(_w.is_open() and _w.is_moving(), "picking the cabinet does not start the walk")
	_no_paper("title")
	await _arrive(true)
	_picture()
	_check(_s.camera.position.distance_to(home) > 1.0, "the camera did not walk")
	_check(_s.active, "the cabinet does not listen")
	var frame := Rect2(Vector2.ZERO, Vector2(_s.vp.size))
	_check(_w.controls.size() == 7, "%d controls" % _w.controls.size())
	for c: Dictionary in _w.controls:
		var id: String = c["id"]
		var p: Vector2 = _w.on_picture(id)
		var plate: Rect2 = _w._rect(c["plate"]["at"], c["plate"]["half"])
		var ink: Label = _w._ink._labels[id]
		print("  %-8s at %s, label %s, words %s" % [id, str(p.round()), str(plate.size.round()), str(ink.size)])
		_check(_w.pick_at(p) == id, "pointing at %s picks '%s'" % [id, _w.pick_at(p)])
		_check(_w.pick_at(plate.get_center()) == id, "pointing at the label of %s picks '%s'" % [id, _w.pick_at(plate.get_center())])
		_check(frame.encloses(plate), "the label of %s is off the picture" % id)
		_check(plate.grow(0.5).encloses(Rect2(ink.position, ink.size)), "the words of %s stick out of their label" % id)
		_check(ink.position == ink.position.round() and ink.visible, "the words of %s are not on whole pixels" % id)
	_check(WorldInk.wrap_words("Odwróć oś Y myszy", 10) == "Odwróć oś\nY myszy", "words are broken wrong")
	_check(WorldInk.wrap_words("Odwróć oś Y myszy", 14) == "Odwróć oś\nY myszy", "lines are not evened out")
	_shapes()
	_by_mouse()
	_by_keys()
	# A new start of the game reads the same values back
	var before: Dictionary = (_menu.get("_settings") as Dictionary).duplicate(true)
	_menu.call("_load_settings")
	for id: String in ["volume", "mouse", "invertY", "retro"]:
		_check(_setting(id) == before[id], "%s does not survive a reload" % id)
	# Wygoda opens over the cabinet and comes back to it
	_w.focus("comfort")
	_w.activate("comfort")
	_check(not _s.active and (_menu.get("_box") as Control).get_child_count() > 0, "Wygoda did not open")
	_menu.call("_settings_screen")
	_check(_s.active and _w.k == 1.0 and _w.focused == "comfort", "Wygoda does not come back to the cabinet")
	await process_frame
	_no_paper("back from Wygoda")
	_key(KEY_ESCAPE)
	_check(not _w.is_open(), "Esc does not leave the cabinet")
	await _arrive(false)
	_check(_s.camera.position.is_equal_approx(home) and _s.active, "Esc does not bring the stairwell back")
	_s.vp.size = Vector2i(768, 432)
	_w.place()
	for id: String in _s.ids():
		_mouse(_s.on_picture(id))
		_check(_s.focused == id, "after Esc pointing at %s gives '%s'" % [id, _s.focused])

func _shapes() -> void:  # other windows: 1080p, 4:3, an old laptop, retro off
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(614, 461), Vector2i(691, 432), Vector2i(1032, 432)]:
		_s.vp.size = size
		_w.place()
		for c: Dictionary in _w.controls:
			var plate: Rect2 = _w._rect(c["plate"]["at"], c["plate"]["half"])
			var ink: Label = _w._ink._labels[c["id"]]
			_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(plate) and plate.grow(0.5).encloses(Rect2(ink.position, ink.size)), "%s does not fit at %s" % [c["id"], str(size)])
	_picture()

func _by_mouse() -> void:
	for id: String in ["volume", "mouse"]:
		var c: Dictionary = _w.control(id)
		for part: float in [0.25, 0.75]:
			var want := lerpf(c["min"], c["max"], part)
			_mouse(_w.track_point(id, lerpf(c["min"], c["max"], 0.5)), MOUSE_BUTTON_LEFT)
			_mouse(_w.track_point(id, want))
			_mouse(_w.track_point(id, want), MOUSE_BUTTON_LEFT, false)
			_mouse(_w.track_point(id, c["min"]))  # let go: no longer dragging
			print("  drag %s to %.2f -> %.2f" % [id, want, _setting(id)])
			_check(absf(_setting(id) - want) <= float(c["step"]) + 0.001, "dragging %s to %.2f gives %.2f" % [id, want, _setting(id)])
			_check(is_equal_approx(_on_disk(id), _setting(id)), "%s is not saved" % id)
		var v: float = _setting(id)
		_mouse(_w.track_point(id, v), MOUSE_BUTTON_WHEEL_UP)
		_check(is_equal_approx(_setting(id), v + float(c["step"])), "the wheel does not turn %s" % id)
	for id: String in ["invertY", "retro"]:
		var was: bool = _setting(id)
		_mouse(_w.on_picture(id), MOUSE_BUTTON_LEFT)
		_mouse(_w.on_picture(id), MOUSE_BUTTON_LEFT, false)
		_picture()
		_check(_setting(id) == not was and _on_disk(id) == not was, "a click does not flip %s" % id)
	_check(Engine.get_meta("retro_on") == _setting("retro"), "the retro switch is not applied at once")

func _by_keys() -> void:
	_w.focus("")
	_key(KEY_DOWN)
	_check(_w.focused == "volume", "the first arrow gives '%s'" % _w.focused)
	for c: Dictionary in _w.controls.duplicate():
		var id: String = c["id"]
		_check(_w.focused == id, "down should reach %s, not '%s'" % [id, _w.focused])
		if c["kind"] == "dial":
			var v: float = _setting(id)
			_key(KEY_LEFT)
			_check(is_equal_approx(_setting(id), v - float(c["step"])), "left does not turn %s down" % id)
			for i in 40:
				_key(KEY_RIGHT)
			_check(is_equal_approx(_setting(id), c["max"]), "%s passes its end: %s" % [id, str(_setting(id))])
			_check(_s._cap.text.begins_with(c["label"] + ": "), "the caption says '%s'" % _s._cap.text)
		elif c["kind"] == "toggle":
			_key(KEY_RIGHT)
			_check(_setting(id) == true, "right does not switch %s on" % id)
			_key(KEY_ENTER)
			_check(_setting(id) == false and _on_disk(id) == false, "Enter does not flip %s" % id)
		_picture()
		_key(KEY_DOWN)

func _from_pause() -> void:
	_menu.call("open_pause")
	_menu.call("_settings_screen")
	await process_frame
	_s = _menu.get("_stair")
	_check(_s != null and _s.screen.k == 1.0, "from the pause the cabinet is not there at once")
	_no_paper("pause")
	_key(KEY_ESCAPE)
	_check(_menu.get("_stair") == null and _menu.get("_mode") == "pause", "Esc does not go back to the pause")
	_check((_menu.get("_box") as Control).get_child_count() > 0, "the pause menu is empty after the cabinet")
	_menu.call("_close")
