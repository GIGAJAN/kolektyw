# Headless test, in both title views (menu.json "titleView": the stairwell, and the sample at the allotment gate, #1049), of the credits on the notice board and of "start a new game?" asked with the cellar key (#673).
# Credits: no paper sheet, every line of data/credits.json stands on a paper, the view slides down the board, Esc walks back.
# Key: with a save it only asks; hanging it back (Esc, Enter, a click) leaves the save as it was; taking it to the padlock wipes the
# save and starts on the allotments; without a save it starts at once; a guest cannot pick it.
#   godot --headless --path godot -s res://test/title_board_key.gd
# Prints "TITLE BOARD KEY OK" (exit 0) or "TITLE BOARD KEY FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Board := preload("res://scripts/title_board.gd")
const SAVE := "user://save.json"
const ASIDE := "user://save.json.board_key_test"
const MARK := 4321.0

var _failed := false
var _menu: Node
var _gs: Node
var _s: Control   # the stairwell
var _w: Node      # its world_screen.gd

func _initialize() -> void:
	root.get_node("Places").autostart = false
	_run()

func _check(ok: bool, reason: String) -> void:
	if not ok:
		print("TITLE BOARD KEY FAIL: %s" % reason)
		_failed = true

func _run() -> void:
	await process_frame
	# The player's own save is only put aside, never lost
	var had := FileAccess.file_exists(SAVE)
	if had:
		DirAccess.rename_absolute(SAVE, ASIDE)
	_menu = root.get_node("Menu")
	_gs = root.get_node("GameState")
	for view: String in ["stairwell", "gate"]:
		print("  title view: %s" % view)
		_menu.get("_cfg")["titleView"] = view
		await _view_of(view)
		await _credits()
		await _key_asks()
		await _guest()
		await _confirm()
		await _no_save()
	DirAccess.remove_absolute(SAVE)
	if had:
		DirAccess.rename_absolute(ASIDE, SAVE)
	if not _failed:
		print("TITLE BOARD KEY OK")
	quit(1 if _failed else 0)

# The six things are on the picture, each picked where it is seen, and the arrows reach them all.
func _view_of(view: String) -> void:
	await _title()
	_check((_s.get("_set").get_script() as GDScript).resource_path.ends_with("title_gate.gd") == (view == "gate"), "%s: not this view" % view)
	var ids: Array = _s.ids()
	_check(ids.size() == 6, "%s: things are %s" % [view, str(ids)])
	var seen := [_s.neighbour("", Vector2.ZERO)]
	var i := 0
	while i < seen.size():
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var n: String = _s.neighbour(seen[i], d)
			if not seen.has(n):
				seen.append(n)
		i += 1
	_check(seen.size() == 6, "%s: arrows only reach %s" % [view, str(seen)])
	for id: String in ids:
		var p: Vector2 = _s.on_picture(id)
		_check(Rect2(Vector2.ZERO, Vector2(_s.vp.size)).grow(-8.0).has_point(p) and _s.pick_at(p) == id, "%s: '%s' cannot be pointed at (%s)" % [view, id, str(p)])
	_menu.call("_close")

func _title() -> void:
	_menu.call("open_title")
	await process_frame
	_s = _menu.get("_stair")
	_w = _s.screen
	_picture(Vector2i(768, 432))

func _picture(size: Vector2i) -> void:  # --headless has a tiny window: check the picture of a 1280 x 720 one
	_s.vp.size = size
	_w.place()

func _press(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e)

