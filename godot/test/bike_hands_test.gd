# Headless test of the hands on the bike's bar and the torch strapped to it (#1181, scripts/bike_hands.gd,
# bike_front.gd), on its own flat floor: in the saddle the walking arms are hidden, the bike is five meshes (the front
# turns with the bar, the wheels and the cranks on their axles) and two fists are closed round the bar's grips (measured from the bike's own mesh) with the bar turned
# by the full 35 degrees of steering either way (drawn turned less, never past BIKE.shownSteerDeg): no point of a hand is inside the rubber, the nearest skin is at most 6 mm from it, the hand goes
# at least half way round it, the wrist bends at most 20 degrees (40 with the bar hard over); each of the four fingers is
# closed as far round the grip as the walking view's fist is round the torch, its tip on the other side of the grip from the
# back of the hand, and the four sit in the middle of the rubber, 8 mm of it showing on both sides;
# with the bar turned the fist is as closed, its knuckles on top, its thumb round by the stem and in sight, and both
# fists are wholly in the picture with the mouse left level; in the default view both
# forearms come in slantwise from below and end outside the picture, and their cloth is closed; the torch's and the dynamo lamp's light look where the
# FRONT WHEEL points; the bar's turn is blended between ticks without a step; off the bike all of it is gone, the
# bike stands in its parts with the front turned as on the kickstand, the walking arms are back and the light is back with the view. Also the triangle count.
#   godot --headless --path godot -s res://test/bike_hands_test.gd --fixed-fps 60
# Prints the measured numbers and "BIKE HANDS OK" (exit 0) or "BIKE HANDS FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const Hands := preload("res://scripts/bike_hands.gd")
const Arms := preload("res://scripts/bike_arms.gd")
const Front := preload("res://scripts/bike_front.gd")
const HitchArt := preload("res://scripts/bike_hitch_art.gd")

const GAP := 0.006             # metres: the nearest skin may be this far from the rubber, and what counts as holding it
const WRAP_DEG := 180.0        # the hand goes at least this far round the grip
const WRIST_DEG := [20.0, 40.0]   # the bar straight, the bar hard over
# How far a finger goes round what it holds, from its knuckle to the skin of its tip, index to little finger: the walking
# view's fist round the torch measures 149, 161, 145 and 117 degrees (the finger is no longer), so less than this is an open hand.
const CLOSED_DEG := [147.0, 159.0, 143.0, 115.0]
const MIDDLE := 0.002          # metres: the four fingers may sit this far off the middle of the rubber
const RUBBER := 0.008          # metres of rubber that show on both sides of them, at least
const LOCK := 35.0            # degrees the bike steers; the bar is drawn turned less (bike_front.gd shown())
const LOOSER_DEG := 5.0        # with the bar turned a finger may go this much less far round the grip than with it straight
const TOP_DEG := 35.0          # the front of the fist (between knuckles and second joints) looks at most this far from "up, or back at the rider"
const THUMB_SEEN := 0.25       # the rider sees at least this share of the thumb's skin past the hand
const FIST_PX := 140.0         # at 1280x720 with the mouse left level: the middle of a fist above the bottom edge, riding straight
const SLANT_DEG := 25.0        # the forearms on the screen, from upright
const FIST := [0.085, 0.10]    # metres across the knuckles
const AIM_DEG := 2.0
# What was built: two of the pack's hands and forearms with their sleeves 2224, the torch on the bar 304, its strap 56.
const MAX_TRIANGLES := 2850

var _world: Node3D
var _player: CharacterBody3D
var _bike: Node3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _run() -> void:
	var why: String = await _check()
	print("BIKE HANDS OK" if why == "" else "BIKE HANDS FAIL: " + why)
	quit(0 if why == "" else 1)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

