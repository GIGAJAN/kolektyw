# The rider's two lower arms on the folding bike's bar (#1181), for bike_hands.gd: the walking view's own arm (fp_arms.gd),
# not a drawing of one: the pack's right hand and forearm (props/fp_arms/arms_rig.glb), its worn jacket sleeve
# (fp_sleeve.gd) and the same picture on both. The left arm is the right one in a mirror.
#   - One mesh, one skeleton of eight bones: hand, forearm, reach and upper arm, right and left. The pack's own weights bend the
#     skin at the wrist, so no cuff or ring has to hide a break there.
#   - The hand is the walking view's closed torch fist, finger for finger (data/player.json HANDS.torchHand; the thumb alone
#     goes round under the bar instead, HANDS.thumb, where you see it from the saddle); the rubber lies
#     where the torch lies in it. The torch stands steeply in that fist (67 degrees from the forearm) and the grips point back
#     at the rider, so with a straight wrist the forearm must come from below: knuckles up, fingers over the top of the grip.
#   - The forearm points at a place that stays with the rider (HANDS.elbow); when the bar turns, the wrist takes
#     the difference, and fist and elbow ease over to the pose for a hand led ahead or brought back (HANDS.ahead, back).
#   - The walking sleeve is 27 cm long; here the same cloth goes on, with more folds, round its bend and back to the rider
#     (the reach: the grips are a metre from the shoulder, further than a real arm goes, so this piece is longer than life),
#     then as the upper arm (HANDS.upperArmM) to the shoulder beside and below the eyes (HANDS.shoulder), closed there by a
#     round cap. The shoulder stays, the elbow gives way as the bar turns. The cloth is shaded darker underneath, or in the
#     dark, where only flat light falls on it, the round arm would look like a board.
# Built in the bike's space: +X forward, y up, +Z the rider's right. Test: test/bike_hands_test.gd.
extends Skeleton3D

