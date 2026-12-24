# First-person arms from the CC0 pack "PSX First Person Arms" by Drillimpact (props/fp_arms/, see CREDITS.txt there), with OUR diffuse
# (props/fp_arms/arms_grimy.png, made by tools/make_arms_texture.gd on the pack's UVs). Same interface as fp_hand.gd (our own built-from-code
# hands, kept as a fallback: player.gd flag USE_PACK_ARMS).
#   - The pack's rig is used as authored: the "camera" bone is placed at our eyes, the model is turned to face -Z, and its clips drive it.
#   - RIGHT hand: the arm of the pack's "guard_idle", frozen, its fingers closed round the torch by data/player.json HANDS.torchHand (worked
#     out by tools/torch_hand_grip.gd); the whole arm is turned a little about the shoulder so the torch points forward.
#     The torch is its OWN object (scenes/torch.tscn, scripts/torch.gd): it is held through a BoneAttachment3D on the hand bone,
#     with its Grip marker where HANDS.torchHand says the barrel lies in the fist.
#   - LEFT hand: hidden, except while the pack's "push_L" clip pushes a door.
# Drawn by player.gd on its own render layer with its own camera (no wall clipping). Local axes: x right, y up, -z forward, eyes at the origin.
extends Node3D

const MODEL := "res://props/fp_arms/arms_rig.glb"
const TEXTURE := "res://props/fp_arms/arms_grimy.png"
const TORCH_SCENE := preload("res://scenes/torch.tscn")
const LeftHand := preload("res://scripts/fp_left_hand.gd")
const PoseScript := preload("res://scripts/fp_arms_pose.gd")
const Sleeve := preload("res://scripts/fp_sleeve.gd")
const Rag := preload("res://scripts/fp_rag.gd")
const Sway := preload("res://scripts/fp_sway.gd")
const TORCH_CLIP := "guard_idle"
const TORCH_TIME := 1.0           # seconds into the clip: the fist we freeze
const PUSH_CLIP := "push_L"
# The torch hand in view (x right, y up, -z ahead, metres from the eyes): where the middle of the fist is, where the lens points, and from
# which side the forearm comes in. The frozen arm is turned and moved to it as one piece, about half a metre out like a real stretched arm.
const FIST := Vector3(0.215, -0.306, -0.47)
const TORCH_AIM := Vector3(-0.22, -0.08, -1.0)
const FOREARM_FROM := Vector3(1.0, -0.8, 0.0)
# The beam lights the hand a little by what it throws back: a weak lamp of the hands' own above the wrist, on with the torch.
const SPILL_AT := Vector3(-0.02, 0.17, 0.0)      # from the fist, in view
const SPILL_ENERGY := 0.2
const SPILL_RANGE := 0.4
# Where the camera bone sits relative to our eyes, for the whole rig (the left arm that pushes doors).
const OFFSET := Vector3(-0.07, -0.17, -0.12)
const SLIDE_DOWN := 0.35
const SLIDE_SECONDS := 0.2
const TorchMesh := preload("res://scripts/fp_torch_mesh.gd")
const GameData := preload("res://scripts/game_data.gd")
const PROBE := 0.12               # player.gd ARM_PROBE_RADIUS
const HANDS_LAYER := 1 << 19      # render layer 20: only the hands camera sees the held torch (same value as player.gd)

var _model: Node3D
var _skel: Skeleton3D
var _ap: AnimationPlayer
var _pose: SkeletonModifier3D
var _att: BoneAttachment3D
var _socket: Marker3D                     # on the hand bone: where the torch's Grip marker goes (the palm)
var _torch: Node3D
var _left: LeftHand                       # the second hand: what you use or throw (#324, #837)
var _hand_bone := -1
var _cam_bone := -1
var _captured := false
var _frame := 0
var _torch_on := true
var _slide := 0.0
var _push_left := 0.0
var sway := Sway.new()                    # steps, turns, breath and the wall (#837); fp_left_hand.gd uses it too
var _player: CharacterBody3D = null
var _health: Node = null                   # the player's: hurt arms tremble (#766)
var _spill: OmniLight3D
var _beam: Node3D = null                  # the player's torch light trembles with the hand
var _shake_amp := 0.0                     # degrees, eased
var _shake_t := 0.0
var shake := Vector2.ZERO                 # what is applied now, degrees (x yaw, y pitch)
var _medicine: MeshInstance3D = null      # what you are applying (#771)
var _rag: Rag = null                      # wound round the hand while the arms are hurt (#773)
var _torch_axis := []                     # [point, direction, barrel radius] in the skeleton's space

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
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS   # hard pixels, like the rest of the world
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
	for side: String in ["R", "L"]:
		Sleeve.new().build(_skel, side, mat, HANDS_LAYER)
	_left = LeftHand.new()
	add_child(_left)
	_left.build(MODEL, mat, HANDS_LAYER)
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
	_torch = TORCH_SCENE.instantiate() as Node3D
	_torch.visible = false
	add_child(_torch)
	_spill = OmniLight3D.new()
	_spill.light_color = Palette.TORCH_BULB
	_spill.light_energy = SPILL_ENERGY
	_spill.omni_range = SPILL_RANGE
	_spill.light_specular = 0.0
	_spill.light_cull_mask = HANDS_LAYER   # nothing in the world, only what you hold and your hands
	_spill.layers = HANDS_LAYER
	_spill.position = FIST + SPILL_AT
	add_child(_spill)
	_ap.play(TORCH_CLIP)
	_ap.seek(TORCH_TIME, true)
	_ap.pause()
	_place(0.0)

