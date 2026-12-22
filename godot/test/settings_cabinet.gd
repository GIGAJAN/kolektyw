# Headless test of the settings inside the fuse cabinet (#671): picking the cabinet walks up to it (no paper sheet), mouse and
# keys change all four settings, the values are saved and survive a reload, Esc walks back to the six things of the stairwell.
# Its other parts (#672): the comfort box, and the list of keys inside the door (a new key, a key already taken, defaults).
#   godot --headless --path godot -s res://test/settings_cabinet.gd
# Prints "SETTINGS CABINET OK" (exit 0) or "SETTINGS CABINET FAIL: <reason>" (exit 1).
extends SceneTree

const WorldInk := preload("res://scripts/world_ink.gd")
const Controls := preload("res://scripts/controls.gd")
const Art := preload("res://scripts/title_cabinet_more_art.gd")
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
	await _parts_from_pause()
	Controls.reset()
	DirAccess.remove_absolute(FILE)
	if had:
		DirAccess.rename_absolute(ASIDE, FILE)
	_menu.call("_load_settings")
	_menu.call("_apply_settings")
	Controls.register(_setting("keys") as Dictionary)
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
	_check(_menu.get("_watch") == null or not _menu.get("_watch").words.visible, "%s: a sheet or scrap lies over the cabinet" % where)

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
	_all_in_place()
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
	await _comfort()
	await _keys()
	_no_paper("back in the cabinet")
	_key(KEY_ESCAPE)
	_check(not _w.is_open(), "Esc does not leave the cabinet")
	await _arrive(false)
	_check(_s.camera.position.is_equal_approx(home) and _s.active, "Esc does not bring the stairwell back")
	_s.vp.size = Vector2i(768, 432)
	_w.place()
	for id: String in _s.ids():
		_mouse(_s.on_picture(id))
		_check(_s.focused == id, "after Esc pointing at %s gives '%s'" % [id, _s.focused])

func _all_in_place() -> void:
	var frame := Rect2(Vector2.ZERO, Vector2(_s.vp.size))
	for c: Dictionary in _w.controls:
		var id: String = c["id"]
		var p: Vector2 = _w.on_picture(id)
		var plate: Rect2 = _w._rect(c["plate"]["at"], c["plate"]["half"])
		var ink: Label = _w._ink._labels[id]
		print("  %-14s at %s, label %s, words %s" % [id, str(p.round()), str(plate.size.round()), str(ink.size)])
		_check(_w.pick_at(p) == id, "pointing at %s picks '%s'" % [id, _w.pick_at(p)])
		_check(_w.pick_at(plate.get_center()) == id, "pointing at the label of %s picks '%s'" % [id, _w.pick_at(plate.get_center())])
		_check(frame.encloses(plate), "the label of %s is off the picture" % id)
		_check(ink.position == ink.position.round() and ink.visible, "the words of %s are not on whole pixels" % id)
	_words_fit()

func _words_fit() -> void:
	for p: Dictionary in _w._plates:
		var id: String = p["id"]
		var plate: Rect2 = _w._rect(p["at"], p["half"])
		var ink: Label = _w._ink._labels[id]
		var words := Rect2(ink.position, ink.size)
		if _w._ink._tails.has(id):
			var tail: Label = _w._ink._tails[id]
			_check(tail.position.x == words.end.x, "%s: the key does not follow its dots" % id)
			words = words.merge(Rect2(tail.position, tail.size))
		_check(Rect2(Vector2.ZERO, Vector2(_s.vp.size)).encloses(plate), "%s is off the picture at %s" % [id, str(_s.vp.size)])
		_check(plate.grow(0.5).encloses(words), "the words of %s stick out of their label at %s" % [id, str(_s.vp.size)])

func _shapes() -> void:  # other windows: 1080p, 4:3, an old laptop, retro off
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(614, 461), Vector2i(691, 432), Vector2i(1032, 432)]:
		_s.vp.size = size
		_w.place()
		_words_fit()
	_picture()

func _open(id: String) -> void:  # picks a thing of the cabinet that leads to another part of it
	var from: Vector3 = _s.camera.position
	_w.focus(id)
	_w.activate(id)
	_check(_w.is_open() and _w.is_moving() and _w.k == 1.0, "%s does not turn the view" % id)
	_no_paper(id)
	await _arrive(true)
	_picture()
	_check(_s.active and _s.camera.position.distance_to(from) > 0.3, "%s is not another place" % id)

