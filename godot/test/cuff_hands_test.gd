# Headless test of your own hands in the two handcuff games (#955: cuff_hands_view.gd, cuff_pick_view.gd, cuff_rub_view.gd): what they show
# is what the game's numbers say. The rules themselves are tested in cuffed_state_test.gd, cuffs_rub_test.gd and hurt_arms_test.gd.
# (1) the wire turns with `pos`, sinks in exactly on the sweet spot, the toothed arm creeps out with `held`, forcing reddens the fingers,
# the end springs the bracelet; (2) the fingers hold the wire at every angle; (3) the link sits in the groove exactly while a stroke would
# count, the cuts count the strokes; (4) afterwards the right hands come back; (5) no old board left; (6) the pictures equal a fresh bake.
#   godot --headless --path godot -s res://test/cuff_hands_test.gd
# Prints "CUFF HANDS OK" (exit 0) or "CUFF HANDS FAIL: <reason>" (exit 1). How it looks: tools/cuff_hands_shot.gd.
extends SceneTree

const Pick := preload("res://scripts/wire_pick.gd")
const Rub := preload("res://scripts/cuffs_rub.gd")
const PickView := preload("res://scripts/cuff_pick_view.gd")
const RubView := preload("res://scripts/cuff_rub_view.gd")
const Art := preload("res://scripts/cuff_hands_art.gd")
const DT := 1.0 / 60.0
const MAX_TRIANGLES := 5000

class FakePlayer extends Node3D:
	var arms := true
	func show_arms(on: bool) -> void:
		arms = on

class FakeCuffs extends Node:
	var cuffed := true
	var grabbed := false
	var hands_free: bool:
		get: return not cuffed and not grabbed
	var player := FakePlayer.new()
	var _hands := Node3D.new()

var _fails: Array[String] = []

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _view(script: GDScript, game: Node, cuffs: Node) -> Node3D:
	game.set_process(false)
	var v: Node3D = script.new()
	v.set("game", game)
	v.set("cuffs", cuffs)
	root.add_child(v)
	v.set_process(false)
	return v

func _go(v: Node3D, seconds: float) -> void:
	for i in roundi(seconds / DT):
		if not v.is_queued_for_deletion():
			v.call("step", DT)

func _run() -> void:
	await process_frame
	_case_pick()
	_case_broke()
	_case_rub()
	_case_files()
	if _fails.is_empty():
		print("CUFF HANDS OK")
	for f in _fails:
		printerr("CUFF HANDS FAIL: " + f)
	quit(0 if _fails.is_empty() else 1)

func _triangles(v: Node3D) -> int:
	var n := 0
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		n += m.mesh.get_faces().size() / 3
	for m: MultiMeshInstance3D in v.find_children("*", "MultiMeshInstance3D", true, false):
		n += m.multimesh.mesh.get_faces().size() / 3 * m.multimesh.instance_count
	return n

func _case_pick() -> void:
	var cuffs := FakeCuffs.new()
	var pick := Pick.new()
	root.add_child(pick)
	var v := _view(PickView, pick, cuffs)
	_check(not cuffs._hands.visible, "(4) the joined hands should be hidden while you pick")
	var swing: float = v.cfg["swingDeg"]
	pick.target = 0.8
	var worst := 0.0
	for p: float in [0.0, 0.25, 0.5, 0.65, 1.0]:
		pick.pos = p
		_go(v, 0.4)
		_check(absf(v.angle - lerpf(-swing, swing, p)) < 0.01, "(1) at pos %.2f the wire is turned %.1f degrees" % [p, v.angle])
		_check(v.out_m > float(v.cfg["looseM"]) * 0.95, "(1) off the spot (pos %.2f) the wire sank in: %.4f m out" % [p, v.out_m])
		worst = maxf(worst, _finger_gap(v))
	_check(worst < 0.012, "(2) the nearest finger tip is %.1f mm from the wire" % (worst * 1000.0))
	pick.pos = pick.target + pick.sweet_width() * 0.45
	_go(v, 0.4)
	_check(v.out_m < 0.001 and v.jaw == 0.0, "(1) on the spot the wire should sink in: %.4f m out, arm %.1f degrees" % [v.out_m, v.jaw])
	pick.held = float(pick.cfg["holdSeconds"]) * 0.7
	_go(v, 0.1)
	var part: float = v.jaw
	_check(part > 0.0 and part < float(v.cfg["jawDeg"]), "(1) after 70 percent of the hold the toothed arm is out %.1f degrees" % part)
	_check(v.red == 0.0, "(1) red fingers without force")
	pick.strain = 0.05
	_go(v, 0.05)
	_check(v.red == 1.0 and v.skin.get_shader_parameter("force") == 1.0, "(1) forcing should redden the fingers: %.2f" % v.red)
	pick.strain = 0.0
	_go(v, 1.0)
	_check(v.red == 0.0, "(1) the red should fade: %.2f" % v.red)
	var tris := _triangles(v)
	_check(tris < MAX_TRIANGLES, "%d triangles" % tris)
	v.call("end", "opened")
	v.call("end", "stopped")   # the game closes right after: the first word counts
	cuffs.cuffed = false
	pick.free()
	_go(v, 0.4)
	_check(v.jaw > float(v.cfg["sprungDeg"]) * 0.95, "(1) the bracelet should spring: %.1f degrees" % v.jaw)
	_check(not cuffs.player.arms, "(4) the arms with the torch should wait until the bracelet has sprung")
	_go(v, 1.0)
	_check(v.is_queued_for_deletion() and cuffs.player.arms, "(4) then the arms should come back")
	print("CUFF HANDS pick: wire %.0f..%.0f degrees, finger tips at most %.1f mm from it, arm %.1f degrees at 70 percent, %d triangles" % [-swing, swing, worst * 1000.0, part, tris])

