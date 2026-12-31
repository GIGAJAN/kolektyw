# TEMPORARY kloszard (bum) figure (#546): how a friend looks in multiplayer until real player models exist,
# and a first body for kloszard NPCs later. Boxes and cylinders only, flat palette colours, built the way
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
const Bike := preload("res://scripts/folding_bike.gd")
const GameData := preload("res://scripts/game_data.gd")

const HIP_Y := 0.80
const LEG_LEN := 0.76
const LEG_R := 0.095
const LEG_SPREAD := 0.12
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
const CROUCH_EASE := 9.0     # how fast the crouch weight follows its goal (per second)

# Seated on the folding bike, in the bike's own space (folding_bike.gd: +X forward, y up, +Z the rider's right).
const RIDE_HIP := Vector3(-0.30, 0.95, 0.0)     # the hip joints, just above the leather of the saddle
const RIDE_GRIP := Vector3(0.173, 1.02, 0.25)   # the middle of a grip of the bar (the left one is its mirror)
const RIDE_CRANK := 0.15                        # the crank, from the bottom bracket to the pedal
const RIDE_CRANK_DEG := -35.0                   # the right one forward and down, as the parked bike's are built
const RIDE_PEDAL_Z := 0.135
const RIDE_ANKLE := Vector3(-0.05, 0.125, 0.0)  # from the middle of a pedal to the ankle: the ball of the foot on it
const RIDE_UPPER := 0.20                        # the trunk tipped to the bar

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
var _riding := false
var _phase := 0.0
var _t := 0.0
var _model: Node3D

## Builds one figure. `look_seed` picks hat, skin, beard, patches and tatters; `jacket` is the oversized jacket.
static func create(jacket: Color, look_seed := 0) -> BumFigure:
	var f := BumFigure.new()
	f._build(jacket, look_seed)
	return f

func set_crouched(on: bool) -> void:
	_crouch_goal = 1.0 if on else 0.0

func is_crouch_goal() -> bool:
	return _crouch_goal > 0.5

## Walking speed in m/s (0 = standing): the legs swing and the body bobs by it.
func set_speed(mps: float) -> void:
	_speed = mps

## In the saddle of the folding bike: hips on it, feet at the pedals, hands on the bar, nothing swings.
## The legs do not follow the turning cranks yet (a polished rider is a later art task).
func set_riding(on: bool) -> void:
	if on == _riding:
		return
	_riding = on
	_speed = 0.0
	(parts["body"] as Node3D).transform = Transform3D.IDENTITY
	for limb: String in ["legL", "legR", "armL", "armR"]:
		(parts[limb] as Node3D).rotation = Vector3.ZERO
	if on:
		_crouch_goal = 0.0
		_crouch = 0.0
	_apply()

func is_riding() -> bool:
	return _riding

## Jumps to the goal crouch weight now (no easing): for a figure that has just appeared, and for tests.
func snap() -> void:
	_crouch = _crouch_goal
	_apply()

## World height of the middle of the head: lower when he crouches.
func head_height() -> float:
	return (parts["head"] as Node3D).global_position.y

func _process(delta: float) -> void:
	if parts.is_empty():
		return
	_t += delta
	_crouch = move_toward(_crouch, _crouch_goal, CROUCH_EASE * delta)
	_phase += delta * (4.0 + _speed * 2.2)
	_apply()

# --- pose -------------------------------------------------------------------------------------------

