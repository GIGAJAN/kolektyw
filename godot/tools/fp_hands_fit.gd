# Works out how the new first-person hands (#837) close on the torch and on the bandage, and measures how well they do. The thing is let
# into the palm until it touches, each finger is curled joint by joint until its skin touches, the thumb is laid on from the other side.
# Prints the numbers for data/player.json HANDS.newHands.
#   godot --headless --path godot -s res://tools/fp_hands_fit.gd [-- torch bandage]
# The measuring half is also what test/fp_hands_new_test.gd uses.
extends SceneTree

const HandMesh := preload("res://scripts/fp_hand_mesh.gd")
const TorchNew := preload("res://scripts/fp_torch_new.gd")
const LeftHand := preload("res://scripts/fp_left_hand.gd")
const Grips := preload("res://tools/left_hand_grips.gd")
const GameData := preload("res://scripts/game_data.gd")
const GAP := 0.0004                # metres kept between the skin and the thing
const MOST := [86.0, 100.0, 62.0]  # degrees each finger joint closes at most

# Points all over the skin (corners, edges, middles) of the parts asked for.
static func skin(faces: Array, parts: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for f: Array in faces:
		if int(f[0][2]) in parts:
			var a: Vector3 = f[0][0]
			var b: Vector3 = f[1][0]
			var c: Vector3 = f[2][0]
			out.append_array([a, (a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5, (a + b + c) / 3.0, a * 0.75 + b * 0.25, a * 0.25 + b * 0.75])
	return out

## The smallest distance of the skin to a thing (metres, negative inside it). `off`: point in the hand's frame -> distance.
static func gap(faces: Array, parts: Array, off: Callable) -> float:
	var best := 9.0
	for p in skin(faces, parts):
		best = minf(best, off.call(p))
	return best

## How deep the deepest of these points is under the closed skin, 0 = none (the skin goes all the way round a point that is inside).
static func under_skin(faces: Array, points: PackedVector3Array) -> float:
	var deep := 0.0
	var tris := faces.filter(func(f: Array) -> bool: return int(f[0][2]) < 7)
	for p in points:
		var round := 0.0
		for f: Array in tris:
			var a: Vector3 = f[0][0] - p
			var b: Vector3 = f[1][0] - p
			var c: Vector3 = f[2][0] - p
			var la := a.length()
			var lb := b.length()
			var lc := c.length()
			round += 2.0 * atan2(a.dot(b.cross(c)), la * lb * lc + a.dot(b) * lc + b.dot(c) * la + c.dot(a) * lb)
		if absf(round) > TAU:
			var near := 9.0
			for f: Array in tris:
				near = minf(near, _to_triangle(p, f[0][0], f[1][0], f[2][0]))
			deep = maxf(deep, near)
	return deep

static func _to_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-16:
		var q := p - n * (n.dot(p - a) / n.length_squared())
		if n.dot((b - a).cross(q - a)) >= 0.0 and n.dot((c - b).cross(q - b)) >= 0.0 and n.dot((a - c).cross(q - c)) >= 0.0:
			return p.distance_to(q)
	var best := 9.0
	for e: Array in [[a, b], [b, c], [c, a]]:
		best = minf(best, Geometry3D.get_closest_point_to_segment(p, e[0], e[1]).distance_to(p))
	return best

## The torch in the hand's frame as the data says: its own axis (z) along `along`, its middle of the grip at `at`.
static func torch_in_hand(pose: Dictionary) -> Transform3D:
	var z := -(HandMesh._v(pose["along"])).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), HandMesh._v(pose["at"])) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -TorchNew.GRIP_Z))

static func torch_off(pose: Dictionary) -> Callable:
	var inv := torch_in_hand(pose).affine_inverse()
	return func(p: Vector3) -> float: return TorchNew.off(inv * p)

static func bandage_off(at: Transform3D) -> Callable:
	var solid := Grips.Solid.new("bandage", LeftHand.mesh_of("bandage"))
	var inv := at.affine_inverse()
	var size := at.basis.get_scale().x
	return func(p: Vector3) -> float: return solid.off(inv * p) * size

func _initialize() -> void:
	await process_frame
	var only := OS.get_cmdline_user_args()
	var data: Dictionary = GameData.load_data("player")["HANDS"]["newHands"]
	if only.is_empty() or "torch" in only:
		_solve("torch", data["torch"].duplicate(true), torch_off)
	if only.is_empty() or "bandage" in only:
		_solve("bandage", data["bandage"].duplicate(true), func(pose: Dictionary) -> Callable: return bandage_off(HandMesh.held(pose)))
	quit()

