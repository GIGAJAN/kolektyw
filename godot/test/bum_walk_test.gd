# The kloszard does not limp or hop (#1237): played at 60 frames a second, standing and crouched, at four speeds, three seeds. How far
# his head goes up and down in a step, that the left and the right step take it equally low and high, that it never jumps (also when he
# starts, stops, changes speed, crouches), and where his lowest sole is.
#   godot --headless --path godot -s res://test/bum_walk_test.gd
# Prints "BUM WALK OK" (exit 0) or "BUM WALK FAIL: <reason>" (exit 1).
extends SceneTree

const FRAME := 1.0 / 60.0
const TRAVEL := {0.0: 0.010, 1.8: 0.045, 3.0: 0.065, 4.0: 0.065}   # m in one step; standing it is his breath
const EVEN := 0.005         # the lowest (highest) heads of two steps one after the other; standing there are no steps
const JUMP := 0.005         # one frame off the line between the frame before and the one after
const SOLE_WALK := 0.020
const SOLE_REST := Vector2(-0.0005, 0.005)

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _sole(man: BumFigure) -> float:
	var low := INF
	for tag: String in ["footL", "footR"]:
		for mi: MeshInstance3D in (man.parts[tag] as Node3D).find_children("*", "MeshInstance3D", true, false):
			for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				low = minf(low, (mi.global_transform * v).y)
	return low

func _man(look: int) -> BumFigure:
	var man := BumFigure.create(Palette.BRICK, look)
	root.add_child(man)
	man.set_process(false)   # played by hand, a frame at a time
	return man

# The furthest any frame is off the line between its neighbours.
func _jump(heads: Array) -> float:
	var out := 0.0
	for i in range(1, heads.size() - 1):
		out = maxf(out, absf(heads[i] - (heads[i - 1] + heads[i + 1]) / 2.0))
	return out

func _steady(look: int, crouched: bool, speed: float) -> void:
	var man := _man(look)
	man.set_crouched(crouched)
	man.set_speed(speed)
	man.snap()
	var heads := []
	var steps := {}          # number of the step -> [lowest, highest head]
	var sole := Vector2(INF, -INF)
	for i in 480:
		man._process(FRAME)
		var h := man.head_height()
		var low := _sole(man)
		heads.append(h)
		sole = Vector2(minf(sole.x, low), maxf(sole.y, low))
		var step := floori(float(man.get("_phase")) / PI)
		var was: Vector2 = steps.get(step, Vector2(INF, -INF))
		steps[step] = Vector2(minf(was.x, h), maxf(was.y, h))
	var whole: Array = steps.values().slice(1, -1)   # the first and the last step are cut off
	var travel := 0.0
	var apart := Vector2.ZERO
	for i in whole.size():
		travel = maxf(travel, whole[i].y - whole[i].x)
		if i > 0:
			apart = apart.max((whole[i] - whole[i - 1]).abs())
	var fastest := 0.0
	for i in range(1, heads.size()):
		fastest = maxf(fastest, absf(heads[i] - heads[i - 1]))
	var what := "%s %.1f m/s, seed %d" % ["crouched" if crouched else "upright", speed, look]
	print("%s: head travels %.1f mm a step; dips %.1f and %.1f mm under his highest; two steps differ by %.1f (low) and %.1f (high); off the line %.1f, at most %.1f a frame; lowest sole %.1f to %.1f mm" % [what,
			travel * 1000.0, (heads.max() - whole[2].x) * 1000.0, (heads.max() - whole[3].x) * 1000.0, apart.x * 1000.0, apart.y * 1000.0, _jump(heads) * 1000.0, fastest * 1000.0, sole.x * 1000.0, sole.y * 1000.0])
	_check(travel <= TRAVEL[speed], "%s: his head travels %.4f m in a step" % [what, travel])
	_check(speed == 0.0 or (apart.x <= EVEN and apart.y <= EVEN), "%s: one step takes his head %.4f m lower, %.4f m higher than the next" % [what, apart.x, apart.y])
	_check(_jump(heads) <= JUMP, "%s: his head jumps %.4f m" % [what, _jump(heads)])
	var due := SOLE_REST if speed == 0.0 else Vector2(-SOLE_WALK, SOLE_WALK)
	_check(sole.x >= due.x and sole.y <= due.y, "%s: his lowest sole is %.4f to %.4f m over the ground" % [what, sole.x, sole.y])
	man.queue_free()

# Starting, stopping, changing speed, crouching and getting up, each at 8 moments of the step. Crouching takes the whole man down in a
# ninth of a second, so the walk is measured against the same man doing the same without walking.
func _changes(look: int) -> void:
	for q: Array in [["starting", 0.0, 4.0, false, false], ["stopping", 4.0, 0.0, false, false], ["speeding up", 1.8, 4.0, false, false], ["slowing down", 4.0, 1.8, false, false],
			["crouching at a walk", 1.8, 1.8, false, true], ["crouching at a run", 4.0, 4.0, false, true], ["getting up at a run", 4.0, 4.0, true, false], ["stopping in a crouch", 4.0, 0.0, true, true]]:
		var worst := 0.0
		var sole := Vector2(INF, -INF)
		for moment in 8:
			var man := _man(look)
			var still := _man(look)
			for m: BumFigure in [man, still]:
				m.set_crouched(q[3])
			man.set_speed(q[1])
			man.snap()
			still.snap()
			man.set("_phase", moment * PI / 8.0)
			var heads := []
			for i in 90:
				if i == 20:
					man.set_speed(q[2])
					for m: BumFigure in [man, still]:
						m.set_crouched(q[4])
				man._process(FRAME)
				still._process(FRAME)
				var low := _sole(man)
				sole = Vector2(minf(sole.x, low), maxf(sole.y, low))
				heads.append(man.head_height() - still.head_height())
			worst = maxf(worst, _jump(heads))
			man.queue_free()
			still.queue_free()
		print("%s, seed %d: off the line by at most %.1f mm; lowest sole meanwhile %.1f to %.1f mm" % [q[0], look, worst * 1000.0, sole.x * 1000.0, sole.y * 1000.0])
		_check(worst <= JUMP, "%s: his head jumps %.4f m" % [q[0], worst])

func _run() -> void:
	await process_frame   # the tree is not ready inside _initialize
	for look: int in [1, 7919, 15839]:
		for crouched: bool in [false, true]:
			for speed: float in TRAVEL:
				_steady(look, crouched, speed)
		_changes(look)
	if _fails.is_empty():
		print("BUM WALK OK")
		quit(0)
	else:
		print("BUM WALK FAIL: " + "; ".join(_fails.slice(0, 8)) + (" and %d more" % (_fails.size() - 8) if _fails.size() > 8 else ""))
		quit(1)
