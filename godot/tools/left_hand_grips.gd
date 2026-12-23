# Works out how the left hand's fingers close on each thing it holds (#837), and measures how well they do. For every entry of
# data/player.json HANDS.leftHand.grips the thing is pushed out of the palm, each finger is curled joint by joint until its skin
# touches, and the thumb is laid on from the other side. Prints one JSON line per thing: paste them into the entry's "seat", "fingers", "thumb".
#   godot --headless --path godot -s res://tools/left_hand_grips.gd [-- <id> ...]
# The measuring half (skin(), Solid) is also what test/fp_second_hand_test.gd uses.
extends SceneTree

const LeftHand := preload("res://scripts/fp_left_hand.gd")
const GameData := preload("res://scripts/game_data.gd")
const SKIN_GAP := 0.0006         # metres kept between the skin and the thing
const STEP := 2.0                # degrees
const MOST := [88.0, 100.0, 70.0]  # how far each finger joint closes
const SackItems := preload("res://scripts/bag_sack_items.gd")
const FLAT := [-14.0, -4.0, 0.0]   # ... and where it starts: the hand laid out flat
const FINGERS := ["index", "middle", "ring", "pinky"]

# The shape of a held thing as maths: how far a point is from its surface (metres, negative inside). Made of a few turned
# profiles, boxes and flat-faced lumps in the mesh's own space; `off_mesh()` says how well it covers the real mesh.
class Solid:
	var parts := []

	func _init(id: String, mesh: Mesh) -> void:
		var flat := Basis(Vector3.RIGHT, -PI * 0.5)   # the things of the bag lie along -z
		match id:
			"bottle":
				var prof := []
				for p: Array in ThrownBottle.PROFILE.slice(1):
					prof.append(Vector2(p[1], p[0]))
				parts.append(["lathe", Transform3D.IDENTITY, prof, 1.0])
			"vodka":
				var lie := Transform3D(flat, Vector3(0, 0.02, 0))
				parts.append(["lathe", lie, [Vector2(0.033, -0.085), Vector2(0.0388, -0.075), Vector2(0.0388, 0.028), Vector2(0.032, 0.045), Vector2(0.014, 0.062)], 0.53])
				parts.append(["lathe", lie, [Vector2(0.0125, 0.05), Vector2(0.0145, 0.084)], 1.0])
			"tin_can":
				parts.append(["lathe", Transform3D(flat, Vector3(0, 0.037, 0)), [Vector2(0.036, -0.05), Vector2(0.037, -0.046), Vector2(0.0345, -0.041), Vector2(0.0345, 0.041), Vector2(0.037, 0.046), Vector2(0.036, 0.05)], 1.0])
				parts.append(["lathe", Transform3D(Basis(Quaternion(Vector3.UP, Vector3(0, 0.6, 0.8))), Vector3(0, 0.0915, -0.064)), [Vector2(0.027, -0.001), Vector2(0.027, 0.001)], 1.0])   # the lid
			"bandage":
				parts.append(["lathe", Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0, 0.035, 0)), [Vector2(0.032, -0.045), Vector2(0.035, -0.03), Vector2(0.035, 0.03), Vector2(0.032, 0.045)], 1.0])
				var strip: Array = SackItems.GAUZE_STRIP
				for i in strip.size() - 1:
					var a: Vector3 = strip[i]
					var b: Vector3 = strip[i + 1]
					var d := (b - a).normalized()
					var wide := Vector3.RIGHT.slide(d).normalized()
					parts.append(["box", Transform3D(Basis(wide, d.cross(wide), d), (a + b) * 0.5), Vector3(0.018, 0.0008, a.distance_to(b) * 0.5)])
			"dressing":
				parts.append(["box", Transform3D(Basis.IDENTITY, Vector3(0, 0.017, 0)), Vector3(0.044, 0.017, 0.035)])
				parts.append(["box", Transform3D(Basis.IDENTITY, Vector3(0, 0.035, 0)), Vector3(0.035, 0.002, 0.027)])
				parts.append(["box", Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 0)), Vector3(0.060, 0.003, 0.034)])
			"splint":
				for s: float in [-1.0, 1.0]:
					parts.append(["box", Transform3D(Basis(Vector3.UP, s * 0.02), Vector3(s * 0.004, 0.006, s * 0.022)), Vector3(0.18, 0.006, 0.016)])
				for x: float in [-0.085, 0.092]:
					parts.append(["box", Transform3D(Basis(Vector3.UP, x * 0.9), Vector3(x, 0.008, 0)), Vector3(0.021, 0.009, 0.044)])
				parts.append(["box", Transform3D(Basis(Vector3.UP, 0.6), Vector3(0.092, 0.022, 0.006)), Vector3(0.011, 0.006, 0.012)])
				parts.append(["box", Transform3D(Basis(Vector3.UP, -0.55), Vector3(0.12, 0.003, 0.052)), Vector3(0.016, 0.001, 0.026)])   # the loose end of the rag
			"sausage":
				var last := Vector3.ZERO
				for i in ThrownSausage.SEGS + 1:
					var a := lerpf(-ThrownSausage.ARC, ThrownSausage.ARC, float(i) / ThrownSausage.SEGS)
					var p := Vector3(sin(a), 0.0, 0.8 - cos(a)) * ThrownSausage.BEND
					if i > 0:
						parts.append(["rod", last, p, float(Throwing.spec("sausage")["radius"]) * (0.7 if i == 1 or i == ThrownSausage.SEGS else 1.0)])
					last = p
				for s: float in [-1.0, 1.0]:   # its string, the loose end hangs free
					var end := Vector3(s * sin(ThrownSausage.ARC), 0.0, 0.8 - cos(ThrownSausage.ARC)) * ThrownSausage.BEND
					var d := Vector3(s * cos(ThrownSausage.ARC), 0.0, sin(ThrownSausage.ARC))
					parts.append(["rod", end, end + d * 0.008, 0.011])
					parts.append(["rod", end + d * 0.008, end + d * 0.028 + Vector3.DOWN * 0.012, 0.003])
			_:
				parts.append(["lump", hull(mesh.get_faces())])

	# The flat faces round a lump of points (its convex hull).
	static func hull(points: PackedVector3Array) -> Array:
		var pts := {}
		for v in points:
			pts[v.snappedf(0.0001)] = true
		var p := pts.keys()
		var out := []
		for i in p.size():
			for j in range(i + 1, p.size()):
				for k in range(j + 1, p.size()):
					var n: Vector3 = (p[j] - p[i]).cross(p[k] - p[i])
					if n.length() < 1e-7:
						continue
					n = n.normalized()
					var d: float = n.dot(p[i])
					var up := 0
					var down := 0
					for q: Vector3 in p:
						var e := n.dot(q) - d
						up += int(e > 1e-5)
						down += int(e < -1e-5)
						if up > 0 and down > 0:
							break
					if up == 0:
						out.append(Plane(n, d))
					elif down == 0:
						out.append(Plane(-n, -d))
		return out

	func off(p: Vector3) -> float:
		var best := 1e9
		for s: Array in parts:
			match s[0]:
				"rod":
					best = minf(best, Geometry3D.get_closest_point_to_segment(p, s[1], s[2]).distance_to(p) - float(s[3]))
				"box":
					var q := ((s[1] as Transform3D).affine_inverse() * p).abs() - (s[2] as Vector3)
					best = minf(best, q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0))
				"lathe":
					var q := (s[1] as Transform3D).affine_inverse() * p
					best = minf(best, _profile(Vector2(Vector2(q.x, q.z / float(s[3])).length(), q.y), s[2]) * (1.0 if absf(q.x) > absf(q.z) else float(s[3])))
				"lump":
					var far := -1e9
					for f: Plane in s[1]:
						far = maxf(far, f.distance_to(p))
					best = minf(best, far)
		return best

	# From a point (radius, height) to the closed outline of the profile and its axis.
	static func _profile(p: Vector2, prof: Array) -> float:
		var best := 1e9
		var first: Vector2 = prof[0]
		var last: Vector2 = prof[-1]
		var line := [Vector2(0.0, first.y)] + prof + [Vector2(0.0, last.y)]
		var inside := false
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p))
			if (a.y > p.y) != (b.y > p.y) and p.x < a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x):
				inside = true
		return -best if inside else best

	# How far the real mesh sticks out of this shape at most.
	func off_mesh(mesh: Mesh) -> float:
		var far := -1.0
		for v in mesh.get_faces():
			far = maxf(far, off(v))
		return far

