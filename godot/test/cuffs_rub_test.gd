# Headless test of rubbing the cuffs through (#241 stage 2: scripts/cuffs_rub.gd).
#   godot --headless --path godot -s res://test/cuffs_rub_test.gd
# Prints "CUFFS RUB OK" (exit 0) or "CUFFS RUB FAIL: <reason>" (exit 1).
extends SceneTree

const RubScript := preload("res://scripts/cuffs_rub.gd")

var _fails: Array[String] = []

func _initialize() -> void:
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _finish() -> void:
	if _fails.is_empty():
		print("CUFFS RUB OK")
		quit(0)
	else:
		for f in _fails:
			printerr("CUFFS RUB FAIL: " + f)
		quit(1)

func _new_rub() -> Node:
	var r: Node = RubScript.new()
	root.add_child(r)
	r.set_process(false)
	return r

# Runs on until the marker is at `at` (0..1) of the next beat.
func _to(r: Node, at: float) -> void:
	var b: float = r.call("beat")
	var t := (floorf(r.get("time") / b) + at) * b
	if t <= r.get("time") + 0.001:
		t += b
	r.call("step", t - r.get("time"))

func _run() -> void:
	await process_frame
	_case_logic()
	_finish()

func _case_logic() -> void:
	var r := _new_rub()
	var opened := [0]
	r.connect("opened", func(): opened[0] += 1)
	for i in 12:
		_to(r, 0.5)
		r.call("press", -1 if i % 2 == 0 else 1)
	_check(opened[0] == 1 and r.get("progress") == 12, "(1) 12 on-beat presses should open, progress %d" % r.get("progress"))
	print("CUFFS RUB case 1: 12 on-beat presses, progress %d, opened after %.2f s" % [r.get("progress"), r.get("time")])
	r.free()
	r = _new_rub()
	for i in 12:
		_to(r, 0.05)
		r.call("press", -1 if i % 2 == 0 else 1)
	_check(r.get("progress") == 0 and not r.get("done"), "(2) off-beat presses must not count, progress %d" % r.get("progress"))
	print("CUFFS RUB case 2: 12 off-beat presses, progress %d" % r.get("progress"))
	for i in 3:
		_to(r, 0.5)
		r.call("press", -1 if i % 2 == 0 else 1)
	var before: int = r.get("progress")
	var side: int = r.get("last_side")
	_to(r, 0.5)
	r.call("press", side)
	_check(r.get("progress") == before - 1, "(3) the same key twice should take one back: %d -> %d" % [before, r.get("progress")])
	print("CUFFS RUB case 3: same key twice, progress %d -> %d" % [before, r.get("progress")])
	before = r.get("progress")
	_to(r, 0.45)
	r.call("press", -side)
	r.call("press", side)   # a second stroke in the same window does not count
	_check(r.get("progress") == before, "(3) two strokes in one window: %d -> %d" % [before, r.get("progress")])
	r.free()
