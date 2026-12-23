# Headless test of the pause in the world (#675): Esc raises the arm with the wristwatch, Esc again puts it away;
# alone the game stands still, in a game with friends it goes on and only our own keys are held; the watch shows the time;
# mouse, arrows and Enter choose; the words lie on the skin in every window; the baked pictures are fresh.
#   godot --headless --path godot -s res://test/pause_watch_test.gd
# Prints "PAUSE WATCH OK" (exit 0) or "PAUSE WATCH FAIL: <reason>" (exit 1).
extends SceneTree

const Art := preload("res://scripts/wristwatch_art.gd")
const Wristwatch := preload("res://scripts/wristwatch.gd")
const Controls := preload("res://scripts/controls.gd")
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
var _ear: Ear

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

func _pause() -> Node:
	return _menu.get("_watch")

func _alone() -> void:
	var gs := root.get_node("GameState")
	gs.state["minutes"] = 21.0 * 60.0 + 35.0
	_tap(KEY_ESCAPE)
	_check(_menu.get("_mode") == "pause" and paused, "Esc does not pause a game played alone")
	if _pause() == null:
		return
	for i in 3:
		await process_frame
	var v: Control = _pause().view
	var w: Wristwatch = v.watch
	_check(v.is_up() and v.visible, "the arm is not up")
	_check(absf(w.reads().x - 9.583) < 0.01 and absf(w.reads().y - 35.0) < 0.01, "21:35 reads %s" % w.reads())
	for t: Vector2 in [Vector2(21, 35), Vector2(23, 34), Vector2(0, 0), Vector2(12, 0), Vector2(3, 15)]:   # where the tips really point on the dial
		v.show_time(t.x * 60.0 + t.y)
		var hour := _points(w._hour)
		var minute := _points(w._minute)
		_check(absf(hour - fposmod(t.x + t.y / 60.0, 12.0) / 12.0) < 0.002 and absf(minute - t.y / 60.0) < 0.002, "%s: the hour hand is at %.3f, the minute hand at %.3f of a turn" % [t, hour, minute])
		print("  %02d:%02d -> hour hand %.3f of a turn, minute hand %.3f" % [t.x, t.y, hour, minute])
	v.lower()
	_check(not v.is_up(), "lower() does not lower the arm")
	v.raise()
	_check(v.is_up(), "raise() does not raise the arm")
	var tris := 0
	for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false):
		tris += m.mesh.get_faces().size() / 3
	print("  the arm with the watch: %d triangles" % tris)
	_check(tris < 2100, "the arm with the watch has %d triangles" % tris)
	_check(not _pause().words.note.visible, "'time goes on' is written although the game stands still")
	_check(_pause().words.date.text == "wt 14.10.1997", "the date under the watch is '%s'" % _pause().words.date.text)
	_tap(KEY_ESCAPE)
	_check(_menu.get("_mode") == "" and not paused and _pause() == null, "Esc again does not close the pause")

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
	var n := _pause()
	_check(n.focused == "resume", "resume is not the first choice")
	for id: String in ["settings", "keys", "toMenu", "resume"]:
		_tap(KEY_DOWN)
		_check(n.focused == id, "down goes to %s, not to %s" % [n.focused, id])
	_tap(KEY_UP)
	_check(n.focused == "toMenu", "up goes to %s" % n.focused)
	n.view.set_process(false)
	for size: Vector2 in SIZES:
		n.view.fit(size)
		n.words.fit(size, true)
		n._lay_out()
		var skin := _arm_on_screen(n.view)
		var last := -1.0
		var lines: Array = n.words.lines.values() + [n.words.note]
		for l: Label in lines:
			var on := 0
			var all := 0
			for y: float in [0.3, 0.55, 0.75]:   # from the top of the capitals to the line
				for x in 21:
					all += 1
					on += int(_covers(skin, (l.position + l.size * Vector2(x / 20.0, y)) / Vector2(n.words.pic)))
			_check(on == all, "%s: '%s' is off the skin (%d of %d points on it)" % [size, l.text, on, all])
			_check(l.position.y >= last - 5.0, "%s: '%s' runs into the line above" % [size, l.text])
			last = l.position.y + l.size.y
		var date: Label = n.words.date
		var dial: Vector2 = n.view.on_screen(n.view.watch.dial()) * Vector2(n.words.pic)
		_check(date.position.y > dial.y and Rect2(Vector2.ZERO, Vector2(n.words.pic)).encloses(Rect2(date.position, date.size)), "%s: the date is not under the watch and on the picture (%s, dial %s)" % [size, date.position, dial])
		for l: Label in lines:
			_check(not Rect2(l.position, l.size).intersects(Rect2(date.position, date.size)), "%s: the date lies on '%s'" % [size, l.text])
		n.words._fitted_for = [Vector2(root.size), true]   # nobody fits it back between two checks
		for id: String in n.words.lines:
			var m := InputEventMouseMotion.new()
			m.position = n.rect_of(id).get_center()
			n._input(m)
			_check(n.focused == id, "%s: the mouse on %s lights %s" % [size, id, n.focused])
	n.view.set_process(true)
	n.view.fit()
	n.words.fit(Vector2(root.size), true)
	n._lay_out()
	n.focused = "settings"
	_tap(KEY_ENTER)
	await process_frame
	_check(_menu.get("_stair") != null and _menu.get("_in_sub"), "Enter on settings does not open the cabinet")
	_tap(KEY_ESCAPE)
	await process_frame
	_check(_menu.get("_mode") == "pause" and _menu.get("_stair") == null and _pause().view.is_up(), "back from the settings the arm is not up")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_pause().words.fit(Vector2(1280, 720), true)   # --headless has a tiny window
	_pause()._lay_out()
	_pause().words.visible = true
	click.position = _pause().rect_of("resume").get_center()
	_pause()._input(click)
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
	_check(_menu.get("_mode") == "pause", "Esc does not open the pause in a game with friends")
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
	_check(_pause().words.note.visible and _pause().words.note.text == "Czas leci dalej", "nothing says that time goes on")
	_net.leave()   # the room is closed: now it is a game for one
	await process_frame
	await process_frame
	_check(paused, "the room is gone but the world does not stop")
	_check(not _pause().words.note.visible, "'time goes on' stays although the world stands")
	_net.host("Tester")
	await process_frame
	await process_frame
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