func _apply() -> void:
	if _riding:
		_apply_riding()
		return
	var c := _crouch
	var walk := clampf(_speed / 1.8, 0.0, 1.6) * (1.0 - c * 0.45)
	var s := sin(_phase)
	var cs := cos(_phase)
	var half := LEG_LEN / 2.0
	var drop := LEG_LEN - half * (cos(CROUCH_HIP) + cos(CROUCH_HIP + CROUCH_KNEE))
	var breath := sin(_t * 1.6)

	# A shuffle: the left leg swings further than the right (a bad hip), knees barely lift.
	var hip_l := s * 0.50 * walk + c * CROUCH_HIP
	var hip_r := -s * 0.38 * walk + c * CROUCH_HIP
	var knee_l := maxf(0.0, -cs) * 0.40 * walk + c * CROUCH_KNEE
	var knee_r := maxf(0.0, cs) * 0.32 * walk + c * CROUCH_KNEE
	(parts["legL"] as Node3D).rotation.x = hip_l
	(parts["legR"] as Node3D).rotation.x = hip_r
	(parts["kneeL"] as Node3D).rotation.x = knee_l
	(parts["kneeR"] as Node3D).rotation.x = knee_r
	(parts["footL"] as Node3D).rotation.x = -(hip_l + knee_l) * c   # boot flat on the floor while crouching
	(parts["footR"] as Node3D).rotation.x = -(hip_r + knee_r) * c

	var body := parts["body"] as Node3D
	body.position.y = -c * drop - absf(s) * 0.025 * walk + breath * 0.004
	body.rotation.z = sin(_t * 1.1) * 0.025 + s * 0.03 * walk   # the slow sway of someone tired
	(parts["upper"] as Node3D).rotation.x = STOOP + c * CROUCH_UPPER + breath * 0.01
	(parts["armL"] as Node3D).rotation.x = -s * 0.40 * walk - c * 0.55
	(parts["armR"] as Node3D).rotation.x = s * 0.30 * walk - c * 0.55
	(parts["head"] as Node3D).rotation.x = 0.26 - c * 0.45 + sin(_t * 0.8) * 0.02
	(parts["head"] as Node3D).rotation.z = sin(_t * 1.1 - 0.6) * 0.04

# A point of the bike in the model's space (+Z forward, +X the rider's LEFT): the figure's origin is the rider's body,
# which is seatBackM behind the middle of the bike (bike.json).
static func _on_bike(at: Vector3) -> Vector3:
	return Vector3(-at.z, at.y, at.x + float(GameData.load_data("bike")["BIKE"]["seatBackM"]))