# --- public (same as fp_hand.gd) ---------------------------------------------------------------------------------------------

func set_torch(on: bool) -> void:
	_torch_on = on
	_torch.call("light", on)

## The left hand pushes a door with the pack's clip. Returns the time until the push has reached the door.
func push_door() -> float:
	var an := _ap.get_animation(PUSH_CLIP)
	_push_left = an.length
	_ap.play(PUSH_CLIP)
	return an.length * 0.5

## Where the light starts.
func lens_position() -> Vector3:
	var lens: Vector3 = _torch.lens_position()
	if sway.wall <= 0.0:
		return lens
	# At a wall the torch is down by your hip: from there its light would miss what you look at, so it starts nearer the eyes.
	var up: Array = sway.wall_cfg["beamFrom"]
	return lens.lerp(to_global(Vector3(up[0], up[1], to_local(lens).z)), sway.wall)

## Wall pull-back (player.gd casts a sphere ahead, every physics tick): 0 = free, 1 = wall touching. The hands are drawn in and lowered.
func set_pullback(amount: float) -> void:
	sway.set_near(amount, float(GameData.load_data("player")["HANDS"]["armsWallDist"]), PROBE)

## Every physics tick. The amount and phase are the camera's own bob, which is quicker than the footsteps: the hands follow the steps.
func set_walk(_amount: float, _phase: float) -> void:
	if _player != null and is_visible_in_tree():
		sway.tick(_player)

## The left hand uses the medicine `id` ("" = done or given up).
func hold_medicine(id: String) -> void:
	_medicine = _left.use(id)

func _set_layers(n: Node, layer: int, shadow: bool) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = layer
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# --- per frame ----------------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_frame += 1
	_slide = move_toward(_slide, 0.0 if _torch_on else 1.0, delta / SLIDE_SECONDS)
	if _push_left > 0.0:
		_push_left -= delta
		_pose.set("hide_left", _left.busy())   # never two left hands
		if _push_left <= 0.0:
			_pose.set("hide_left", true)
			_ap.play(TORCH_CLIP)
			_ap.seek(TORCH_TIME, true)
			_ap.pause()
	_spill.light_energy = SPILL_ENERGY * (1.0 - _slide)
	if not _captured and _frame >= 2:
		_capture()
	if is_visible_in_tree():
		var ahead := -global_basis.z
		sway.frame(delta, Vector2(atan2(-ahead.x, -ahead.z), asin(clampf(ahead.y, -1.0, 1.0))), float(Engine.get_meta("bob_scale", 1.0)), clampf(_shake_amp / 0.4, 0.0, 1.0))
	else:
		sway.still()   # cuffs, a station or the film have hands of their own
	_tremble(delta)
	_wrap()
	_place(delta)

# Hurt arms (#766): a small smooth wobble of the hands and the beam's aim, never a jerk; the camera stays still.
func _tremble(delta: float) -> void:
	if _health == null:   # looked up here: the player makes its Health node after its hands
		var n := get_parent()
		while n != null and _health == null:
			_health = n.get_node_or_null("Health")
			if _health != null:
				_player = n as CharacterBody3D
				# The hands camera sits in a viewport of its own, where the player's "no engine smoothing" (#701) does not reach: it was
				# drawn up to a tick behind the hands, which stood 7 cm off when walking and 11 cm when running.
				var cam: Variant = _player.get("_hands_cam")
				if cam is Camera3D:
					(cam as Camera3D).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				_beam = n.get_node_or_null("Head/Camera3D/Flashlight") as Node3D
			n = n.get_parent()
		if _health == null:
			return
	_shake_amp = move_toward(_shake_amp, float(_health.shake_deg()), float(_health.shake_ease_deg()) * delta)
	_shake_t = fposmod(_shake_t + delta * float(_health.shake_hz()), 100.0)
	var a := _shake_t * TAU   # the factors below are whole hundredths, so the wrap at 100 is seamless
	var wave := Vector2(sin(a) * 0.65 + sin(a * 1.37 + 1.7) * 0.35, sin(a * 1.13 + 4.0) * 0.65 + sin(a * 0.71 + 0.6) * 0.35)
	shake = wave.limit_length(1.0) * _shake_amp
	if _beam != null:
		var follow := sway.turned * float(sway.cfg["beam"])   # the light goes only part of the way with the hand's own turning
		_beam.rotation = Vector3(deg_to_rad(shake.y + follow.y), deg_to_rad(shake.x + follow.x), 0.0)