# The two grips on the ridden bike's mesh, [right, left], in the bike's space: their rings as [middle, radius].
func _grips() -> Array:
	var found := []
	for q: Dictionary in Bike.new(0.0).patches:
		if q["m"] != Bike.GRIP or not q.has("p") or q["p"].size() != 3 or q["p"][0].size() != 7:
			continue
		var rings := []
		for ring: Array in q["p"]:
			var mid := Vector3.ZERO
			for k in 6:
				mid += (ring[k] as Vector3) / 6.0
			rings.append([mid, mid.distance_to(ring[0])])
		if rings[0][0].y > 0.95:
			found.append(rings)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0][0].z > b[0][0].z)
	return found

# How a hand holds a grip: `points` of the skin in the grip's own space (the bar not turned).
func _hold(points: PackedVector3Array, rings: Array) -> Dictionary:
	var from: Vector3 = rings[0][0]
	var axis: Vector3 = (rings[2][0] as Vector3) - from
	var side := axis.cross(Vector3.UP).normalized()
	var up := side.cross(axis).normalized()
	var inside := 0
	var nearest := INF
	var round_it := []
	for p in points:
		var t := (p - from).dot(axis) / axis.length_squared()
		if t < 0.0 or t > 1.0:
			continue
		var thick := lerpf(rings[0][1], rings[1][1], t / 0.1) if t < 0.1 else lerpf(rings[1][1], rings[2][1], (t - 0.1) / 0.9)
		var off := p - from - axis * t
		var gap := off.length() - thick
		nearest = minf(nearest, gap)
		if gap < 0.0:
			inside += 1
		if gap <= GAP:
			round_it.append(rad_to_deg(atan2(off.dot(up), off.dot(side))))
	round_it.sort()
	var hole := 360.0 if round_it.is_empty() else 360.0 - float(round_it[-1]) + float(round_it[0])
	for i in range(1, round_it.size()):
		hole = maxf(hole, float(round_it[i]) - float(round_it[i - 1]))
	return {"inside": inside, "gap": nearest, "round": 360.0 - hole, "touching": round_it.size()}

# How the four fingers lie round a grip (`fingers`: bike_arms.gd, in the grip's own space): {"wrap": degrees from each
# knuckle, by way of the joints, to the skin of the tip that got least far, "far_side": every tip is on the other side of the
# grip's middle line from the knuckles, "beyond": metres of rubber past the index and past the little finger}.
func _closed_on(fingers: Array, rings: Array, sign: float) -> Dictionary:
	var from: Vector3 = rings[0][0]
	var axis := ((rings[2][0] as Vector3) - from).normalized()
	var wrap := []
	var far_side := true
	var most := -INF
	var least := INF
	for f: Array in fingers:
		var gone := INF
		for tip: Vector3 in f[1]:
			var way: Array = Array(f[0]) + [tip]
			var sum := 0.0
			for i in range(1, way.size()):
				sum += ((way[i - 1] as Vector3) - from).slide(axis).signed_angle_to(((way[i] as Vector3) - from).slide(axis), axis)
			gone = minf(gone, -rad_to_deg(sum) * sign)
			far_side = far_side and (tip - from).slide(axis).dot(((f[0][0] as Vector3) - from).slide(axis)) < 0.0
		wrap.append(gone)
		for p: Vector3 in f[2]:
			most = maxf(most, (p - from).dot(axis))
			least = minf(least, (p - from).dot(axis))
	return {"wrap": wrap, "far_side": far_side, "beyond": [least, from.distance_to(rings[2][0]) - most]}

# Degrees from the way the front of the fist looks (off the grip's line, half way between the row of knuckles and the row of
# second joints) to the nearest way between straight up and straight back at the rider. Bike space.
func _off_top(fingers: Array, grip: Array) -> float:
	var axis := ((grip[1] as Vector3) - (grip[0] as Vector3)).normalized()
	var way := Vector3.ZERO
	for f: Array in fingers:
		way += ((f[0][0] as Vector3) - (grip[0] as Vector3)).slide(axis) + ((f[0][1] as Vector3) - (grip[0] as Vector3)).slide(axis)
	way = way.normalized()
	var near := Vector3(minf(way.x, 0.0), maxf(way.y, 0.0), 0.0)
	return rad_to_deg(way.angle_to(near)) if near.length() > 0.001 else 180.0