# From the point the fingers should hold to the nearest skin.
func _finger_gap(v: Node3D) -> float:
	var at: Vector3 = v._arm.transform * v._grip
	var skin := v.right.get_child(0) as MeshInstance3D
	var best := 9.0
	for p in skin.mesh.get_faces():
		best = minf(best, (v.right.transform * p).distance_to(at))
	return best

func _case_broke() -> void:
	var cuffs := FakeCuffs.new()
	var pick := Pick.new()
	root.add_child(pick)
	var v := _view(PickView, pick, cuffs)
	_go(v, 0.3)
	v.call("end", "broke")
	pick.free()
	_go(v, 2.0)
	_check(v.is_queued_for_deletion() and cuffs._hands.visible, "(4) after a snapped wire the joined hands should be back")

func _case_rub() -> void:
	var cuffs := FakeCuffs.new()
	var rub := Rub.new()
	root.add_child(rub)
	var v := _view(RubView, rub, cuffs)
	var wrong := 0
	for i in 200:
		rub.step(rub.beat() / 23.0)
		v.call("step", DT)
		if v.in_groove != rub.on_beat():
			wrong += 1
		if rub.on_beat():
			_check(absf(v.shift) < 0.012, "(3) the link is %.1f mm beside the groove while a stroke counts" % (v.shift * 1000.0))
	_check(wrong == 0, "(3) the groove is wrong at %d of 200 moments" % wrong)
	for n in 12:
		rub.time = rub.beat() * (100 + n + 0.5)
		var side := -1 if n % 2 == 0 else 1
		_go(v, DT)
		_check(signf(v._way) == side, "(3) the chain goes the wrong way before stroke %d" % (n + 1))
		rub.press(side)
		v.call("stroke", side, true)
		_go(v, DT * 2)
		_check(v.cuts.visible_instance_count == n + 1, "(3) after %d strokes there are %d cuts" % [n + 1, v.cuts.visible_instance_count])
	_check(rub.progress == int(rub.cfg["strokes"]) and is_equal_approx(v.nick, 1.0), "(3) the link should be through: %.2f" % v.nick)
	var tris := _triangles(v)
	_check(tris < MAX_TRIANGLES, "%d triangles" % tris)
	v.call("end", "opened")
	cuffs.cuffed = false
	_go(v, 0.4)
	var apart: float = v._halves[0].position.distance_to(v._halves[1].position)
	_check(apart > 0.1, "(3) the two halves of the link should fly apart: %.3f m" % apart)
	_go(v, 1.0)
	_check(v.is_queued_for_deletion() and cuffs.player.arms, "(4) the arms should come back after the chain parted")
	print("CUFF HANDS rub: 200 moments right, 12 cuts, halves %.2f m apart, %d triangles" % [apart, tris])
	rub.free()

func _case_files() -> void:
	for path in ["res://scripts/wire_pick.gd", "res://scripts/cuffs_rub.gd", "res://scripts/cuff_hands_view.gd"]:
		var text := FileAccess.get_file_as_string(path)
		for old in ["RaggedUI", "HudTape", "draw_rect"]:
			_check(not old in text, "(5) %s still uses %s" % [path, old])
	for n: String in Art.NAMES:
		var fresh := Art.paint(n)
		var kept := Image.load_from_file(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
		kept.convert(fresh.get_format())
		_check(kept.get_data() == fresh.get_data(), "(6) %s.png is not a fresh bake: run tools/bake_cuff_hands.gd" % n)
		var seen := {}
		for y in fresh.get_height():
			for x in fresh.get_width():
				seen[fresh.get_pixel(x, y).to_rgba32()] = true
		_check(seen.size() <= 24 and fresh.get_width() == 512, "(6) %s.png: %d colours" % [n, seen.size()])
