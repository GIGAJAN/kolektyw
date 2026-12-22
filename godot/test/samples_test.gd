# F9 and the look samples (#875): from the cellar every sample of data/samples.json loads in order, then the cellar again, and the
# save is as it was (even after things were changed in a sample). Nothing happens in a raid; a missing scene is skipped.
#   godot --headless --path godot -s res://test/samples_test.gd        prints "SAMPLES OK"
extends SceneTree

var _bad := 0
var _places: Node
var _gs: Node

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("SAMPLES FAIL: " + what)

func _f9() -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_F9
	e.pressed = true
	root.push_input(e)

func _settle() -> void:
	await process_frame
	while _places.fading:
		await process_frame
	for i in 10:
		await physics_frame

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	_places = root.get_node("Places")
	_gs = root.get_node("GameState")
	_places.autostart = false
	await process_frame
	await _places.go("cellar", "", false)
	await _settle()
	_gs.state["money"] = 123
	_gs.state["bag"] = ["medal"]
	_gs.state["health"] = {"legs": 40.0}
	# a broken entry in the middle of the list must only be skipped
	var list: Array = _places.samples
	var real := list.size()
	_check(real > 0, "data/samples.json lists nothing")
	list.push_front({"id": "gone", "name": "x", "scene": "res://scenes/places/nothing.tscn", "spawn": "Spawn"})
	var watched := ["place", "bag", "money", "minutes", "day", "health"]
	var before := {}
	for k in watched:
		before[k] = var_to_str(_gs.state[k])
	for i in range(1, list.size()):
		_f9()
		await _settle()
		var s: Dictionary = list[i]
		_check(current_scene.scene_file_path == s["scene"], "F9 number %d loaded %s" % [i, current_scene.scene_file_path])
		var player := current_scene.get_node_or_null("Player") as Node3D
		var spawn := current_scene.get_node_or_null(str(s["spawn"])) as Node3D
		_check(player != null and spawn != null and player.global_position.distance_to(spawn.global_position) < 0.3, "not at the spawn of " + str(s["id"]))
		_check(str(_gs.state["place"]) == "cellar", "the sample became the save's place")
		_check(str(_places._sample_line.text).contains(str(s["name"])) and _places._sample_words.visible, "no line with the name")
		_gs.state["money"] = 999  # whatever happens there is undone on the way out
		_gs.state["bag"].append("medal")
	_f9()
	await _settle()
	_check(current_scene.name == "Cellar", "after the last sample: %s, not the cellar" % current_scene.name)
	_check(not _places._sample_words.visible, "the sample's line stayed in the cellar")
	for k in watched:
		# the clock runs again once home, so give it the fade's few game minutes of slack
		if k == "minutes":
			_check(absf(float(_gs.state[k]) - float(str_to_var(before[k]))) < 2.0, "minutes %s -> %s" % [before[k], _gs.state[k]])
		else:
			_check(var_to_str(_gs.state[k]) == before[k], "%s changed: %s -> %s" % [k, before[k], _gs.state[k]])
	_check(root.get_node("WorldClock").is_processing(), "the clock stayed stopped")
	var run := Node.new()
	var script := GDScript.new()
	script.source_code = "extends Node\nvar running := true\n"
	script.reload()
	run.set_script(script)
	run.name = "RaidRun"
	current_scene.add_child(run)
	_f9()
	await _settle()
	_check(current_scene.name == "Cellar", "F9 worked during a raid")
	print("SAMPLES %s (%d sample(s))" % ["OK" if _bad == 0 else "FAIL", real])
	quit(0 if _bad == 0 else 1)
