# TEMPORARY kloszard (bum) figure (#546; painted coat and the rest #1237, bum_coat.gd, bum_kit.gd): how a friend looks in multiplayer until real player models exist,
# and a first body for kloszard NPCs later. Boxes and cylinders only, each wrapped in its place of two painted pictures; built the way
# the railway guard is (guard_body.gd, guard_gfx.gd; look rules in docs/NPC_MODEL_PIPELINE.md):
# a hunched man in an oversized worn jacket (in `jacket`, the friend's colour), baggy patched trousers,
# a beanie or flat cap, stubble or a beard, a scarf, worn boots and a sack on his back. Raggedy on purpose.
#
#   var f := BumFigure.create(jacket_colour, look_seed)   # same seed = same man; other seeds vary the details
#   f.set_crouched(true)       # eases into a crouch (snap() jumps there at once)
#   f.set_speed(1.8)           # m/s: drives the shuffling walk
#   f.set_riding(true)         # sits on the folding bike: the figure's origin is the rider's body (ride_bike.gd)
#   f.head_height()            # world height of the head, for the name label and for tests
#
# Faces -Z (Godot's forward), like the guards: the model is built in the JS frame (+Z forward) and turned
# half a circle once, so rotation.y of the figure is the yaw of the player it stands for.
# Hierarchy: BumFigure -> Model (180 deg) -> body (bob, sway) -> legs / upper (hip bend) -> trunk -> arms, head
class_name BumFigure
extends Node3D

const G := preload("res://scripts/npc/guard_gfx.gd")
const Coat := preload("res://scripts/npc/bum_coat.gd")
const Kit := preload("res://scripts/npc/bum_kit.gd")
const RidePose := preload("res://scripts/npc/bum_ride_pose.gd")

const HIP_Y := 0.80
const LEG_LEN := 0.76
const LEG_R := 0.095
const LEG_SPREAD := 0.12
const BOOT := Vector2(0.165, 0.31)   # the sole, width and length
const LIFT := 0.0725                 # on foot the whole man stands this much higher than he is built: a boot is taller than HIP_Y - LEG_LEN (#1237)
const FLOAT := 0.004                 # at rest the soles may hang this far over the ground
# Walking, his body sinks and rises evenly, the same on both steps, however uneven the legs are (#1237). Upright and crouched:
const DIP_LATE := Vector2(0.1444, 0.70)   # how long after the legs are furthest apart he is lowest (radians of the step)
const DIP_LEAST := Vector2(0.215, 0.0)   # how much of the dip is left at his highest
const DIP_SHARP := Vector2(1.317, 2.0)
const ANKLE_FLAT := 0.742              # a boot passing under him is kept this much level, or its toe would dig into the ground
const ANKLE_GIVE := 0.215             # the ankle of the leg behind gives by this much of the swing
const PACE_EASE := 10.0              # m/s per second: how fast his stride follows his speed, so that his head never jumps
const DIP_EASE := 10.0               # (per second) ...and the sinking and rising follows the stride and the crouch
const WALK_MOST := 1.6
const WALK_CROUCHED := 0.55          # so much of the stride is left in a crouch
const STEP_TILT := 0.03              # how far he tips over the leg he stands on
const SHOULDER_Y := 1.40
const SHOULDER_X := 0.33
const ARM_LEN := 0.62
const ARM_R := 0.085
const HEAD_Y := 1.60
const HEAD_R := 0.14
const STOOP := 0.17          # the hunch: trunk always bent a little forward
const CROUCH_HIP := -1.0     # thighs forward (same numbers as GuardPose, so the boots stay flat)
const CROUCH_KNEE := 1.7
const CROUCH_UPPER := 0.55
const RAGS_UP := 0.15        # longer than the longest torn strip under the hem
const CROUCH_EASE := 9.0     # how fast the crouch weight follows its goal (per second)

## Skin pairs (face, shade) by seed: the guards' three skins, nothing new.
const SKINS := [
	[Palette.GUARD_SKIN_DRIED, Palette.GUARD_SKIN_DRIED_SHADE],
	[Palette.GUARD_SKIN_SWOLLEN, Palette.GUARD_SKIN_SWOLLEN_SHADE],
	[Palette.GUARD_SKIN_YOUNG, Palette.GUARD_SKIN_YOUNG_SHADE],
]

var parts := {}
var _crouch_goal := 0.0
var _crouch := 0.0
var _speed := 0.0
var _pace := 0.0             # the speed his legs have got to: eases after _speed
var _riding := false
var _phase := 0.0
var _t := 0.0
var _model: Node3D
var _look := {}              # what the riding parts must repeat: jacket, patches, seed
var _on_foot: Array[Node3D] = []   # the long coat, the straight arms (with the bag), the walking legs: hidden in the saddle
var _ride: Node3D            # bum_ride_pose.gd, built on the first ride
var _ride_torso: Node3D
var _tread := PackedVector3Array()   # the corners of the two soles that can touch the ground, in the foot's space
var _stride := 0.0           # the stride and the crouch his sinking and rising have got to
var _sunk := 0.0
var _dip := Vector2.ZERO     # how far the body goes down (or up) with each step, upright and crouched...
var _dip_for := -1.0         # ...worked out for this stride