func _esc_to_cabinet(id: String) -> void:
	_key(KEY_ESCAPE)
	_check(_w.is_open() and not _w.control("volume").is_empty(), "Esc from %s does not go to the cabinet" % id)
	await _arrive(true)
	_picture()
	_check(_w.focused == id, "back from %s the torch is on '%s'" % [id, _w.focused])

func _comfort() -> void:
	await _open("comfort")
	_check(_w.controls.size() == 8, "%d comfort controls" % _w.controls.size())
	_all_in_place()
	_shapes()
	for id: String in ["headBob", "fov"]:
		var c: Dictionary = _w.control(id)
		for part: float in [0.25, 0.75]:
			var want := lerpf(c["min"], c["max"], part)
			_mouse(_w.track_point(id, lerpf(c["min"], c["max"], 0.5)), MOUSE_BUTTON_LEFT)
			_mouse(_w.track_point(id, want))
			_mouse(_w.track_point(id, want), MOUSE_BUTTON_LEFT, false)
			print("  drag %s to %.1f -> %.1f" % [id, want, _setting(id)])
			_check(absf(_setting(id) - want) <= float(c["step"]) + 0.001, "dragging %s to %.1f gives %.1f" % [id, want, _setting(id)])
			_check(is_equal_approx(_on_disk(id), _setting(id)), "%s is not saved" % id)
		_key(KEY_LEFT)
		_check(_setting(id) < lerpf(c["min"], c["max"], 0.75) + 0.001, "left does not turn %s down" % id)
	var wide := roundi(rad_to_deg(2.0 * atan(tan(deg_to_rad(_setting("fov")) * 0.5) * 16.0 / 9.0)))  # shown as the width angle (#824)
	_check(_s._cap.text == "Pole widzenia (°): %d" % wide, "the caption says '%s'" % _s._cap.text)
	_check(is_equal_approx(Engine.get_meta("fov"), _setting("fov")) and is_equal_approx(Engine.get_meta("bob_scale"), _setting("headBob") / 100.0), "the dials do not reach the player")
	for a: Array in [["tilt", "tilt_on"], ["sprintFov", "sprint_fov_on"], ["landDip", "dip_on"], ["dot", "center_dot"]]:
		var was: bool = _setting(a[0])
		_mouse(_w.on_picture(a[0]), MOUSE_BUTTON_LEFT)
		_mouse(_w.on_picture(a[0]), MOUSE_BUTTON_LEFT, false)
		_check(_setting(a[0]) == not was and _on_disk(a[0]) == not was and Engine.get_meta(a[1]) == not was, "a click does not flip %s" % a[0])
	var full: bool = _setting("fullscreen")
	_mouse(_w.on_picture("fullscreen"), MOUSE_BUTTON_LEFT)
	_mouse(_w.on_picture("fullscreen"), MOUSE_BUTTON_LEFT, false)
	_check(_setting("fullscreen") == not full and _on_disk("fullscreen") == not full, "a click does not flip fullscreen")
	var before: Dictionary = (_menu.get("_settings") as Dictionary).duplicate(true)
	_menu.call("_load_settings")
	_check(_menu.get("_settings") == before, "the comfort settings do not survive a reload")
	await _esc_to_cabinet("comfort")

func _line(id: String) -> String:
	return _w._ink._labels[id].text + _w._ink._tails[id].text

