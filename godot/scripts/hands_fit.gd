# Proportion fix for the LESED survivor hands (licensed, see player.gd _setup_hands): a SkeletonModifier3D, so it runs AFTER
# the animation every frame. In the model the forearm is a fat sleeve (about 13 cm across seen from the eyes) and the hand only
# 15 cm long (a real adult hand is 18-19 cm). Bone Y is the bone's axis, so:
#   upper arm + forearm: radial scale (thinner sleeve, same length)
#   hand: uniform scale (longer fingers and palm; the wrist stays where it is because the hand origin is on the forearm axis)
# The hand inherits the thinner forearm scale, so its own scale is the larger one and the net hand width ends about 1.15 and its length 1.55 (about 23 cm: a bold hand so it reads on a small screen).
extends SkeletonModifier3D

@export var arm_radial := 0.75
@export var hand_scale := 1.55
# Left hand only (it holds the torch): extra bend of every finger joint, positive = more open. Local X is the curl axis of these bones.
@export var finger_open_deg := -15.0
@export var thumb_open_deg := 8.0
# The torch clip holds the torch with the palm UP (the hand looks upside down). Roll the hand and the torch together around the
# forearm axis, through the wrist, so the palm faces the torch from the side.
@export var grip_roll := -45.0      # degrees about the torch axis (thumb up .. back of hand up)
@export var grip_lift := 0.0      # metres: torch toward the palm side (+) or out of the fingers (-)
@export var grip_back := 0.06     # metres from the torch bone origin to the middle of the grip
@export var torch_aim := Vector3(0.1, -0.12, -1.0)

var _bones := {}  # bone index -> Vector3 scale
var _fingers: Array[int] = []
var _thumbs: Array[int] = []

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for f in ["index", "middle", "ring", "pinky"]:
		for j in ["1", "2", "3"]:
			var fi := sk.find_bone(f + j + ".L")
			if fi >= 0:
				_fingers.append(fi)
	for j in ["1", "2", "3"]:
		var ti := sk.find_bone("thumb" + j + ".L")
		if ti >= 0:
			_thumbs.append(ti)
	for side in ["L", "R"]:
		for n in ["upperarm.", "forearm."]:
			var i := sk.find_bone(n + side)
			if i >= 0:
				_bones[i] = Vector3(arm_radial, 1.0, arm_radial)
		var h := sk.find_bone("hand." + side)
		if h >= 0:
			_bones[h] = Vector3.ONE * hand_scale

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_roll_torch(sk)
	for i in _bones:
		sk.set_bone_pose_scale(i, _bones[i])
	_loosen(sk, _fingers, finger_open_deg)
	_loosen(sk, _thumbs, thumb_open_deg)

# Bend each joint a little further than the animation did (runs after it, so it works on the animated pose).
func _loosen(sk: Skeleton3D, list: Array[int], deg: float) -> void:
	var q := Quaternion(Vector3.RIGHT, deg_to_rad(deg))
	for i in list:
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * q)

# Torch hand: the clip cradles the torch palm-up, which looks upside down. We turn the hand into a fist grip like a real torch
# (reference photo: knuckle line along the torch, thumb on top, torch pointing straight ahead and a little down, lens far away):
# the hand is rotated about the wrist so its knuckle line (pinky to index) points along `torch_aim` (model space, -Z forward, +X toward
# the middle for the left hand, which player.gd mirrors into the right hand) and its palm faces the middle (+ grip_roll about the
# torch axis), then the torch bone is laid in the pocket the curled fingers make, its +Z (lens end) along torch_aim.
func _roll_torch(sk: Skeleton3D) -> void:
	var hand := sk.find_bone("hand.L")
	var prop := sk.find_bone("prop_flashlight")
	var fore := sk.find_bone("forearm.L")
	var i1 := sk.find_bone("index1.L")
	var p1 := sk.find_bone("pinky1.L")
	var m1 := sk.find_bone("middle1.L")
	var m2 := sk.find_bone("middle2.L")
	var m3 := sk.find_bone("middle3.L")
	if hand < 0 or prop < 0 or fore < 0 or i1 < 0 or p1 < 0 or m1 < 0 or m2 < 0 or m3 < 0:
		return
	var hg := sk.get_bone_global_pose(hand)
	var fg := sk.get_bone_global_pose(fore)
	var w := hg.origin
	var pm1 := sk.get_bone_global_pose(m1).origin
	var pm2 := sk.get_bone_global_pose(m2).origin
	var pm3 := sk.get_bone_global_pose(m3).origin
	var f := (pm1 - w).normalized()                                   # wrist to knuckles
	var across := (sk.get_bone_global_pose(i1).origin - sk.get_bone_global_pose(p1).origin)
	across = (across - f * across.dot(f)).normalized()               # pinky to index: the torch lies along this
	var n := (pm3 - pm1)
	n = n - f * n.dot(f)
	n = (n - across * n.dot(across)).normalized()                    # palm side (where the fingers curl to)
	var src := Basis(across, n, across.cross(n))
	var d := torch_aim.normalized()
	var inward := Vector3.RIGHT
	var n_t := (inward - d * inward.dot(d)).normalized()
	n_t = Quaternion(d, deg_to_rad(grip_roll)) * n_t
	var tgt := Basis(d, n_t, d.cross(n_t))
	var r := tgt * src.inverse()
	var new_hand := r * hg.basis.orthonormalized()
	sk.set_bone_pose_rotation(hand, (fg.basis.orthonormalized().inverse() * new_hand).get_rotation_quaternion())
	var pocket := w + r * ((w + pm1 + pm2 + pm3) / 4.0 - w)
	var pb := Basis(n_t.cross(d), n_t, d)                            # x, y, z = lens end
	sk.set_bone_global_pose(prop, Transform3D(pb, pocket + n_t * grip_lift - d * grip_back))
