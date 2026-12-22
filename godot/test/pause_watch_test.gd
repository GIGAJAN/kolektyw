# Headless test of the pause in the world (#675): Esc raises the wristwatch with the page of options, Esc again puts it away;
# alone the game stands still, in a game with friends it goes on and only our own keys are held; the watch shows the time;
# mouse, arrows and Enter choose; the words lie on the page on every screen; the baked pictures are fresh.
#   godot --headless --path godot -s res://test/pause_watch_test.gd
# Prints "PAUSE WATCH OK" (exit 0) or "PAUSE WATCH FAIL: <reason>" (exit 1).
extends SceneTree

const Art := preload("res://scripts/wristwatch_art.gd")
const Wristwatch := preload("res://scripts/wristwatch.gd")
const Controls := preload("res://scripts/controls.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const SIZES := [Vector2(768, 432), Vector2(1280, 720), Vector2(1920, 1080), Vector2(1024, 768), Vector2(2560, 1080)]

# Stands in the place like the player's helpers do: hears keys and polls them.
class Ear extends Node:
	var heard := 0
	var walked := 0
	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.is_action_pressed("inventory"):
			heard += 1
	func _physics_process(_d: float) -> void:
		if Input.is_action_pressed("move_forward"):
			walked += 1

var _failed := false
var _menu: Node
var _net: Node
var _place: Node3D
var _player: Node3D
var _ear := Ear.new()

func _initialize() -> void:
	root.get_node("Places").autostart = false
	_run()

func _check(ok: bool, reason: String) -> void:
	if not ok:
		print("PAUSE WATCH FAIL: %s" % reason)
		_failed = true

func _run() -> void:
	await process_frame
	_menu = root.get_node("Menu")
	_net = root.get_node("Net")
	_check(not _menu.get("_hold").holds(), "the keys are held before any pause")
	_new_place()
	for i in 5:
		await physics_frame
	await _until(func() -> bool: return _player.get("_hands").get("_captured"), "the test itself: the player's arms are not ready")
	await _alone()
	await _choosing()
	await _together()
	await _place_lost()
	_pictures()
	if not _failed:
		print("PAUSE WATCH OK")
	quit(1 if _failed else 0)

func _new_place() -> void:
	_place = Node3D.new()
	root.add_child(_place)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20, 1, 20)
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	_place.add_child(floor_body)
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_place.add_child(_player)
	_ear = Ear.new()
	_player.add_child(_ear)

func _key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _tap(code: Key) -> void:
	_key(code)
	_key(code, false)

func _watches() -> Array:
	return _player.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Wristwatch)

func _note() -> Control:
	return _menu.get("_box").get_child(0)

func _alone() -> void:
	var gs := root.get_node("GameState")
	gs.state["minutes"] = 21.0 * 60.0 + 35.0
	_tap(KEY_ESCAPE)
	_check(_menu.get("_mode") == "pause" and paused, "Esc does not pause a game played alone")
	_check(_watches().size() == 1 and _menu.get("_watch") == _watches()[0], "no wristwatch on the player's camera")
	if _watches().is_empty():
		return
	var w: Wristwatch = _watches()[0]
	for i in 3:
		await process_frame
	_check(w.visible and w.is_up(), "the arm is not up")
	_check(absf(w.reads().x - 9.583) < 0.01 and absf(w.reads().y - 35.0) < 0.01, "21:35 reads %s" % w.reads())
	for t: Vector2 in [Vector2(21, 35), Vector2(23, 34), Vector2(0, 0), Vector2(12, 0), Vector2(3, 15)]:   # where the tips really point on the dial
		w.show_time(t.x * 60.0 + t.y)
		var hour := _points(w._hour)
		var minute := _points(w._minute)
		_check(absf(hour - fposmod(t.x + t.y / 60.0, 12.0) / 12.0) < 0.002 and absf(minute - t.y / 60.0) < 0.002, "%s: the hour hand is at %.3f, the minute hand at %.3f of a turn" % [t, hour, minute])
		print("  %02d:%02d -> hour hand %.3f of a turn, minute hand %.3f" % [t.x, t.y, hour, minute])
	w.show_time(gs.state["minutes"])
	for g: Node in w.find_children("*", "GeometryInstance3D", true, false):
		_check((g as GeometryInstance3D).layers == Wristwatch.LAYER, "%s is not drawn by the hands camera" % g.name)
	var arms: Node = _player.get("_hands")
	_check((arms.get("_torch") as Node3D).global_position.distance_to((arms.get("_socket") as Node3D).global_position) < 0.001, "the torch is not in the fist")
	_check(not _menu.get("_box").get_children().is_empty() and _menu.get("_root").find_children("*", "TextureRect", true, false).is_empty(), "a sheet lies over the picture")
	_check(not _note()._ink._labels[""].visible, "'time goes on' is written although the game stands still")
	_tap(KEY_ESCAPE)
	_check(_menu.get("_mode") == "" and not paused, "Esc again does not close the pause")
	_check(w.is_going_down(), "the arm stays up")
	await _until(func() -> bool: return _watches().is_empty(), "the arm never goes away")

# Share of a turn, clockwise from 12, at which the far tip of a needle stands on the dial.
func _points(needle: Node3D) -> float:
	var tip := Vector3.ZERO
	for v: Vector3 in (needle.get_child(0) as MeshInstance3D).mesh.get_faces():
		if Vector2(v.x, v.y).length() > Vector2(tip.x, tip.y).length():
			tip = v
	var on_dial := needle.transform * tip
	return snappedf(fposmod(atan2(on_dial.x, on_dial.y), TAU) / TAU, 0.0001) if absf(on_dial.x) > 0.00001 or on_dial.y < 0.0 else 0.0