const Sleeve := preload("res://scripts/fp_sleeve.gd")
const GameData := preload("res://scripts/game_data.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const MODEL := "res://props/fp_arms/arms_rig.glb"
const TEXTURE := "res://props/fp_arms/arms_grimy.png"
# The cloth past the walking sleeve's end: [metres from the wrist, how far off the arm, how far the fold sags to one side].
# (HANDS.sleeveBackM and sleeveSlim are still to come off.) From 1.05 on it is the upper arm, from 1.35 the shoulder's cap.
const MORE := [[0.31, 0.014, 0.008], [0.345, 0.030, 0.011], [0.385, 0.010, 0.009], [0.44, 0.027, 0.012], [0.50, 0.009, 0.009],
	[0.57, 0.018, 0.009], [0.67, 0.010, 0.007], [0.87, 0.018, 0.007], [1.00, 0.011, 0.005], [1.05, 0.017, 0.005], [1.17, 0.019, 0.004],
	[1.35, 0.028, 0.0], [1.385, 0.018, 0.0], [1.41, -0.010, 0.0], [1.415, -0.05, 0.0]]
const ELBOW_M := 0.33             # from the wrist up the arm; the cloth bends over this much on either side of it:
const ELBOW_SOFT_M := 0.07
const REACH_M := 0.70            # from that bend to the elbow proper, where the upper arm begins
const UNDER := 0.4               # how light the cloth's underside is against its top,
const SHADE_M := [0.42, 0.58]    # coming in over this much of the arm (nearer the hand the fill light does it)
const CAP_M := 1.35              # past this row of MORE the picture lies flat over the shoulder's cap (round it, it would pinch to a star),
const CAP_PX := Vector2(130.0, 400.0)   # its middle here on the sheet
const TURN_M := 0.30             # the cloth's picture runs back and forth over its plain part, short of the patch and the cuff:
const TURN_PX := 215.0           # so many pixels in so many metres (the turns lie on rings, at 0.57, 0.87 and 1.17)
const SEED := 1181
const FINGERS := ["f_index", "f_middle", "f_ring", "f_pinky"]
const TIP_M := 0.004              # the skin this near the end of a finger is its tip

static var _cache := {}

var _elbows := []                # [right, left], bike space, as they were laid last
var _shoulders := []
var _upper := 0.0                # metres from the elbow to the shoulder
var _uppers := [[], []]          # [elbow, shoulder] of the right and left upper arm, as laid last
var _eye := Vector3.ZERO
var _lock := 0.0                 # the bar hard over, radians
var _poses := []                 # [elbow from the eyes, roll of the fist]: the bar straight, this hand led all the way ahead, back to you
var _slide := 0.0
var _seat := 0.0
var _wrist := [0.0, 0.0]         # how far each wrist is bent now, radians

func build(eye: Vector3, own: Dictionary, layers: int) -> void:
	_eye = eye
	_lock = deg_to_rad(float(GameData.load_data("bike")["BIKE"]["maxSteerDeg"]))
	_poses = [[_v3(own["elbow"]), deg_to_rad(float(own["rollDeg"]))]]
	for hard: Dictionary in [own["ahead"], own["back"]]:
		_poses.append([_v3(hard["elbow"]), deg_to_rad(float(hard["rollDeg"]))])
	_elbows = [eye, eye]
	var sh := _v3(own["shoulder"])
	_shoulders = [eye + sh, eye + sh * Vector3(1, 1, -1)]
	_upper = float(own["upperArmM"])
	_slide = float(own["slideM"])
	_seat = float(own["seatM"])
	for bone: String in ["handR", "forearmR", "reachR", "upperR", "handL", "forearmL", "reachL", "upperL"]:
		add_bone(bone)
	var skin := Skin.new()
	for i in 8:
		skin.add_bind(i, Transform3D.IDENTITY)
	var mi := MeshInstance3D.new()
	mi.name = "Skin"
	pose(Transform3D.IDENTITY)   # the straight bar: the mesh is shaded by what is above and below there
	if not _cache.has("mesh"):
		_cache["mesh"] = _make([2, 3, 6, 7].map(func(b: int) -> Vector3: return get_bone_pose(b).basis.inverse() * Vector3.UP))
	mi.mesh = _cache["mesh"]
	mi.skin = skin
	mi.material_override = _material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers |= layers
	mi.custom_aabb = AABB(Vector3(-1.4, 0.5, -0.7), Vector3(2.0, 1.1, 1.4))   # every pose is inside it
	add_child(mi)
	mi.skeleton = NodePath("..")

## `bar`: how the front of the bike is turned (bike_front.gd). Fists on the grips, forearms at the elbows.
func pose(bar: Transform3D) -> void:
	var arm := _arm()
	var turned := bar.basis.get_rotation_quaternion()
	var steer := turned.get_angle() * signf(turned.get_axis().y) if absf(turned.w) < 0.999999 else 0.0   # plus = to the left
	for side in 2:
		var sign := 1.0 if side == 0 else -1.0
		# Turned, one grip goes ahead and lies across your view, the other comes back and points at you. A fist rolled round
		# both as round the straight bar would show you its back with the fingers standing up: so it rolls over with the turn,
		# knuckles on top, and the elbow goes along so far that the wrist can do it.
		var hard: Array = _poses[1 if steer * sign > 0.0 else 2]
		var much := smoothstep(0.0, 1.0, absf(steer) / _lock)
		var roll := lerpf(_poses[0][1], hard[1], much)
		_elbows[side] = _eye + (_poses[0][0] as Vector3).lerp(hard[0], much) * Vector3(1.0, 1.0, sign)
		var mirror := Basis.from_scale(Vector3(sign, 1.0, 1.0))
		var ends := grip(side)
		var out := (bar.basis * ((ends[1] as Vector3) - (ends[0] as Vector3))).normalized()
		var middle: Vector3 = bar * (((ends[0] as Vector3) + (ends[1] as Vector3)) * 0.5) + out * _slide
		var c: Vector3 = mirror * (arm["c"] - (arm["palm"] as Vector3).slide(arm["d"]).normalized() * _seat)
		var fore: Vector3 = mirror * arm["fore"]
		# The grip's line in the fist along the bar's grip, thumb towards the stem, the palm down on it, then rolled round it
		var q := Quaternion(mirror * arm["d"], out)
		q = Quaternion(out, (q * (mirror * arm["palm"])).slide(out).signed_angle_to(Vector3.DOWN.slide(out), out)) * q
		q = Quaternion(out, roll * sign) * q
		var wrist: Vector3 = middle + q * (mirror * arm["wrist"] - c)
		var way := ((_elbows[side] as Vector3) - wrist).normalized()
		_wrist[side] = (q * fore).angle_to(way)
		var bent := Quaternion((q * fore).normalized(), way) * q
		_set_bone(side * 4, Transform3D(Basis(q), middle - q * c))
		_set_bone(side * 4 + 1, Transform3D(Basis(bent), wrist - bent * (mirror * arm["wrist"])))
		var bend := wrist + way * ELBOW_M
		var shoulder: Vector3 = _shoulders[side]
		# Two lengths between two points: the elbow goes down and outwards, further the nearer the bar brings the hand.
		var line := shoulder - bend
		var far := minf(line.length(), REACH_M + _upper)
		var on := (far * far + REACH_M * REACH_M - _upper * _upper) / (2.0 * far)
		var off := sqrt(maxf(REACH_M * REACH_M - on * on, 0.0))
		var elbow := bend + line.normalized() * on + Vector3(0.0, -1.0, 0.7 * sign).slide(line.normalized()).normalized() * off
		_uppers[side] = [elbow, shoulder]
		var back := Quaternion(way, (elbow - bend).normalized()) * bent
		_set_bone(side * 4 + 2, Transform3D(Basis(back), bend - back * (mirror * (arm["wrist"] + arm["fore"] * ELBOW_M))))
		var up := Quaternion((elbow - bend).normalized(), (shoulder - elbow).normalized()) * back
		_set_bone(side * 4 + 3, Transform3D(Basis(up), elbow - up * (mirror * (arm["wrist"] + arm["fore"] * (ELBOW_M + REACH_M)))))

func _set_bone(i: int, t: Transform3D) -> void:
	set_bone_pose_position(i, t.origin)
	set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())