# Legs by the two bones reaching from the hip to the pedal (knee forward), arms aimed from the shoulder at the grips.
func _apply_riding() -> void:
	var half := LEG_LEN / 2.0
	var body := parts["body"] as Node3D
	var hip := _on_bike(RIDE_HIP)
	body.position = hip - Vector3(0.0, HIP_Y, 0.0)
	var upper := parts["upper"] as Node3D
	upper.rotation.x = RIDE_UPPER
	var crank := Vector3(cos(deg_to_rad(RIDE_CRANK_DEG)), sin(deg_to_rad(RIDE_CRANK_DEG)), 0.0) * RIDE_CRANK
	for side: float in [-1.0, 1.0]:   # -1 ("L" in the model) is the rider's right: the forward pedal
		var tag := "L" if side < 0.0 else "R"
		var pedal := Bike.BB - crank * side + Vector3(0.0, 0.0, -side * RIDE_PEDAL_Z)
		var reach := _on_bike(pedal + RIDE_ANKLE) - hip
		var toward := atan2(reach.z, -reach.y)
		var bend := acos(clampf(Vector2(reach.z, reach.y).length() / (half * 2.0), 0.0, 1.0))
		(parts["leg" + tag] as Node3D).rotation.x = -(toward + bend)
		(parts["knee" + tag] as Node3D).rotation.x = bend * 2.0
		(parts["foot" + tag] as Node3D).rotation.x = toward - bend   # the boot flat on the pedal
		var arm := parts["arm" + tag] as Node3D
		var trunk := arm.get_parent() as Node3D
		var grip := (body.transform * upper.transform * trunk.transform).affine_inverse() * _on_bike(RIDE_GRIP * Vector3(1.0, 1.0, -side))
		arm.basis = Basis(Quaternion(Vector3.DOWN, (grip - arm.position).normalized()))
	(parts["head"] as Node3D).rotation = Vector3(-0.05, 0.0, 0.0)   # up and looking where he rides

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
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * LEG_SPREAD, HIP_Y, 0.0)
		# Baggy: thick at the thigh, the cloth bunching over the boot.
		leg.add_child(G.at(G.cyl(LEG_R, LEG_R * 0.95, half, Palette.BUM_TROUSERS, 7), 0.0, -half / 2.0, 0.0))
		var knee := Node3D.new()
		knee.position.y = -half
		leg.add_child(knee)
		knee.add_child(G.at(G.cyl(LEG_R * 0.95, LEG_R * 0.88, half, Palette.BUM_TROUSERS, 7), 0.0, -half / 2.0, 0.0))
		if side == patch_side:
			knee.add_child(G.at(G.box(0.15, 0.13, 0.03, patch_col), 0.0, 0.07, LEG_R * 0.90))   # square patch, crooked
			(knee.get_child(knee.get_child_count() - 1) as Node3D).rotation.z = rng.randf_range(-0.25, 0.25)
		knee.add_child(G.at(G.cyl(LEG_R * 1.20, LEG_R * 1.10, 0.08, Palette.BUM_TROUSERS, 7), 0.0, -half + 0.04, 0.0))
		var foot := Node3D.new()
		foot.position.y = -half
		knee.add_child(foot)
		foot.add_child(G.at(G.box(0.16, 0.12, 0.30, Palette.GUARD_BOOTS), 0.0, -0.04, 0.04))
		foot.add_child(G.at(G.box(0.165, 0.035, 0.31, Palette.GUARD_STUBBLE), 0.0, -0.095, 0.04))   # worn-out sole, a different colour
		body.add_child(leg)
		var tag := "L" if side < 0.0 else "R"
		parts["leg" + tag] = leg
		parts["knee" + tag] = knee
		parts["foot" + tag] = foot

# The jacket: far too big, hem hanging past the hips, collar up, patched, hem torn.
func _jacket(trunk: Node3D, col: Color, rng: RandomNumberGenerator) -> void:
	var dark := col.darkened(0.30)
	trunk.add_child(G.at(G.box(0.60, 0.66, 0.38, col), 0.0, 1.12, 0.0))
	trunk.add_child(G.at(G.box(0.66, 0.26, 0.42, col), 0.0, 0.86, 0.0))   # the skirt of the jacket, wider than him
	# The hem is torn: a few strips hang lower than the rest.
	for i in 4:
		var x := -0.24 + i * 0.16 + rng.randf_range(-0.03, 0.03)
		var len_ := rng.randf_range(0.05, 0.14)
		var strip := G.at(G.box(0.10, len_, 0.04, dark if i % 2 == 0 else col), x, 0.73 - len_ / 2.0, 0.20 + rng.randf_range(-0.02, 0.03))
		strip.rotation.z = rng.randf_range(-0.12, 0.12)
		trunk.add_child(strip)
	# Pockets sag, one more than the other.
	for s in [-1.0, 1.0]:
		var pocket := G.at(G.box(0.17, 0.17, 0.035, dark), s * 0.20, 0.88 - (0.05 if s > 0.0 else 0.0), 0.215)
		pocket.rotation.z = s * 0.10
		trunk.add_child(pocket)
	trunk.add_child(G.at(G.box(0.025, 0.55, 0.02, dark), 0.0, 1.05, 0.196))   # the zip, half undone
	# Collar standing up round the scarf.
	trunk.add_child(G.at(G.box(0.46, 0.10, 0.30, dark), 0.0, 1.47, 0.0))
	# The scarf: a thick roll round the neck and a tail hanging over the chest.
	trunk.add_child(G.at(G.cyl(0.125, 0.135, 0.10, Palette.BUM_SCARF, 8), 0.0, 1.53, 0.02))
	var tail := G.at(G.box(0.09, 0.30, 0.03, Palette.BUM_SCARF), 0.06, 1.34, 0.21)
	tail.rotation.z = 0.12
	trunk.add_child(tail)

