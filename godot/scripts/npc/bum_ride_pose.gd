# The kloszard figure (bum_figure.gd) in the saddle of the folding bike (#1186): the parts of him that bend otherwise
# than on foot. While he rides, his long coat, straight arms and walking legs are hidden and these are shown: the seat of
# his trousers on the saddle, the coat split at the hip (two flaps on the thighs, two short tails behind the saddle), legs of two
# bones that follow the pedals. Everything here lives in the BIKE's own space (folding_bike.gd: +X forward, +Z the rider's
# right), so a point of the bike can be used as it is.
# Built on the first ride only; one mesh per moving part. Test: test/net_bike_pose_test.gd.
extends Node3D

const G := preload("res://scripts/npc/guard_gfx.gd")
const Coat := preload("res://scripts/npc/bum_coat.gd")
const Kit := preload("res://scripts/npc/bum_kit.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const GameData := preload("res://scripts/game_data.gd")

const HIP := Vector3(-0.35, 1.0, 0.122)      # the right hip joint: the seat of the trousers, 0.115 below it, is on the leather
const THIGH := 0.41
const SHIN := 0.40
const THIGH_R := 0.082
const CRANK := 0.15                          # from the bottom bracket to the pedal
const CRANK_DEG := -35.0                     # where the right one points when the cranks have not turned (as built)
const PEDAL_Z := 0.135
const ANKLE := Vector3(-0.05, 0.125, 0.025)  # from the middle of a pedal to the ankle: the ball of the foot on it, the boot clear of the crank
const SHOULDER := Vector3(0.29, 1.37, 0.0)   # in the figure's trunk, the left one
const UPPER_ARM := 0.30
const FOREARM := 0.36                        # from the elbow to the middle of the fist
const GRIP := Vector3(0.173, 1.02, 0.25)     # the middle of the right grip of the bar, the bar straight ahead
const GRIP_WAY := Vector3(0.906, 0.026, -0.421)   # along that grip towards the stem: where the thumb lies
const ELBOW_WAY := Vector3(-0.35, -0.6, 0.75)     # the elbows hang down and out
const SHOULDER_SHARE := 0.35                 # the shoulders follow the bar by this share
const SPREAD := 0.75                         # radians the raised knee swings out, at the bar's lock
const TRUNK_LEAN := 0.42                     # from the hip to the bar, radians
const LEG_CLOTH := 0.94                       # his bent leg is longer than the walking one: the same cloth, a little stretched
const TRUNK_REL := 0.80                      # the hip's height in the figure's trunk (BumFigure.HIP_Y)

var crank := 0.0      # radians the cranks have turned (as bike_remote.gd draws them), plus = forwards
var steer := 0.0      # radians the bar is turned, plus = left
var _legs := {}       # side (+1 = the rider's right) -> [thigh, shin, foot]
var _arms := {}       # side -> [upper arm, forearm, fist]

# The figure's model looks along +Z with +X on the rider's left; its origin is the rider's body, seatBackM behind the
# middle of the bike (bike.json).
static func on_model() -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(0.0, 0.0, float(GameData.load_data("bike")["BIKE"]["seatBackM"])))

# look: {seed, jacket, skin, shade, patch_side, patch_col, patch_tilt, elbows: {side: [colour, tilt]}} as bum_figure.gd dressed him; trunk: his trunk, which leans to the bar.
func build(look: Dictionary, trunk: Node3D) -> Node3D:
	name = "Ride"
	transform = on_model()
	var coat: Color = look["jacket"]
	var rng := RandomNumberGenerator.new()   # its own: the walking figure's look must not change
	rng.seed = int(look["seed"])
	var pivots := []
	for side: float in [1.0, -1.0]:
		var leg := _leg(coat, side, rng, look if side == -float(look["patch_side"]) else {})
		_legs[side] = leg
		_arms[side] = _arm(look, side)
		for part: Node3D in leg + _arms[side]:
			add_child(part)
			pivots.append(part)
	_seat(coat, rng)
	G.merge_parts(self, pivots, Coat.merge(self, pivots))
	var torso := _torso(coat)
	trunk.add_child(torso)
	Coat.merge(torso, [])
	return torso

