# Headless test of playing with friends at the mailboxes (#674), with a pretended network (tools/fake_net.gd) and once with the
# real one on this computer. No paper sheet; hosting shows the address; what is typed on the slip is exactly what Net.join() gets;
# one strip of paper for each player; every state can be seen on the slip; only the host can start; Esc walks back, the room stays.
#   godot --headless --path godot -s res://test/title_mailboxes.gd
# Prints "TITLE MAILBOXES OK" (exit 0) or "TITLE MAILBOXES FAIL: <reason>" (exit 1).
extends SceneTree

const FakeNet := preload("res://tools/fake_net.gd")
const NetLobby := preload("res://scripts/net_lobby.gd")
const SAVE := "user://save.json"
const ASIDE := "user://save.json.mailboxes_test"
const SIZES := [Vector2i(768, 432), Vector2i(1152, 648), Vector2i(1920, 1080), Vector2i(614, 461), Vector2i(691, 432), Vector2i(1032, 432)]

var _failed := false
var _menu: Node
var _net: Node
var _s: Control   # the stairwell
var _w: Node      # its world_screen.gd

func _initialize() -> void:
	root.get_node("Places").autostart = false
	_run()

func _check(ok: bool, reason: String) -> void:
	if not ok:
		print("TITLE MAILBOXES FAIL: %s" % reason)
		_failed = true

func _run() -> void:
	await process_frame
	var had := FileAccess.file_exists(SAVE)
	if had:
		DirAccess.rename_absolute(SAVE, ASIDE)
	_menu = root.get_node("Menu")
	_net = FakeNet.new()
	_menu.set("_lobby", NetLobby.new(_menu, _net))
	await _typing()
	await _states()
	await _players()
	await _pause()
	await _start()
	await _real()
	_net.free()
	DirAccess.remove_absolute(SAVE)
	if had:
		DirAccess.rename_absolute(ASIDE, SAVE)
	if not _failed:
		print("TITLE MAILBOXES OK")
	quit(1 if _failed else 0)

func _picture(size: Vector2i) -> void:  # --headless has a tiny window
	_s.vp.size = size
	_w.place()

func _walk_up() -> void:
	_menu.call("open_title")
	await process_frame
	_s = _menu.get("_stair")
	_w = _s.screen
	_picture(SIZES[0])
	_s.focus("friends")
	_s.activate()
	_check(_w.is_open() and _w.is_moving(), "picking the mailboxes does not start the walk")
	await _arrive()

func _arrive() -> void:
	var t0 := Time.get_ticks_msec()
	while _w.is_moving() and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	_check(not _w.is_moving(), "the walk never ends")
	_picture(SIZES[0])
	_check((_menu.get("_box") as Control).get_child_count() == 0, "a sheet or scrap lies over the picture")

func _key(code: Key, letter := "", ctrl := false) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		e.ctrl_pressed = ctrl
		if letter != "":
			e.unicode = letter.unicode_at(0)
		root.push_input(e)

func _type(text: String) -> void:
	for l in text:
		_key(OS.find_keycode_from_string(l.to_upper()), l)

func _mouse(id: String, click := false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = _w.on_picture(id) / Vector2(_s.vp.size) * _s.size
	root.push_input(move)
	for down: bool in ([true, false] if click else []):
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = move.position
		root.push_input(e)

func _ink(id: String) -> String:
	return (_w._ink._labels[id] as Label).text.replace("\n", " ") if _w._ink._labels.has(id) else "<none>"

func _has(id: String) -> bool:
	return not _w.control(id).is_empty()

func _mail() -> Node3D:
	return _s.get("_set").mail

func _strips() -> int:
	return _mail()._strips.filter(func(n: Node3D) -> bool: return n.visible).size()

# Every text on whole pixels, inside its paper and inside the picture, in every shape of window.
func _words_fit(where: String) -> void:
	for size: Vector2i in SIZES:
		_picture(size)
		for p: Dictionary in _w._plates:
			var l: Label = _w._ink._labels[p["id"]]
			var r: Rect2 = _w._rect(p["at"], p["half"])
			_check(l.visible and l.position == l.position.round(), "%s %s: '%s' is not on whole pixels" % [where, size, l.text])
			_check(r.grow(2.5).encloses(Rect2(l.position, l.size)), "%s %s: '%s' sticks out of its place (%s in %s)" % [where, size, l.text, l.size, r.size])
			_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(Rect2(l.position, l.size)), "%s %s: '%s' is off the picture" % [where, size, l.text])
	_picture(SIZES[0])