# A raffia sack on his back (always) with a bottle neck out of it (sometimes), held by two worn straps.
func _sack(trunk: Node3D, rng: RandomNumberGenerator) -> void:
	var sack := G.at(G.box(0.38, 0.46, 0.22, Palette.STRAW), 0.02, 1.10, -0.31)
	sack.rotation.z = rng.randf_range(-0.10, 0.10)
	trunk.add_child(sack)
	trunk.add_child(G.at(G.cyl(0.07, 0.10, 0.12, Palette.STRAW, 7), 0.02, 1.38, -0.31))   # the gathered, tied neck of the sack
	trunk.add_child(G.at(G.box(0.14, 0.05, 0.05, Palette.BUM_SCARF), 0.02, 1.34, -0.31))  # rag tied round it
	if rng.randf() < 0.6:
		var bottle := G.cyl(0.035, 0.035, 0.22, Palette.GUARD_BOTTLE, 6)
		bottle.position = Vector3(-0.08, 1.46, -0.31)
		bottle.rotation.z = 0.25
		trunk.add_child(bottle)
	for s in [-1.0, 1.0]:
		trunk.add_child(G.at(G.box(0.05, 0.50, 0.02, Palette.GUARD_BELT), s * 0.17, 1.14, 0.196))    # straps on the chest
		trunk.add_child(G.at(G.box(0.05, 0.50, 0.02, Palette.GUARD_BELT), s * 0.17, 1.14, -0.196))
		var over := G.at(G.box(0.05, 0.02, 0.40, Palette.GUARD_BELT), s * 0.17, 1.455, 0.0)         # ...and over the shoulders
		trunk.add_child(over)

func _arms(trunk: Node3D, col: Color, skin: Color, shade: Color, rng: RandomNumberGenerator) -> void:
	var patch_col: Color = Palette.BUM_PATCH_B if rng.randf() < 0.5 else Palette.BUM_PATCH_A
	var with_bag := rng.randf() < 0.5
	for side in [-1.0, 1.0]:
		var arm := G.limb(ARM_R, ARM_LEN, col)
		arm.position = Vector3(side * SHOULDER_X, SHOULDER_Y, 0.0)
		# Sleeves too long: the cuff is frayed and swallows half the hand.
		arm.add_child(G.at(G.cyl(ARM_R * 1.15, ARM_R * 1.15, 0.06, col.darkened(0.30), 7), 0.0, -ARM_LEN + 0.03, 0.0))
		if side > 0.0 or rng.randf() < 0.4:
			var patch := G.at(G.box(0.10, 0.10, 0.025, patch_col), 0.0, -ARM_LEN * 0.45, ARM_R * 0.92)   # elbow patch
			patch.rotation.z = rng.randf_range(-0.3, 0.3)
			arm.add_child(patch)
		var hand := Node3D.new()
		hand.position.y = -ARM_LEN - 0.03
		hand.add_child(G.box(ARM_R * 2.0, 0.08, ARM_R * 2.0, skin))
		hand.add_child(G.at(G.box(0.02, 0.07, ARM_R * 1.8, shade), side * ARM_R * 1.0, 0.0, 0.0))
		arm.add_child(hand)
		if with_bag and side > 0.0:
			# A grey plastic bag with a knot of handles, hanging from the right fist.
			hand.add_child(G.at(G.box(0.02, 0.10, 0.02, Palette.CONCRETE), 0.0, -0.08, 0.0))
			var bag := G.at(G.box(0.20, 0.24, 0.12, Palette.CONCRETE), 0.0, -0.24, 0.0)
			bag.rotation.z = 0.08
			hand.add_child(bag)
		trunk.add_child(arm)
		parts["arm" + ("L" if side < 0.0 else "R")] = arm

