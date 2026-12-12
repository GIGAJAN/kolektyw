# First-person arms from the CC0 pack "PSX First Person Arms" by Drillimpact (props/fp_arms/, see CREDITS.txt there), with OUR diffuse
# (props/fp_arms/arms_grimy.png, made by tools/make_arms_texture.gd on the pack's UVs). Same interface as fp_hand.gd (our own built-from-code
# hands, kept as a fallback: player.gd flag USE_PACK_ARMS).
#   - The pack's rig is used as authored: the "camera" bone is placed at our eyes, the model is turned to face -Z, and its clips drive it.
#   - RIGHT hand: the pack's "guard_idle" fist, frozen, with our torch laid through the fist (hole axis = the knuckle line, lens forward).
#   - LEFT hand: hidden, except while the pack's "push_L" clip pushes a door.
# Drawn by player.gd on its own render layer with its own camera (no wall clipping). Local axes: x right, y up, -z forward, eyes at the origin.
extends Node3D

const MODEL := "res://props/fp_arms/arms_rig.glb"
const TEXTURE := "res://props/fp_arms/arms_grimy.png"
const FpHand := preload("res://scripts/fp_hand.gd")
const PoseScript := preload("res://scripts/fp_arms_pose.gd")
const TORCH_CLIP := "guard_idle"
const TORCH_TIME := 1.0           # seconds into the clip: the fist we freeze
const PUSH_CLIP := "push_L"
# Where the camera bone sits relative to our eyes: the pack was made for a wide lens with the arms low; we move the whole rig a little
# toward the bottom right so the torch fist ends up in the corner. Tuned on screenshots.
const OFFSET := Vector3(0.07, -0.035, -0.10)
const TORCH_SCALE := 1.15         # the pack's hands are bigger than the ones the torch was sized for
const SLIDE_DOWN := 0.35
const SLIDE_SECONDS := 0.2

var _model: Node3D
var _skel: Skeleton3D
var _ap: AnimationPlayer
var _pose: SkeletonModifier3D
var _torch: Node3D
var _lens: Node3D
var _hand_bone := -1
var _cam_bone := -1
var _torch_skel := Transform3D.IDENTITY   # the torch in skeleton space (the frozen fist never moves, so this is constant)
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
	# Our torch (the same one fp_hand.gd builds), laid through the fist once the frozen pose is known.
	var th := FpHand.new()
	th.torch_only = true
	_torch = th
	add_child(_torch)
	_lens = Node3D.new()
	_lens.position = Vector3(0.0, 0.0, -0.1157)
	_torch.add_child(_lens)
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
	return _lens.global_position

func set_walk(amount: float, phase: float) -> void:
	_walk_amt = amount
	_walk_phase = phase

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

# Take the frozen right-arm pose from the clip (already applied by the AnimationPlayer) and lay the torch through the fist.
func _capture() -> void:
	_captured = true
	var snap := {}
	for b in _pose.get("right_bones"):
		snap[b] = [_skel.get_bone_pose_position(b), _skel.get_bone_pose_rotation(b), _skel.get_bone_pose_scale(b)]
	_pose.set("snapshot", snap)
	# The fist: the knuckle line (pinky to index) is the hole's axis; the middle finger's joints give the middle of the grip.
	var P := func(n: String) -> Vector3:
		return _skel.get_bone_global_pose(_skel.find_bone(n)).origin
	var across: Vector3 = (P.call("f_index.01.R") - P.call("f_pinky.01.R")).normalized()
	var centre: Vector3 = (P.call("f_middle.01.R") + P.call("f_middle.02.R") + P.call("f_middle.03.R")) / 3.0
	var lens_dir := -across                          # lens toward the pinky side = forward (the model faces +Z, we turn it by 180 degrees)
	var up := Vector3.UP
	var x := up.cross(-lens_dir).normalized()        # basis with z = the torch's butt direction (lens toward -z)
	var y := (-lens_dir).cross(x).normalized()
	_torch_skel = Transform3D(Basis(x, y, -lens_dir), centre)

func _place(delta: float) -> void:
	var rb := Basis(Vector3.UP, PI)
	var cam := _skel.get_bone_global_pose(_cam_bone).origin
	var sway := Vector3(sin(_walk_phase) * 0.006, absf(sin(_walk_phase * 2.0)) * -0.006, 0.0) * _walk_amt
	sway += Vector3(sin(_time * 0.9) * 0.0012, sin(_time * 1.6) * 0.0016, 0.0)
	var ease_s := _slide * _slide * (3.0 - 2.0 * _slide)
	var off := OFFSET + sway + Vector3(0.0, -SLIDE_DOWN * ease_s, 0.0)
	_model.transform = Transform3D(rb, off - rb * cam)
	if _captured:
		_torch.transform = global_transform.affine_inverse() * _skel.global_transform * _torch_skel * Transform3D(Basis.from_scale(Vector3.ONE * TORCH_SCALE), Vector3.ZERO)