func _mouse(p: Vector2, click := false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = p / Vector2(_s.vp.size) * _s.size
	root.push_input(move)
	for down: bool in ([true, false] if click else []):
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = move.position
		root.push_input(e)

func _until(done: Callable, what: String) -> void:
	var t0 := Time.get_ticks_msec()
	while not done.call():
		if Time.get_ticks_msec() - t0 > 60000:  # only a guard against hanging; the allotments load slowly when tests run four at a time
			return _check(false, "waited too long: %s" % what)
		await process_frame

func _arrive() -> void:
	await _until(func() -> bool: return not _w.is_moving(), "the walk")
	_picture(Vector2i(768, 432))

func _no_paper(where: String) -> void:
	_check(_menu.get("_watch") == null, "%s: a sheet or scrap lies over the picture" % where)

func _ink(id: String) -> Label:
	return _w._ink._labels[id]

# Every text inside its paper, on whole pixels, legible: one size of letters for the same kind of line.
func _words_fit(where: String, in_picture: bool) -> void:
	for p: Dictionary in _w._plates:
		var r: Rect2 = _w._rect(p["at"], p["half"])
		var l := _ink(p["id"])
		_check(l.visible and l.position == l.position.round(), "%s: '%s' is not shown on whole pixels" % [where, l.text])
		_check(r.grow(1.5).encloses(Rect2(l.position, l.size)), "%s: '%s' sticks out of its place (%s in %s)" % [where, l.text, str(l.size), str(r.size)])
		if in_picture:
			_check(Rect2(Vector2.ZERO, Vector2(_s.vp.size)).encloses(Rect2(l.position, l.size)), "%s: '%s' is off the picture" % [where, l.text])

func _credits() -> void:
	await _title()
	var home: Vector3 = _s.camera.position
	_s.focus("credits")
	_s.activate()
	_check(_w.is_open() and _w.is_moving(), "picking the board does not start the walk")
	_no_paper("credits")
	await _arrive()
	_no_paper("credits, there")
	# Every line of the data, word for word but for the emoji
	var credits: Array = GameData.load_data("credits")["CREDITS"]
	var on: Array = _w._plates.map(func(p: Dictionary) -> String: return _ink(p["id"]).text.replace("\n", " "))
	var lines := 0
	for e: Dictionary in credits:
		for what: String in e:
			if e[what] is String:
				lines += 1
				_check(Board.clean(e[what]) in on, "not on the board: '%s'" % e[what])
	print("  %d lines of credits, %d texts on the board" % [lines, on.size()])
	_check(on.size() == lines + 1, "%d texts for %d lines and the tag" % [on.size(), lines])
	_check(Board.clean("🔦 Raider: a") == "Raider: a", "the emoji stay")
	# No two texts on top of each other, none off its paper
	var laid := Board.lay_out(credits)
	for a: Dictionary in laid:
		var paper: String = String(a["id"]).rstrip("0123456789")
		_check((Board.Art.PAPERS[paper] as Rect2).encloses(a["rect"]), "'%s' does not fit on its paper: %s" % [a["text"], str(a["rect"])])
		for b: Dictionary in laid:
			_check(a == b or not (a["rect"] as Rect2).intersects(b["rect"]), "'%s' lies on '%s'" % [a["text"], b["text"]])
	# Everything can be read: some place of the view shows it whole; also in other windows
	for size: Vector2i in [Vector2i(768, 432), Vector2i(1152, 648), Vector2i(1920, 1080), Vector2i(614, 461), Vector2i(691, 432), Vector2i(1032, 432)]:
		_picture(size)
		_words_fit(str(size), false)
		var seen := {}
		for c: Dictionary in _w.controls:
			_w._walk_to(c["id"])
			_w._lean = _w._lean_to
			_w.place()
			for p: Dictionary in _w._plates:
				if Rect2(Vector2.ZERO, Vector2(size)).encloses(Rect2(_ink(p["id"]).position, _ink(p["id"]).size)):
					seen[p["id"]] = true
		_check(seen.size() == _w._plates.size(), "%s: only %d of %d texts can be brought into the picture" % [str(size), seen.size(), _w._plates.size()])
	_picture(Vector2i(768, 432))
	# Arrows reach every paper and the view slides; the mouse at the lower edge does the same
	_w._walk_to("people")
	_w._lean = _w._lean_to
	_w.place()
	var top: float = _s.camera.position.y
	var been := ["people"]
	var i := 0
	while i < been.size():
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var n: String = _w.neighbour(been[i], d)
			if not been.has(n):
				been.append(n)
		i += 1
	_check(been.size() == 6, "arrows only reach %s" % str(been))
	_press(KEY_DOWN)
	_check(_w.focused == "office", "down from the tenants gives '%s'" % _w.focused)
	await _until(func() -> bool: return _s.camera.position.y < top - 0.08, "the view sliding down")
	_mouse(Vector2(200, 40))
	await _until(func() -> bool: return _s.camera.position.y > top - 0.01, "the view sliding up after the mouse")
	_check(_w.focused == "people", "the mouse on the tenants gives '%s'" % _w.focused)
	# The tag and Esc walk back
	_mouse(_w.on_picture("back"), true)
	_check(not _w.is_open(), "the tag does not walk back")
	await _arrive()
	_check(_s.camera.position.is_equal_approx(home) and _s.active and not _menu.get("_in_sub"), "the stairwell is not back")
	_s.focus("credits")
	_s.activate()
	await _arrive()
	_press(KEY_ESCAPE)
	_check(not _w.is_open(), "Esc does not walk back from the board")
	await _arrive()
	_menu.call("_close")

func _save() -> String:
	_gs.reset_state()
	_gs.state["money"] = MARK
	_gs.save_game()
	return FileAccess.get_file_as_string(SAVE)

func _pick_key() -> void:
	await _title()
	_check(not _s.is_off("newGame"), "the key is off")
	_s.focus("newGame")
	_s.activate()
	_check(_w.is_open() and _menu.get("_mode") == "title", "with a save the key does not ask")
	_no_paper("the key")
	await _arrive()

func _key_asks() -> void:
	var before := _save()
	var same := func() -> bool: return FileAccess.file_exists(SAVE) and FileAccess.get_file_as_string(SAVE) == before
	for how: String in ["Esc", "Enter", "click"]:
		await _pick_key()
		_check(same.call(), "picking the key touches the save")
		_check(_w.focused == "hangBack", "the first answer is '%s', not the harmless one" % _w.focused)
		for size: Vector2i in [Vector2i(768, 432), Vector2i(1152, 648), Vector2i(1920, 1080), Vector2i(614, 461), Vector2i(691, 432), Vector2i(1032, 432)]:
			_picture(size)
			_words_fit("key " + str(size), true)
		_picture(Vector2i(768, 432))
		_check(_ink("question").text.replace("\n", " ") == _menu.get("_cfg")["texts"]["confirmNew"], "the tag says '%s'" % _ink("question").text)
		for id: String in ["hangBack", "confirmYes"]:
			_mouse(_w.on_picture(id))
			_check(_w.focused == id and _s._cap.text == _menu.get("_cfg")["buttons"][id] and _s._why.text != "", "pointing at %s gives '%s', '%s'" % [id, _w.focused, _s._cap.text])
		# Left and right go from one answer to the other
		_press(KEY_LEFT)
		_check(_w.focused == "hangBack", "left gives '%s'" % _w.focused)
		_press(KEY_RIGHT)
		_check(_w.focused == "confirmYes", "right gives '%s'" % _w.focused)
		_press(KEY_RIGHT)
		match how:
			"Esc": _press(KEY_ESCAPE)
			"Enter": _press(KEY_ENTER)
			"click": _mouse(_w.on_picture("hangBack"), true)
		_check(not _w.is_open(), "%s does not hang the key back" % how)
		await _arrive()
		_check(same.call() and _menu.get("_mode") == "title" and _gs.state["money"] == MARK, "%s: the save is not as it was" % how)
		_check(not _s.is_off("continue") and _s.focused in ["newGame", ""], "%s: the stairwell is not as it was" % how)
		_menu.call("_close")

func _guest() -> void:
	_gs.net_guest = true
	await _title()
	var got := []
	_s.picked.connect(func(id: String) -> void: got.append(id))
	_s.focus("newGame")
	_s.activate()
	_menu.call("_on_new")
	_menu.call("_start_new")
	_check(_s.is_off("newGame") and got.is_empty() and not _w.is_open() and _menu.get("_mode") == "title", "a guest can pick the key")
	_check(FileAccess.file_exists(SAVE) and _gs.state["money"] == MARK, "a guest wiped the save")
	_gs.net_guest = false
	_menu.call("_close")

func _started(how: String) -> void:
	var places := root.get_node("Places")
	await _until(func() -> bool: return _menu.get("_mode") == "", how + ": the game starting")
	_check(_menu.get("_stair") == null and not paused, how + ": the title is still there")
	await _until(func() -> bool: return not places.fading, how + ": home")
	_check(places.current == "plots" and _gs.state["money"] != MARK, how + ": not a new game at home")

func _confirm() -> void:
	_save()
	await _pick_key()
	_mouse(_w.on_picture("confirmYes"), true)
	_check(FileAccess.file_exists(SAVE), "the save is gone before the padlock is off")
	_press(KEY_ESCAPE)  # too late
	_check(_w.is_open(), "Esc still works with the key in the lock")
	await _started("yes")
	var now: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))  # not a text search: "4321" turns up in a seed or a float
	_check(now is Dictionary and now["money"] != MARK, "the old save survived: %s" % [now])

func _no_save() -> void:
	DirAccess.remove_absolute(SAVE)
	_gs.state["money"] = MARK
	await _title()
	_s.focus("newGame")
	_s.activate()
	_check(_menu.get("_mode") == "", "without a save the key does not start at once")
	await _started("no save")