# The share of `points` that the eye sees past the triangles of `skin`.
func _seen(points: PackedVector3Array, eye: Vector3, skin: PackedVector3Array) -> float:
	var n := 0
	for p in points:
		var free := true
		var to := p.move_toward(eye, 0.002)   # its own faces do not hide a point: those of the far side of the thumb do
		for i in range(0, skin.size(), 3):
			if Geometry3D.segment_intersects_triangle(eye, to, skin[i], skin[i + 1], skin[i + 2]) != null:
				free = false
				break
		n += int(free)
	return float(n) / points.size()

func _flat_angle(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))

# The cloth of one arm is closed: its only open edge is the bottom of the cuff's mouth, inside the cuff round the wrist.
func _closed(cloth: PackedVector3Array) -> int:
	var edges := {}
	for i in range(0, cloth.size(), 3):
		var k := []
		for j in 3:
			k.append(Vector3i((cloth[i + j] * 20000.0).round()))   # points in the same place are one point
		if k[0] == k[1] or k[1] == k[2] or k[0] == k[2]:
			continue   # no area: the fan of the closed end
		for e in 3:
			var edge := [k[e], k[(e + 1) % 3]] if k[e] < k[(e + 1) % 3] else [k[(e + 1) % 3], k[e]]
			edges[edge] = int(edges.get(edge, 0)) + 1
	return edges.values().filter(func(n: int) -> bool: return n == 1).size()

# How thick the cloth is round the line through `at` along `along`, within `near` metres of there: [mean radius, narrowest / widest].
func _thick(cloth: PackedVector3Array, at: Vector3, along: Vector3, near: float) -> Array:
	var sum := 0.0
	var n := 0
	var least := INF
	var most := 0.0
	for p in cloth:
		if absf((p - at).dot(along)) < near and p.distance_to(at) < 0.12:   # not the rest of the arm
			var r := (p - at).slide(along).length()
			sum += r
			n += 1
			least = minf(least, r)
			most = maxf(most, r)
	return [sum / maxi(n, 1), least / maxf(most, 0.0001)]