## Builds one figure. `look_seed` picks hat, skin, beard, patches and tatters; `jacket` is the oversized jacket.
static func create(jacket: Color, look_seed := 0) -> BumFigure:
	var f := BumFigure.new()
	f._build(jacket, look_seed)
	return f

func set_crouched(on: bool) -> void:
	_crouch_goal = 1.0 if on else 0.0

func is_crouch_goal() -> bool:
	return _crouch_goal > 0.5

## Walking speed in m/s (0 = standing): the legs swing and the body bobs by it, easing into it (snap() jumps there).
func set_speed(mps: float) -> void:
	_speed = mps

## In the saddle of the folding bike: hips on it, feet on the pedals, hands on the bar (bum_ride_pose.gd).
func set_riding(on: bool) -> void:
	if on == _riding:
		return
	_riding = on
	_speed = 0.0
	_pace = 0.0
	_stride = 0.0
	_sunk = 0.0
	(parts["body"] as Node3D).transform = Transform3D.IDENTITY
	(parts["upper"] as Node3D).rotation = Vector3.ZERO
	for limb: String in ["legL", "legR", "armL", "armR"]:
		(parts[limb] as Node3D).rotation = Vector3.ZERO
	if on:
		_crouch_goal = 0.0
		_crouch = 0.0
		if _ride == null:
			_ride = RidePose.new()
			_ride_torso = _ride.build(_look, (parts["head"] as Node3D).get_parent())
			_model.add_child(_ride)
	for part: Node3D in _on_foot:
		part.visible = not on
	_ride.visible = on
	_ride_torso.visible = on
	_apply()

func is_riding() -> bool:
	return _riding

## Every drawn frame of a ride (bike_remote.gd, once it has turned the bike's own parts): how far the cranks have
## turned and the bar is turned (radians, plus = left).
func ride_pose(crank: float, steer: float) -> void:
	if _riding:
		_ride.crank = crank
		_ride.steer = steer
		_apply_riding()

## Jumps to the goal crouch weight and stride now (no easing): for a figure that has just appeared, and for tests.
func snap() -> void:
	_crouch = _crouch_goal
	_pace = _speed
	_stride = _walk()
	_sunk = _crouch
	_apply()

## World height of the middle of the head: lower when he crouches.
func head_height() -> float:
	return (parts["head"] as Node3D).global_position.y

func _process(delta: float) -> void:
	if parts.is_empty():
		return
	if _riding:
		return   # posed by the bike, ride_pose()
	_t += delta
	_crouch = move_toward(_crouch, _crouch_goal, CROUCH_EASE * delta)
	_pace = move_toward(_pace, _speed, PACE_EASE * delta)
	_phase += delta * (4.0 + _pace * 2.2)
	_stride = lerpf(_stride, _walk(), 1.0 - exp(-DIP_EASE * delta))
	_sunk = lerpf(_sunk, _crouch, 1.0 - exp(-DIP_EASE * delta))
	_apply()

# --- pose -------------------------------------------------------------------------------------------

# How hard he walks: 0 standing, 1 at 1.8 m/s.
func _walk() -> float:
	return clampf(_pace / 1.8, 0.0, WALK_MOST)

func _apply() -> void:
	if _riding:
		_apply_riding()
		return
	var c := _crouch
	var walk := _walk() * lerpf(1.0, WALK_CROUCHED, c)
	var calm := 1.0 - walk / WALK_MOST   # the faster he goes, the less the slow sway and breath show between his steps
	var s := sin(_phase)
	var half := LEG_LEN / 2.0
	var drop := LEG_LEN - half * (cos(CROUCH_HIP) + cos(CROUCH_HIP + CROUCH_KNEE))
	var breath := sin(_t * 1.6)

	var legs := _legs_at(_phase, walk, c)
	for i in 2:
		var tag: String = ["L", "R"][i]
		(parts["leg" + tag] as Node3D).rotation.x = legs[i].x
		(parts["knee" + tag] as Node3D).rotation.x = legs[i].y
		(parts["foot" + tag] as Node3D).rotation.x = legs[i].z

	var body := parts["body"] as Node3D
	var sway := sin(_t * 1.1) * 0.025 * calm   # the slow sway of someone tired
	body.position.y = -c * drop + breath * 0.004 * calm
	body.rotation.z = sway + s * STEP_TILT * walk
	(parts["upper"] as Node3D).rotation.x = STOOP + c * CROUCH_UPPER + breath * 0.01 * calm
	# Bending, he pulls the front of the coat up over his knees and its torn strips go up behind the hem: hanging on, they
	# stuck out under the coat like planks, seen from behind.
	(parts["rags"] as Node3D).position.y = c * RAGS_UP
	(parts["seat"] as Node3D).scale.y = maxf(c, 0.02)
	(parts["armL"] as Node3D).rotation.x = -s * 0.40 * walk - c * 0.55
	(parts["armR"] as Node3D).rotation.x = s * 0.30 * walk - c * 0.55
	(parts["head"] as Node3D).rotation.x = 0.26 - c * 0.45 + sin(_t * 0.8) * 0.02
	(parts["head"] as Node3D).rotation.z = sin(_t * 1.1 - 0.6) * 0.04

	# At rest his soles are on the ground to a few mm, whatever the breath, the sway and the crouch do...
	var rest := _lowest(_legs_at(0.0, 0.0, c), sway) + body.position.y
	_model.position.y = clampf(LIFT, -rest, -rest + FLOAT) + _dip_now()