func _solve(name: String, pose: Dictionary, solid: Callable) -> void:
	pose["fingers"] = [[-6, 0, 0], [-6, 0, 0], [-6, 0, 0], [-6, 0, 0]]
	var thumb: Array = pose["thumb"]
	pose["at"][1] = 0.09
	var off: Callable = solid.call(pose)
	for i in 400:   # down into the palm (the thumb is out of the way)
		pose["at"][1] -= 0.0004
		off = solid.call(pose)
		if gap(HandMesh.faces(pose), [5, 6], off) < GAP:
			pose["at"][1] += 0.0004
			break
	pose["at"][1] = snappedf(pose["at"][1], 0.0001)
	off = solid.call(pose)
	for f in 4:
		var curl: Array = pose["fingers"][f]
		var stopped := 0
		while stopped < 3:
			if range(stopped, 3).all(func(j: int) -> bool: return float(curl[j]) >= MOST[j]):
				break
			var before := curl.duplicate()
			for j in range(stopped, 3):
				curl[j] = minf(float(curl[j]) + 1.5 * [1.0, 1.15, 0.7][j], MOST[j])
			var faces := HandMesh.faces(pose)
			var hit := 0
			var bones: Array = HandMesh.BONES[f]
			for t: Array in faces:
				if int(t[0][2]) == f and hit == 0:
					var s: float = (t[0][4] + t[1][4] + t[2][4]) / 3.0
					for p in skin([t], [f]):
						if off.call(p) < GAP:
							hit = 1 if s < float(bones[0]) else (2 if s < float(bones[0]) + float(bones[1]) else 3)
							break
			if hit == 0 and stopped == 0 and gap(faces, [5, 6], off) < GAP:   # the first joint takes the web of the palm along
				hit = 1
			if hit > 0:
				for j in 3:
					curl[j] = before[j]
				stopped = maxi(stopped + 1, hit)
		for j in 3:
			curl[j] = snappedf(curl[j], 0.1)
	# the thumb: hill climbing on its five angles towards the place it should press
	var rng := RandomNumberGenerator.new()
	rng.seed = 837
	var to := HandMesh._v(pose["thumbTo"])
	var fingers := skin(HandMesh.faces(pose), [0, 1, 2, 3])
	var low := [-35.0, -40.0, -45.0, -5.0, -10.0]
	var high := [70.0, 40.0, 50.0, 60.0, 75.0]
	var best := 1e9
	for it in 1400:
		var trial := thumb.duplicate()
		if it > 0:
			for i in 5:
				if rng.randf() < 0.45:
					trial[i] = clampf(float(trial[i]) + rng.randfn(0.0, 14.0 * (1.0 - 0.9 * it / 1400.0)), low[i], high[i])
		pose["thumb"] = trial
		var faces := HandMesh.faces(pose)
		var pts := skin(faces, [4])
		var cost := 0.0
		var near := 9.0
		for p in pts:
			var d: float = off.call(p)
			if d < GAP:
				cost += 0.002 + (GAP - d) * 4.0
			near = minf(near, d)
		var tip := pts[pts.size() - 7]
		cost += tip.distance_to(to) + maxf(near, 0.0) * 1.5
		for i in 5:
			cost += absf(float(trial[i]) - [10.0, 0.0, 0.0, 15.0, 20.0][i]) * 0.00005
		if cost < best:   # only then the slow question: does it go into the other fingers
			for i in range(0, pts.size(), 2):
				for q in fingers:
					if pts[i].distance_squared_to(q) < 0.0000100:
						cost += 0.0008
		if cost < best:
			best = cost
			thumb = trial
	pose["thumb"] = thumb.map(func(a: float) -> float: return snappedf(a, 0.1))
	print("FIT %s %s" % [name, JSON.stringify({"at": pose["at"], "fingers": pose["fingers"], "thumb": pose["thumb"]})])
	var done := HandMesh.faces(pose)
	print("GAPS mm fingers %s thumb %.2f palm %.2f, thumb cost %.4f" % [range(4).map(func(f: int) -> float: return snappedf(gap(done, [f], off) * 1000.0, 0.01)), gap(done, [4], off) * 1000.0, gap(done, [5, 6], off) * 1000.0, best])
