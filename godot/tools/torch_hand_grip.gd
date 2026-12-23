# Works out how the right hand's fingers close on the torch (#837) and measures how well they do: the barrel is let down into the palm until
# it touches, each finger is curled joint by joint until its skin touches, the thumb is laid on from the other side. Prints one line for
# data/player.json HANDS.torchHand (at, fingers, thumb).
#   godot --headless --path godot -s res://tools/torch_hand_grip.gd
# The measuring half is also what test/torch_hand_test.gd uses.
extends SceneTree

const TorchMesh := preload("res://scripts/fp_torch_mesh.gd")
const GameData := preload("res://scripts/game_data.gd")
const GAP := 0.0004                # metres kept between the skin and the torch
const MOST := [88.0, 100.0, 70.0]  # degrees each finger joint closes at most
const FLAT := [-10.0, 0.0, 0.0]
const FINGERS := ["f_index", "f_middle", "f_ring", "f_pinky"]

## The right hand's triangles as posed now, in the skeleton's space: [a, b, c, the bone that moves the first corner most].
static func faces(skel: Skeleton3D, mi: MeshInstance3D) -> Array:
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var mats: Array[Transform3D] = []
	var names := PackedStringArray()
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		if b < 0:
			b = skel.find_bone(mi.skin.get_bind_name(i))
		mats.append(skel.get_bone_global_pose(b) * mi.skin.get_bind_pose(i))
		names.append(skel.get_bone_name(b))
	var n := bones.size() / verts.size()
	var at := PackedVector3Array()
	var of := PackedStringArray()
	for v in verts.size():
		var p := Vector3.ZERO
		var most := v * n
		for k in range(v * n, v * n + n):
			if weights[k] > weights[most]:
				most = k
		if names[bones[most]].ends_with(".R"):
			for k in range(v * n, v * n + n):
				if weights[k] > 0.0:
					p += (mats[bones[k]] * verts[v]) * weights[k]
		at.append(p)
		of.append(names[bones[most]])
	var out := []
	var tris: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in range(0, tris.size(), 3):
		if of[tris[i]].ends_with(".R") and not of[tris[i]].begins_with("shoulder") and not of[tris[i]].begins_with("upper"):
			out.append([at[tris[i]], at[tris[i + 1]], at[tris[i + 2]], of[tris[i]]])
	return out

## The smallest distance from the skin (corners, edges, middles) to the tin, metres, negative inside it. `to_torch`: from the faces' space.
static func gap(all: Array, to_torch: Transform3D, only := "") -> float:
	var best := 9.0
	for f: Array in all:
		if (f[3] as String).begins_with(only):
			for p: Vector3 in [f[0], (f[0] + f[1]) * 0.5, (f[1] + f[2]) * 0.5, (f[2] + f[0]) * 0.5, (f[0] + f[1] + f[2]) / 3.0]:
				best = minf(best, TorchMesh.off(to_torch * p))
	return best

## How deep the deepest of these points is under the skin, 0 = none (a point is inside when the skin goes all the way round it).
static func under_skin(all: Array, points: PackedVector3Array) -> float:
	var deep := 0.0
	for p in points:
		var round := 0.0
		var near := 9.0
		for f: Array in all:
			var a: Vector3 = f[0] - p
			var b: Vector3 = f[1] - p
			var c: Vector3 = f[2] - p
			var la := a.length()
			var lb := b.length()
			var lc := c.length()
			round += 2.0 * atan2(a.dot(b.cross(c)), la * lb * lc + a.dot(b) * lc + b.dot(c) * la + c.dot(a) * lb)
			near = minf(near, minf(((a + b + c) / 3.0).length(), minf(la, minf(lb, lc))))
		if absf(round) > TAU:
			deep = maxf(deep, near)
	return deep

func _initialize() -> void:
	_run()