# Hip, knee and ankle of the left and the right leg at a moment of the step.
func _legs_at(phase: float, walk: float, c: float) -> Array[Vector3]:
	var s := sin(phase)
	var cs := cos(phase)
	# A shuffle: the left leg swings further than the right (a bad hip), knees barely lift.
	var swing := [s * 0.50 * walk, -s * 0.38 * walk]
	var bend := [maxf(0.0, -cs) * 0.40 * walk, maxf(0.0, cs) * 0.32 * walk]
	var level := c + (1.0 - c) * ANKLE_FLAT * pow(cs, 4.0)   # boot flat on the floor while crouching
	var out: Array[Vector3] = []
	for i in 2:
		var hip: float = swing[i] + c * CROUCH_HIP
		var knee: float = bend[i] + c * CROUCH_KNEE
		out.append(Vector3(hip, knee, -(hip + knee) * level - (1.0 - c) * ANKLE_GIVE * maxf(0.0, swing[i])))
	return out

# The lowest point of his soles in such a pose, the body tilted to the side by `tilt`, its own height left out.
func _lowest(legs: Array[Vector3], tilt: float) -> float:
	var low := INF
	var body := Basis(Vector3.BACK, tilt)
	var shin := Vector3.DOWN * LEG_LEN / 2.0
	for i in 2:
		var at := Transform3D(body, Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, legs[i].x), Vector3(LEG_SPREAD * (i * 2 - 1), HIP_Y, 0.0))
		at = at * Transform3D(Basis(Vector3.RIGHT, legs[i].y), shin) * Transform3D(Basis(Vector3.RIGHT, legs[i].z), shin)
		for p: Vector3 in _tread:
			low = minf(low, (at * p).y)
	return low

# ...and each step takes him down and up again in one smooth curve, the same for the left and the right one. How far is the mean
# of what the two would need with the legs apart: following the lowest sole exactly made him limp and hop (#1237).
func _dip_now() -> float:
	var out := Vector2.ZERO
	for c in 2:
		if _dip_for != _stride:
			var walk := _stride * (WALK_CROUCHED if c == 1 else 1.0)
			_dip[c] = _lowest(_legs_at(0.0, 0.0, c), 0.0)
			for apart: float in [PI / 2.0 + DIP_LATE[c], -PI / 2.0 + DIP_LATE[c]]:
				_dip[c] -= 0.5 * _lowest(_legs_at(apart, walk, c), sin(apart) * STEP_TILT * walk)
		out[c] = _dip[c] * lerpf(DIP_LEAST[c], 1.0, pow(absf(sin(_phase - DIP_LATE[c])), 2.0 * DIP_SHARP[c]))
	_dip_for = _stride
	return lerpf(out.x, out.y, _sunk)

# The hips on the saddle, the trunk leaning from them to the bar; the rest is posed on the bike (bum_ride_pose.gd).
func _apply_riding() -> void:
	_model.position.y = 0.0   # the saddle says how high he is
	var on_bike := RidePose.on_model()
	var body := parts["body"] as Node3D
	body.position = on_bike * (RidePose.HIP * Vector3(1.0, 1.0, 0.0)) - Vector3(0.0, HIP_Y, 0.0)
	var upper := parts["upper"] as Node3D
	# The shoulders twist about his own spine: turned about the plumb line, a bent back would tip sideways out over the bike's lean.
	upper.basis = Basis(Vector3.RIGHT, RidePose.TRUNK_LEAN) * Basis(Vector3.UP, _ride.steer * RidePose.SHOULDER_SHARE)
	_ride.pose(body.transform * upper.transform * _ride_torso.get_parent().transform)
	(parts["head"] as Node3D).basis = upper.basis.inverse() * Basis.from_euler(Vector3(0.10, _ride.steer * RidePose.SHOULDER_SHARE, 0.0))   # up and looking where he rides

# --- build ------------------------------------------------------------------------------------------