func _head(trunk: Node3D, skin: Color, shade: Color, rng: RandomNumberGenerator) -> void:
	trunk.add_child(G.at(G.cyl(0.07, 0.07, 0.10, shade, 7), 0.0, 1.50, 0.02))   # neck
	var pivot := Node3D.new()
	pivot.position = Vector3(0.0, HEAD_Y, 0.06)   # head pushed forward of the shoulders: the hunch
	var R := HEAD_R
	var head := G.ball(R, skin, 12, 9)
	head.scale = Vector3(1.0, 1.08, 0.95)
	pivot.add_child(head)
	var face := func(mesh: Node3D, x: float, y: float, z: float) -> void:
		mesh.position = Vector3(x, y, z)
		pivot.add_child(mesh)
	# Eyes: small, dark, tired, under a heavy brow.
	for s in [-1.0, 1.0]:
		face.call(G.box(0.045, 0.030, 0.03, Palette.GUARD_EYE_WHITE), s * 0.055, 0.025, R * 0.90)
		face.call(G.box(0.022, 0.026, 0.03, Palette.GUARD_EYE), s * 0.052, 0.022, R * 0.93)
		var brow: Node3D = G.box(0.075, 0.025, 0.04, Palette.GUARD_BROW)
		face.call(brow, s * 0.058, 0.062, R * 0.88)
		brow.rotation.z = s * 0.20
	face.call(G.box(0.05, 0.07, 0.06, Palette.GUARD_NOSE if rng.randf() < 0.6 else shade), 0.0, -0.005, R * 0.98)   # nose, reddened by the cold
	# Beard: stubble, short grey, or a full untidy one (by seed).
	var beard := rng.randi() % 3
	var beard_col: Color = Palette.GUARD_STUBBLE if beard == 0 else Palette.GUARD_HAIR
	var beard_h := 0.07 if beard == 0 else (0.11 if beard == 1 else 0.19)
	var jaw := G.box(0.20, beard_h, 0.15, beard_col)
	jaw.position = Vector3(0.0, -0.075 - beard_h * 0.25, R * 0.62)
	pivot.add_child(jaw)
	face.call(G.box(0.10, 0.025, 0.04, beard_col), 0.0, -0.045, R * 0.97)   # moustache
	for s in [-1.0, 1.0]:
		face.call(G.box(0.04, beard_h * 0.9, 0.10, beard_col), s * 0.115, -0.06, R * 0.36)   # sideburns / cheeks
	# Hair: a grey fringe at the back and the sides under the hat.
	face.call(G.box(0.26, 0.09, 0.07, Palette.GUARD_HAIR), 0.0, -0.01, -R * 0.82)
	# Hat by seed: two knit beanies and a flat cap.
	var hat := rng.randi() % 3
	if hat == 2:
		var cap := G.cyl(R * 1.12, R * 1.15, 0.07, Palette.BUM_CAP, 10)
		cap.position = Vector3(0.0, R * 0.93, 0.0)
		cap.rotation.x = -0.08
		pivot.add_child(cap)
		var peak := G.box(0.20, 0.016, 0.10, Palette.BUM_CAP)
		peak.position = Vector3(0.0, R * 0.78, R * 0.98)
		peak.rotation.x = 0.30   # pulled down over the eyes
		pivot.add_child(peak)
	else:
		var wool: Color = Palette.BUM_BEANIE_A if hat == 0 else Palette.BUM_BEANIE_B
		var crown := G.cyl(R * 0.98, R * 1.08, 0.15, wool, 9)
		crown.position = Vector3(0.0, R * 0.88, 0.0)
		crown.rotation.z = rng.randf_range(-0.10, 0.10)   # pulled on crooked
		pivot.add_child(crown)
		pivot.add_child(G.at(G.cyl(R * 1.14, R * 1.14, 0.05, wool.darkened(0.2), 9), 0.0, R * 0.64, 0.0))   # the rolled brim
	trunk.add_child(pivot)
	parts["head"] = pivot