func _until(done: Callable, what: String) -> void:
	var end := Time.get_ticks_msec() + 5000
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame
	_check(done.call(), what)

func _choosing() -> void:
	_tap(KEY_ESCAPE)
	await process_frame
	var n := _note()
	_check(n.focused == "resume", "resume is not the first choice")
	for id: String in ["settings", "keys", "toMenu", "resume"]:
		_tap(KEY_DOWN)
		_check(n.focused == id, "down goes to %s, not to %s" % [n.focused, id])
	_tap(KEY_UP)
	_check(n.focused == "toMenu", "up goes to %s" % n.focused)
	for size: Vector2 in SIZES:   # the words stay on the page and apart
		n._pic.fit(size, true)
		n._place()
		var last := -1.0
		for id: String in n._at:
			var l: Label = n._ink._labels[id]
			var r: Rect2 = n._at[id]
			_check(l.size.x <= r.size.x and l.get_line_count() == 1, "%s: '%s' is wider than the page" % [size, l.text])
			_check(l.position.y >= last - 1.0, "%s: '%s' runs into the line above" % [size, l.text])
			_check(r.position.x > 0.0 and r.end.x < n._pic.pic.x and r.end.y < n._pic.pic.y, "%s: '%s' is off the screen" % [size, l.text])
			last = l.position.y + PixelFont.ASCENT
			var m := InputEventMouseMotion.new()
			m.position = n.on_screen(id)
			n._input(m)
			_check(n.focused == id, "%s: the mouse on %s lights %s" % [size, id, n.focused])
	n._pic.fit(Vector2(root.size), true)
	n._place()
	n.focused = "settings"
	_tap(KEY_ENTER)
	await process_frame
	_check(_menu.get("_stair") != null and _menu.get("_in_sub"), "Enter on settings does not open the cabinet")
	_tap(KEY_ESCAPE)
	await process_frame
	_check(_menu.get("_mode") == "pause" and _menu.get("_stair") == null and _watches().size() == 1, "back from the settings the arm is not up")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = _note().on_screen("resume")
	_note()._input(click)
	_check(_menu.get("_mode") == "" and not paused, "a click on resume does not resume")

func _together() -> void:
	_key(KEY_W)
	for i in 3:
		await physics_frame
	_check(_ear.walked > 0, "the test itself: W is not heard before the pause")
	_net.port = 24699
	_net.host("Tester")
	_check(_net.online, "the test itself: no room was opened")
	_tap(KEY_ESCAPE)
	_check(_menu.get("_mode") == "pause" and _watches().size() >= 1, "Esc does not open the pause in a game with friends")
	_check(not paused, "the world stands still for friends")
	await physics_frame
	var walked := _ear.walked
	var heard := _ear.heard
	var ticks := Engine.get_physics_frames()
	_key(KEY_W, false)
	_key(KEY_W)
	_tap(Controls.key_of("inventory") as Key)
	for i in 5:
		await physics_frame
	_check(Engine.get_physics_frames() > ticks and _player.can_process(), "the player's body does not live on")
	_check(_ear.walked == walked, "the player walks on during his pause (%d steps)" % (_ear.walked - walked))
	_check(_ear.heard == heard and not paused, "the bag opens under the pause")
	_check(_note()._ink._labels[""].visible, "nothing says that time goes on")
	_net.leave()   # the room is closed: now it is a game for one
	_check(paused, "the room is gone but the world does not stop")
	_net.host("Tester")
	_check(not paused, "the room is back but the world stands")
	_key(KEY_W, false)
	_tap(KEY_ESCAPE)
	_check(_menu.get("_mode") == "" and not paused, "Esc again does not close the pause with friends")
	_key(KEY_W)
	walked = _ear.walked
	for i in 3:
		await physics_frame
	_key(KEY_W, false)
	_check(_ear.walked > walked, "the keys stay dead after the pause")
	_check(_player.is_processing_input(), "the player stays deaf after the pause")

func _place_lost() -> void:   # caught by a guard during a pause with friends: the place goes, the pause goes with it
	_tap(KEY_ESCAPE)
	_place.queue_free()
	await process_frame
	await process_frame
	_check(_menu.get("_mode") == "" and not _menu.get("_hold").holds(), "the pause outlives its place")
	_net.leave()
	_tap(KEY_ESCAPE)   # and where nobody stands, Esc still works
	await process_frame
	_check(_menu.get("_mode") == "pause" and _menu.get("_watch").is_up(), "no pause without a player")
	_tap(KEY_ESCAPE)
	_check(_menu.get("_mode") == "" and not paused, "no way out of a pause without a player")

func _pictures() -> void:
	for n: String in Art.NAMES:
		var baked := (load(Art.DIR + n + ".png") as Texture2D).get_image()
		var fresh := Art.paint(n)
		_check(baked.has_mipmaps(), "%s.png has no mipmaps" % n)
		baked.clear_mipmaps()
		baked.convert(Image.FORMAT_RGBA8)
		_check(baked.get_size() == fresh.get_size(), "%s.png has another size: bake again" % n)
		var off := 0
		for y in range(0, fresh.get_height(), 3):
			for x in range(0, fresh.get_width(), 3):
				var a := baked.get_pixel(x, y)
				var b := fresh.get_pixel(x, y)
				if b.a > 0.5 and absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.03:
					off += 1
		_check(off == 0, "%s.png is not a fresh bake (%d pixels): tools/bake_wristwatch.gd" % [n, off])