func _arrows_reach(where: String) -> void:
	var been := [_w.controls[0]["id"]]
	var i := 0
	while i < been.size():
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var n: String = _w.neighbour(been[i], d)
			if not been.has(n):
				been.append(n)
		i += 1
	_check(been.size() == _w.controls.size(), "%s: arrows only reach %s of %d" % [where, been, _w.controls.size()])

func _typing() -> void:
	await _walk_up()
	_words_fit("before anything")
	_arrows_reach("before anything")
	for id: String in ["host", "name", "addr", "join", "back"]:
		_mouse(id)
		_check(_w.focused == id and _s._cap.text != "", "pointing at %s gives '%s'" % [id, _w.focused])
	# The name: only up to its limit, letters of ours, rubbed out from the end
	_mouse("name")
	for i in 10:
		_key(KEY_BACKSPACE)
	_type("Wiesława Złomiarska")
	_check(_ink("name") == "Wiesława Złomi", "the strip says '%s'" % _ink("name"))
	for i in 6:
		_key(KEY_BACKSPACE)
	_check(_ink("name") == "Wiesława_", "after rubbing out the strip says '%s'" % _ink("name"))
	# The address, the pointer left on another thing: Enter must join, not press that thing
	_mouse("addr")
	_type("26.12")
	_check(_ink("addr") == "26.12_", "the slip says '%s'" % _ink("addr"))
	_mouse("host")
	_check(_w.focused == "host" and _ink("addr") == "26.12", "the pointer on the box: '%s', '%s'" % [_w.focused, _ink("addr")])
	_type("0.7.9x")
	_key(KEY_BACKSPACE)
	_check(_w.focused == "addr" and _net.calls.is_empty(), "typing does not bring the torch back to the slip")
	_key(KEY_ENTER)
	_check(_net.calls == [["join", "26.120.7.9", "Wiesława"]], "Enter asked the network for %s" % str(_net.calls))
	_check(_ink("says") == _net.text("joining") and _ink("addr") == "26.120.7.9" and not _has("join") and not _has("host"), "joining: the slip says '%s'" % _ink("says"))
	# The same with a click; an address with a port and capital letters stays as it was written
	_net.pretend("failed")
	_mouse("addr")
	for i in 30:
		_key(KEY_BACKSPACE)
	_type("Dom-7.example:24999")
	_net.calls.clear()
	_mouse("join", true)
	_check(_net.calls == [["join", "Dom-7.example:24999", "Wiesława"]], "a click asked the network for %s" % str(_net.calls))
	# Esc: back in the stairwell, nothing cut off
	_net.calls.clear()
	_key(KEY_ESCAPE)
	_check(not _w.is_open() and _net.calls.is_empty() and _net.status == "joining", "Esc does not simply walk back: %s" % str(_net.calls))
	await _arrive()
	_check(_s.active and _s.focused in ["friends", ""] and not _menu.get("_in_sub"), "the stairwell is not back")
	_menu.call("_close")

func _states() -> void:
	await _walk_up()
	_net.last_address = "26.120.7.9"
	for what: String in ["idle", "joining", "failed", "full", "hostGone", "badAddress"]:
		_net.pretend(what)
		var says := _ink("says")
		_check(says == _net.text(what) and _s._why.text == says, "%s: the slip says '%s', the caption '%s'" % [what, says, _s._why.text])
		_check(_mail()._stroke.visible == (what == "failed") and _mail()._stamp.visible == (what == "full"), "%s: wrong marks on the slip" % what)
		_check((_w._ink._plates["says"]["ink"] == Palette.EYE_VEIN_DARK) == (what in ["failed", "full", "hostGone", "badAddress"]), "%s: wrong ink" % what)
		_check(not _has("start") and not _mail()._key.visible, "%s: the key is there without a room" % what)
		_words_fit(what)
		_arrows_reach(what)
	# Writing another address takes the red pencil off
	_net.pretend("failed")
	_mouse("addr")
	_key(KEY_BACKSPACE)
	_check(not _mail()._stroke.visible, "the old address is still struck out")
	_menu.call("_close")