func _keys() -> void:
	await _open("keys")
	_check(_w.controls.size() == Controls.defs().size() + Controls.fixed().size() + 2, "%d lines" % _w.controls.size())
	# The rules printed on the paper belong to these groups
	for i in Controls.groups().size():
		var g: String = Controls.groups()[i]
		var n: int = (Controls.defs() + Controls.fixed()).filter(func(d: Dictionary) -> bool: return d["group"] == g).size()
		_check(Art.GROUPS[i] == n, "the paper is printed for %d lines of %s, there are %d: change GROUPS and bake" % [Art.GROUPS[i], g, n])
	_all_in_place()
	for d: Dictionary in Controls.defs():
		_check(_line(d["id"]).begins_with(d["label"] + " ") and _line(d["id"]).ends_with(" " + Controls.label(d["id"])), "the line says '%s'" % _line(d["id"]))
		_w.focus(d["id"])  # what it does stands below
		_words_fit()
	_shapes()
	# A free key, picked with the mouse; the arrows and Enter do not walk about while a line waits
	_mouse(_w.on_picture("torch_toggle"), MOUSE_BUTTON_LEFT)
	_check(_w.waiting == "torch_toggle" and _line("torch_toggle").ends_with(" ?"), "a click does not wait for a key")
	_mouse(_w.on_picture("throw"))
	_check(_w.focused == "torch_toggle", "the torch wanders off while a line waits")
	_key(KEY_UP)
	_check(_w.waiting == "" and _w.focused == "torch_toggle" and Controls.key_of("torch_toggle") == KEY_UP, "an arrow is not taken as the new key")
	_check(_line("torch_toggle").ends_with(" Up"), "the line says '%s'" % _line("torch_toggle"))
	_check(int(_on_disk("keys")["torch_toggle"]) == KEY_UP, "the new key is not saved")
	# Esc gives up and stays on the list
	_key(KEY_ENTER)
	_check(_w.waiting == "torch_toggle", "Enter does not wait for a key")
	_key(KEY_ESCAPE)
	_check(_w.waiting == "" and Controls.key_of("torch_toggle") == KEY_UP and not _w.control("reset").is_empty(), "Esc does not only give up")
	# A key already taken: they swap, and the paper says so in red
	_key(KEY_ENTER)
	_key(KEY_E)
	_check(Controls.key_of("torch_toggle") == KEY_E and Controls.key_of("interact") == KEY_UP, "a taken key does not swap")
	_check(_line("torch_toggle").ends_with(" E") and _line("interact").ends_with(" Up"), "the swap is not on the paper")
	var note: Label = _w._ink._labels["remark"]
	_check(note.text.replace("\n", " ").contains(Controls.action_label("interact")) and note.get_theme_color("font_color") == Palette.EYE_VEIN, "no red note about the swap: '%s'" % note.text)
	_words_fit()
	# A new start of the game: the same keys
	_menu.call("_load_settings")
	Controls.register(_setting("keys") as Dictionary)
	_check(Controls.key_of("torch_toggle") == KEY_E and Controls.key_of("interact") == KEY_UP, "the keys do not survive a reload")
	# The longest names of keys still fit
	for k: Key in [KEY_BRACKETLEFT, KEY_KP_SUBTRACT, KEY_BACKSPACE, KEY_PAGEDOWN, KEY_CAPSLOCK]:
		_w.focus("exit_markers")
		_key(KEY_ENTER)
		_key(k)
		_check(_line("exit_markers").begins_with("Pokaż wyjazdy (trzymaj) "), "the line says '%s'" % _line("exit_markers"))
		_words_fit()
	# The stamp
	_mouse(_w.on_picture("reset"), MOUSE_BUTTON_LEFT)
	_check(Controls.overrides().is_empty() and (_on_disk("keys") as Dictionary).is_empty(), "the stamp does not bring the defaults back")
	_check(_line("torch_toggle").ends_with(" F") and _line("interact").ends_with(" E"), "the paper does not show the defaults")
	await _esc_to_cabinet("keys")

func _parts_from_pause() -> void:  # Klawiszologia has its own entry in the pause: Esc goes back there, through the cabinet if you came through it
	_menu.call("open_pause")
	_menu.call("_keys_screen")
	await process_frame
	_s = _menu.get("_stair")
	_w = _s.screen
	_check(_w.k == 1.0 and not _w.control("reset").is_empty(), "from the pause the list of keys is not there at once")
	_no_paper("keys from the pause")
	_key(KEY_ESCAPE)
	_check(_menu.get("_stair") == null and _menu.get("_mode") == "pause", "Esc from the keys does not go back to the pause")
	_menu.call("_settings_screen")
	await process_frame
	_s = _menu.get("_stair")
	_w = _s.screen
	for id: String in ["comfort", "keys"]:
		await _open(id)
		await _esc_to_cabinet(id)
	_key(KEY_ESCAPE)
	_check(_menu.get("_stair") == null and _menu.get("_mode") == "pause", "Esc from the cabinet does not go back to the pause")
	_menu.call("_close")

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
	_check(_menu.get("_watch").view.is_up(), "the pause menu is empty after the cabinet")
	_menu.call("_close")