# The left hand's skin as posed now, in the hand's own frame (fp_left_hand.gd hand_frame()): {part: PackedVector3Array}, a part
# being "palm", "wrist" or "<finger>1".."<finger>3" / "thumb1".. by the bone that moves the corner most. Between the corners too: the
# edge of a slat fits between two of them. `only`: the parts whose names begin so.
static func skin(hand: LeftHand, only := "") -> Dictionary:
	var out := {}
	for c: Array in _faces(hand):
		var part: String = c[3]
		if part.begins_with(only):
			if not out.has(part):
				out[part] = PackedVector3Array()
			out[part].append_array([c[0], (c[0] + c[1]) * 0.5, (c[1] + c[2]) * 0.5, (c[2] + c[0]) * 0.5, (c[0] + c[1] + c[2]) / 3.0])
	return out

# The hand's triangles, same space: [a, b, c, part].
static func _faces(hand: LeftHand) -> Array:
	var sk := hand.skeleton()
	var mi := sk.find_children("ArmsMesh", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var to_hand := hand.hand_frame().affine_inverse()
	var mats := []
	var parts := []
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		if b < 0:
			b = sk.find_bone(mi.skin.get_bind_name(i))
		mats.append(to_hand * sk.get_bone_global_pose(b) * mi.skin.get_bind_pose(i))
		parts.append(_part(sk.get_bone_name(b)))
	var n := bones.size() / verts.size()
	var at := PackedVector3Array()
	var of := PackedStringArray()
	for v in verts.size():
		var p := Vector3.ZERO
		var most := 0.0
		var whose := ""
		for k in n:
			var w := weights[v * n + k]
			if w > 0.0:
				p += (mats[bones[v * n + k]] as Transform3D) * verts[v] * w
				if w > most:
					most = w
					whose = parts[bones[v * n + k]]
		at.append(p)
		of.append(whose)
	var out := []
	var tris: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in range(0, tris.size(), 3):
		if of[tris[i]] != "":
			out.append([at[tris[i]], at[tris[i + 1]], at[tris[i + 2]], of[tris[i]]])
	return out

# Points all over a thing, `at` = where it lies in the hand's frame; what is far from the hand is left out.
static func surface(mesh: Mesh, at: Transform3D) -> PackedVector3Array:
	var faces := mesh.get_faces()
	var out := {}
	for i in range(0, faces.size(), 3):
		for a in 5:   # corners, edges and between: a big flat side has few corners of its own
			for b in 5 - a:
				var p := at * (faces[i] * (a / 4.0) + faces[i + 1] * (b / 4.0) + faces[i + 2] * ((4 - a - b) / 4.0))
				if p.length() < 0.14:
					out[p.snappedf(0.0015)] = true
	return PackedVector3Array(out.keys())

# How deep the deepest of these points (the hand's frame) is under the skin, 0 = none is: a point is inside when the skin goes all
# the way round it (the sum of the angles its triangles are seen under).
static func under_skin(hand: LeftHand, points: PackedVector3Array, thumb := true) -> float:
	var faces := _faces(hand).filter(func(f: Array) -> bool: return thumb or not (f[3] as String).begins_with("thumb"))
	var deep := 0.0
	for p in points:
		var round := 0.0
		var near := 1e9
		for f: Array in faces:
			var a: Vector3 = f[0] - p
			var b: Vector3 = f[1] - p
			var c: Vector3 = f[2] - p
			var la := a.length()
			var lb := b.length()
			var lc := c.length()
			round += 2.0 * atan2(a.dot(b.cross(c)), la * lb * lc + a.dot(b) * lc + b.dot(c) * la + c.dot(a) * lb)
			near = minf(near, minf(la, minf(lb, minf(lc, ((a + b + c) / 3.0).length()))))
		if absf(round) > TAU:
			deep = maxf(deep, near)
	return deep

static func _part(bone: String) -> String:
	if not bone.ends_with(".L"):
		return ""
	if bone.begins_with("palm"):
		return "palm"
	if bone.begins_with("hand."):
		return "wrist"
	for f: String in FINGERS:
		if bone.begins_with("f_" + f):
			return f + bone.substr(bone.length() - 3, 1)
	return "thumb" + bone.substr(7, 1) if bone.begins_with("thumb") else ""

# The nearest corner of the skin to the thing, per part (metres, negative = inside it).
static func gaps(hand: LeftHand, solid: Solid, id: String, only := "") -> Dictionary:
	var at := hand.held_in_hand(id)
	var size := at.basis.get_scale().x
	var inv := at.affine_inverse()
	var out := {}
	var s := skin(hand, only)
	for part: String in s:
		var best := 1e9
		for p: Vector3 in s[part]:
			best = minf(best, solid.off(inv * p) * size)
		out[part] = best
	return out

func _initialize() -> void:
	await process_frame
	var hand := LeftHand.new()
	root.add_child(hand)
	hand.build("res://props/fp_arms/arms_rig.glb", StandardMaterial3D.new(), 1)
	var only := OS.get_cmdline_user_args()
	for id: String in hand.cfg["grips"]:
		if only.is_empty() or id in only:
			_solve(hand, id)
	root.remove_child(hand)
	hand.free()
	quit()

func _solve(hand: LeftHand, id: String) -> void:
	var g: Dictionary = hand.cfg["grips"][id]
	var mesh := LeftHand.mesh_of(id)
	var solid := Solid.new(id, mesh)
	print("%s: the mesh sticks out of its maths shape by at most %.1f mm" % [id, solid.off_mesh(mesh) * 1000.0])
	g["fingers"] = range(4).map(func(_i: int) -> Array: return FLAT.duplicate())
	g["thumb"] = [[0, 0, 0], [0, 0, 0], [0, 0, 0]]
	g["seat"] = 0.0
	hand.grip(id)
	for i in 200:   # out of the palm until it only touches
		var gap := gaps(hand, solid, id)
		if gap.keys().all(func(k: String) -> bool: return k.begins_with("thumb") or float(gap[k]) >= SKIN_GAP) and under_skin(hand, surface(mesh, hand.held_in_hand(id)), false) == 0.0:
			break
		g["seat"] += 0.0005
	for f in 4:
		var curl: Array = g["fingers"][f]
		var stopped := 0           # joints up to this one have met the thing
		var most: Array = g.get("most", MOST)
		while stopped < 3:
			var free := false
			for j in range(stopped, 3):
				free = free or float(curl[j]) < float(most[j])
			if not free:
				break
			var before := curl.duplicate()
			for j in range(stopped, 3):
				curl[j] = minf(float(curl[j]) + STEP, float(most[j]))
			hand.grip(id)
			var gap := gaps(hand, solid, id, FINGERS[f])
			var hit := 0
			for j in 3:
				if float(gap.get(FINGERS[f] + str(j + 1), 1.0)) < SKIN_GAP:
					hit = j + 1
					break
			if hit > 0:
				for j in 3:
					curl[j] = before[j]
				stopped = maxi(stopped + 1, hit)
		if f > 0 and most == curl:   # nothing there to hold: it lies beside its neighbour
			for j in 3:
				curl[j] = minf(float(g["fingers"][f - 1][j]) + 6.0, float(most[j]))
	hand.grip(id)
	# A sharp corner can still have gone in between the points of the skin: that finger gives a little.
	var skinned := surface(mesh, hand.held_in_hand(id))
	var deep := under_skin(hand, skinned, false)
	for f in 4:
		var kept: float = g["fingers"][f][0]
		for i in 6:
			if deep == 0.0:
				break
			g["fingers"][f][0] -= STEP
			hand.grip(id)
			var now := under_skin(hand, skinned, false)
			if now < deep:
				deep = now
				kept = g["fingers"][f][0]
		g["fingers"][f][0] = kept
	hand.grip(id)
	_thumb(hand, solid, id, g)
	g["seat"] = snappedf(g["seat"], 0.0001)
	print("GRIP %s %s" % [id, JSON.stringify({"seat": g["seat"], "fingers": g["fingers"], "thumb": g["thumb"]})])
	var gap := gaps(hand, solid, id)
	print("UNDER %s %.1f mm" % [id, under_skin(hand, surface(mesh, hand.held_in_hand(id))) * 1000.0])
	print("GAPS mm ", " ".join(gap.keys().map(func(k: String) -> String: return "%s %.1f" % [k, float(gap[k]) * 1000.0])))

# Hill climbing on the three thumb joints: the pad on the thing near `thumbTo` (in the hand's frame), never inside it or in a finger.
func _thumb(hand: LeftHand, solid: Solid, id: String, g: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 837
	var to: Array = g["thumbTo"]
	var want := Vector3(to[0], to[1], to[2])
	var best := 1e9
	var off := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var fixed := skin(hand)
	var others := PackedVector3Array()
	for part: String in fixed:
		if not part.begins_with("thumb"):
			if part != "palm" and part != "wrist":
				others.append_array(fixed[part])
	var at := hand.held_in_hand(id)
	var size := at.basis.get_scale().x
	var inv := at.affine_inverse()
	for it in 1500:
		var trial := off.duplicate()
		if it > 0:
			var f := 1.0 - 0.9 * it / 1500.0
			var i := rng.randi_range(0, 2)
			var lim := [Vector3(45, 25, 45), Vector3(50, 6, 6), Vector3(65, 4, 4)][i] as Vector3
			var e: Vector3 = trial[i] + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 14.0 * f
			trial[i] = e.clamp(-lim, lim)
		g["thumb"] = trial.map(func(e: Vector3) -> Array: return [snappedf(e.x, 0.1), snappedf(e.y, 0.1), snappedf(e.z, 0.1)])
		hand.grip(id)
		var s := skin(hand, "thumb")
		var cost := 0.0
		var tip := Vector3.ZERO
		var near := 1e9
		for part: String in ["thumb1", "thumb2", "thumb3"]:
			for p: Vector3 in s[part]:
				var d := solid.off(inv * p) * size
				if d < SKIN_GAP and part != "thumb1":
					cost += 0.004 + (SKIN_GAP - d)
				elif d < SKIN_GAP:
					cost += 0.002 + (SKIN_GAP - d)
				if part == "thumb3":
					near = minf(near, d)
					tip += p / (s[part] as PackedVector3Array).size()
				for o in others:
					if o.distance_squared_to(p) < 0.000016:
						cost += 0.002
		cost += tip.distance_to(want) + maxf(near, 0.0) * 1.5
		for e: Vector3 in trial:
			cost += e.length() * 0.00005
		if cost < best:
			best = cost
			off = trial
	g["thumb"] = off.map(func(e: Vector3) -> Array: return [snappedf(e.x, 0.1), snappedf(e.y, 0.1), snappedf(e.z, 0.1)])
	hand.grip(id)