func _run() -> void:
	var arms: Node3D = (load("res://scripts/fp_arms.gd") as GDScript).new()
	root.add_child(arms)
	for i in 5:
		await process_frame
	var grip: Dictionary = GameData.load_data("player")["HANDS"]["torchHand"]
	var skel: Skeleton3D = arms.get("_skel")
	var mi: MeshInstance3D = arms.call("_skin")
	arms.set_process(false)
	var frame: Transform3D = arms.call("right_frame")   # the fingers do not move it
	var to_torch := func() -> Transform3D:   # any roll: the tin is round here
		var z := -(frame.basis * _v(grip["along"])).normalized()
		var x := Vector3.UP.cross(z).normalized()
		return (Transform3D(Basis(x, z.cross(x), z), frame * _v(grip["at"])) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -TorchMesh.GRIP_Z))).affine_inverse()
	grip["fingers"] = range(4).map(func(_i: int) -> Array: return FLAT.duplicate())
	grip["thumb"] = [[0, 0, 0], [0, 0, 0], [0, 0, 0]]
	arms.call("close_fist", grip)
	var all := faces(skel, mi)
	var parts := {}
	for f: Array in all:
		parts[f[3]] = true
	print("PARTS ", parts.keys())
	var palm := all.filter(func(f: Array) -> bool: return not (f[3] as String).begins_with("f_") and not (f[3] as String).begins_with("thumb"))
	grip["at"][1] = 0.08
	while gap(palm, to_torch.call()) > GAP and grip["at"][1] > 0.02:
		grip["at"][1] -= 0.0005
	grip["at"][1] = snappedf(grip["at"][1] + 0.0005, 0.0001)
	for part: String in ["palm.01", "palm.02", "palm.03", "palm.04", "hand", "forearm"]:
		print("SEAT %s %.1f mm" % [part, gap(palm, to_torch.call(), part) * 1000.0])
	for f in 4:
		var curl: Array = grip["fingers"][f]
		var stopped := 0
		while stopped < 3 and range(stopped, 3).any(func(j: int) -> bool: return float(curl[j]) < MOST[j]):
			var before := curl.duplicate()
			for j in range(stopped, 3):
				curl[j] = minf(float(curl[j]) + 1.5 * [1.0, 1.15, 0.8][j], MOST[j])
			arms.call("close_fist", grip)
			all = faces(skel, mi)
			var hit := 0
			for j in 3:
				if hit == 0 and gap(all, to_torch.call(), "%s.0%d" % [FINGERS[f], j + 1]) < GAP:
					hit = j + 1
			if hit > 0:
				for j in 3:
					curl[j] = before[j]
				stopped = maxi(stopped + 1, hit)
		for j in 3:
			curl[j] = snappedf(curl[j], 0.1)
	arms.call("close_fist", grip)
	all = faces(skel, mi)
	var fingers := PackedVector3Array()
	for f: Array in all:
		if (f[3] as String).begins_with("f_"):
			fingers.append((f[0] + f[1] + f[2]) / 3.0)
	# the thumb: hill climbing on its three joints
	var rng := RandomNumberGenerator.new()
	rng.seed = 837
	var best := 1e9
	var off := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var inv: Transform3D = to_torch.call()
	var want := frame * _v(grip["thumbTo"])
	for it in 1500:
		var trial := off.duplicate()
		if it > 0:
			var i := rng.randi_range(0, 2)
			var lim: Vector3 = [Vector3(50, 35, 50), Vector3(55, 8, 8), Vector3(60, 4, 4)][i]
			var by := 14.0 * (1.0 - 0.9 * it / 1500.0)
			trial[i] = (trial[i] + Vector3(rng.randf_range(-by, by), rng.randf_range(-by, by), rng.randf_range(-by, by))).clamp(-lim, lim)
		grip["thumb"] = trial.map(func(e: Vector3) -> Array: return [snappedf(e.x, 0.1), snappedf(e.y, 0.1), snappedf(e.z, 0.1)])
		arms.call("close_fist", grip)
		var thumb := faces(skel, mi).filter(func(f: Array) -> bool: return (f[3] as String).begins_with("thumb"))
		var cost := 0.0
		var near := 9.0
		var tip := Vector3.ZERO
		var n := 0
		for f: Array in thumb:
			var mid: Vector3 = (f[0] + f[1] + f[2]) / 3.0
			for p: Vector3 in [f[0], (f[0] + f[1]) * 0.5, mid]:
				var d := TorchMesh.off(inv * p)
				if d < GAP:
					cost += 0.002 + (GAP - d) * 2.0
				if f[3] == "thumb.03.R":
					near = minf(near, d)
			if f[3] == "thumb.03.R":
				tip += mid
				n += 1
		cost += (tip / n).distance_to(want) + maxf(near, 0.0) * 1.5
		if cost < best:
			for f: Array in thumb:
				for q in fingers:
					if q.distance_squared_to((f[0] + f[1] + f[2]) / 3.0) < 0.000016:
						cost += 0.002
		if cost < best:
			best = cost
			off = trial
	grip["thumb"] = off.map(func(e: Vector3) -> Array: return [snappedf(e.x, 0.1), snappedf(e.y, 0.1), snappedf(e.z, 0.1)])
	arms.call("close_fist", grip)
	all = faces(skel, mi)
	print("GRIP ", JSON.stringify({"at": grip["at"], "fingers": grip["fingers"], "thumb": grip["thumb"]}))
	print("GAPS mm ", FINGERS.map(func(f: String) -> float: return snappedf(gap(all, inv, f) * 1000.0, 0.01)), " thumb ", snappedf(gap(all, inv, "thumb") * 1000.0, 0.01), " all ", snappedf(gap(all, inv) * 1000.0, 0.01))
	var tip := Vector3.ZERO
	var n := 0
	for f: Array in all:
		if f[3] == "thumb.03.R":
			tip += (f[0] + f[1] + f[2]) / 3.0
			n += 1
	print("THUMB in the hand ", (frame.affine_inverse() * (tip / n)).snappedf(0.001), " cost ", snappedf(best, 0.0001))
	quit()

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
