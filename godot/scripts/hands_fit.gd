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
@export var finger_open_deg := 14.0
@export var thumb_open_deg := 8.0
# The torch clip holds the torch with the palm UP (the hand looks upside down). Roll the hand and the torch together around the
# forearm axis, through the wrist, so the palm faces the torch from the side.
@export var torch_roll_deg := -45.0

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

func _roll_torch(sk: Skeleton3D) -> void:
	var fore := sk.find_bone("forearm.L")
	var hand := sk.find_bone("hand.L")
	var prop := sk.find_bone("prop_flashlight")
	if fore < 0 or hand < 0 or prop < 0 or absf(torch_roll_deg) < 0.01:
		return
	var hg := sk.get_bone_global_pose(hand)
	var axis := (hg.origin - sk.get_bone_global_pose(fore).origin).normalized()
	var b := Basis(axis, deg_to_rad(torch_roll_deg))
	var turn := Transform3D(b, hg.origin - b * hg.origin)  # rotation about the forearm axis through the wrist
	# The torch bone first (needs the un-rolled wrist), then the hand: its local roll axis is the forearm's Y.
	var pg := sk.get_bone_global_pose(prop)
	sk.set_bone_global_pose(prop, turn * pg)
	sk.set_bone_pose_rotation(hand, Quaternion(Vector3.UP, deg_to_rad(torch_roll_deg)) * sk.get_bone_pose_rotation(hand))