func _check() -> String:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = Vector3(1.2, 0.02, 0.5)
	_world.add_child(_player)
	_bike = RideBike.stand(_world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	await _frames(20)
	var cfg: Dictionary = _bike.get("cfg")
	var walking := _player.get("_hands") as Node3D
	var light := _player.get_node("Head/Camera3D/Flashlight") as SpotLight3D
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	light.visible = true
	if walking == null or not walking.visible:
		return "no walking arms before getting on"
	if not root.find_children("BikeHands*", "", true, false).is_empty():
		return "riding hands on a bike nobody rides"

	var model := _bike.get("look") as Node3D
	var picture := (model.get_node("Look") as MeshInstance3D).material_override
	var bike_meshes := func() -> int:
		return model.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.material_override == picture).size()
	var parked: int = bike_meshes.call()
	if not _bike.call("mount", _player):
		return "could not get on"
	await _frames(5)
	var hands := model.get_node_or_null("BikeHands") as Node3D
	var bar := model.get_node_or_null("Look/Front") as Node3D
	print("bike meshes: %d parked, %d ridden" % [parked, bike_meshes.call()])
	if parked != 1 or bike_meshes.call() != 5 or bar == null:
		return "the bike nobody has ridden must be 1 mesh and the ridden one 5 (body, turning front, two wheels, cranks)"
	if walking.visible:
		return "in the saddle the walking arms (and the torch in them) still show"
	if hands == null or hands.get_node_or_null("Arms/Skin") == null or hands.get_node_or_null("Front/BarTorch") == null:
		return "in the saddle: no riding arms or no torch on the bar"
	var count := Hands.triangles()
	var total: int = int(count["arms"]) + int(count["torch"]) + int(count["strap"])
	print("triangles: two arms %d + torch %d + strap %d = %d (guarded at %d); draw calls: arms 1, torch 2; the strap rides in the dynamo's mesh" % [
			count["arms"], count["torch"], count["strap"], total, MAX_TRIANGLES])
	if total > MAX_TRIANGLES:
		return "%d triangles, at most %d" % [total, MAX_TRIANGLES]
	var grips := _grips()
	if grips.size() != 2:
		return "found %d grips on the bike's mesh, not 2" % grips.size()
	var arms := hands.get_node("Arms") as Skeleton3D
	var across := Arms.fist_width()
	print("the fist is %.3f m across the knuckles" % across)
	if across < FIST[0] or across > FIST[1]:
		return "the fist is %.3f m across the knuckles" % across
	# the fingers are bent as in the walking hand that is drawn: from the knuckle to the last joint and to the wrist it is as far
	var pack := walking.get("_skel") as Skeleton3D
	var worst_joint := 0.0
	for f in 4:
		var bones := [1, 2, 3].map(func(j: int) -> Vector3: return pack.get_bone_global_pose(pack.find_bone("%s.0%d.R" % [Arms.FINGERS[f], j])).origin)
		var ours: PackedVector3Array = (arms.call("fingers", 0) as Array)[f][0]
		var wrist_at: Vector3 = pack.get_bone_global_pose(pack.find_bone("hand.R")).origin
		worst_joint = maxf(worst_joint, absf(ours[0].distance_to(ours[2]) - (bones[0] as Vector3).distance_to(bones[2])))
		worst_joint = maxf(worst_joint, absf(ours[2].distance_to((arms.call("forearm", 0) as Array)[0]) - (bones[2] as Vector3).distance_to(wrist_at)))
	print("the finger joints lie at most %.2f mm from where the walking torch hand has them" % (worst_joint * 1000.0))
	bar.set_process(false)   # the bar is turned by hand here
	bar.set_physics_process(false)
	root.size = Vector2i(1280, 720)
	await _frames(20)   # the gaze has come to rest
	bar.set_process(false)
	var straight_wrap := []
	for steer_deg: float in [0.0, LOCK, -LOCK, LOCK / 2.0, -LOCK / 2.0]:
		bar.call("turn", Front.shown(deg_to_rad(steer_deg)))
		hands.call("follow")
		for i in 2:
			var at_rest := bar.transform.affine_inverse()
			var skin := PackedVector3Array()
			for p: Vector3 in (arms.call("lying", i) as Dictionary)["skin"]:
				skin.append(at_rest * p)
			var hold := _hold(skin, grips[i])
			var wrist: float = arms.call("wrist_deg", i)
			var most: float = WRIST_DEG[0 if steer_deg == 0.0 else 1]
			var who := "steering %+.0f, %s hand" % [steer_deg, ["right", "left"][i]]
			print("%s: %d points inside the grip, nearest skin %.1f mm from it, %d points within %.0f mm going %.0f deg round it; the wrist bends %.1f deg (at most %.0f)" % [
					who, hold["inside"], hold["gap"] * 1000.0, hold["touching"], GAP * 1000.0, hold["round"], wrist, most])
			var closed := _closed_on((arms.call("fingers", i) as Array).map(func(f: Array) -> Array: return f.map(func(q: PackedVector3Array) -> PackedVector3Array: return at_rest * q)),
					grips[i], 1.0 if i == 0 else -1.0)
			var wrap: Array = closed["wrap"]
			var beyond: Array = closed["beyond"]
			var long: float = (grips[i][0][0] as Vector3).distance_to(grips[i][2][0])
			print("%s: from the knuckle to the tip the fingers go %.0f, %.0f, %.0f, %.0f deg round the grip (at least %.0f, %.0f, %.0f, %.0f), the tips %s; the grip is %.1f mm long, the four fingers %.1f mm wide: rubber past the index finger %.1f mm, past the little finger %.1f mm (at least %.0f)" % (
					[who] + wrap + CLOSED_DEG + ["on the far side" if closed["far_side"] else "NOT ON THE FAR SIDE", long * 1000.0, (long - beyond[0] - beyond[1]) * 1000.0,
					beyond[0] * 1000.0, beyond[1] * 1000.0, RUBBER * 1000.0]))
			for f in 4:
				if wrap[f] < CLOSED_DEG[f] or not closed["far_side"]:
					return "%s is open: finger %d goes %.0f degrees round the grip, the walking fist at least %.0f" % [who, f + 1, wrap[f], CLOSED_DEG[f]]
			if absf(beyond[0] - beyond[1]) > MIDDLE * 2.0:
				return "%s is not in the middle of the grip" % who
			if minf(beyond[0], beyond[1]) < RUBBER:
				return "%s covers the end of the grip: %.1f mm of rubber left" % [who, minf(beyond[0], beyond[1]) * 1000.0]
			if hold["inside"] > 0 or hold["gap"] > GAP or hold["round"] < WRAP_DEG:
				return "%s does not hold the grip" % who
			if wrist > most:
				return "%s: the wrist is bent %.1f degrees" % [who, wrist]
			# turned, the fist is as closed as before and on top; the thumb goes round by the stem, in sight
			if steer_deg == 0.0:
				straight_wrap.append(wrap)
			for f in 4:
				if wrap[f] < straight_wrap[i][f] - LOOSER_DEG:
					return "%s: finger %d goes %.0f degrees round the grip, with the bar straight %.0f" % [who, f + 1, wrap[f], straight_wrap[i][f]]
			var grip := Arms.grip(i).map(func(p: Vector3) -> Vector3: return bar.transform * p)
			var off_top := _off_top(arms.call("fingers", i), grip)
			var to_stem := INF   # how far along the grip, from its inner end, the thumb's tip lies: minus = past it, on the stem's side
			var thumb: Array = arms.call("thumb", i)
			for p: Vector3 in thumb[1]:
				to_stem = minf(to_stem, (p - (grip[0] as Vector3)).dot(((grip[1] as Vector3) - (grip[0] as Vector3)).normalized()))
			var eye := model.global_transform.affine_inverse() * cam.global_position
			var lie: Dictionary = arms.call("lying", i)
			var seen := _seen(thumb[2], eye, lie["skin"])
			var in_sight := steer_deg * (1.0 if i == 0 else -1.0) >= 0.0   # a hand brought back hides its thumb behind itself
			var frame := Rect2(cam.unproject_position(model.global_transform * (thumb[1][0] as Vector3)), Vector2.ZERO)
			for p: Vector3 in lie["hand"]:
				frame = frame.expand(cam.unproject_position(model.global_transform * p))
			var middle := 720.0 - cam.unproject_position(model.global_transform * (((grip[0] as Vector3) + (grip[1] as Vector3)) * 0.5)).y
			print("%s: the front of the fist looks %.1f deg off up-or-at-the-rider (at most %.0f); the thumb's tip lies %.1f mm from the grip's inner end (the index finger %.1f), %.0f%% of it in sight; on the screen the fist fills %.0f..%.0f x %.0f..%.0f of 1280 x 720, its middle %.0f px above the edge" % [
					who, off_top, TOP_DEG, to_stem * 1000.0, beyond[0] * 1000.0, seen * 100.0, frame.position.x, frame.end.x, frame.position.y, frame.end.y, middle])
			if off_top > TOP_DEG:
				return "%s: the knuckles are not on top (%.1f degrees off)" % [who, off_top]
			if to_stem > beyond[0]:
				return "%s: the thumb is not on the stem's side of the fist" % who
			if in_sight and seen < THUMB_SEEN:
				return "%s: only %.0f%% of the thumb is in sight" % [who, seen * 100.0]
			if not Rect2(0, 0, 1280, 720).encloses(frame) or (steer_deg == 0.0 and middle < FIST_PX):
				return "%s: the fist is not in the picture (%s, its middle %.0f px above the edge)" % [who, frame, middle]
	if worst_joint > 0.0005:
		return "the fingers are not bent as in the walking torch hand"
	# all the way over, a degree at a time: the wrist never breaks on the way, and the fists roll smoothly round the grips
	var worst := 0.0
	var jump := 0.0
	var was := []
	for deg in range(-int(LOCK), int(LOCK) + 1):
		bar.call("turn", Front.shown(deg_to_rad(float(deg))))
		hands.call("follow")
		var now := [arms.get_bone_pose_rotation(arms.find_bone("handR")), arms.get_bone_pose_rotation(arms.find_bone("handL"))]
		for i in 2:
			worst = maxf(worst, arms.call("wrist_deg", i))
			if not was.is_empty():
				jump = maxf(jump, rad_to_deg((now[i] as Quaternion).angle_to(was[i])))
		was = now
	print("the bar from hard right to hard left: the wrists bend at most %.1f deg, a fist turns at most %.1f deg for one of the bar" % [worst, jump])
	if worst > WRIST_DEG[1] or jump > 4.0:
		return "on the way over a wrist bends %.1f degrees or a fist jumps %.1f" % [worst, jump]
	bar.call("turn", 0.0)
	hands.call("follow")
	# the default view: from the saddle, straight ahead
	var model_at := model.global_transform
	for i in 2:
		var lie: Dictionary = arms.call("lying", i)
		var line: Array = arms.call("forearm", i)
		var a := cam.unproject_position(model_at * (line[0] as Vector3))
		var b := cam.unproject_position(model_at * ((line[0] as Vector3).lerp(line[1], 0.15 / (line[0] as Vector3).distance_to(line[1]))))
		var slant := rad_to_deg(atan2((b.x - a.x) * (1.0 if i == 0 else -1.0), b.y - a.y))
		var far := 0.0
		for p: Vector3 in lie["cloth"]:
			far = maxf(far, p.distance_to(line[0]))
		var seen := 0
		for p: Vector3 in lie["cloth"]:
			if p.distance_to(line[0]) > far - 0.12 and cam.is_position_in_frustum(model_at * p):
				seen += 1
		var open := _closed(lie["cloth"])
		print("%s forearm, default view: %.0f deg from upright on the screen, outwards; the cloth ends %.2f m from the wrist, %d points of its end in the picture; %d open edges (the cuff's mouth has %d)" % [
				["right", "left"][i], slant, far, seen, open, Arms.Sleeve.SIDES])
		if slant < SLANT_DEG:
			return "the %s forearm stands %.0f degrees from upright on the screen" % [["right", "left"][i], slant]
		if seen > 0 or open != Arms.Sleeve.SIDES:
			return "the end of the %s sleeve shows, or it is open" % ["right", "left"][i]
	# the upper arm, up to the shoulder: a grown man's, thicker at the shoulder, closed; whatever the bar does
	var eye := Vector3(-float(_bike.cfg["seatBackM"]), float(_bike.cfg["eyeHeight"]), 0.0)
	for turn_deg: float in [0.0, LOCK, -LOCK]:
		bar.call("turn", deg_to_rad(turn_deg))
		hands.call("follow")
		for i in 2:
			var ends: Array = arms.call("upper_arm", i)
			var long: float = (ends[0] as Vector3).distance_to(ends[1])
			var cloth: PackedVector3Array = (arms.call("lying", i) as Dictionary)["cloth"]
			var up: Vector3 = ((ends[1] as Vector3) - (ends[0] as Vector3)).normalized()
			var line: Array = arms.call("forearm", i)
			var at_shoulder := _thick(cloth, ends[1], up, 0.02)
			var at_elbow := _thick(cloth, (ends[0] as Vector3) + up * 0.12, up, 0.02)
			var fore: Vector3 = ((line[1] as Vector3) - (line[0] as Vector3)).normalized()
			var forearm := _thick(cloth, (line[0] as Vector3) + fore * 0.20, fore, 0.03)
			var nearest := INF
			for p in cloth:
				nearest = minf(nearest, p.distance_to(eye))
			print("bar %+.0f, %s upper arm: %.3f m long; radius %.3f m at the shoulder, %.3f above the elbow, forearm sleeve %.3f; %d open edges (the cuff's mouth has %d); no cloth nearer than %.2f m to the eyes" % [
					turn_deg, ["right", "left"][i], long, at_shoulder[0], at_elbow[0], forearm[0], _closed(cloth), Arms.Sleeve.SIDES, nearest])
			if long < 0.27 or long > 0.33:
				return "the upper arm is %.3f m long" % long
			if at_shoulder[0] <= forearm[0] or at_shoulder[0] < 0.055 or at_shoulder[0] > 0.065 or at_shoulder[1] < 0.9:
				return "the shoulder is %.3f m in radius (forearm %.3f), %.2f as flat as wide" % [at_shoulder[0], forearm[0], at_shoulder[1]]
			if _closed(cloth) != Arms.Sleeve.SIDES:
				return "the shoulder is open"
			if nearest < 0.15:
				return "the cloth is %.2f m from the eyes" % nearest
	bar.call("turn", 0.0)
	hands.call("follow")
	_bike.set("pitch", 0.0)
	await _frames(2)
	# leaning, the arms go with the bike: they are its children
	if not model.is_ancestor_of(arms):
		return "the arms do not lean with the bike"
	# the lights look where the front wheel points, whatever the head does
	_bike.set("head_yaw", deg_to_rad(90.0))
	var lamp_light := model.get_node("Look/Lamp").get("light") as SpotLight3D
	for steer_deg: float in [LOCK, -LOCK]:
		bar.call("turn", Front.shown(deg_to_rad(steer_deg)))
		await _frames(2)
		bar.call("turn", Front.shown(deg_to_rad(steer_deg)))
		hands.call("follow")
		var wheel := bar.global_basis.x
		var torch_off := absf(_flat_angle(-light.global_basis.z, wheel))
		var lamp_off := absf(_flat_angle(-lamp_light.global_basis.z, wheel))
		print("steering %+.0f, head turned 90: the front wheel points %.1f deg from the bike's line; the torch light is %.2f deg from the wheel, the lamp light %.2f deg; the view %.1f deg from the bike's line" % [
				steer_deg, absf(_flat_angle(wheel, _bike.call("ahead"))), torch_off, lamp_off, absf(_flat_angle(-cam.global_basis.z, _bike.call("ahead")))])
		if torch_off > AIM_DEG or lamp_off > AIM_DEG:
			return "a light looks %.1f degrees away from where the front wheel points" % maxf(torch_off, lamp_off)
		if absf(_flat_angle(wheel, _bike.call("ahead"))) < 10.0:
			return "the front did not turn"
	if (model.get_node("Look/Lamp/Dynamo") as MeshInstance3D).mesh != HitchArt._mesh("dynamo_strap"):
		return "no strap round the torch"
	_bike.set("head_yaw", 0.0)
	# between two ticks of a steady turn-in the bar moves on every drawn frame and never back: 144 frames a second
	bar.set_physics_process(true)
	_bike.set("steer", 0.0)
	var drawn := []
	var clock := 0.0
	for tick in 12:
		_bike.set("steer", deg_to_rad(2.0 * (tick + 1)))
		bar.call("_physics_process", 1.0 / 60.0)
		while clock < 1.0:
			drawn.append(rad_to_deg(float(bar.call("angle_at", clock))))
			clock += 60.0 / 144.0
		clock -= 1.0
	bar.set_physics_process(false)
	var least := INF
	var most := 0.0
	for i in range(3, drawn.size()):
		least = minf(least, drawn[i] - drawn[i - 1])
		most = maxf(most, drawn[i] - drawn[i - 1])
	print("turning in 2 deg a tick, drawn at 144 a second: %d frames, each %.3f to %.3f deg further (0.833 would be even)" % [drawn.size(), least, most])
	if least <= 0.0 or most > 1.2:
		return "the bar steps between ticks (%.3f to %.3f degrees a frame)" % [least, most]
	var why := _shown_turn(bar)
	if why != "":
		return why
	_bike.set("steer", 0.0)
	bar.set_process(true)
	bar.set_physics_process(true)

	if not _bike.call("dismount"):
		return "could not get off"
	await _frames(4)
	var left := root.find_children("BikeHands*", "", true, false)
	var back := absf(rad_to_deg((-light.global_basis.z).angle_to(-cam.global_basis.z)))
	var dynamo := ((_bike.get("look") as Node3D).get_node("Look/Lamp/Dynamo") as MeshInstance3D).mesh
	print("off the bike: %d riding-hand nodes left, %d bike mesh, walking arms %s, the light %.2f deg from the view and %.3f m from the eye, strap %s" % [left.size(), bike_meshes.call(),
			"visible" if walking.visible else "HIDDEN", back, light.global_position.distance_to(cam.global_position), "gone" if dynamo == HitchArt._mesh("dynamo") else "STILL THERE"])
	if not left.is_empty():
		return "the riding hands are still there after getting off"
	var stood := (_bike.get("look") as Node3D).get_node("Look/Front") as Node3D
	if bike_meshes.call() != 5 or not stood.transform.is_equal_approx(Bike.front_turn(Bike.TURN)):
		return "parked again, the bike keeps its 5 parts (wheels as they stopped) with the front turned as on the kickstand"
	if not walking.visible:
		return "the walking arms did not come back"
	if light.get_parent() != cam or back > AIM_DEG or light.global_position.distance_to(cam.global_position) > 0.6:
		return "the light did not come back to the hand"
	if dynamo != HitchArt._mesh("dynamo"):
		return "the torch's strap stayed on the bar"
	return ""

