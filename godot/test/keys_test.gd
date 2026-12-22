# Headless test of the key bindings and comfort settings (controls.gd, menu_keys.gd, menu.gd settings, player.gd).
#   godot --headless --path godot -s res://test/keys_test.gd
# Prints "KEYS OK" (exit 0) or "KEYS FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 60000
const Controls := preload("res://scripts/controls.gd")
const PlayerScene := preload("res://scenes/player.tscn")

var _world: Node3D
var _player: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://settings.json")
	Input.use_accumulated_input = false
	_run()

func _fail(reason: String) -> void:
	DirAccess.remove_absolute("user://settings.json")
	print("KEYS FAIL: %s" % reason)
	quit(1)

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

# Head height range while walking forward for 90 ticks.
func _walk_range() -> float:
	_player.global_position = Vector3(0, 0, 0)
	_player.velocity = Vector3.ZERO
	await _ticks(20)
	var head: Node3D = _player.get("_head")
	var lo := 999.0
	var hi := -999.0
	_key(KEY_W, true)
	for i in 90:
		await physics_frame
		lo = minf(lo, head.position.y)
		hi = maxf(hi, head.position.y)
	_key(KEY_W, false)
	return hi - lo

func _run() -> void:
	await process_frame
	var menu := root.get_node("Menu")
	# 1. Defaults are in the InputMap.
	for d in Controls.defs():
		var id := String(d["id"])
		if not InputMap.has_action(id) or Controls.key_of(id) != Controls.default_key(id):
			return _fail("default key missing for %s" % id)
	if Controls.key_of("interact") != KEY_E or Controls.key_of("sprint") != KEY_SHIFT:
		return _fail("interact/sprint defaults wrong")
	if Controls.label("interact") != "E":
		return _fail("label of interact is '%s'" % Controls.label("interact"))
	# 2. Rebind, save, reload.
	if Controls.rebind("torch_toggle", KEY_H) != "":
		return _fail("rebinding to a free key reported a swap")
	if Controls.key_of("torch_toggle") != KEY_H:
		return _fail("torch_toggle not on H")
	menu._settings["keys"] = Controls.overrides()
	menu._save_settings()
	Controls.reset()
	if Controls.key_of("torch_toggle") != KEY_F:
		return _fail("reset did not restore F")
	menu._settings["keys"] = {}
	menu._load_settings()
	Controls.register(menu._settings["keys"] as Dictionary)
	if Controls.key_of("torch_toggle") != KEY_H:
		return _fail("binding did not survive save/load")
	# 3. Swap on conflict.
	var other := Controls.rebind("interact", KEY_H)
	if other != "torch_toggle" or Controls.key_of("torch_toggle") != KEY_E or Controls.key_of("interact") != KEY_H:
		return _fail("swap on conflict wrong (other=%s)" % other)
	Controls.reset()
	if not Controls.overrides().is_empty():
		return _fail("overrides not empty after reset")
	# 4. Comfort settings reach the player.
	_world = Node3D.new()
	root.add_child(_world)
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(300, 1, 300)
	cs.shape = bx
	floor_body.add_child(cs)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_world.add_child(_player)
	await _ticks(10)
	Engine.set_meta("bob_scale", 1.0)
	var with_bob := await _walk_range()
	Engine.set_meta("bob_scale", 0.0)
	var no_bob := await _walk_range()
	Engine.set_meta("bob_scale", 1.0)
	if with_bob < 0.002 or no_bob > 0.0005:
		return _fail("head bob range: full %.4f, off %.4f" % [with_bob, no_bob])
	Engine.set_meta("fov", 90.0)
	await _ticks(60)
	var cam: Camera3D = _player.get("_camera")
	if absf(cam.fov - 90.0) > 0.5:
		return _fail("FOV setting not applied: %.2f" % cam.fov)
	# 5. A rebound movement key moves the player.
	Controls.rebind("move_forward", KEY_I)
	_player.global_position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	await _ticks(10)
	var z0 := _player.global_position.z
	_key(KEY_I, true)
	await _ticks(40)
	_key(KEY_I, false)
	if _player.global_position.z > z0 - 0.5:
		return _fail("rebound forward key did not move the player")
	Controls.reset()
	# 6. T puts nothing down (#838): a saved binding of the removed action is ignored, the torch stays in the hand and F works it.
	menu._settings["keys"] = {"torch_drop": KEY_T}
	menu._save_settings()
	menu._load_settings()
	Controls.register(menu._settings["keys"] as Dictionary)
	if InputMap.has_action("torch_drop") or not Controls.overrides().is_empty():
		return _fail("a saved key of a removed action was not ignored")
	await _ticks(30)
	var torch := _player.find_child("Torch", true, false) as Node3D
	var beam: SpotLight3D = _player.get("_flashlight")
	if torch == null or not torch.visible:
		return _fail("no torch in the hand")
	var parent := torch.get_parent()
	var nodes := _world.find_children("*", "", true, false).size()
	var lit := beam.visible
	_key(KEY_T, true)
	await _ticks(20)
	_key(KEY_T, false)
	if torch.get_parent() != parent or not torch.visible or beam.visible != lit or _world.find_children("*", "", true, false).size() != nodes:
		return _fail("T changed something")
	_key(KEY_F, true)
	await _ticks(2)
	_key(KEY_F, false)
	await _ticks(2)
	if beam.visible == lit or torch.get_parent() != parent:
		return _fail("F no longer switches the torch")
	DirAccess.remove_absolute("user://settings.json")
	print("KEYS OK")
	quit(0)