func _build(jacket: Color, look_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = look_seed
	_model = Node3D.new()
	_model.name = "Model"
	_model.rotation.y = PI   # built looking along +Z, turned once to look along -Z
	add_child(_model)

	var body := Node3D.new()
	body.name = "body"
	_model.add_child(body)
	var upper := Node3D.new()
	upper.name = "upper"
	upper.position.y = HIP_Y
	body.add_child(upper)
	var trunk := Node3D.new()
	trunk.name = "trunk"
	trunk.position.y = -HIP_Y
	upper.add_child(trunk)
	parts["body"] = body
	parts["upper"] = upper

	_look = {"seed": look_seed, "jacket": jacket}
	var skin_pair: Array = SKINS[rng.randi() % SKINS.size()]
	var skin: Color = skin_pair[0]
	var shade: Color = skin_pair[1]
	_legs(body, rng)
	_jacket(trunk, jacket, rng)
	_sack(trunk, rng)
	_arms(trunk, jacket, skin, shade, rng)
	_head(trunk, skin, shade, rng)
	_apply()

func _legs(body: Node3D, rng: RandomNumberGenerator) -> void:
	var half := LEG_LEN / 2.0
	var patch_side := -1.0 if rng.randf() < 0.5 else 1.0   # which knee wears the patch
	var patch_col: Color = Palette.BUM_PATCH_A if rng.randf() < 0.5 else Palette.BUM_PATCH_B
	_look.merge({"patch_side": patch_side, "patch_col": patch_col, "patch_tilt": 0.0})
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * LEG_SPREAD, HIP_Y, 0.0)
		# Baggy: thick at the thigh, a knee, the cloth bunching over the boot.
		leg.add_child(Kit.thigh(half, LEG_R, side, 7, 1.0, true))
		var knee := Node3D.new()
		knee.position.y = -half
		leg.add_child(knee)
		knee.add_child(Kit.shin(half, LEG_R, side, 7, half, 1.0, true))
		if side == patch_side:
			_look["patch_tilt"] = rng.randf_range(-0.25, 0.25)
			knee.add_child(Kit.knee_patch(half, LEG_R, _look["patch_tilt"], patch_col))   # crooked
		var foot := Node3D.new()
		foot.position.y = -half
		knee.add_child(foot)
		foot.add_child(Kit.boot(BOOT, side))
		var sole := Kit.sole(BOOT, side)   # worn-out, a different colour
		foot.add_child(sole)
		for p: Vector3 in sole.mesh.get_meta("arrays")[0]:
			if p.y < Kit.SOLE_LOW + 0.009 and not _tread.has(p):
				_tread.append(p)
		body.add_child(leg)
		_on_foot.append(leg)
		var tag := "L" if side < 0.0 else "R"
		parts["leg" + tag] = leg
		parts["knee" + tag] = knee
		parts["foot" + tag] = foot

# The jacket: far too big, hem hanging past the hips, collar up, patched, hem torn.
func _jacket(trunk: Node3D, col: Color, rng: RandomNumberGenerator) -> void:
	var dark := col.darkened(0.30)
	# The body: straight up to the armpits, then the cloth falls off round the shoulders.
	var rows := [[0.785, 0.300, 0.19, -0.19], [1.290, 0.300, 0.19, -0.19], [1.375, 0.288, 0.176, -0.180], [1.432, 0.248, 0.142, -0.150], [1.466, 0.185, 0.100, -0.110]]
	var half := func(y: float) -> Vector3:
		for i in range(1, rows.size()):
			if y <= rows[i][0] or i == rows.size() - 1:
				var t := clampf(inverse_lerp(rows[i - 1][0], rows[i][0], y), 0.0, 1.0)
				return Vector3(lerpf(rows[i - 1][1], rows[i][1], t), lerpf(rows[i - 1][2], rows[i][2], t), -lerpf(rows[i - 1][3], rows[i][3], t))
		return Vector3.ONE
	trunk.add_child(Coat.dress(Kit.barrel(rows, col, true), Coat.body(half)))
	trunk.add_child(Coat.dress(Kit.barrel([[0.73, 0.33, 0.21, -0.21], [0.99, 0.33, 0.21, -0.21], [0.995, 0.28, 0.18, -0.18]], col, false), Coat.skirt(0.66, 0.42, 0.99, 0.73)))   # the skirt of the jacket, wider than him
	_lining(trunk, col)
	_rags(trunk, col, rng)
	# Pockets sag, one more than the other.
	for s in [-1.0, 1.0]:
		var pocket := G.at(G.box(0.17, 0.17, 0.035, dark), s * 0.20, 0.88 - (0.05 if s > 0.0 else 0.0), 0.215)
		pocket.rotation.z = s * 0.10
		trunk.add_child(Coat.dress(pocket, Coat.sewn(Coat.POCKETS[0 if s > 0.0 else 1], pocket.transform, Vector2(0.17, 0.17))))
	var zip := G.at(G.box(0.025, 0.55, 0.02, dark), 0.0, 1.05, 0.196)   # half undone
	trunk.add_child(Coat.dress(zip, Coat.sewn(Coat.ZIP, zip.transform, Vector2(0.025, 0.55))))
	for part: Node3D in trunk.get_children():   # all of it so far is the long coat
		_on_foot.append(part)
	# Collar standing up round the scarf, higher on one side, open in front.
	var stands := [[1.418, 0.222, 0.155, -0.150], [1.490, 0.212, 0.160, -0.158], [1.523, 0.192, 0.145, -0.145], [1.472, 0.150, 0.110, -0.110]]
	trunk.add_child(Coat.dress(Kit.barrel(stands, dark, false, func(p: Vector3, i: int) -> Vector3:
		return p + Vector3.DOWN * ((0.022 if p.z > 0.09 else 0.0) + (0.014 if p.x > 0.0 else 0.0)) if i == 2 else p), Coat.collar(0.46, 0.30)))
	# The scarf: a thick roll round the neck and a tail hanging over the chest.
	trunk.add_child(Kit.round_it(G.at(G.cyl(0.125, 0.135, 0.10, Palette.BUM_SCARF, 8), 0.0, 1.53, 0.02), Kit.SCARF, Kit.SCARF_TOP))
	var tail := G.at(G.box(0.09, 0.30, 0.03, Palette.BUM_SCARF), 0.06, 1.34, 0.21)
	tail.rotation.z = 0.12
	trunk.add_child(Kit.box(tail, Kit.SCARF_TAIL, Kit.RAG, Kit.RAG))