func wrist_deg(side: int) -> float:
	return rad_to_deg(_wrist[side])

## [wrist, the place its forearm points at], bike space.
func forearm(side: int) -> Array:
	var wrist: Vector3 = Basis.from_scale(Vector3(1.0 if side == 0 else -1.0, 1.0, 1.0)) * _arm()["wrist"]
	return [get_bone_pose(side * 4 + 1) * wrist, _elbows[side]]

## [elbow, shoulder] of the upper arm, bike space.
func upper_arm(side: int) -> Array:
	return _uppers[side]

## Metres across the four knuckles, skin to skin.
static func fist_width() -> float:
	return _arm()["across"]

## One arm's skin and cloth as it lies now, bike space: {"skin": points of the hand and forearm, "cloth": points of
## the sleeve}, three for each triangle, and "hand": those of the skin that go with the hand. For the test.
func lying(side: int) -> Dictionary:
	var a := (_cache["mesh"] as ArrayMesh).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var cloth_from: int = _cache["cloth_from"]
	var half := v.size() / 2
	var hand := get_bone_pose(side * 4)
	var fore := get_bone_pose(side * 4 + 1)
	var back := get_bone_pose(side * 4 + 2)
	var upper := get_bone_pose(side * 4 + 3)
	var skin := PackedVector3Array()
	var cloth := PackedVector3Array()
	var of_hand := PackedVector3Array()
	for i in half:
		var at := side * half + i
		var p := hand * v[at] * w[at * 4] + fore * v[at] * w[at * 4 + 1] + back * v[at] * w[at * 4 + 2] + upper * v[at] * w[at * 4 + 3]
		if i < cloth_from:
			skin.append(p)
			if w[at * 4] >= 0.5:
				of_hand.append(p)
		else:
			cloth.append(p)
	return {"skin": skin, "cloth": cloth, "hand": of_hand}

