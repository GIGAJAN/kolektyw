# Headless check of the elevator build site in the courtyard: every stage 0..6 shows the right parts and colliders.
# Run: godot --headless --path godot -s res://test/elevator_test.gd     Prints "ELEVATOR OK" or "ELEVATOR FAIL: <reason>".
extends SceneTree

const PARTS := ["Marking", "Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power", "Stage4_Tether", "Stage5_Control", "Stage6_Launch", "Stage6_Rope"]
# stage -> names that must be visible
const EXPECT := {
	0: ["Marking", "Junk"],
	1: ["Junk", "Stage1_Foundation"],
	2: ["Junk", "Stage1_Foundation", "Stage2_Tower"],
	3: ["Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power"],
	4: ["Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power", "Stage4_Tether"],
	5: ["Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power", "Stage4_Tether", "Stage5_Control"],
	6: ["Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power", "Stage4_Tether", "Stage5_Control", "Stage6_Launch", "Stage6_Rope"],
}
const SOLID := {0: 1, 1: 2, 2: 2, 3: 3, 4: 3, 5: 4, 6: 5}  # stage colliders switched on

func _fail(msg: String) -> void:
	print("ELEVATOR FAIL: " + msg)
	quit(1)

func _initialize() -> void:
	var scene := (load("res://scenes/places/courtyard.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var site := scene.get_node_or_null("ElevatorSite")
	if site == null:
		return _fail("no ElevatorSite node in the courtyard")
	if int(site.get("stage")) != 0:
		return _fail("default stage is not 0")
	# The main look must not hold the site a second time.
	for n in (scene.get_node("Look") as Node).find_children("*", "Node3D", true, false):
		if String(n.name) in PARTS:
			return _fail("courtyard Look still contains " + String(n.name))
	var parts := {}
	for n in site.find_children("*", "Node3D", true, false):
		if String(n.name) in PARTS:
			parts[String(n.name)] = n
	for p in PARTS:
		if not parts.has(p):
			return _fail("site glb has no node " + p)
	await process_frame
	for stage in range(7):
		site.call("set_stage", stage)
		await process_frame
		for p in PARTS:
			var want: bool = p in (EXPECT[stage] as Array)
			if (parts[p] as Node3D).visible != want:
				return _fail("stage %d: %s visible=%s, expected %s" % [stage, p, (parts[p] as Node3D).visible, want])
		var solid := 0
		for body in site.get_node("Colliders").get_children():
			if not (body.get_child(0) as CollisionShape3D).disabled:
				solid += 1
		if solid != int(SOLID[stage]):
			return _fail("stage %d: %d colliders on, expected %d" % [stage, solid, SOLID[stage]])
		print("stage %d ok: %d parts, %d colliders" % [stage, (EXPECT[stage] as Array).size(), solid])
	# F6 steps through the stages and wraps around (debug builds, which headless runs are).
	site.call("set_stage", 6)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F6
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	if int(site.get("stage")) != 0:
		return _fail("F6 from stage 6 did not wrap to 0 (stage = %d)" % int(site.get("stage")))
	print("ELEVATOR OK")
	quit(0)