# The hem is torn: in front a few strips hang lower than the rest. They are single cloth, pale outside and dark inside, and hang
# between the skirt and its lining, round the corner of the skirt too. All in one mesh, so that they can be pulled up (_apply).
func _rags(trunk: Node3D, col: Color, rng: RandomNumberGenerator) -> void:
	const TOP := 0.775      # behind the cloth over the tears
	const CORNER := 0.72 * 0.33 - 0.002
	var rags := Node3D.new()
	rags.name = "rags"
	trunk.add_child(rags)
	# 4 mm behind the outline of the skirt
	var hang := func(x: float, y: float) -> Vector3:
		return Vector3(x, y, lerpf(0.206, 0.101, clampf(inverse_lerp(CORNER, 0.328, absf(x)), 0.0, 1.0)))
	for i in 4:
		var x := -0.24 + i * 0.16 + rng.randf_range(-0.03, 0.03)
		var low := 0.73 - rng.randf_range(0.05, 0.14)
		rng.randf()
		var lean := rng.randf_range(-0.12, 0.12)
		var pts := []
		for y: float in [low, TOP]:
			var mid := x - (y - (low + 0.73) / 2.0) * lean
			var l := clampf(mid - 0.05, -0.325, 0.325)
			var r := clampf(mid + 0.05, -0.325, 0.325)
			pts.append_array([hang.call(l, y), hang.call(clampf(CORNER * signf(x), l, r), y), hang.call(r, y)])
		var front := [0, 1, 3, 1, 4, 3, 1, 2, 4, 2, 5, 4]
		var back := front.duplicate()
		back.reverse()
		var cloth := col.darkened(0.30) if i % 2 == 0 else col
		rags.add_child(Coat.dress(G.tri_mesh(pts, front, cloth), Coat.strip(low)))
		rags.add_child(Coat.dress(G.tri_mesh(pts, back, _inner(col)), Coat.strip(low)))
	var whole: MeshInstance3D = Coat.merge(rags, [])[0]
	whole.material_override = whole.mesh.surface_get_material(0)
	parts["rags"] = rags

# The colour of the inside of his coat: the same cloth, where no sun and no light gets.
static func _inner(col: Color) -> Color:
	return col.darkened(0.30)

