# Headless check of the elevator build site on the allotments: every stage 0..6 shows the right parts and colliders.
# Then the build board (#688): one bill line per need with the real numbers, giving by mouse and keys does what donate() does, a
# full stage is stamped and the ring moves on, nothing of the old paper panel is left.
# Run: godot --headless --path godot -s res://test/elevator_test.gd     Prints "ELEVATOR OK" or "ELEVATOR FAIL: <reason>".
extends SceneTree

const PARTS := ["Marking", "Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power", "Stage4_Tether", "Stage5_Control", "Stage6_Launch"]
# stage -> names that must be visible
const EXPECT := {
	0: ["Marking", "Junk"],
	1: ["Junk", "Stage1_Foundation"],
	2: ["Junk", "Stage1_Foundation", "Stage2_Tower"],
	3: ["Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power"],
	4: ["Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power", "Stage4_Tether"],
	5: ["Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power", "Stage4_Tether", "Stage5_Control"],
	6: ["Junk", "Stage1_Foundation", "Stage2_Tower", "Stage3_Power", "Stage4_Tether", "Stage5_Control", "Stage6_Launch"],
}
const SOLID := {0: 3, 1: 11, 2: 12, 3: 14, 4: 15, 5: 15, 6: 15}  # stage colliders switched on (data/plots/elevator.json "bodies")

func _fail(msg: String) -> void:
	print("ELEVATOR FAIL: " + msg)
	quit(1)