func _players() -> void:
	await _walk_up()
	_net.calls.clear()
	_mouse("host", true)
	_check(_net.calls.size() == 1 and _net.calls[0][0] == "host", "the plaster on box 1 asked for %s" % str(_net.calls))
	_check(_ink("copy") == "203.0.113.87" and _net.best_address().begins_with(_ink("copy")), "the address on the slip is '%s'" % _ink("copy"))
	_check(_strips() == 1 and _ink("host_mark") == _net.text("hostMark"), "alone: %d strips, '%s'" % [_strips(), _ink("host_mark")])
	for n: int in [1, 2, 1, 0]:  # friends come and go
		_net.pretend("host", n)
		_check(_strips() == n + 1, "%d friends: %d strips" % [n, _strips()])
		for i in n:
			_check(_ink("name%d" % (i + 1)) == FakeNet.FRIENDS[i], "box %d says '%s'" % [i + 2, _ink("name%d" % (i + 1))])
	# The first friend leaves: the other one keeps his box
	_net.pretend("host", 2)
	_net.players.erase(20)
	_net.room_changed.emit()
	_check(_strips() == 2 and not _mail()._strips[1].visible and _ink("name2") == FakeNet.FRIENDS[1], "a friend moved to another box")
	for what: String in ["host", "hostWait", "hostRadmin", "hostFail", "copied"]:
		_net.pretend(what, 2)
		var usual := ":%d" % int(_net._cfg["port"])
		for l: String in _net.address_text().split("\n"):
			_check((_ink("copy") + _ink("says")).contains(l.trim_suffix(usual).trim_suffix(":")), "%s: '%s' is nowhere on the slip" % [what, l])
		_check(_has("start") and _mail()._key.visible and _has("leave") and _has("copy"), "%s: something to pick is missing" % what)
		_words_fit(what)
		_arrows_reach(what)
	_net.pretend("host", 2)
	_mouse("copy", true)
	_check(_net.status == "copied" and _ink("head") == _net.text("copied"), "picking the address does not copy it: '%s'" % _ink("head"))
	# Longest names there can be, one with letters we do not have
	_net.players[20]["name"] = "WWWWWWWWWWWWWW"
	_net.players[21]["name"] = "Ömer"
	_net.room_changed.emit()
	_check(_ink("name2") == "?mer", "a strange letter gives '%s'" % _ink("name2"))
	_words_fit("long names")
	_net.calls.clear()
	_mouse("leave", true)
	_check(_net.calls == [["leave"]] and _has("host") and _strips() == 1, "leaving the room: %s, %d strips" % [_net.calls, _strips()])
	# A guest: his own plaster on his own box, no key, and nothing happens if he asks for it
	_net.pretend("guest", 2)
	_check(_strips() == 3 and _ink("name0") == FakeNet.FRIENDS[0] and _ink("name1") == _net.local_name, "a guest sees '%s', '%s'" % [_ink("name0"), _ink("name1")])
	_check(not _has("start") and not _mail()._key.visible and _has("leave") and not _has("copy"), "a guest can pick what only the host can")
	_menu.call("_on_thing", "start")
	_check(_menu.get("_mode") == "title", "a guest started the game")
	_words_fit("guest")
	_arrows_reach("guest")
	_menu.call("_close")

func _pause() -> void:  # opened over a pause: in front of the boxes at once
	_net.pretend("idle")
	_menu.call("open_pause")
	_menu.call("_friends_screen")
	_s = _menu.get("_stair")
	_w = _s.screen
	_check(_s.at_mail() and not _w.is_moving(), "from the pause you do not stand at the boxes at once")
	_check((_menu.get("_box") as Control).get_child_count() == 0, "from the pause: a scrap lies over the picture")
	_key(KEY_ESCAPE)
	_check(_menu.get("_mode") == "pause" and _menu.get("_stair") == null and (_menu.get("_box") as Control).get_child_count() > 0, "Esc does not go back to the pause")
	_menu.call("_close")

func _start() -> void:
	root.get_node("GameState").save_game()
	await _walk_up()
	_net.pretend("host", 1)
	_mouse("start", true)
	_check(_menu.get("_mode") == "" and not paused and _net.online, "the key does not start the game")

func _real() -> void:  # the real Net, on this computer
	var net := root.get_node("Net")
	net.port = 24697
	_menu.set("_lobby", null)
	await _walk_up()
	_mouse("host", true)
	_check(net.online and net.is_host and _strips() == 1 and _has("start"), "a real room is not opened (status '%s')" % net.status)
	if net.best_address() != "":
		_check(_ink("copy") == net.best_address(), "a port of its own is not on the slip: '%s'" % _ink("copy"))
	_key(KEY_ESCAPE)
	_check(net.online, "Esc closed the room")
	await _arrive()
	_s.focus("friends")
	_s.activate()
	await _arrive()
	_mouse("leave", true)
	_check(not net.online and _has("host"), "the real room is not closed")
	_mouse("addr")
	for i in 40:
		_key(KEY_BACKSPACE)
	_type("127.0.0.1:24698")
	_key(KEY_ENTER)
	_check(net.last_address == "127.0.0.1:24698" and net.status == "joining", "the real Net got '%s' (%s)" % [net.last_address, net.status])
	net.leave()
	_menu.call("_close")