# A piece of cloth round the y axis: from angle a0 to a1 (degrees, 0 = front, 90 = the left), `rows` = [y, radius x, radius z],
# from the hem up; the hem is torn by the seed.
func _cloth(a0: float, a1: float, cols: int, rows: Array, torn: float, col: Color, rng: RandomNumberGenerator) -> MeshInstance3D:
	var tears := range(cols + 1).map(func(_i: int) -> float: return rng.randf_range(0.0, torn))
	return G.sheet(cols, range(rows.size()), func(u: float, i: int) -> Vector3:
		var a := deg_to_rad(lerpf(a0, a1, u))
		var row: Array = rows[i]
		return Vector3(sin(a) * float(row[1]), float(row[0]) + (float(tears[roundi(u * cols)]) if i == 0 else 0.0), cos(a) * float(row[2])), col, true)

func _leg(coat: Color, side: float, rng: RandomNumberGenerator, patch: Dictionary) -> Array:
	var cloth := Palette.BUM_TROUSERS
	var thigh := Node3D.new()
	thigh.add_child(Kit.leg(G.at(G.cyl(THIGH_R * 1.04, THIGH_R * 0.95, THIGH, cloth, 8), 0.0, -THIGH / 2.0, 0.0), -side, 0.0, LEG_CLOTH))
	# The front of the coat, split: each half lies on its thigh.
	thigh.add_child(Coat.dress(_cloth(-80.0, 80.0, 6, [[-0.165, 0.106, 0.102], [-0.08, 0.104, 0.100], [0.05, 0.100, 0.098]], 0.05, coat, rng),
			Coat.flap(-side * 0.17, 0.0, 0.12, -0.165, -0.08)))
	thigh.add_child(Coat.dress(_cloth(-76.0, 76.0, 6, [[-0.185, 0.104, 0.100], [-0.125, 0.104, 0.100]], 0.05, coat.darkened(0.30), rng), Coat.lining(0.0, -0.185, -0.125)))   # the lining at the torn edge
	var shin := Node3D.new()
	shin.add_child(Kit.leg(G.ball(THIGH_R * 0.98, cloth, 7, 4), -side, THIGH * LEG_CLOTH, LEG_CLOTH))   # the knee
	shin.add_child(Kit.leg(G.at(G.cyl(THIGH_R * 0.95, 0.060, SHIN, cloth, 8), 0.0, -SHIN / 2.0, 0.0), -side, THIGH * LEG_CLOTH, LEG_CLOTH))
	shin.add_child(Kit.leg(G.at(G.cyl(0.066, 0.064, 0.07, cloth, 8), 0.0, -SHIN + 0.05, 0.0), -side, THIGH * LEG_CLOTH + 0.01, LEG_CLOTH))   # bunched over the boot
	if not patch.is_empty():
		var sewn := G.at(G.box(0.12, 0.13, 0.03, patch["patch_col"]), 0.0, -0.02, THIGH_R * 0.92)
		sewn.rotation.z = float(patch["patch_tilt"])
		shin.add_child(Kit.flat(sewn, Kit.KNEE))
	var foot := Node3D.new()
	foot.add_child(Kit.boot(G.at(G.box(0.126, 0.12, 0.28, Palette.GUARD_BOOTS), 0.0, -0.04, 0.04), -side))
	foot.add_child(Kit.sole(G.at(G.box(0.130, 0.035, 0.29, Palette.GUARD_STUBBLE), 0.0, -0.095, 0.04), -side))
	return [thigh, shin, foot]

