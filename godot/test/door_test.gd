# Headless test of the doors between places: stand in front of the courtyard's basement door, press E, the cellar
# must load with the player at its spawn; then the same back through the cellar's door.
#   godot --headless --path godot -s res://test/door_test.gd
# Prints "DOOR OK" (exit 0) or "DOOR FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 60000  # only a guard against hanging; tests run four at a time (#737)

var _step := 0
var _wait := 0
var _started_ms := 0

func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")  # a clean slate: an earlier run's save must not move us elsewhere
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "yard"
	var packed := load("res://scenes/places/courtyard.tscn") as PackedScene
	var yard := packed.instantiate()
	root.add_child(yard)
	current_scene = yard  # change_scene_to_file frees the current scene, like in the real game

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		return _fail("timed out in step %d (scene %s)" % [_step, str(current_scene.name) if current_scene else "none"])
	if _wait > 0:
		_wait -= 1
		return false
	match _step:
		0:  # courtyard: far from the door the prompt stays hidden and E does nothing
			var yard := root.get_node("Courtyard")
			var door := yard.get_node("PlaceDoor01")
			var player := yard.get_node("Player") as Node3D
			if door.call("can_use"):
				return _fail("courtyard door usable from the spawn (should be too far)")
			# Two metres in front of the door (it is at z=11.9, the yard is south->north), looking at it.
			player.global_position = Vector3(-6.0, 0.0, 9.9)
			player.rotation.y = PI  # looking towards +z
			(player.get_node("Head") as Node3D).rotation.x = 0.0
			_wait = 3
			_step = 1
		1:
			var yard := root.get_node("Courtyard")
			if not yard.get_node("PlaceDoor01").call("can_use"):
				return _fail("courtyard door not usable when standing in front of it")
			_press_e()
			_wait = 300  # with the hands the door waits 0.6 s for the push before it fades
			_step = 2
		2:
			if root.get_node("Places").fading:
				return false  # still fading / swapping
			if root.get_node_or_null("Courtyard") != null:
				return _fail("the courtyard is still there after the switch")
			var cellar := root.get_node_or_null("Cellar")
			if cellar == null:
				return _fail("press E at the courtyard door did not load the cellar (children: %s)" % [root.get_children()])
			var player := cellar.get_node("Player") as Node3D
			var spawn := cellar.get_node("Spawn") as Node3D
			if player.global_position.distance_to(spawn.global_position) > 0.5:
				return _fail("cellar: player not at the spawn (%s vs %s)" % [player.global_position, spawn.global_position])
			var door := cellar.get_node("PlaceDoor01")
			if not door.call("can_use") and player.global_position.distance_to(door.global_position) > 3.5:
				return _fail("cellar spawn is not in front of the exit door (%.2f m away)" % player.global_position.distance_to(door.global_position))
			# Walk up to the cellar door (top of the stairs, x=8.6, landing floor y=1.4) and press E. E was still held through the switch and must not have
			# used the door at the spawn (the player starts with the key counted as already down); let go, then press anew.
			_release_e()
			player.global_position = Vector3(7.6, 1.4, 5.2)
			player.rotation.y = -PI / 2.0  # looking towards +x
			(player.get_node("Head") as Node3D).rotation.x = 0.0
			_wait = 3
			_step = 3
		3:
			if not root.get_node("Cellar/PlaceDoor01").call("can_use"):
				return _fail("cellar door not usable when standing in front of it")
			_press_e()
			_wait = 300  # with the hands the door waits 0.6 s for the push before it fades
			_step = 4
		4:
			if root.get_node("Places").fading:
				return false
			if root.get_node_or_null("Cellar") != null or root.get_node_or_null("Courtyard") == null:
				return _fail("press E at the cellar door did not switch to the courtyard")
			print("DOOR OK (courtyard -> cellar -> courtyard)")
			quit(0)
	return false

func _press_e() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.keycode = KEY_E
	ev.pressed = true
	Input.parse_input_event(ev)

func _release_e() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.keycode = KEY_E
	ev.pressed = false
	Input.parse_input_event(ev)

func _fail(reason: String) -> bool:
	print("DOOR FAIL: %s" % reason)
	quit(1)
	return false
