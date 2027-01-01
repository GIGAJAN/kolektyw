# The night frame of a raid may only darken the picture (#1215): it multiplies, its colour is nearly black, and its strength is
# nightEdge at night, 0 by day and in between at dawn. What it does to real pixels: tools/night_frame_shots.gd.
#   godot --headless --path godot -s res://test/night_frame_test.gd
extends SceneTree

const RaidRun := preload("res://scripts/raid_run.gd")
const GameData := preload("res://scripts/game_data.gd")
const NightGate := preload("res://scripts/night_gate.gd")

var _bad := 0

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("  FAIL ", what)

func _run() -> void:
	await process_frame
	var gs: Node = root.get_node("GameState")
	var run: Node3D = RaidRun.new()   # never in the tree: only its frame is built, no raid starts
	run.set("_gs", gs)
	run.call("_build_edge")
	var edge: Control = run.get("_edge")
	var mat := edge.material as ShaderMaterial
	_check(mat != null, "the frame is painted over the picture, not multiplied with it")
	if mat != null:
		_test_darkens(mat)
		_test_hours(run, mat, gs)
	run.free()
	if _bad == 0:
		print("NIGHT FRAME OK")
	quit(0 if _bad == 0 else 1)

func _test_darkens(mat: ShaderMaterial) -> void:
	var modes := RegEx.create_from_string("render_mode([^;]*);").search(mat.shader.code)
	_check(modes != null and "blend_mul" in modes.get_string(1), "the shader does not multiply the picture")
	var c: Color = mat.get_shader_parameter("edge_color")
	_check(maxf(c.r, maxf(c.g, c.b)) < 0.1, "the edge colour %s is not nearly black" % c)

func _test_hours(run: Node, mat: ShaderMaterial, gs: Node) -> void:
	var full := float(GameData.load_data("raid")["RAID"]["nightEdge"])
	_check(full > 0.0 and full <= 1.0, "nightEdge is %.2f" % full)
	var sunrise := NightGate.sun_times(int(gs.state["day"])).x
	for row: Array in [[1380.0, full, full], [720.0, 0.0, 0.0], [sunrise, full * 0.4, full * 0.6]]:
		gs.state["minutes"] = row[0]
		run.call("_update_edge")
		var s: float = mat.get_shader_parameter("strength")
		print("  %s  strength %.3f" % [RaidRun.WorldClock.time_text(row[0]), s])
		_check(s >= row[1] - 0.001 and s <= row[2] + 0.001, "strength %.3f at minute %.0f, wanted %.2f to %.2f" % [s, row[0], row[1], row[2]])