func _arm(look: Dictionary, side: float) -> Array:
	var coat: Color = look["jacket"]
	var upper := Node3D.new()
	var on_upper := Coat.sleeve(-side)           # his left is the figure's +X
	upper.add_child(Coat.dress(G.ball(0.092, coat, 7, 4), Coat.sleeve(-side, 0.0, 1.0, Coat.End.CROWN)))   # the shoulder
	upper.add_child(Coat.dress(G.at(G.cyl(0.090, 0.078, UPPER_ARM, coat, 8), 0.0, -UPPER_ARM / 2.0, 0.0), on_upper))
	var fore := Node3D.new()
	var on_fore := Coat.sleeve(-side, UPPER_ARM, 1.1)
	fore.add_child(Coat.dress(G.ball(0.080, coat, 7, 4), Coat.sleeve(-side, UPPER_ARM, 1.1, Coat.End.ELBOW)))    # the elbow, its patch on the outside of the bend
	fore.add_child(Coat.dress(G.at(G.cyl(0.078, 0.066, 0.27, coat, 8), 0.0, -0.135, 0.0), on_fore))
	fore.add_child(Coat.dress(G.at(G.cyl(0.074, 0.076, 0.05, coat.darkened(0.30), 8), 0.0, -0.265, 0.0), on_fore))   # the frayed cuff, over the wrist
	fore.add_child(Kit.round_it(G.at(G.cyl(0.034, 0.036, 0.09, look["skin"], 7), 0.0, -0.315, 0.0), Kit.SKIN, Kit.SKIN, 4))   # the wrist, in line with it
	var elbows: Dictionary = look["elbows"]
	if elbows.has(-side):
		var patch := G.at(G.box(0.09, 0.10, 0.025, elbows[-side][0]), 0.0, -0.02, 0.072)
		patch.rotation.z = elbows[-side][1]
		fore.add_child(Coat.dress(patch, Coat.sewn(Coat.PATCH, patch.transform, Vector2(0.09, 0.10))))
	# The fist, its middle on the middle of the grip: +Z along the grip to the thumb's side, +Y towards the wrist.
	var skin: Color = look["skin"]
	var shade: Color = look["shade"]
	var fist := Node3D.new()
	fist.add_child(Kit.fingers(G.rod(0.030, 0.030, 0.078, shade, 6), side))   # what is seen between the fingers
	for i in 4:   # four fingers shut round the grip
		fist.add_child(Kit.fingers(G.at(G.rod(0.037, 0.037, 0.016, skin, 6), 0.0, -0.001 * absf(i - 1.0), -0.030 + i * 0.020), side))
	fist.add_child(Kit.cut(G.at(G.box(0.050, 0.026, 0.076, skin), 0.0, 0.034, 0.0), Kit.SKIN))    # the back of the hand over the knuckles
	var thumb := G.at(G.box(0.022, 0.026, 0.060, skin), -side * 0.030, 0.012, 0.030)   # laid over the grip on the inner side
	thumb.rotation.y = side * 0.25
	fist.add_child(Kit.cut(thumb, Kit.SKIN))
	return [upper, fore, fist]

# What sits: the seat of the trousers, pressed on the leather, and the tails of the coat hanging behind the saddle.
func _seat(coat: Color, rng: RandomNumberGenerator) -> void:
	var seat := Node3D.new()
	seat.transform = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), HIP * Vector3(1, 1, 0))   # its +Z is the bike's +X, as in the figure
	var hips := G.ball(0.10, Palette.BUM_TROUSERS, 8, 6)
	hips.scale = Vector3(1.55, 1.0, 1.30)
	hips.position.y = -0.018
	seat.add_child(Kit.leg(hips, 1.0, 0.10))
	# The vent is open: two short tails, the back of the saddle seen between them.
	for q: Array in [[130.0, 168.0], [188.0, 230.0]]:
		var middle := deg_to_rad((q[0] + q[1]) / 2.0)
		seat.add_child(Coat.dress(_cloth(q[0], q[1], 4, [[-0.115, 0.218, 0.190], [-0.04, 0.210, 0.177], [0.09, 0.200, 0.150]], 0.05, coat, rng),
				Coat.flap(0.98 + angle_difference(PI, middle) * 0.25, middle, 0.25, -0.115, -0.04)))
		seat.add_child(Coat.dress(_cloth(q[0] + 3.0, q[1] - 3.0, 4, [[-0.135, 0.213, 0.185], [-0.08, 0.209, 0.178]], 0.04, coat.darkened(0.30), rng),
				Coat.lining(middle, -0.135, -0.08)))
	add_child(seat)