# A dirty rag on the hand exactly while the arms are hurt or bad (#773).
func _wrap() -> void:
	if not _captured or _health == null:
		return
	var hurt := int(_health.wound_level("arms")) > 0
	if hurt and _rag == null:
		_apply_snapshot(_pose.get("snapshot"))   # a push clip may have left the raw arm bones elsewhere
		_rag = Rag.new()
		_rag.fit(_skel, _skin(), _torch_axis, _to_eye())
		_rag.layers = HANDS_LAYER
		_att.add_child(_rag)
	elif not hurt and _rag != null:
		_rag.queue_free()
		_rag = null

func _skin() -> MeshInstance3D:
	return _skel.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D

# From the wrist to the eyes, in the skeleton's space (the model is turned by 180 degrees).
func _to_eye() -> Vector3:
	var from_cam := _skel.get_bone_global_pose(_hand_bone).origin - _skel.get_bone_global_pose(_cam_bone).origin
	return -(from_cam + Basis(Vector3.UP, PI) * OFFSET).normalized()

## The rag's shape on this hand, for tools/bake_rag.gd (its sheet is painted by place on the hand).
func rag_strips() -> Array:
	_apply_snapshot(_pose.get("snapshot"))
	return Rag.strips(_skel, _skin(), _torch_axis, _to_eye())

# --- measuring the fist ---------------------------------------------------------------------------------------------------------

# Skinned (as posed right now) vertices of the right hand, in skeleton space: CPU skinning with the mesh's own bind poses.
func _hand_vertices(thumb_only := false) -> PackedVector3Array:
	var mi := _model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var skin := mi.skin
	var mats: Array[Transform3D] = []
	var right: Array[bool] = []
	for i in skin.get_bind_count():
		var bi := skin.get_bind_bone(i)
		if bi < 0:
			bi = _skel.find_bone(skin.get_bind_name(i))
		mats.append(_skel.get_bone_global_pose(bi) * skin.get_bind_pose(i))
		right.append(_skel.get_bone_name(bi).begins_with("thumb.") if thumb_only else _skel.get_bone_name(bi).ends_with(".R"))
	var stride := bones.size() / verts.size()
	var out := PackedVector3Array()
	for v in verts.size():
		var p := Vector3.ZERO
		var wr := 0.0
		for k in stride:
			var w := weights[v * stride + k]
			if w <= 0.0:
				continue
			var bi2 := bones[v * stride + k]
			p += (mats[bi2] * verts[v]) * w
			if right[bi2]:
				wr += w
		if wr >= 0.5:
			out.append(p)
	return out

func _apply_snapshot(snap: Dictionary) -> void:
	for b in snap:
		var s: Array = snap[b]
		_skel.set_bone_pose_position(b, s[0])
		_skel.set_bone_pose_rotation(b, s[1])
		_skel.set_bone_pose_scale(b, s[2])

# The right hand's own frame, in the skeleton's space: the middle knuckle is 0, x towards the thumb, y out of the palm, z along the fingers.
func right_frame() -> Transform3D:
	var at := func(bone: String) -> Vector3: return _skel.get_bone_global_pose(_skel.find_bone(bone)).origin
	var knuckle: Vector3 = at.call("f_middle.01.R")
	var ahead := (knuckle - (at.call("hand.R") as Vector3)).normalized()
	var thumb: Vector3 = ((at.call("f_index.01.R") - at.call("f_pinky.01.R")) as Vector3).slide(ahead).normalized()
	return Transform3D(Basis(thumb, thumb.cross(ahead), ahead), knuckle)

