# First-person arms from the CC0 pack "PSX First Person Arms" by Drillimpact (props/fp_arms/, see CREDITS.txt there), with OUR diffuse
# (props/fp_arms/arms_grimy.png, made by tools/make_arms_texture.gd on the pack's UVs). Same interface as fp_hand.gd (our own built-from-code
# hands, kept as a fallback: player.gd flag USE_PACK_ARMS), plus drop_torch / take_torch / holding.
#   - The pack's rig is used as authored: the "camera" bone is placed at our eyes, the model is turned to face -Z, and its clips drive it.
#   - RIGHT hand: the pack's "guard_idle" fist, frozen; the whole arm is turned a little about the shoulder so the torch points forward.
#     The torch is its OWN object (scenes/torch.tscn, a RigidBody3D, scripts/torch.gd): it is held through a BoneAttachment3D on the hand bone,
#     frozen and without collisions, with its Grip marker lined up with the middle of the curled fingers (the fist closes round the barrel).
#   - LEFT hand: hidden, except while the pack's "push_L" clip pushes a door.
# Drawn by player.gd on its own render layer with its own camera (no wall clipping). Local axes: x right, y up, -z forward, eyes at the origin.
extends Node3D

const MODEL := "res://props/fp_arms/arms_rig.glb"
const TEXTURE := "res://props/fp_arms/arms_grimy.png"
const TORCH_SCENE := preload("res://scenes/torch.tscn")
const PoseScript := preload("res://scripts/fp_arms_pose.gd")
const TORCH_CLIP := "guard_idle"
const TORCH_TIME := 1.0           # seconds into the clip: the fist we freeze
const PUSH_CLIP := "push_L"
# The torch must point forward (a little down): the frozen arm is turned about the shoulder until the lens axis, in view space, is this.
const TORCH_AIM := Vector3(0.0, -0.10, -1.0)
# Where the camera bone sits relative to our eyes: the pack was made for a wide lens with the arms low; we move the whole rig a little
# toward the bottom right so the torch fist ends up in the corner. Tuned on screenshots.
const OFFSET := Vector3(-0.07, -0.17, -0.12)
const SLIDE_DOWN := 0.35
const SLIDE_SECONDS := 0.2
const HANDS_LAYER := 1 << 19      # render layer 20: only the hands camera sees the held torch (same value as player.gd)

var _model: Node3D
var _skel: Skeleton3D
var _ap: AnimationPlayer
var _pose: SkeletonModifier3D
var _att: BoneAttachment3D
var _socket: Marker3D                     # on the hand bone: where the torch's Grip marker goes (the palm)
var _torch: RigidBody3D
var _holding := true
var _hand_bone := -1
var _cam_bone := -1
var _captured := false
var _frame := 0
var _torch_on := true
var _slide := 0.0
var _push_left := 0.0
var _walk_amt := 0.0
var _walk_phase := 0.0
var _time := 0.0

func _ready() -> void:
	_model = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(_model)
	_skel = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_ap = _model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_hand_bone = _skel.find_bone("hand.R")
	_cam_bone = _skel.find_bone("camera")
	# Our texture on the pack's UVs.
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(TEXTURE) as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.roughness = 1.0
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
	# The pose modifier: right arm frozen, left arm hidden.
	_pose = PoseScript.new()
	_pose.set("left_root", _skel.find_bone("shoulder.L"))
	var rb: Array[int] = []
	for i in _skel.get_bone_count():
		if _skel.get_bone_name(i).ends_with(".R"):
			rb.append(i)
	_pose.set("right_bones", rb)
	_skel.add_child(_pose)
	# The hand holds the torch through a BoneAttachment3D (the torch is added to it in _capture, once the grip is known).
	_att = BoneAttachment3D.new()
	_att.name = "HandAttachment"
	_skel.add_child(_att)
	_att.bone_name = "hand.R"
	_socket = Marker3D.new()
	_socket.name = "TorchSocket"
	_att.add_child(_socket)
	# The torch body is NOT a child of the moving bone: a frozen (kinematic) rigid body is moved by setting its global transform to the
	# socket's every frame, which is the reliable way (a physics body under a moving parent can drift).
	_torch = TORCH_SCENE.instantiate() as RigidBody3D
	_torch.visible = false
	add_child(_torch)
	_ap.play(TORCH_CLIP)
	_ap.seek(TORCH_TIME, true)
	_ap.pause()
	_place(0.0)

# --- public (same as fp_hand.gd) ---------------------------------------------------------------------------------------------

func set_torch(on: bool) -> void:
	_torch_on = on

## The left hand pushes a door with the pack's clip. Returns the time until the push has reached the door.
func push_door() -> float:
	var an := _ap.get_animation(PUSH_CLIP)
	_push_left = an.length
	_pose.set("hide_left", false)
	_ap.play(PUSH_CLIP)
	return an.length * 0.5

func lens_position() -> Vector3:
	return _torch.lens_position()

func set_walk(amount: float, phase: float) -> void:
	_walk_amt = amount
	_walk_phase = phase

# --- the torch as an object ---------------------------------------------------------------------------------------------------

func holding() -> bool:
	return _holding