# What is seen under the skirt and through the gaps of its torn hem: one dark cloth, behind the hem all the way round and closed
# underneath. It hangs on the coat, so it goes with the hem when he crouches, and nothing is seen past it. Low down it draws away
# from the hem, so that the threads hang free of it. Its bottom is flat while he stands; in a crouch it is stretched over his seat
# and thighs (_apply), which went through a flat one.
func _lining(trunk: Node3D, col: Color) -> void:
	const HALF := Coat.UNDER_HALF
	var rim := Kit.RIM.duplicate()
	rim.insert(2, Vector2(1.0, 0.0))      # the two ends of the seam across it
	rim.insert(7, Vector2(-1.0, 0.0))
	var wall := []
	var seat := []
	var round_it := []
	var under := []
	for i in 10:
		var full := Vector3(rim[i].x * Coat.UNDER_WIDE.x, 0.0, rim[i].y * Coat.UNDER_WIDE.y)
		var at := Coat.under_edge(rim[i])
		wall.append_array([full + Vector3.UP * Coat.UNDER_TOP, full + Vector3.UP * Coat.UNDER_MID, at + Vector3.UP * Coat.UNDER_LOW])
		seat.append_array([at, at * 0.68 + Vector3.DOWN * (0.040 if at.z < -0.01 else 0.050)])
		var a := i * 3
		var b := (i + 1) % 10 * 3
		round_it.append_array([a + 1, b + 1, a, a, b + 1, b, a + 2, b + 2, a + 1, a + 1, b + 2, b + 1])
		a = i * 2
		b = (i + 1) % 10 * 2
		under.append_array([20, b + 1, a + 1, a + 1, b + 1, a, a, b + 1, b])
	seat.append(Vector3.DOWN * 0.058)
	# Lit as one soft cloth: with flat facets it is a fan of wedges, and its edge a bright band in the gaps of the hem. And lit as if
	# it faced backwards and up: a torch behind him then only grazes it, and the painted cloth can be light enough to be seen by day
	# without being brighter than the outside of the coat at night.
	var soft := func(p: Vector3) -> Vector3:
		return Vector3(p.x / HALF.x * 0.35, 0.4 + 0.4 * maxf(p.z, 0.0) / HALF.y, -1.0).normalized()
	trunk.add_child(Coat.dress(Coat.soften(G.tri_mesh(wall, round_it, _inner(col)), soft), Coat.under()))
	var cloth := G.at(Coat.soften(G.tri_mesh(seat, under, _inner(col)), soft), 0.0, Coat.UNDER_LOW, 0.0)
	trunk.add_child(Coat.dress(cloth, Coat.under()))
	parts["seat"] = cloth

# A raffia sack on his back (always) with a bottle neck out of it (sometimes), held by two worn straps.
func _sack(trunk: Node3D, rng: RandomNumberGenerator) -> void:
	var sack := G.at(G.box(0.38, 0.46, 0.22, Palette.STRAW), 0.02, 1.10, -0.31)
	sack.rotation.z = rng.randf_range(-0.10, 0.10)
	trunk.add_child(Kit.box(sack, Kit.SACK, Kit.SACK_TOP, Kit.SACK_LOW))
	trunk.add_child(Kit.round_it(G.at(G.cyl(0.07, 0.10, 0.12, Palette.STRAW, 7), 0.02, 1.38, -0.31), Kit.SACK_NECK, Kit.SACK_MOUTH))   # the gathered, tied neck of the sack
	trunk.add_child(Kit.box(G.at(G.box(0.14, 0.05, 0.05, Palette.BUM_SCARF), 0.02, 1.34, -0.31), Kit.RAG, Kit.RAG, Kit.RAG))  # rag tied round it
	if rng.randf() < 0.6:
		var bottle := G.cyl(0.035, 0.035, 0.22, Palette.GUARD_BOTTLE, 6)
		bottle.position = Vector3(-0.08, 1.46, -0.31)
		bottle.rotation.z = 0.25
		trunk.add_child(Kit.round_it(bottle, Kit.BOTTLE, Kit.DARK, 0))
	# The straps: up the chest, over the shoulder, down the back, lying on the cloth. [height, ahead]
	var up := [[0.89, 0.200], [1.29, 0.199], [1.378, 0.188], [1.438, 0.155]]
	var over := [[1.438, 0.155], [1.480, 0.108], [1.487, 0.0], [1.480, -0.118], [1.438, -0.165]]
	var down := [[1.438, -0.165], [1.378, -0.197], [1.24, -0.212], [0.89, -0.200]]
	for s in [-1.0, 1.0]:
		var i := 0 if s > 0.0 else 1
		for q: Array in [[up, Kit.STRAPS[i], false], [over, Kit.OVERS[i], true], [down, Kit.STRAPS[2 + i], false]]:
			var path: Array = q[0]
			var at := func(u: float, k: int) -> Vector3:
				return Vector3(s * (0.17 - 0.022 * smoothstep(1.38, 1.48, path[k][0])) + (u - 0.5) * 0.05, path[k][0], path[k][1])
			var box := AABB(at.call(0.0, 0), Vector3.ZERO)
			for k in path.size():
				box = box.expand(at.call(0.0, k)).expand(at.call(1.0, k))
			var mid := box.get_center()      # the picture is laid on from the middle of a part
			var strap := G.sheet(1, range(path.size()), func(u: float, k: int) -> Vector3: return at.call(u, k) - mid, Palette.GUARD_BELT)
			trunk.add_child(Kit.flat(G.at(strap, mid.x, mid.y, mid.z), q[1], q[2]))