func _place_lost() -> void:   # caught by a guard during a pause with friends: the place goes, the keys must come back
	_tap(KEY_ESCAPE)
	_place.queue_free()
	await process_frame
	await process_frame
	_tap(KEY_ESCAPE)
	_net.leave()
	_check(_menu.get("_mode") == "" and not paused and InputMap.action_get_events("move_forward").size() == 1, "after a pause that outlived its place the keys are dead")
	_tap(KEY_ESCAPE)   # and where nobody stands, Esc still works
	await process_frame
	_check(_menu.get("_mode") == "pause" and _pause().view.is_up(), "no pause without a player")
	_tap(KEY_ESCAPE)
	_check(_menu.get("_mode") == "" and not paused, "no way out of a pause without a player")

# Every triangle of the bare hand as it stands on the picture, 0..1 both ways; the watch and the sleeve do not count.
func _arm_on_screen(v: Control) -> Array:
	var out := []
	for m: MeshInstance3D in v.watch.find_children("*", "MeshInstance3D", true, false):
		var rig := m.get_node_or_null(m.skeleton) as Skeleton3D
		if rig == null or m.skin == null:
			continue
		var to: Transform3D = v.watch.global_transform.affine_inverse() * rig.global_transform
		var a := m.mesh.surface_get_arrays(0)
		var skin := m.skin
		var at := PackedVector3Array()
		var per: int = a[Mesh.ARRAY_BONES].size() / a[Mesh.ARRAY_VERTEX].size()
		for i in a[Mesh.ARRAY_VERTEX].size():   # by hand: --headless keeps no skin to bake from
			var p := Vector3.ZERO
			for k in per:
				var much: float = a[Mesh.ARRAY_WEIGHTS][i * per + k]
				if much > 0.0:
					var bind: int = a[Mesh.ARRAY_BONES][i * per + k]
					var bone := skin.get_bind_bone(bind)
					if bone < 0:
						bone = rig.find_bone(skin.get_bind_name(bind))
					p += rig.get_bone_global_pose(bone) * skin.get_bind_pose(bind) * (a[Mesh.ARRAY_VERTEX][i] as Vector3) * much
			at.append(to * p)
		var f := PackedVector3Array()
		for i: int in a[Mesh.ARRAY_INDEX]:
			f.append(at[i])
		for i in range(0, f.size(), 3):
			out.append([v.on_screen(f[i]), v.on_screen(f[i + 1]), v.on_screen(f[i + 2])])
	return out

func _covers(tris: Array, p: Vector2) -> bool:
	return tris.any(func(t: Array) -> bool: return Geometry2D.point_is_inside_triangle(p, t[0], t[1], t[2]))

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
