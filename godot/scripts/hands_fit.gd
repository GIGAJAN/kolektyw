# Proportions + our OWN torch grip for the LESED survivor hands (licensed, see player.gd _setup_hands).
# A SkeletonModifier3D: it runs AFTER the animation every frame.
#
# 1. Proportions. The forearm is a fat sleeve and the hand only 15 cm long (real adults: 18-19 cm). Bone Y is the bone's axis:
#    upper arm + forearm get a radial scale (thinner sleeve), the hand a uniform one.
# 2. The torch grip. Their torch clip cradles the torch palm-up and twisting it gave a broken hand, so the LEFT-hand chain of the
#    model (player.gd mirrors it into the right hand) is posed here from scratch, as a static power grip, weighted by `weight`:
#      - forearm: aimed by yaw/pitch (degrees, yaw positive = toward the middle of the view) and rolled by fore_roll,
#      - wrist: flex/deviation/twist from the REST pose (the rest hand is straight, so 0,0,0 is neutral),
#      - fingers: flexion only, about the bone's own X axis (X is the curl axis of these bones: negative turns toward the palm),
#        absolute angles for MCP/PIP/DIP, clamped to anatomical ranges, no sideways bend and no twist,
#      - thumb: three small euler rotations from rest,
#      - torch bone: a rigid child of the hand (torch_pos/torch_rot in hand space), not taken from the clip.
#    Their clips stay in use for the left-hand door push (the right-hand clip, mirrored) and for hiding the torch.
extends SkeletonModifier3D

@export var arm_radial := 0.75
@export var hand_scale := 1.55
## 0 = their animation, 1 = our grip (player.gd eases it when the torch is drawn or put away).
@export var weight := 1.0
@export_group("Arm")
@export var fore_yaw := 40.0   # forearm toward the middle (model space: + = inward), degrees
@export var fore_pitch := 35.0
@export var wrist_flex := 0.0     # + = extension (back of the hand up), anatomical range -60..+60
@export var wrist_twist := 0.0
@export_group("Fingers (degrees of flexion MCP, PIP, DIP)")
@export var index_flex := Vector3(60, 85, 30)
@export var middle_flex := Vector3(70, 90, 35)
@export var ring_flex := Vector3(72, 92, 38)
@export var pinky_flex := Vector3(75, 95, 42)
@export_group("Thumb (euler degrees from rest, bones 1, 2, 3)")
@export var thumb1 := Vector3(0, 0, 0)
@export var thumb2 := Vector3(20, 0, 0)
@export var thumb3 := Vector3(10, 0, 0)
@export_group("Torch in the hand")
@export var torch_pos := Vector3(0.017, 0.066, -0.006)    # metres, hand space (before hand_scale): the middle of the curled fingers, backed off 6 cm along the torch
@export var torch_rot := Vector3(0, 0, 0)    # euler degrees, hand space
@export var torch_dir := Vector3(0.1, -0.12, -1.0)  # where the torch points (model space; +X = toward the middle for this chain)
@export var palm_dir := Vector3(0, -1, 0)        # which way the palm should face
@export var palm_weight := 0.5
@export var lens_on_pinky_side := true  # true: the lens points toward the pinky (overhand grip), false: toward the index/thumb
@export var print_joints := false

# Anatomical limits (degrees of flexion): MCP -20 (hyperextension) .. 90, PIP 0 .. 110, DIP 0 .. 80.
const MCP_MAX := 90.0
const PIP_MAX := 110.0
const DIP_MAX := 80.0

var _scales := {}  # bone index -> Vector3 scale
var _roll := 0.0
var _aerr := 0.0
var _perr := 0.0
var _across := Vector3.ZERO
var _palm := Vector3.ZERO
var _dev := 0.0
var _printed := false
var _printed2 := false

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for side in ["L", "R"]:
		for n in ["upperarm.", "forearm."]:
			var i := sk.find_bone(n + side)
			if i >= 0:
				_scales[i] = Vector3(arm_radial, 1.0, arm_radial)
		var h := sk.find_bone("hand." + side)
		if h >= 0:
			_scales[h] = Vector3.ONE * hand_scale

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if weight > 0.001:
		_pose_forearm(sk)
	for i in _scales:
		sk.set_bone_pose_scale(i, _scales[i])
	if weight > 0.001:
		_pose_hand(sk)

# Set a bone's local rotation to `mine`, blended with what the animation gave (weight 1 = fully ours).
func _put(sk: Skeleton3D, bone: int, mine: Quaternion) -> void:
	var anim := sk.get_bone_pose_rotation(bone)
	sk.set_bone_pose_rotation(bone, mine if weight >= 1.0 else anim.slerp(mine, weight))

# Wanted forearm direction: forward (-Z), turned toward the middle (+X for this left-hand chain) and up.
func _lens_sign() -> float:
	return -1.0 if lens_on_pinky_side else 1.0

func _forearm_dir() -> Vector3:
	return (Basis(Vector3.UP, deg_to_rad(-fore_yaw)) * Basis(Vector3.RIGHT, deg_to_rad(fore_pitch)) * Vector3(0, 0, -1)).normalized()

