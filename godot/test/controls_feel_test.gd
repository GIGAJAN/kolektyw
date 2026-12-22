extends SceneTree
# The first-person control feel (#824): how far the mouse turns the view, the walk and sprint speeds, the sprint jump, the field of view, and old saved
# settings being converted once.
#   godot --headless --path godot -s res://test/controls_feel_test.gd   -> CONTROLS FEEL OK
# Headless cannot capture the mouse, so it calls player.look(), the same function the mouse event calls.

const FILE := "user://settings.json"
const GameData := preload("res://scripts/game_data.gd")

var _world: Node3D
var _player: CharacterBody3D
var _failed := false

func _initialize() -> void:
	_run()

func _fail(why: String) -> void:
	_failed = true
	printerr("CONTROLS FEEL FAIL: " + why)

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fail(why)

func _box(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = pos
	_world.add_child(b)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	await process_frame
	_world = Node3D.new()
	root.add_child(_world)
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_world.add_child(_player)
	await _ticks(10)
	await _mouse()
	await _speeds()
	await _sprint_jump()
	await _view()
	_old_settings()
	_fullscreen()
	if not _failed:
		print("CONTROLS FEEL OK")
	quit(1 if _failed else 0)

# 1. 100 mouse counts turn the view 6.3 degrees (about 18 cm of hand for a full turn at 800 DPI), whatever the window size.
func _mouse() -> void:
	Engine.set_meta("mouse_mult", 1.0)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		await process_frame
		var yaw := _player.rotation.y
		_player.look(Vector2(100, 0))
		var deg := rad_to_deg(absf(angle_difference(yaw, _player.rotation.y)))
		print("mouse at %dx%d: 100 counts -> %.2f deg" % [size.x, size.y, deg])
		_check(absf(deg - 6.3) <= 0.1, "100 counts turn %.2f deg at %s (want 6.3 +- 0.1)" % [deg, size])

func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

# 2a. Walking and sprinting hold the speeds of data/player.json over 3 seconds on flat ground.
func _speeds() -> void:
	var cfg: Dictionary = GameData.load_data("player")["PLAYER"]
	for gait: Array in [["walk", float(cfg["walkSpeed"])], ["sprint", float(cfg["runSpeed"])]]:
		_player.global_position = Vector3(0, 0.01, 80)
		_player.velocity = Vector3.ZERO
		_player.rotation.y = 0.0
		if gait[0] == "sprint":
			Input.action_press("sprint")
		Input.action_press("move_forward")
		await _ticks(30)
		var z := _player.global_position.z
		await _ticks(180)
		var got := absf(_player.global_position.z - z) / (180.0 / Engine.physics_ticks_per_second)
		Input.action_release("sprint")
		Input.action_release("move_forward")
		await _ticks(30)
		print("%s: %.3f m/s over 3 s" % [gait[0], got])
		_check(absf(got - gait[1]) <= 0.05, "%s speed %.3f (want %.2f +- 0.05)" % [gait[0], got, gait[1]])

# 2. A sprint jump with W held keeps the take-off speed in the air and carries at least as far as that speed allows.
func _sprint_jump() -> void:
	var run := float(GameData.load_data("player")["PLAYER"]["runSpeed"])
	_player.global_position = Vector3(0, 0.01, 60)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await _ticks(40)
	var takeoff := _speed()
	var z := _player.global_position.z
	_key(KEY_SPACE, true)
	var slowest := 99.0
	var left := false
	for i in 120:
		await physics_frame
		if not _player.is_on_floor():
			left = true
			slowest = minf(slowest, _speed())
		elif left:
			break
	_key(KEY_SPACE, false)
	var far := absf(_player.global_position.z - z)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _ticks(30)
	print("sprint jump: take-off %.2f m/s, slowest in the air %.2f, distance %.2f m" % [takeoff, slowest, far])
	_check(absf(takeoff - run) <= 0.05, "take-off speed %.2f (want %.2f)" % [takeoff, run])
	_check(left and slowest >= takeoff - 0.1, "the air speed drops to %.2f from %.2f" % [slowest, takeoff])
	_check(far >= run * 0.6, "a sprint jump covers %.2f m (want >= %.2f)" % [far, run * 0.6])

# 3. The default view is 90 degrees wide on a 16:9 screen (the camera holds the height angle).
func _view() -> void:
	await _ticks(90)  # let the sprint widening ease back
	var cam: Camera3D = _player.get("_camera")
	var wide := rad_to_deg(2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * 16.0 / 9.0))
	print("field of view: %.1f high -> %.1f wide at 16:9" % [cam.fov, wide])
	_check(absf(wide - 90.0) <= 1.0, "the view is %.1f degrees wide (want 90 +- 1)" % wide)

# A settings file from before #824 starts the retuned settings afresh once; what is saved after that is kept.
func _old_settings() -> void:
	var menu := root.get_node("Menu")
	var had := FileAccess.get_file_as_string(FILE) if FileAccess.file_exists(FILE) else ""
	_write({"mouse": 2.0, "fov": 90.0, "volume": 0.5})
	menu._load_settings()
	_check(menu._settings["mouse"] == 1.0, "an old sensitivity of 2.0 loads as %s (want the default 1.0)" % menu._settings["mouse"])
	_check(menu._settings["fov"] == 59.0, "an old field of view of 90 loads as %s (want the default 59)" % menu._settings["fov"])
	_check(menu._settings["volume"] == 0.5, "the old volume is lost: %s" % menu._settings["volume"])
	menu._set_setting("mouse", 1.4)
	menu._load_settings()
	_check(menu._settings["mouse"] == 1.4, "a sensitivity saved now comes back as %s (want 1.4)" % menu._settings["mouse"])
	print("old settings ok (old mouse 2.0 -> 1.0 and fov 90 -> 59, new mouse 1.4 kept)")
	if had == "":
		DirAccess.remove_absolute(FILE)
	else:
		FileAccess.open(FILE, FileAccess.WRITE).store_string(had)

# Fullscreen (#878): on for new and old settings files, saved, and applied as a window mode (never to a headless window).
func _fullscreen() -> void:
	var menu := root.get_node("Menu")
	var had := FileAccess.get_file_as_string(FILE) if FileAccess.file_exists(FILE) else ""
	DirAccess.remove_absolute(FILE)
	menu._load_settings()
	_check(menu._settings["fullscreen"] == true, "new settings are not fullscreen")
	_write({"volume": 0.5, "version": 2})  # saved before the setting existed
	menu._load_settings()
	_check(menu._settings["fullscreen"] == true, "old settings without the key are not fullscreen")
	menu._apply_settings()
	_check(Engine.get_meta("window_mode") == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, "fullscreen asks for window mode %s" % Engine.get_meta("window_mode"))
	menu._set_setting("fullscreen", false)
	_check(Engine.get_meta("window_mode") == DisplayServer.WINDOW_MODE_WINDOWED, "switching off does not ask for a window")
	menu._settings["fullscreen"] = true
	menu._load_settings()
	_check(menu._settings["fullscreen"] == false, "the window choice does not survive a reload")
	print("fullscreen ok (default on, old file on, off saved and reloaded)")
	if had == "":
		DirAccess.remove_absolute(FILE)
	else:
		FileAccess.open(FILE, FileAccess.WRITE).store_string(had)

func _write(d: Dictionary) -> void:
	FileAccess.open(FILE, FileAccess.WRITE).store_string(JSON.stringify(d))