## The four fingers as they lie now, bike space, index to little finger: [[knuckle, second joint, last joint], the skin at
## the very end of the last bone, all the finger's skin]. For the test.
func fingers(side: int) -> Array:
	var to := get_bone_pose(side * 4) * Transform3D(Basis.from_scale(Vector3(1.0 if side == 0 else -1.0, 1.0, 1.0)), Vector3.ZERO)
	return (_arm()["fingers"] as Array).map(func(f: Array) -> Array: return [to * (f[0] as PackedVector3Array), to * (f[1] as PackedVector3Array), to * (f[2] as PackedVector3Array)])

## The thumb, as one of the fingers above.
func thumb(side: int) -> Array:
	var to := get_bone_pose(side * 4) * Transform3D(Basis.from_scale(Vector3(1.0 if side == 0 else -1.0, 1.0, 1.0)), Vector3.ZERO)
	return (_arm()["thumb"] as Array).map(func(q: PackedVector3Array) -> PackedVector3Array: return to * q)

static func grip(side: int) -> Array:
	return Bike.GRIP_R if side == 0 else Bike.GRIP_L

static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _material() -> StandardMaterial3D:
	if not _cache.has("skin"):
		var mat := StandardMaterial3D.new()   # as fp_arms.gd: our picture on the pack's UVs
		mat.albedo_texture = load(TEXTURE) as Texture2D
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.vertex_color_use_as_albedo = true   # _make: white, but for the cloth's shaded underside
		mat.roughness = 1.0
		mat.metallic_specular = 0.0
		_cache["skin"] = mat
	return _cache["skin"]

# ---- the mesh: both arms as the pack holds them out, the poses above bring them to the bar ----

## The mesh as worn; before anybody has got on, one that is not kept (its shade is not right yet), to count triangles.
static func mesh() -> ArrayMesh:
	return _cache["mesh"] if _cache.has("mesh") else _make([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])

# `ups`: which way is up for the right reach and upper arm, then the left ones.
static func _make(ups: Array) -> ArrayMesh:
	var arm := _arm()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var shade := PackedColorArray()
	for side in 2:
		var mirror := Basis.from_scale(Vector3(1.0 if side == 0 else -1.0, 1.0, 1.0))
		for i in range(0, (arm["v"] as PackedVector3Array).size(), 3):
			for k: int in ([0, 1, 2] if side == 0 else [0, 2, 1]):   # a mirror turns the faces inside out: turn them back
				v.append(mirror * arm["v"][i + k])
				n.append(mirror * arm["n"][i + k])
				uv.append(arm["uv"][i + k])
				var hand: float = arm["w"][i + k]
				var x: float = ((arm["v"][i + k] as Vector3) - arm["wrist"]).dot(arm["fore"])
				var past := smoothstep(ELBOW_M - ELBOW_SOFT_M, ELBOW_M + ELBOW_SOFT_M, x)   # past the bend
				var upper := smoothstep(ELBOW_M + REACH_M - ELBOW_SOFT_M, ELBOW_M + REACH_M + ELBOW_SOFT_M, x)
				bones.append_array([side * 4, side * 4 + 1, side * 4 + 2, side * 4 + 3])
				weights.append_array([hand, (1.0 - hand) * (1.0 - past), (1.0 - hand) * past * (1.0 - upper), (1.0 - hand) * upper])
				var above := (ups[side * 2] as Vector3).lerp(ups[side * 2 + 1], upper).normalized().dot(n[n.size() - 1])
				var lit := lerpf(1.0, lerpf(UNDER, 1.0, smoothstep(-0.7, 0.9, above)), smoothstep(SHADE_M[0], SHADE_M[1], x))
				shade.append(Color(lit, lit, lit))
	_cache["cloth_from"] = arm["cloth_from"]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = shade
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