## The fingers closed by a grip (data/player.json HANDS.torchHand): from the pack's straight hand, degrees per joint. Returns the pose.
func close_fist(grip: Dictionary) -> Dictionary:
	var snap := {}
	for b in _pose.get("right_bones"):
		snap[b] = [_skel.get_bone_pose_position(b), _skel.get_bone_pose_rotation(b), _skel.get_bone_pose_scale(b)]
	var bend := func(bone: String, turn: Quaternion) -> void:
		var b := _skel.find_bone(bone)
		var rest := _skel.get_bone_rest(b)
		snap[b] = [rest.origin, rest.basis.get_rotation_quaternion() * turn, rest.basis.get_scale()]
	for j in 3:
		for f in 4:
			bend.call("f_%s.0%d.R" % [["index", "middle", "ring", "pinky"][f], j + 1], Quaternion(Vector3.RIGHT, deg_to_rad(grip["fingers"][f][j])))
		var t: Array = grip["thumb"][j]
		bend.call("thumb.0%d.R" % (j + 1), Quaternion.from_euler(Vector3(t[0], t[1], t[2]) * PI / 180.0))
	_apply_snapshot(snap)
	return snap

# Close the frozen arm's fist round the torch, then turn and move the whole arm as one piece (FIST, TORCH_AIM, FOREARM_FROM).
func _capture() -> void:
	_captured = true
	var grip: Dictionary = GameData.load_data("player")["HANDS"]["torchHand"]
	var snap := close_fist(grip)
	var P := func(n: String) -> Vector3:
		return _skel.get_bone_global_pose(_skel.find_bone(n)).origin
	var frame := right_frame()
	var c := frame * Vector3(grip["at"][0], grip["at"][1], grip["at"][2])
	var d := (frame.basis * Vector3(grip["along"][0], grip["along"][1], grip["along"][2])).normalized()
	var rb := Basis(Vector3.UP, PI)
	var want := (rb.inverse() * TORCH_AIM.normalized()).normalized()
	# Turn the whole arm (rigid, from the shoulder, which is off screen): the lens along TORCH_AIM, then round the torch until the forearm
	# comes from FOREARM_FROM, and move it so that the fist is at FIST. The model itself stays: the push clip uses its other arm.
	var fore: Vector3 = (P.call("forearm.R") - P.call("hand.R")).normalized()
	var q := Quaternion(d, want)
	var from := rb.inverse() * FOREARM_FROM
	q = Quaternion(want, (q * fore).slide(want).signed_angle_to(from.slide(want), want)) * q
	var cam := _skel.get_bone_global_pose(_cam_bone).origin
	var turn := Transform3D(Basis(q), cam + rb.inverse() * (FIST - OFFSET) - q * c)
	var top := _skel.find_bone("shoulder.R")
	var local := _skel.get_bone_global_pose(_skel.get_bone_parent(top)).affine_inverse() * turn * _skel.get_bone_global_pose(top)
	snap[top] = [local.origin, local.basis.get_rotation_quaternion(), snap[top][2]]
	_pose.set("snapshot", snap)
	_apply_snapshot(snap)
	c = turn * c
	d = q * d
	# Torch frame in skeleton space: lens (-z of the torch) along d (its switch then lies by the thumb); the Grip marker at c.
	var z := -d
	var x := Vector3.UP.cross(z).normalized()
	var body_skel := Transform3D(Basis(x, z.cross(x).normalized(), z), c) * Transform3D(Basis.IDENTITY, -_torch.call("grip_position") as Vector3)
	_socket.transform = _skel.get_bone_global_pose(_hand_bone).affine_inverse() * body_skel
	_torch_axis = [c, d, TorchMesh.R]
	_torch.global_transform = _socket.global_transform
	_torch.call("light", _torch_on)
	_set_layers(_torch, HANDS_LAYER, false)
	_torch.visible = true

func _place(_delta: float) -> void:
	var rb := Basis(Vector3.UP, PI)
	var cam := _skel.get_bone_global_pose(_cam_bone).origin
	var ease_s := _slide * _slide * (3.0 - 2.0 * _slide)
	var wobble := Transform3D(Basis(Vector3.UP, deg_to_rad(shake.x)) * Basis(Vector3.RIGHT, deg_to_rad(shake.y)), Vector3.ZERO)   # about the eyes
	var still := Transform3D(rb, OFFSET - rb * cam)
	var moved := sway.move(FIST)
	_model.transform = wobble * Transform3D(Basis.IDENTITY, Vector3(0.0, -SLIDE_DOWN * ease_s, 0.0)) * moved * still
	_spill.position = moved * FIST + SPILL_AT
	# The arm that pushes a door is in the same model: it stays with the pack's clip, whatever the torch hand does.
	var to_model := _model.global_transform.affine_inverse() * _skel.global_transform
	_pose.set("left_fix", to_model.affine_inverse() * _model.transform.affine_inverse() * wobble * still * to_model)
	if _captured:
		_torch.global_transform = _socket.global_transform
		if _beam != null and is_visible_in_tree():   # player.gd has put it where the lens was a frame ago
			var lens: Vector3 = (_beam.get_parent() as Node3D).to_local(lens_position())
			_beam.position = Vector3(lens.x, lens.y, 0.0)