# Steering all the way from right to left through the real tick: the drawn front follows, one way only, as good as the
# same for small turns and never past BIKE.shownSteerDeg; the bike itself still steers by the full angle.
func _shown_turn(bar: Node3D) -> String:
	var limit := float((_bike.get("cfg") as Dictionary)["shownSteerDeg"])
	var full := rad_to_deg(float(_bike.call("max_steer", 1.0)))
	var last := -INF
	var most := 0.0
	var at_five := 0.0
	for half in range(-int(LOCK) * 2, int(LOCK) * 2 + 1):
		var steer_deg := half / 2.0
		_bike.set("steer", deg_to_rad(steer_deg))
		bar.call("_physics_process", 1.0 / 60.0)
		bar.call("turn", bar.call("angle_at", 1.0))
		var angle := rad_to_deg(float(bar.call("angle_at", 1.0)))
		if absf(rad_to_deg(float(_bike.get("steer"))) - steer_deg) > 0.01:
			return "drawing the bar changed the steering"
		if angle <= last:
			return "steering %.1f degrees the drawn bar goes back" % steer_deg
		last = angle
		most = maxf(most, absf(angle))
		if steer_deg == 5.0:
			at_five = angle
	print("steering -%.0f to %.0f deg: the bar is drawn turned at most %.2f deg (limit %.0f), %.2f at 5" % [full, full, most, limit, at_five])
	if absf(full - LOCK) > 0.01:
		return "at walking pace the bike steers %.1f degrees, not %.0f" % [full, LOCK]
	if most > limit:
		return "the bar is drawn turned %.1f degrees, past %.0f" % [most, limit]
	if absf(at_five - 5.0) >= 0.5:
		return "steering 5 degrees the bar is drawn at %.2f" % at_five
	return ""
