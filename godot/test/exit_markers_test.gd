# Headless test of the exit markers and the bike exit of depot 6 (#404, #321; scripts/exit_markers.gd).
#   godot --headless --path godot -s res://test/exit_markers_test.gd
# Checks: depot 6's way out is a bike; the "exit_markers" action exists on X; the label text format; labels are hidden until the
# key is held, show "Wyjazd: rower · N m" with a live distance while it is held, and hide again on release.
# Prints "EXIT MARKERS OK" (exit 0) or "EXIT MARKERS FAIL: <reason>" (exit 1).
extends SceneTree

const Markers := preload("res://scripts/exit_markers.gd")
const Controls := preload("res://scripts/controls.gd")

var _fails: Array[String] = []

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	_check(Markers.marker_text("rower", 41.6) == "Wyjazd: rower · 42 m", "text format: " + Markers.marker_text("rower", 41.6))
	if not InputMap.has_action("exit_markers"):
		Controls.register()
	_check(InputMap.has_action("exit_markers") and Controls.key_of("exit_markers") == KEY_X, "exit_markers is not on X")
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var run := b.get_node("RaidRun")
	_check(run.get("vehicle_kind") == "bike", "the exit is not a bike")
	# The ride ends at home (the allotments), so the prompt must not promise the cellar (#1213).
	var door_text := String(b.get_node("BikeDoor").get("prompt_text"))
	_check(door_text == "Wsiądź na rower i wracaj do domu", "the door prompt is '%s'" % door_text)
	var em := b.get_node("ExitMarkers") as CanvasLayer
	var labels: Array = em.get_children().filter(func(c): return c is Label)
	_check(labels.size() == 1, "%d labels (want 1: the bike)" % labels.size())
	# stand 5 m in front of the bike, looking at it (+z)
	var player := b.get_node("Player") as CharacterBody3D
	player.position = Vector3(35, 0.02, 30.5)
	player.rotation.y = PI
	for i in 3:
		await process_frame
	var l := labels[0] as Label
	_check(not l.visible, "label visible without the key held")
	Input.action_press("exit_markers")
	for i in 3:
		await process_frame
	_check(l.visible, "label hidden while X is held (looking at the bike)")
	_check(l.text.begins_with("Wyjazd: rower · "), "label text: " + l.text)
	var m := (l.text.get_slice("· ", 1)).to_int()
	_check(m >= 4 and m <= 6, "distance %d m, want about 5" % m)
	player.position = Vector3(35, 0.02, 20.5)
	for i in 3:
		await process_frame
	_check((l.text.get_slice("· ", 1)).to_int() >= 14, "distance did not follow the player: " + l.text)
	Input.action_release("exit_markers")
	for i in 3:
		await process_frame
	_check(not l.visible, "label still visible after release")
	b.queue_free()
	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("EXIT MARKERS OK")
		quit(0)
	else:
		for f in _fails:
			print("EXIT MARKERS FAIL: ", f)
		quit(1)