func _wrist_basis(flex: float, dev: float, twist: float) -> Basis:
	return Basis(Quaternion(Vector3.RIGHT, deg_to_rad(clampf(flex, -60.0, 60.0))) \
		* Quaternion(Vector3.BACK, deg_to_rad(clampf(dev, -20.0, 35.0))) \
		* Quaternion(Vector3.UP, deg_to_rad(clampf(twist, -10.0, 10.0))))

# Aim the forearm, then find the forearm roll and the wrist deviation (within anatomical limits) that point the knuckle line
# (hand +X, pinky to index = the torch) along torch_dir with the palm (hand -Z) facing palm_dir. Brute force on a coarse grid.
func _pose_forearm(sk: Skeleton3D) -> void:
	var fore := sk.find_bone("forearm.L")
	var hand := sk.find_bone("hand.L")
	if fore < 0 or hand < 0:
		return
	var parent := sk.get_bone_parent(fore)
	var pb := sk.get_bone_global_pose(parent).basis.orthonormalized()
	var g := sk.get_bone_global_pose(fore).basis.orthonormalized()
	var want := _forearm_dir()
	var swung := Basis(Quaternion(g.y.normalized(), want)) * g
	var rest := Basis(sk.get_bone_rest(hand).basis.get_rotation_quaternion())
	var d := torch_dir.normalized()
	var pd := palm_dir.normalized()
	var best := 1e9
	for dev_i in range(-4, 8):
		var dev := dev_i * 5.0
		var w := rest * _wrist_basis(wrist_flex, dev, wrist_twist)
		for roll_i in 72:
			var roll := roll_i * 5.0 - 180.0
			var h := Basis(want, deg_to_rad(roll)) * swung * w
			var cost := (h.x * _lens_sign()).angle_to(d) + palm_weight * (-h.z).angle_to(pd) + 0.004 * absf(dev)
			if cost < best:
				best = cost
				_roll = roll
				_dev = dev
				_aerr = rad_to_deg((h.x * _lens_sign()).angle_to(d))
				_perr = rad_to_deg((-h.z).angle_to(pd))
				_across = h.x
				_palm = -h.z
	var rolled := Basis(want, deg_to_rad(_roll)) * swung
	_put(sk, fore, (pb.inverse() * rolled).get_rotation_quaternion())

func _pose_hand(sk: Skeleton3D) -> void:
	var hand := sk.find_bone("hand.L")
	if hand < 0:
		return
	var rest := sk.get_bone_rest(hand).basis.get_rotation_quaternion()
	_put(sk, hand, rest * _wrist_basis(wrist_flex, _dev, wrist_twist).get_rotation_quaternion())
	var report := ""
	for finger in [["index", index_flex], ["middle", middle_flex], ["ring", ring_flex], ["pinky", pinky_flex]]:
		var a := finger[1] as Vector3
		var lim := [clampf(a.x, -20.0, MCP_MAX), clampf(a.y, 0.0, PIP_MAX), clampf(a.z, 0.0, DIP_MAX)]
		for j in 3:
			var b := sk.find_bone("%s%d.L" % [finger[0], j + 1])
			if b < 0:
				continue
			# Flexion about the bone's own X, from its rest rotation: no sideways bend, no twist.
			_put(sk, b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, deg_to_rad(-lim[j])))
		report += "%s MCP %.0f PIP %.0f DIP %.0f | " % [finger[0], lim[0], lim[1], lim[2]]
	var thumbs := [thumb1, thumb2, thumb3]
	for j in 3:
		var b := sk.find_bone("thumb%d.L" % [j + 1])
		if b >= 0:
			var e: Vector3 = thumbs[j]
			_put(sk, b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z))))
	if print_joints and not _printed:
		_printed = true
		print("GRIPERR torch off by %.0f deg, palm off by %.0f deg; across %s palm %s" % [_aerr, _perr, _across, _palm])
		print("JOINTS forearm roll %.0f | wrist flex %.0f dev %.0f twist %.0f | %sthumb %s %s %s" % [_roll, wrist_flex, _dev, wrist_twist, report, thumb1, thumb2, thumb3])
	if print_joints and not _printed2:
		_printed2 = true
		var hg0 := sk.get_bone_global_pose(hand)
		var inv := Transform3D(hg0.basis.orthonormalized(), hg0.origin).affine_inverse()
		for n in ["index1", "index2", "index3", "middle1", "middle2", "middle3", "ring1", "pinky1", "pinky2", "pinky3", "thumb1", "thumb2", "thumb3"]:
			var bi := sk.find_bone(n + ".L")
			print("HANDLOCAL ", n, " ", (inv * sk.get_bone_global_pose(bi).origin) / hand_scale)
	# The torch: a rigid child of the hand. Hand space: +X = pinky to index (the torch's lens side), +Y = toward the fingers, -Z = palm side.
	var prop := sk.find_bone("prop_flashlight")
	if prop >= 0 and weight > 0.5:
		var hg := sk.get_bone_global_pose(hand)
		var hb := hg.basis.orthonormalized()
		var local := Transform3D((Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)) if lens_on_pinky_side else Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))) * Basis.from_euler(Vector3(deg_to_rad(torch_rot.x), deg_to_rad(torch_rot.y), deg_to_rad(torch_rot.z))), torch_pos * hand_scale)
		sk.set_bone_global_pose(prop, Transform3D(hb, hg.origin) * local)
