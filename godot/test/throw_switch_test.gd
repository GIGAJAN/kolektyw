# Headless test of the one throw key and switching what is in the hand (#754: scripts/throwing.gd).
#   godot --headless --path godot -s res://test/throw_switch_test.gd --fixed-fps 60
# Prints "THROW SWITCH OK" (exit 0) or "THROW SWITCH FAIL: <reasons>" (exit 1).
extends SceneTree

const Controls := preload("res://scripts/controls.gd")

var _gs: Node
var _throwing: Throwing
var _thrown: Array = []
var _fails: PackedStringArray = []

func _initialize() -> void:
	Input.use_accumulated_input = false
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func _count(what: String) -> int:
	return (_gs.state["bag"] as Array).count(what)

func _shows(what: String) -> bool:
	for id in Throwing.ids():
		if _throwing._hand_of(id).visible != (id == what):
			return false
	return _throwing.holding and _throwing.kind == what

func _mouse(button: MouseButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _q() -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_Q
		ev.keycode = KEY_Q
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _hold() -> void:
	Input.action_press("throw")
	await _frames(12)

func _let_go() -> void:
	Input.action_release("throw")
	await _frames(3)

func _bag(items: Array) -> void:
	_gs.state["bag"] = items

func _run() -> void:
	await process_frame
	_gs = root.get_node("GameState")
	var world := Node3D.new()
	root.add_child(world)
	var player := CharacterBody3D.new()
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 0)
	player.add_child(cam)
	world.add_child(player)
	_throwing = Throwing.new()
	player.add_child(_throwing)
	_throwing.setup(player, cam)
	_throwing.thrown.connect(func(s): _thrown.append(s.what))
	Controls.register()
	_check(Controls.key_of("throw") == KEY_G and Controls.key_of("throw_next") == KEY_Q, "defaults should be G and Q")
	_check(not InputMap.has_action("sausage"), "the old sausage action is still registered")

	# nothing carried: G does nothing
	_bag([])
	await _hold()
	_check(not _throwing.holding and _shows("") == false, "G with nothing carried started a throw")
	await _let_go()
	_check(_thrown.is_empty(), "something flew from an empty bag")

	# Q alone throws nothing
	_bag(["stone", "stone", "sausage"])
	_q()
	await _frames(6)
	Input.action_press("throw_next")
	await _frames(6)
	Input.action_release("throw_next")
	await _frames(3)
	_check(not _throwing.holding and _thrown.is_empty() and _gs.state["bag"].size() == 3, "Q alone did something")

	# hold G: the remembered kind; wheel and Q change it, the charge is not reset
	_gs.state["throwKind"] = "stone"
	await _hold()
	_check(_shows("stone"), "holding G should show the remembered stone")
	await _frames(12)
	var before := _throwing.charge
	_mouse(MOUSE_BUTTON_WHEEL_DOWN)
	_check(_shows("sausage"), "a wheel notch should take the sausage, has %s" % _throwing.kind)
	_check(_throwing.charge == before and before > 0.2, "the switch changed the charge: %.3f -> %.3f" % [before, _throwing.charge])
	_check(_gs.state["throwKind"] == "sausage", "the choice was not remembered")
	_mouse(MOUSE_BUTTON_WHEEL_DOWN)
	_check(_shows("sausage"), "a second event within the debounce should not step again")
	await _frames(20)
	_mouse(MOUSE_BUTTON_WHEEL_UP)
	_check(_shows("stone"), "wheel up should go back to the stone")
	before = _throwing.charge
	_q()
	_check(_shows("sausage") and _throwing.charge == before, "Q while held should switch and keep the charge")

	# release throws what is shown
	await _let_go()
	_check(_thrown == ["sausage"] and _count("sausage") == 0 and _count("stone") == 2, "release threw %s, bag %s" % [_thrown, _gs.state["bag"]])
	# the sausage ran out: the stone is selected
	_check(_gs.state["throwKind"] == "stone", "after the last sausage the choice is %s" % _gs.state["throwKind"])
	await _hold()
	_check(_shows("stone"), "with no sausage left G should show the stone")
	_mouse(MOUSE_BUTTON_WHEEL_DOWN)
	_check(_shows("stone"), "with one kind the wheel should change nothing")

	# right button: cancels, nothing used; G must be let go before the next wind-up
	_mouse(MOUSE_BUTTON_RIGHT)
	await _frames(12)
	_check(not _throwing.holding and not _throwing._hand_of("stone").visible, "the right button did not put the stone away")
	await _let_go()
	_check(_count("stone") == 2 and _thrown.size() == 1, "cancel used something up: %s" % str(_gs.state["bag"]))

	# nobody winds up with cuffed hands is covered by cuffed_state_test.gd; saving:
	_bag(["stone", "sausage"])
	await _hold()
	_q()
	_mouse(MOUSE_BUTTON_RIGHT)
	await _let_go()
	_check(_gs.state["throwKind"] == "sausage", "switched to the sausage, choice is %s" % _gs.state["throwKind"])
	_check(_gs.save_game(), "could not save")
	_gs.reset_state()
	_check(_gs.state["throwKind"] == "stone", "a fresh game should start with the stone")
	_check(_gs.load_game() and _gs.state["throwKind"] == "sausage", "the choice was not restored: %s" % _gs.state["throwKind"])
	DirAccess.remove_absolute("user://save.json")

	print("THROW SWITCH OK" if _fails.is_empty() else "THROW SWITCH FAIL: %s" % "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)
