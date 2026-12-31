# The kloszard figure (bum_figure.gd) in the saddle of the folding bike (#1186): the parts of him that bend otherwise
# than on foot. While he rides, his long coat, straight arms and walking legs are hidden and these are shown: the seat of
# his trousers on the saddle, the coat split at the hip (two flaps on the thighs, two short tails behind the saddle), legs of two
# bones that follow the pedals. Everything here lives in the BIKE's own space (folding_bike.gd: +X forward, +Z the rider's
# right), so a point of the bike can be used as it is.
# Built on the first ride only; one mesh per moving part. Test: test/net_bike_pose_test.gd.
extends Node3D

const G := preload("res://scripts/npc/guard_gfx.gd")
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
const TRUNK_LEAN := 0.42                     # from the hip to the bar, radians
const TRUNK_REL := 0.80                      # the hip's height in the figure's trunk (BumFigure.HIP_Y)

var crank := 0.0      # radians the cranks have turned (as bike_remote.gd draws them), plus = forwards
var _legs := {}       # side (+1 = the rider's right) -> [thigh, shin, foot]

# The figure's model looks along +Z with +X on the rider's left; its origin is the rider's body, seatBackM behind the
# middle of the bike (bike.json).
static func on_model() -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(0.0, 0.0, float(GameData.load_data("bike")["BIKE"]["seatBackM"])))

# look: {seed, jacket, patch_side, patch_col, patch_tilt} as bum_figure.gd dressed him; trunk: his trunk, which leans to the bar.
func build(look: Dictionary, trunk: Node3D) -> Node3D:
	name = "Ride"
	transform = on_model()
	var coat: Color = look["jacket"]
	var rng := RandomNumberGenerator.new()   # its own: the walking figure's look must not change
	rng.seed = int(look["seed"])
	var pivots := []
	for side: float in [1.0, -1.0]:
		var leg := _leg(coat, rng, look if side == -float(look["patch_side"]) else {})
		_legs[side] = leg
		for part: Node3D in leg:
			add_child(part)
			pivots.append(part)
	_seat(coat, rng)
	G.merge_parts(self, pivots)
	var torso := _torso(coat)
	trunk.add_child(torso)
	G.merge_parts(torso, [])
	return torso

# A piece of cloth round the y axis: from angle a0 to a1 (degrees, 0 = front, 90 = the left), `rows` = [y, radius x, radius z],
# from the hem up; the hem is torn by the seed.
func _cloth(a0: float, a1: float, cols: int, rows: Array, torn: float, col: Color, rng: RandomNumberGenerator) -> MeshInstance3D:
	var tears := range(cols + 1).map(func(_i: int) -> float: return rng.randf_range(0.0, torn))
	return G.sheet(cols, range(rows.size()), func(u: float, i: int) -> Vector3:
		var a := deg_to_rad(lerpf(a0, a1, u))
		var row: Array = rows[i]
		return Vector3(sin(a) * float(row[1]), float(row[0]) + (float(tears[roundi(u * cols)]) if i == 0 else 0.0), cos(a) * float(row[2])), col, true)

func _leg(coat: Color, rng: RandomNumberGenerator, patch: Dictionary) -> Array:
	var cloth := Palette.BUM_TROUSERS
	var thigh := Node3D.new()
	thigh.add_child(G.at(G.cyl(THIGH_R * 1.04, THIGH_R * 0.95, THIGH, cloth, 8), 0.0, -THIGH / 2.0, 0.0))
	# The front of the coat, split: each half lies on its thigh.
	thigh.add_child(_cloth(-80.0, 80.0, 6, [[-0.205, 0.108, 0.104], [-0.10, 0.104, 0.100], [0.05, 0.100, 0.098]], 0.05, coat, rng))
	thigh.add_child(_cloth(-76.0, 76.0, 6, [[-0.225, 0.106, 0.102], [-0.165, 0.106, 0.102]], 0.05, coat.darkened(0.30), rng))   # the lining at the torn edge
	var shin := Node3D.new()
	shin.add_child(G.ball(THIGH_R * 0.98, cloth, 8, 6))   # the knee
	shin.add_child(G.at(G.cyl(THIGH_R * 0.95, 0.060, SHIN, cloth, 8), 0.0, -SHIN / 2.0, 0.0))
	shin.add_child(G.at(G.cyl(0.066, 0.064, 0.07, cloth, 8), 0.0, -SHIN + 0.05, 0.0))   # bunched over the boot
	if not patch.is_empty():
		var sewn := G.at(G.box(0.12, 0.13, 0.03, patch["patch_col"]), 0.0, -0.02, THIGH_R * 0.92)
		sewn.rotation.z = float(patch["patch_tilt"])
		shin.add_child(sewn)
	var foot := Node3D.new()
	foot.add_child(G.at(G.box(0.126, 0.12, 0.28, Palette.GUARD_BOOTS), 0.0, -0.04, 0.04))
	foot.add_child(G.at(G.box(0.130, 0.035, 0.29, Palette.GUARD_STUBBLE), 0.0, -0.095, 0.04))
	return [thigh, shin, foot]

