# Proportion fix for the LESED survivor hands (licensed, see player.gd _setup_hands): a SkeletonModifier3D, so it runs AFTER
# the animation every frame. In the model the forearm is a fat sleeve (about 13 cm across seen from the eyes) and the hand only
# 15 cm long (a real adult hand is 18-19 cm). Bone Y is the bone's axis, so:
#   upper arm + forearm: radial scale (thinner sleeve, same length)
#   hand: uniform scale (longer fingers and palm; the wrist stays where it is because the hand origin is on the forearm axis)
# The hand inherits the thinner forearm scale, so its own scale is the larger one and the net hand width ends about 1.0 and its length 1.3 (about 19 cm).
extends SkeletonModifier3D

@export var arm_radial := 0.75
@export var hand_scale := 1.3

var _bones := {}  # bone index -> Vector3 scale

func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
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
	for i in _bones:
		sk.set_bone_pose_scale(i, _bones[i])