## Let go of the torch: it becomes a normal body in `parent` (the place), at `at`, and falls. Returns it (or null if the hand was empty).
func drop_torch(parent: Node, at: Transform3D) -> RigidBody3D:
	if not _holding or not _captured:
		return null
	_holding = false
	remove_child(_torch)
	parent.add_child(_torch)
	_torch.global_transform = at
	_set_layers(_torch, 1, true)          # the main camera sees it again
	_torch.call("set_held", false)
	_torch.add_to_group("torch_item")
	_torch.visible = true
	return _torch

## Pick a dropped torch up again: it goes back into the fist.
func take_torch(t: RigidBody3D) -> void:
	if _holding:
		return
	_holding = true
	_torch.remove_from_group("torch_item")
	t.get_parent().remove_child(t)
	_torch = t
	add_child(_torch)
	_torch.call("set_held", true)
	_torch.linear_velocity = Vector3.ZERO
	_torch.angular_velocity = Vector3.ZERO
	_torch.global_transform = _socket.global_transform
	_set_layers(_torch, HANDS_LAYER, false)

func _set_layers(n: Node, layer: int, shadow: bool) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = layer
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# --- per frame ----------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_frame += 1
	_slide = move_toward(_slide, 0.0 if _torch_on else 1.0, delta / SLIDE_SECONDS)
	if _push_left > 0.0:
		_push_left -= delta
		if _push_left <= 0.0:
			_pose.set("hide_left", true)
			_ap.play(TORCH_CLIP)
			_ap.seek(TORCH_TIME, true)
			_ap.pause()
	if not _captured and _frame >= 2:
		_capture()
	_place(delta)

# Take the frozen right-arm pose from the clip (already applied by the AnimationPlayer), turn the arm so the torch points forward,
# and work out where the torch body sits in the hand bone's space so that its Grip marker is in the middle of the curled fingers.
func _capture() -> void:
	_captured = true
	var snap := {}
	for b in _pose.get("right_bones"):
		snap[b] = [_skel.get_bone_pose_position(b), _skel.get_bone_pose_rotation(b), _skel.get_bone_pose_scale(b)]
	var P := func(n: String) -> Vector3:
		return _skel.get_bone_global_pose(_skel.find_bone(n)).origin
	# The fist: the knuckle line (pinky to index) is the hole's axis; the middle finger's joints give the middle of the grip.
	var across: Vector3 = (P.call("f_index.01.R") - P.call("f_pinky.01.R")).normalized()
	var centre: Vector3 = (P.call("f_middle.01.R") + P.call("f_middle.02.R") + P.call("f_middle.03.R")) / 3.0
	var lens_dir := -across                          # the lens toward the pinky side (the model faces +Z, we turn it by 180 degrees)
	# Turn the whole arm about the shoulder joint (off screen) by the shortest rotation that makes the lens point where we want.
	var rb := Basis(Vector3.UP, PI)
	var want := (rb.inverse() * TORCH_AIM.normalized()).normalized()
	var q := Quaternion(lens_dir, want)
	var upper := _skel.find_bone("upper_arm.R")
	var pivot: Vector3 = _skel.get_bone_global_pose(upper).origin
	var upper_g := _skel.get_bone_global_pose(upper).basis.orthonormalized()
	var parent_g := _skel.get_bone_global_pose(_skel.get_bone_parent(upper)).basis.orthonormalized()
	var new_upper := (parent_g.inverse() * Basis(q) * upper_g).get_rotation_quaternion()
	snap[upper] = [snap[upper][0], new_upper, snap[upper][2]]
	_pose.set("snapshot", snap)
	# The same rotation applied to what we measured (the hand, the grip centre, the axis).
	var turn := Transform3D(Basis(q), pivot - Basis(q) * pivot)
	var hand_g := turn * _skel.get_bone_global_pose(_hand_bone)
	centre = turn * centre
	lens_dir = q * lens_dir
	# Torch frame in skeleton space: lens (-z of the torch) along lens_dir; the Grip marker (on the torch's z axis) at the grip centre.
	var z := -lens_dir
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x).normalized()
	var body_skel := Transform3D(Basis(x, y, z), centre) * Transform3D(Basis.IDENTITY, -_torch.call("grip_position") as Vector3)
	_socket.transform = hand_g.affine_inverse() * body_skel
	_torch.global_transform = _socket.global_transform
	_set_layers(_torch, HANDS_LAYER, false)
	_torch.visible = true

func _place(_delta: float) -> void:
	var rb := Basis(Vector3.UP, PI)
	var cam := _skel.get_bone_global_pose(_cam_bone).origin
	var sway := Vector3(sin(_walk_phase) * 0.006, absf(sin(_walk_phase * 2.0)) * -0.006, 0.0) * _walk_amt
	sway += Vector3(sin(_time * 0.9) * 0.0012, sin(_time * 1.6) * 0.0016, 0.0)
	var ease_s := _slide * _slide * (3.0 - 2.0 * _slide)
	var off := OFFSET + sway + Vector3(0.0, -SLIDE_DOWN * ease_s, 0.0)
	_model.transform = Transform3D(rb, off - rb * cam)
	if _holding and _captured:
		_torch.global_transform = _socket.global_transform