# A sleeve hanging from the shoulder joint: round over the shoulder, leaning in to the neck there.
func _sleeve(col: Color, side: float) -> MeshInstance3D:
	# [height, radius, towards the neck] from the cuff up
	const ROWS := [[-ARM_LEN, 0.075, 0.0], [-0.30, 0.084, 0.0], [-0.04, 0.092, 0.003], [0.030, 0.076, 0.016], [0.056, 0.040, 0.034]]
	var at := func(u: float, i: int) -> Vector3:
		var a := u * TAU + PI
		return Vector3(sin(a) * float(ROWS[i][1]) - side * float(ROWS[i][2]), ROWS[i][0], cos(a) * float(ROWS[i][1]))
	var skin := G.sheet(8, range(ROWS.size()), at, col)
	var top := G.lid(range(8).map(func(c: int) -> Vector3: return at.call(c / 8.0, ROWS.size() - 1)), Vector3(-side * 0.036, 0.060, 0.0), col, true)
	var mesh := [PackedVector3Array(), PackedVector3Array()]
	for part: MeshInstance3D in [skin, top]:
		for k in 2:
			mesh[k].append_array(part.mesh.get_meta("arrays")[k])
		part.free()
	return Kit._solid(mesh, col)

func _arms(trunk: Node3D, col: Color, skin: Color, shade: Color, rng: RandomNumberGenerator) -> void:
	var patch_col: Color = Palette.BUM_PATCH_B if rng.randf() < 0.5 else Palette.BUM_PATCH_A
	var with_bag := rng.randf() < 0.5
	_look.merge({"skin": skin, "shade": shade, "elbows": {}})
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.add_child(Coat.dress(_sleeve(col, side), Coat.sleeve(side, 0.0, 1.0, Coat.End.CROWN)))
		arm.position = Vector3(side * SHOULDER_X, SHOULDER_Y, 0.0)
		# Sleeves too long: the cuff is frayed and swallows half the hand.
		arm.add_child(Coat.dress(G.at(G.cyl(ARM_R * 1.15, ARM_R * 1.15, 0.06, col.darkened(0.30), 7), 0.0, -ARM_LEN + 0.03, 0.0), Coat.sleeve(side)))
		if side > 0.0 or rng.randf() < 0.4:
			var tilt := rng.randf_range(-0.3, 0.3)
			arm.add_child(Coat.dress(Kit.patch(func(y: float) -> Vector2: return Vector2.ONE * lerpf(0.083, 0.076, (-y - 0.30) / 0.32), 0.62, -0.33, -0.23, tilt, patch_col),
					Kit.on_patch(Coat.PATCH, 0.62, -0.33, -0.23, tilt)))   # elbow patch
			_look["elbows"][side] = [patch_col, tilt]
		var hand := Node3D.new()
		hand.position.y = -ARM_LEN - 0.03
		hand.add_child(Kit.box(G.box(ARM_R * 2.0, 0.08, ARM_R * 2.0, skin), Kit.HANDS, Kit.SKIN, Kit.SKIN))
		hand.add_child(Kit.box(G.at(G.box(0.02, 0.07, ARM_R * 1.8, shade), side * ARM_R * 1.0, 0.0, 0.0), Kit.HANDS, Kit.SKIN, Kit.SKIN))
		arm.add_child(hand)
		if with_bag and side > 0.0:
			# A grey plastic bag with a knot of handles, hanging from the right fist.
			hand.add_child(Kit.cut(G.at(G.box(0.02, 0.10, 0.02, Palette.CONCRETE), 0.0, -0.08, 0.0), Kit.HANDLES))
			var bag := G.at(G.box(0.20, 0.24, 0.12, Palette.CONCRETE), 0.0, -0.24, 0.0)
			bag.rotation.z = 0.08
			hand.add_child(Kit.box(bag, Kit.BAG, Kit.BAG_TOP, Kit.BAG_TOP))
		trunk.add_child(arm)
		_on_foot.append(arm)
		parts["arm" + ("L" if side < 0.0 else "R")] = arm

