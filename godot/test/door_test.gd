# Headless test of the doors between places: at the cellar's street door (shut in the game, here pointed at the allotments)
# press E, the allotments must load with the player at their spawn; then back through a door put there for the test.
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
		places.current = "cellar"
	var cellar := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	cellar.get_node("PlaceDoor01").set("target_place", "plots")  # before _ready: in the game it leads nowhere (#836)
	root.add_child(cellar)
	current_scene = cellar  # change_scene_to_file frees the current scene, like in the real game

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		return _fail("timed out in step %d (scene %s)" % [_step, str(current_scene.name) if current_scene else "none"])
	if _wait > 0:
		_wait -= 1
		return false
	match _step:
		0:  # cellar: far from the door the prompt stays hidden and E does nothing
			var cellar := root.get_node("Cellar")
			var door := cellar.get_node("PlaceDoor01")
			var player := cellar.get_node("Player") as Node3D
			if door.call("can_use"):
				return _fail("cellar door usable from the spawn without looking at it")
			# The top of the stairs, landing floor y=1.4, looking at the door at x=8.6.
			player.global_position = Vector3(7.6, 1.4, 5.2)
			player.rotation.y = -PI / 2.0  # looking towards +x
			(player.get_node("Head") as Node3D).rotation.x = 0.0
			_wait = 3
			_step = 1
		1:
			if not root.get_node("Cellar/PlaceDoor01").call("can_use"):
				return _fail("cellar door not usable when standing in front of it")
			_press_e()
			_wait = 300  # with the hands the door waits 0.6 s for the push before it fades
			_step = 2
		2:
			if root.get_node("Places").fading:
				return false  # still fading / swapping
			if root.get_node_or_null("Cellar") != null:
				return _fail("the cellar is still there after the switch")
			var plots := root.get_node_or_null("Plots")
			if plots == null:
				return _fail("press E at the cellar door did not load the plots (children: %s)" % [root.get_children()])
			var player := plots.get_node("Player") as Node3D
			var spawn := plots.get_node("Spawn") as Node3D
			if player.global_position.distance_to(spawn.global_position) > 0.5:
				return _fail("plots: player not at the spawn (%s vs %s)" % [player.global_position, spawn.global_position])
			# E was still held through the switch and must not have used anything here; let go, then press anew.
			_release_e()
			var door: Node3D = (load("res://scripts/place_door.gd") as GDScript).new()
			door.name = "TestDoor"
			door.set("target_place", "cellar")
			door.position = spawn.global_position - spawn.global_basis.z * 1.0 + Vector3.UP * 1.05
			plots.add_child(door)
			_wait = 3
			_step = 3
		3:
			if not root.get_node("Plots/TestDoor").call("can_use"):
				return _fail("the door on the plots is not usable when looked at")
			_press_e()
			_wait = 300
			_step = 4
		4:
			if root.get_node("Places").fading:
				return false
			if root.get_node_or_null("Plots") != null or root.get_node_or_null("Cellar") == null:
				return _fail("press E at the door on the plots did not switch to the cellar")
			print("DOOR OK (cellar -> plots -> cellar)")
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