# The upper half of the coat: narrow at the hip, wide at the shoulders, a bent back. In the trunk's own space.
func _torso(coat: Color) -> Node3D:
	var dark := coat.darkened(0.30)
	var torso := Node3D.new()
	torso.name = "RideTorso"
	torso.position.y = TRUNK_REL
	# [y, half width, front, back] from the hem up
	var rows := [[-0.02, 0.205, 0.140, -0.150], [0.05, 0.220, 0.172, -0.172], [0.22, 0.245, 0.190, -0.200], [0.44, 0.285, 0.186, -0.205], [0.57, 0.285, 0.160, -0.185], [0.655, 0.200, 0.110, -0.130]]
	var rim := [Vector2(0.72, 1.0), Vector2(1.0, 0.5), Vector2(1.0, -0.5), Vector2(0.72, -1.0), Vector2(-0.72, -1.0), Vector2(-1.0, -0.5), Vector2(-1.0, 0.5), Vector2(-0.72, 1.0)]
	var at := func(u: float, i: int) -> Vector3:
		var q: Vector2 = rim[roundi(u * 8.0) % 8]
		var row: Array = rows[i]
		return Vector3(q.x * float(row[1]), float(row[0]), q.y * float(row[2]) if q.y > 0.0 else -q.y * float(row[3]))
	var half := func(y: float) -> Vector3:
		for i in range(1, rows.size()):
			if y <= rows[i][0] or i == rows.size() - 1:
				var t := clampf(inverse_lerp(rows[i - 1][0], rows[i][0], y), 0.0, 1.0)
				return Vector3(lerpf(rows[i - 1][1], rows[i][1], t), lerpf(rows[i - 1][2], rows[i][2], t), -lerpf(rows[i - 1][3], rows[i][3], t))
		return Vector3.ONE
	var on_body := Coat.body(half, TRUNK_REL)
	torso.add_child(Coat.dress(G.sheet(8, range(rows.size()), at, coat), on_body))
	var top := range(8).map(func(i: int) -> Vector3: return at.call(i / 8.0, rows.size() - 1))
	torso.add_child(Coat.dress(G.lid(top, Vector3(0.0, 0.67, 0.0), coat, true), on_body))
	var hem := range(8).map(func(i: int) -> Vector3: return at.call(i / 8.0, 0))
	torso.add_child(Coat.dress(G.lid(hem, Vector3(0.0, -0.02, 0.0), dark, false), on_body))
	for s: float in [-1.0, 1.0]:   # sagging pockets, one more than the other
		var pocket := G.at(G.box(0.13, 0.13, 0.03, dark), s * 0.115, 0.115 - (0.03 if s > 0.0 else 0.0), 0.180)
		pocket.rotation = Vector3(0.10, 0.0, s * 0.10)
		torso.add_child(Coat.dress(pocket, Coat.sewn(Coat.POCKETS[0 if s > 0.0 else 1], pocket.transform, Vector2(0.13, 0.13))))
	var zip := G.at(G.box(0.025, 0.46, 0.02, dark), 0.0, 0.30, 0.186)
	torso.add_child(Coat.dress(zip, Coat.sewn(Coat.ZIP, zip.transform, Vector2(0.025, 0.46))))
	return torso

# ---- every drawn frame ----

# The middle of a pedal: side +1 = the rider's right.
func pedal(side: float) -> Vector3:
	var a := deg_to_rad(CRANK_DEG) - crank
	return Bike.BB + Vector3(cos(a), sin(a), 0.0) * CRANK * side + Vector3(0.0, 0.0, PEDAL_Z * side)