func _head(trunk: Node3D, skin: Color, shade: Color, rng: RandomNumberGenerator) -> void:
	trunk.add_child(Kit.round_it(G.at(G.cyl(0.07, 0.07, 0.10, shade, 7), 0.0, 1.50, 0.02), Kit.SKIN, Kit.SKIN, 4))   # neck
	var pivot := Node3D.new()
	pivot.position = Vector3(0.0, HEAD_Y, 0.06)   # head pushed forward of the shoulders: the hunch
	var R := HEAD_R
	var head := G.ball(R, skin, 12, 9)
	head.scale = Vector3(1.0, 1.08, 0.95)
	pivot.add_child(Kit.round_it(head, Kit.HEAD, Rect2i(), 0))
	var face := func(mesh: Node3D, x: float, y: float, z: float) -> void:
		mesh.position = Vector3(x, y, z)
		pivot.add_child(mesh)
	# Eyes: small, dark, tired, sunk under a heavy lid and a heavy brow; all three fall away towards the temple, as a face does.
	for s in [-1.0, 1.0]:
		var away := func(x: float) -> float: return maxf(0.0, s * x / 0.0225 + 0.2)
		face.call(Kit.eye(Kit.shaped(G.box(0.045, 0.030, 0.03, skin), func(p: Vector3) -> Vector3:
			return Vector3(p.x * 0.94, p.y * 0.86, p.z - 0.008 * away.call(p.x)) if p.z > 0.0 else p), Vector3(s * 0.055, 0.025, R * 0.84)), s * 0.055, 0.025, R * 0.84)
		face.call(Kit.cut(G.box(0.013, 0.015, 0.02, Palette.GUARD_EYE), Kit.DARK), s * 0.051, 0.0235, R * 0.84 + 0.0025)
		var lid: Node3D = Kit.cut(Kit.shaped(G.box(0.050, 0.014, 0.03, skin), func(p: Vector3) -> Vector3:
			return Vector3(p.x, p.y + (0.005 if p.y > 0.0 and p.z < 0.0 else 0.0), p.z - 0.008 * away.call(p.x) - (0.006 if p.y > 0.0 and p.z > 0.0 else 0.0))), Kit.SKIN)
		face.call(lid, s * 0.055, 0.0365, R * 0.84 + 0.004)
		lid.rotation.z = -s * 0.16
		var brow: Node3D = Kit.cut(Kit.shaped(G.box(0.070, 0.022, 0.04, Palette.GUARD_BROW), func(p: Vector3) -> Vector3:
			return Vector3(p.x, p.y * (1.0 if s * p.x < 0.0 else 0.55) - (0.004 if s * p.x > 0.0 else 0.0), p.z - 0.014 * maxf(0.0, s * p.x / 0.035))), Kit.BROW)
		face.call(brow, s * 0.053, 0.053, R * 0.88)
		brow.rotation.z = s * 0.10
	face.call(Kit.nose(Palette.GUARD_NOSE if rng.randf() < 0.6 else shade), 0.0, -0.005, R * 0.98)   # reddened by the cold
	# Beard: stubble, short grey, or a full untidy one (by seed).
	var beard := rng.randi() % 3
	var beard_col: Color = Palette.GUARD_STUBBLE if beard == 0 else Palette.GUARD_HAIR
	var beard_h := 0.07 if beard == 0 else (0.11 if beard == 1 else 0.19)
	var jaw := G.box(0.20, beard_h, 0.15, beard_col)
	jaw.position = Vector3(0.0, -0.075 - beard_h * 0.25, R * 0.62)
	pivot.add_child(Kit.box(jaw, Kit.BEARD, Kit.BEARD_LOW, Kit.BEARD_LOW, 0.05))
	face.call(Kit.box(G.box(0.10, 0.025, 0.04, beard_col), Kit.MOUSTACHE, Kit.BEARD_LOW, Kit.BEARD_LOW), 0.0, -0.045, R * 0.97)   # moustache
	for s in [-1.0, 1.0]:
		face.call(Kit.box(G.box(0.04, beard_h * 0.9, 0.10, beard_col), Kit.BEARD, Kit.BEARD_LOW, Kit.BEARD_LOW, 0.05), s * 0.115, -0.06, R * 0.36)   # sideburns / cheeks
	# Hair: a grey fringe at the back and the sides under the hat.
	face.call(Kit.box(G.box(0.26, 0.09, 0.07, Palette.GUARD_HAIR), Kit.HAIR, Kit.BEARD_LOW, Kit.BEARD_LOW), 0.0, -0.01, -R * 0.82)
	# Hat by seed: two knit beanies and a flat cap.
	var hat := rng.randi() % 3
	if hat == 2:
		var cap := G.cyl(R * 1.12, R * 1.15, 0.07, Palette.BUM_CAP, 10)
		cap.position = Vector3(0.0, R * 0.93, 0.0)
		cap.rotation.x = -0.08
		pivot.add_child(Kit.round_it(cap, Kit.CAP, Kit.HAT_TOP))
		var peak := G.box(0.20, 0.016, 0.10, Palette.BUM_CAP)
		peak.position = Vector3(0.0, R * 0.78, R * 0.98)
		peak.rotation.x = 0.30   # pulled down over the eyes
		pivot.add_child(Kit.flat(peak, Kit.PEAK, true))
	else:
		var wool: Color = Palette.BUM_BEANIE_A if hat == 0 else Palette.BUM_BEANIE_B
		var crown := G.cyl(R * 0.98, R * 1.08, 0.15, wool, 9)
		crown.position = Vector3(0.0, R * 0.88, 0.0)
		crown.rotation.z = rng.randf_range(-0.10, 0.10)   # pulled on crooked
		pivot.add_child(Kit.round_it(crown, Kit.KNIT, Kit.HAT_TOP))
		pivot.add_child(Kit.round_it(G.at(G.cyl(R * 1.14, R * 1.14, 0.05, wool.darkened(0.2), 9), 0.0, R * 0.64, 0.0), Kit.BRIM, Kit.HAT_TOP))   # the rolled brim
	trunk.add_child(pivot)
	parts["head"] = pivot