func _initialize() -> void:
	var scene := (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var site := scene.get_node_or_null("ElevatorSite")
	if site == null:
		return _fail("no ElevatorSite node on the plots")
	if int(site.get("stage")) != 0:
		return _fail("default stage is not 0")
	# The main look must not hold the site a second time.
	for n in (scene.get_node("Look") as Node).find_children("*", "Node3D", true, false):
		if String(n.name) in PARTS:
			return _fail("the plots Look still contains " + String(n.name))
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
	if not await _board_part(scene, site):
		return
	print("ELEVATOR OK")
	quit(0)

# ---- the build board ----

const Elevator := preload("res://scripts/elevator_logic.gd")
const ElevatorArt := preload("res://scripts/elevator_drawing_art.gd")

func _board_part(yard: Node, site: Node) -> bool:
	var gs := root.get_node("GameState")
	gs.reset_state()
	DirAccess.remove_absolute("user://save.json")
	current_scene = yard
	var panel := site.get_node("ElevatorPanel")
	var stage_seen := []
	panel.stage_completed.connect(func(n: int) -> void: stage_seen.append(n))
	for n: String in ["blueprint", "bill", "sack"]:  # the baked pictures are the painter's
		var baked := Image.load_from_file(ProjectSettings.globalize_path("res://materials/elevator/%s.png" % n))  # the import repaints see-through pixels
		if baked.get_data() != ElevatorArt.paint(n).get_data():
			_fail("materials/elevator/%s.png is not a fresh bake" % n)
			return false
	# Stage 2 (aluminium 35, steel 30) with something for each, 5 kg of steel already there.
	gs.state["elevator"] = {"stage": 1, "donated": {"steel": 5.0}}
	gs.add_metal("steel", 70.0)
	gs.add_metal("aluminium", 18.0)
	panel.open()
	var view: Control = panel.view
	if view.ringed != 1 or not paused:
		_fail("the ring is on stage %d, expected 1 (paused %s)" % [view.ringed, paused])
		return false
	var t0 := Time.get_ticks_msec()
	panel.refill()
	print("drawing the board again: %d ms" % (Time.get_ticks_msec() - t0))
	var lines: Array = panel.bill_entries().map(func(e: Dictionary) -> String: return "%s %s" % [e["text"], e["amounts"]])
	if lines != ["ALUMINIUM 0 / 35 KG", "STAL 5 / 30 KG"]:
		_fail("the bill says %s" % [lines])
		return false
	for kind in ["Button", "PanelContainer", "VBoxContainer", "HBoxContainer", "ProgressBar", "ScrollContainer"]:
		if not panel.find_children("*", kind, true, false).is_empty():
			_fail("a %s of the old panel is still there" % kind)
			return false
	if view.heaps.size() != 2 or view.portions.size() != 2:
		_fail("%d heaps and %d buckets on the tarpaulin, expected 2 and 2" % [view.heaps.size(), view.portions.size()])
		return false
	if not _all_pointable(view):
		return false
	# The mouse on the bucket: one step of 10 kg, exactly what donate("steel", 10) would do.
	var pieces: int = view.stacks["steel"].size()
	_click(view, "some:steel")
	if view.focused != "some:steel" or not _is(gs, "steel", 15.0, 60.0):
		_fail("a click on the steel bucket gave %s, left %s" % [Elevator.donated(gs, "steel"), gs.state["metals"].get("steel")])
		return false
	if view.stacks["steel"].size() <= pieces:
		_fail("the delivered pile did not grow (%d pieces)" % pieces)
		return false
	# Enter on the heap: all 18 kg of aluminium go, the heap is gone, the line is not full yet.
	view.focus("aluminium")
	var enter := InputEventAction.new()
	enter.action = "ui_accept"
	enter.pressed = true
	root.push_input(enter, true)
	if not _is(gs, "aluminium", 18.0, 0.0) or view.heaps.has("aluminium"):
		_fail("Enter on the aluminium gave %s" % Elevator.donated(gs, "aluminium"))
		return false
	view.picked.emit("row:aluminium")  # nothing left to give: nothing happens
	view.picked.emit("steel")
	if not _is(gs, "steel", 30.0, 45.0) or not bool(panel.bill_entries()[1]["full"]) or view.stacks["steel"].size() != view.pieces_for(1.0):
		_fail("the rest of the steel: given %s, left %s" % [Elevator.donated(gs, "steel"), gs.state["metals"].get("steel")])
		return false
	# The last delivery: stamped, then the ring moves on, then the board closes and the site grows.
	gs.add_metal("aluminium", 20.0)
	panel.refill()
	var heat := float(gs.state["heat"])
	view.picked.emit("aluminium")
	if Elevator.stage_index(gs) != 2 or absf(float(gs.state["metals"]["aluminium"]) - 3.0) > 1e-6 or absf(float(gs.state["heat"]) - heat - 15.0) > 1e-6:
		_fail("completing the tower: stage %d, aluminium left %s" % [Elevator.stage_index(gs), gs.state["metals"].get("aluminium")])
		return false
	if not panel.is_open or not view.stamped or view.ringed != -1 or not stage_seen.is_empty():
		_fail("the finished stage is not shown on the board")
		return false
	await create_timer(1.6).timeout
	if not panel.is_open or view.ringed != 2:
		_fail("the ring did not move to the next stage (%d)" % view.ringed)
		return false
	await create_timer(2.2).timeout
	if panel.is_open or paused or stage_seen != [2] or int(site.get("stage")) != 2:
		_fail("after the stamp: open %s, paused %s, told %s, site %s" % [panel.is_open, paused, stage_seen, site.get("stage")])
		return false
	# Leaving during the stamp tells the site too; three precious needs, then money, then nothing at all.
	gs.state["elevator"] = {"stage": 4, "donated": {"silver": 0.4, "gold": 0.015}}
	gs.add_metal("palladium", 0.5)
	panel.open()
	lines = panel.bill_entries().map(func(e: Dictionary) -> String: return e["amounts"])
	if lines != ["400 / 400 G", "15 / 15 G", "0 / 10 G"] or not _all_pointable(panel.view):
		_fail("the bill of the control stage says %s" % [lines])
		return false
	panel.view.picked.emit("palladium")
	panel.close()
	if stage_seen != [2, 5] or int(site.get("stage")) != 5:
		_fail("leaving early did not tell the site (%s)" % [stage_seen])
		return false
	gs.state["money"] = 26000
	panel.open()
	if panel.bill_entries()[0]["amounts"] != "0 / 25 000" or not _all_pointable(panel.view):
		_fail("the bill of the launch says %s" % [panel.bill_entries()[0]["amounts"]])
		return false
	panel.view.picked.emit("some:money")
	if int(gs.state["money"]) != 25000 or Elevator.donated(gs, "money") != 1000.0:
		_fail("one bundle took %d" % (26000 - int(gs.state["money"])))
		return false
	panel.view.picked.emit("money")
	panel.close()
	panel.open()
	if not Elevator.is_finished(gs) or panel.view.ringed != -1 or not panel.view.heaps.is_empty() or not panel.bill_entries().is_empty():
		_fail("the finished elevator still asks for something")
		return false
	panel.close()
	gs.reset_state()
	DirAccess.remove_absolute("user://save.json")
	print("board ok: bill, bucket, heap, stamp, ring, money, finished")
	return true

func _is(gs: Node, id: String, given: float, left: float) -> bool:
	return absf(Elevator.donated(gs, id) - given) < 1e-6 and absf(float(gs.state["metals"].get(id, 0.0)) - left) < 1e-6

func _all_pointable(view: Control) -> bool:
	for id: String in view.ids():
		var got: String = view.pick_at(view.on_picture(id))
		if got != id or not Rect2(Vector2.ZERO, view.vp.size).has_point(view.on_picture(id)):
			_fail("pointing at %s (%s) picks '%s'" % [id, view.on_picture(id), got])
			return false
	return true

func _click(view: Control, id: String) -> void:
	var p: Vector2 = view.on_picture(id) / Vector2(view.vp.size) * view.size
	var move := InputEventMouseMotion.new()
	move.position = p
	root.push_input(move, true)
	var click := InputEventMouseButton.new()
	click.position = p
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