# The pack's right arm, straight, its fingers closed as round the torch, skinned once: triangles (in the rig's space) of the
# hand and forearm, then of the sleeve; "w" = how much each point goes with the hand and not with the forearm; the point
# and line the held thing runs through, the way out of the palm, the wrist and the way to the elbow.
static func _arm() -> Dictionary:
	if _cache.has("arm"):
		return _cache["arm"]
	var rig := (load(MODEL) as PackedScene).instantiate() as Node3D
	var skel := rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mi := rig.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var closed: Dictionary = GameData.load_data("player")["HANDS"]["torchHand"]   # the very fist of the walking view
	var on_bar: Array = GameData.load_data("bike")["HANDS"]["thumb"]   # but for its thumb, which here lies along the bar
	# every bone at rest (the pack's straight hand), the finger joints bent by the grip: as fp_arms.gd close_fist
	var local := []
	for b in skel.get_bone_count():
		local.append(skel.get_bone_rest(b))
	var bend := func(bone: String, turn: Quaternion) -> void:
		var b := skel.find_bone(bone)
		var rest := skel.get_bone_rest(b)
		local[b] = Transform3D(Basis(rest.basis.get_rotation_quaternion() * turn).scaled(rest.basis.get_scale()), rest.origin)
	for j in 3:
		for f in 4:
			bend.call("f_%s.0%d.R" % [["index", "middle", "ring", "pinky"][f], j + 1], Quaternion(Vector3.RIGHT, deg_to_rad(closed["fingers"][f][j])))
		bend.call("thumb.0%d.R" % (j + 1), Quaternion.from_euler(_v3(on_bar[j]) * PI / 180.0))
	var held := []   # parents come before their children in the pack's rig
	for b in skel.get_bone_count():
		var parent := skel.get_bone_parent(b)
		held.append(local[b] if parent < 0 else held[parent] * local[b])
	var at := func(bone: String) -> Vector3: return (held[skel.find_bone(bone)] as Transform3D).origin
	var knuckle: Vector3 = at.call("f_middle.01.R")
	var wrist: Vector3 = at.call("hand.R")
	var ahead := (knuckle - wrist).normalized()
	var thumb: Vector3 = ((at.call("f_index.01.R") - at.call("f_pinky.01.R")) as Vector3).slide(ahead).normalized()
	var frame := Transform3D(Basis(thumb, thumb.cross(ahead), ahead), knuckle)   # fp_arms.gd right_frame
	var fore: Vector3 = ((at.call("forearm.R") as Vector3) - wrist).normalized()
	# CPU skinning with the mesh's own bind poses
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var mats: Array[Transform3D] = []
	var right: Array[bool] = []
	var with_hand: Array[bool] = []
	var bone_of: Array[int] = []
	for i in mi.skin.get_bind_count():
		var bi := mi.skin.get_bind_bone(i)
		if bi < 0:
			bi = skel.find_bone(mi.skin.get_bind_name(i))
		mats.append((held[bi] as Transform3D) * mi.skin.get_bind_pose(i))
		var bone := skel.get_bone_name(bi)
		bone_of.append(bi)
		right.append(bone.ends_with(".R"))
		with_hand.append(not (bone.begins_with("forearm") or bone.begins_with("upper_arm") or bone.begins_with("shoulder")))
	var stride := bones.size() / verts.size()
	var cuff := float(Sleeve.RINGS[2][0]) + float(GameData.load_data("bike")["HANDS"]["sleeveBackM"])   # where the cloth begins, from the wrist
	var p := PackedVector3Array()
	var nn := PackedVector3Array()
	var hand := PackedFloat32Array()
	var keep := PackedByteArray()
	var of_right := PackedByteArray()
	var of_bone := PackedInt32Array()   # the bone that moves a point most
	for v in verts.size():
		var at_v := Vector3.ZERO
		var n_v := Vector3.ZERO
		var ours := 0.0
		var with := 0.0
		var strongest := 0
		for k in stride:
			var w := weights[v * stride + k]
			if w > weights[v * stride + strongest]:
				strongest = k
			if w <= 0.0:
				continue
			var m := mats[bones[v * stride + k]]
			at_v += (m * verts[v]) * w
			n_v += (m.basis * normals[v]) * w
			if right[bones[v * stride + k]]:
				ours += w
			if with_hand[bones[v * stride + k]]:
				with += w
		p.append(at_v)
		nn.append(n_v.normalized())
		hand.append(clampf(with, 0.0, 1.0))
		of_bone.append(bone_of[bones[v * stride + strongest]])
		of_right.append(1 if ours >= 0.5 else 0)
		keep.append(1 if ours >= 0.5 and (at_v - wrist).dot(fore) < cuff + 0.06 else 0)
	var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "w": PackedFloat32Array(),
			"wrist": wrist, "fore": fore, "palm": frame.basis.y, "c": frame * _v3(closed["at"]), "d": (frame.basis * _v3(closed["along"])).normalized(),
			"across": 0.0}
	out["fingers"] = []
	for f: String in FINGERS + ["thumb"]:
		var joints := PackedVector3Array()
		for j in 3:
			joints.append(at.call("%s.0%d.R" % [f, j + 1]))
		var last := skel.find_bone("%s.03.R" % f)
		var along := (held[last] as Transform3D).basis.y.normalized()   # a bone lies along its y
		var far := -INF
		for v in verts.size():
			if of_bone[v] == last:
				far = maxf(far, along.dot(p[v]))
		var tip := PackedVector3Array()
		var skin := PackedVector3Array()
		for v in verts.size():
			if skel.get_bone_name(of_bone[v]).begins_with(f) and of_right[v] == 1:
				skin.append(p[v])
			if of_bone[v] == last and along.dot(p[v]) > far - TIP_M:
				tip.append(p[v])
		if f == "thumb":
			out["thumb"] = [joints, tip, skin]
		else:
			out["fingers"].append([joints, tip, skin])
	var most := -INF
	var least := INF
	for v in verts.size():   # the row of knuckles, from the side of the index finger to the side of the little one
		var q := frame.affine_inverse() * p[v]
		if of_right[v] == 1 and absf(q.z) < 0.012 and q.y < 0.02 and not skel.get_bone_name(of_bone[v]).begins_with("thumb"):
			most = maxf(most, q.x)
			least = minf(least, q.x)
	out["across"] = most - least
	for i in range(0, index.size(), 3):
		if keep[index[i]] + keep[index[i + 1]] + keep[index[i + 2]] == 0 or of_right[index[i]] + of_right[index[i + 1]] + of_right[index[i + 2]] < 3:
			continue
		for k in 3:
			var at_v := p[index[i + k]]
			var x := (at_v - wrist).dot(fore)
			var axis := wrist + fore * x
			out["v"].append(axis + (at_v - axis) * lerpf(1.0, 0.75, smoothstep(cuff - 0.008, cuff + 0.025, x)))   # under the cloth: never through it
			out["n"].append(nn[index[i + k]])
			out["uv"].append(uvs[index[i + k]])
			out["w"].append(hand[index[i + k]])
	out["cloth_from"] = (out["v"] as PackedVector3Array).size()
	_sleeve(skel, wrist, fore, out)
	rig.free()
	_cache["arm"] = out
	return out