# The middle of a grip as the bar stands now.
func grip(side: float) -> Vector3:
	return Bike.front_turn(rad_to_deg(steer)) * (GRIP * Vector3(1.0, 1.0, side))

# `trunk_at`: the figure's trunk in the model's space, already leant and turned.
func pose(trunk_at: Transform3D) -> void:
	var to_bike := transform.affine_inverse() * trunk_at
	for side: float in _legs:
		_pose_leg(side)
		_pose_arm(side, to_bike * (SHOULDER * Vector3(-side, 1.0, 1.0)))

func _pose_arm(side: float, shoulder: Vector3) -> void:
	var fist := grip(side)
	var bend := two_bones(shoulder.distance_to(fist), UPPER_ARM, FOREARM)
	var along := (fist - shoulder).normalized()
	var way := ELBOW_WAY * Vector3(1.0, 1.0, side)
	var out := (way - along * way.dot(along)).normalized()
	var elbow := shoulder + along * bend.x + out * bend.y
	var arm: Array = _arms[side]
	(arm[0] as Node3D).transform = bone(shoulder, elbow, out)
	(arm[1] as Node3D).transform = bone(elbow, fist, out)
	# Shut round the grip, the wrist towards the elbow.
	var axis := (Bike.front_turn(rad_to_deg(steer)).basis * (GRIP_WAY * Vector3(1.0, 1.0, side))).normalized()
	var wrist := elbow - fist
	wrist = (wrist - axis * wrist.dot(axis)).normalized()
	(arm[2] as Node3D).transform = Transform3D(Basis(wrist.cross(axis), wrist, axis), fist)

func _pose_leg(side: float) -> void:
	var out := Vector3(1.0, 1.0, side)
	var hip := HIP * out
	var ankle := pedal(side) + ANKLE * out
	var flat := Vector2(ankle.x - hip.x, ankle.y - hip.y)
	var bend := two_bones(flat.length(), THIGH, SHIN)
	var along := flat.normalized()
	var ahead := Vector2(-along.y, along.x)   # square to the leg, forwards and up
	# With the bar hard over, its grip on this side comes back to where the knee rises: the knee goes out past it.
	var spread := SPREAD * smoothstep(0.12, 0.45, -side * steer) * smoothstep(0.30, 0.46, ankle.y)
	var front := Vector3(ahead.x, ahead.y, 0.0) * cos(spread) + Vector3(0.0, 0.0, side) * sin(spread)
	var knee := Vector3(hip.x + along.x * bend.x, hip.y + along.y * bend.x, lerpf(hip.z, ankle.z, 0.5)) + front * bend.y
	var leg: Array = _legs[side]
	(leg[0] as Node3D).transform = bone(hip, knee, front)
	(leg[1] as Node3D).transform = bone(knee, ankle, front)
	# The boot stays flat on the pedal, the toe dips a little while the foot comes up behind.
	var a := deg_to_rad(CRANK_DEG) - crank + (0.0 if side > 0.0 else PI)
	var dip := 0.07 - 0.07 * cos(a)
	(leg[2] as Node3D).transform = bone(ankle, ankle + Vector3(-sin(dip), -cos(dip), 0.0), Vector3(cos(dip), -sin(dip), 0.0))

# Two bones a and b between two ends `reach` apart: how far along the joint lies, and how far out of the line.
static func two_bones(reach: float, a: float, b: float) -> Vector2:
	var d := minf(reach, a + b - 0.01)
	var t := (a * a - b * b + d * d) / (2.0 * d)
	return Vector2(t, sqrt(maxf(0.0, a * a - t * t)))

# A limb hangs down its own -Y with its front at +Z: from one point to another, the front turned to `front`.
static func bone(from: Vector3, to: Vector3, front: Vector3) -> Transform3D:
	var up := (from - to).normalized()
	var z := (front - up * front.dot(up)).normalized()
	return Transform3D(Basis(up.cross(z), up, z), from)
