# Runs after the animation every frame (SkeletonModifier3D) for fp_arms.gd: the RIGHT arm is held in a frozen pose taken from the pack's
# own "guard_idle" clip (a closed fist), and the LEFT arm is hidden (scaled away) unless it is pushing a door with the pack's push_L clip.
extends SkeletonModifier3D

var right_bones: Array[int] = []
var snapshot := {}              # bone index -> [position, rotation, scale]
var left_root := -1             # shoulder.L: scaling it hides the whole left arm
var hide_left := true

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for b in right_bones:
		if snapshot.has(b):
			var s: Array = snapshot[b]
			sk.set_bone_pose_position(b, s[0])
			sk.set_bone_pose_rotation(b, s[1])
			sk.set_bone_pose_scale(b, s[2])
	if left_root >= 0:
		sk.set_bone_pose_scale(left_root, Vector3.ONE * (0.0001 if hide_left else 1.0))