# The walking sleeve as it is, then the same cloth on up the arm, closed at its end.
static func _sleeve(skel: Skeleton3D, wrist: Vector3, up: Vector3, out: Dictionary) -> void:
	var bone := skel.get_bone_global_rest(skel.find_bone("forearm.R"))
	var arrays := (Sleeve._mesh(skel, "R") as ArrayMesh).surface_get_arrays(0)
	var e1 := Vector3.BACK.slide(up).normalized()   # as fp_sleeve.gd lays it round the arm
	var e2 := up.cross(e1)
	var last := []        # the walking sleeve's last ring: the cloth goes on from it
	last.resize(Sleeve.SIDES)
	var far: float = Sleeve.RINGS[-1][0]
	var turned := {}      # and its normals, so that no edge shows there
	var own: Dictionary = GameData.load_data("bike")["HANDS"]
	var fit := func(p: Vector3) -> Vector3:   # pulled back from the wrist and drawn in round the arm
		var x := (p - wrist).dot(up)
		var axis := wrist + up * x
		return axis + (p - axis) * lerpf(1.0, float(own["sleeveSlim"]), smoothstep(0.08, 0.2, x)) + up * float(own["sleeveBackM"])
	for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var at: Vector3 = bone * (arrays[Mesh.ARRAY_VERTEX][i] as Vector3)
		var normal: Vector3 = (bone.basis * (arrays[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized()
		out["v"].append(fit.call(at))
		out["n"].append(normal)
		out["uv"].append(arrays[Mesh.ARRAY_TEX_UV][i])
		out["w"].append(0.0)
		var off := at - wrist
		if off.dot(up) > far - Sleeve.RAGGED * 1.5:
			last[posmod(roundi(atan2(off.dot(e2), off.dot(e1)) / TAU * Sleeve.SIDES), Sleeve.SIDES)] = at
			turned[(at * 10000.0).round()] = normal
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var rows := [last]
	for q: Array in MORE:
		var row := []
		var sag := rng.randf() * TAU
		for j in Sleeve.SIDES:
			var a := TAU * j / Sleeve.SIDES
			var off := float(q[1]) + float(q[2]) * cos(a - sag) + (rng.randf_range(-0.0025, 0.0025) if q[1] > 0.0 else 0.0)
			row.append(wrist + up * (float(q[0]) + float(q[2]) * sin(a - sag)) + e1 * cos(a) * maxf(0.051 + off, 0.0) + e2 * sin(a) * maxf(0.049 + off, 0.0))
		rows.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in MORE.size():
		for j in Sleeve.SIDES:
			var way := e1 * cos(TAU * (j + 0.5) / Sleeve.SIDES) + e2 * sin(TAU * (j + 0.5) / Sleeve.SIDES)
			var q := []
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var along := 0.0 if i + k.y == 0 else pingpong((float(MORE[i + k.y - 1][0]) - far) / TURN_M, 1.0)
				var px := Sleeve.CLOTH.position + Vector2(TURN_PX * along, Sleeve.CLOTH.size.y * (j + k.x) / float(Sleeve.SIDES))
				if float(MORE[i][0]) > CAP_M:
					var flat: Vector3 = ((rows[i + k.y][(j + k.x) % Sleeve.SIDES] as Vector3) - wrist).slide(up)
					px = CAP_PX + Vector2(flat.dot(e1), flat.dot(e2)) * TURN_PX / TURN_M
				q.append([rows[i + k.y][(j + k.x) % Sleeve.SIDES], px / Sleeve.SHEET])
			if ((q[1][0] - q[0][0]) as Vector3).cross(q[2][0] - q[0][0]).dot(way) > 0.0:   # Godot: the front face runs clockwise
				q = [q[0], q[2], q[1], q[3], q[5], q[4]]
			for corner: Array in q:
				st.set_uv(corner[1])
				st.add_vertex(corner[0])
	st.generate_normals()
	var more := st.commit().surface_get_arrays(0)
	for i in (more[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var at: Vector3 = more[Mesh.ARRAY_VERTEX][i]
		out["v"].append(fit.call(at))
		out["n"].append(turned.get((at * 10000.0).round(), more[Mesh.ARRAY_NORMAL][i]))
		out["uv"].append(more[Mesh.ARRAY_TEX_UV][i])
		out["w"].append(0.0)