# What sits: the seat of the trousers, pressed on the leather, and the tails of the coat hanging behind the saddle.
func _seat(coat: Color, rng: RandomNumberGenerator) -> void:
	var seat := Node3D.new()
	seat.transform = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), HIP * Vector3(1, 1, 0))   # its +Z is the bike's +X, as in the figure
	var hips := G.ball(0.10, Palette.BUM_TROUSERS, 10, 8)
	hips.scale = Vector3(1.55, 1.0, 1.30)
	hips.position.y = -0.018
	seat.add_child(hips)
	# The vent is open: two short tails, the back of the saddle seen between them.
	for q: Array in [[130.0, 168.0], [188.0, 230.0]]:
		seat.add_child(_cloth(q[0], q[1], 4, [[-0.17, 0.222, 0.196], [-0.06, 0.212, 0.180], [0.09, 0.200, 0.150]], 0.05, coat, rng))
		seat.add_child(_cloth(q[0] + 3.0, q[1] - 3.0, 4, [[-0.19, 0.217, 0.191], [-0.12, 0.213, 0.184]], 0.04, coat.darkened(0.30), rng))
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
	torso.add_child(G.sheet(8, range(rows.size()), at, coat))
	var top := range(8).map(func(i: int) -> Vector3: return at.call(i / 8.0, rows.size() - 1))
	torso.add_child(G.lid(top, Vector3(0.0, 0.67, 0.0), coat, true))
	var hem := range(8).map(func(i: int) -> Vector3: return at.call(i / 8.0, 0))
	torso.add_child(G.lid(hem, Vector3(0.0, -0.02, 0.0), dark, false))
	for s: float in [-1.0, 1.0]:   # sagging pockets, one more than the other
		var pocket := G.at(G.box(0.13, 0.13, 0.03, dark), s * 0.115, 0.115 - (0.03 if s > 0.0 else 0.0), 0.180)
		pocket.rotation = Vector3(0.10, 0.0, s * 0.10)
		torso.add_child(pocket)
	torso.add_child(G.at(G.box(0.025, 0.46, 0.02, dark), 0.0, 0.30, 0.186))   # the zip
	return torso

# ---- every drawn frame ----

# The middle of a pedal: side +1 = the rider's right.
func pedal(side: float) -> Vector3:
	var a := deg_to_rad(CRANK_DEG) - crank
	return Bike.BB + Vector3(cos(a), sin(a), 0.0) * CRANK * side + Vector3(0.0, 0.0, PEDAL_Z * side)

func pose() -> void:
	for side: float in _legs:
		_pose_leg(side)

func _pose_leg(side: float) -> void:
	var out := Vector3(1.0, 1.0, side)
	var hip := HIP * out
	var ankle := pedal(side) + ANKLE * out
	var flat := Vector2(ankle.x - hip.x, ankle.y - hip.y)
	var bend := two_bones(flat.length(), THIGH, SHIN)
	var along := flat.normalized()
	var ahead := Vector2(-along.y, along.x)   # square to the leg, forwards and up
	var bent := along * bend.x + ahead * bend.y
	var knee := Vector3(hip.x + bent.x, hip.y + bent.y, lerpf(hip.z, ankle.z, 0.5))
	var front := Vector3(ahead.x, ahead.y, 0.0)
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
