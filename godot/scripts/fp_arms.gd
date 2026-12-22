# First-person arms from the CC0 pack "PSX First Person Arms" by Drillimpact (props/fp_arms/, see CREDITS.txt there), with OUR diffuse
# (props/fp_arms/arms_grimy.png, made by tools/make_arms_texture.gd on the pack's UVs). Same interface as fp_hand.gd (our own built-from-code
# hands, kept as a fallback: player.gd flag USE_PACK_ARMS).
#   - The pack's rig is used as authored: the "camera" bone is placed at our eyes, the model is turned to face -Z, and its clips drive it.
#   - RIGHT hand: the pack's "guard_idle" fist, frozen; the whole arm is turned a little about the shoulder so the torch points forward.
#     The torch is its OWN object (scenes/torch.tscn, scripts/torch.gd): it is held through a BoneAttachment3D on the hand bone,
#     with its Grip marker lined up with the middle of the curled fingers (the fist closes round the barrel).
#   - LEFT hand: hidden, except while the pack's "push_L" clip pushes a door.
# Drawn by player.gd on its own render layer with its own camera (no wall clipping). Local axes: x right, y up, -z forward, eyes at the origin.
extends Node3D

const MODEL := "res://props/fp_arms/arms_rig.glb"
const TEXTURE := "res://props/fp_arms/arms_grimy.png"
const TORCH_SCENE := preload("res://scenes/torch.tscn")
const ThrowHand := preload("res://scripts/fp_throw_hand.gd")
const PoseScript := preload("res://scripts/fp_arms_pose.gd")
const SackItems := preload("res://scripts/bag_sack_items.gd")
const Rag := preload("res://scripts/fp_rag.gd")
const MEDICINE_AT := Vector3(-0.07, -0.13, -0.36)  # in view: lower middle, a little left of the torch hand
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
const MIN_HOLE_RADIUS := 0.015    # a fist hole smaller than this cannot hold a believable torch: the fingers are curled open
const OPEN_TO_RADIUS := 0.0165    # ... until the hole is about this wide (a slim torch: ~2.6 cm barrel), at most MAX_OPEN degrees
const MAX_OPEN := 30.0
const THUMB_LEAN := 0.3           # the axis leans toward the base of the thumb (so the thumb can reach the top of the barrel)
const MAX_AXIS_DRIFT := 0.03     # the fitted axis may move at most this far from the middle of the curled fingers (it must stay IN the fist)
const HANDS_LAYER := 1 << 19      # render layer 20: only the hands camera sees the held torch (same value as player.gd)

var _model: Node3D
var _skel: Skeleton3D
var _ap: AnimationPlayer
var _pose: SkeletonModifier3D
var _att: BoneAttachment3D
var _socket: Marker3D                     # on the hand bone: where the torch's Grip marker goes (the palm)
var _torch: Node3D
var _throw_hand: ThrowHand                # the free hand with the sausage (#324)
var print_fit := false             # true: print what the fist measurement found (tools, tests)
var _hand_bone := -1
var _cam_bone := -1
var _captured := false
var _frame := 0
var _torch_on := true
var _slide := 0.0
var _push_left := 0.0
var _walk_amt := 0.0
var _pull := 0.0
var _walk_phase := 0.0
var _time := 0.0
var _health: Node = null                   # the player's: hurt arms tremble (#766)
var _beam: Node3D = null                  # the player's torch light trembles with the hand
var _shake_amp := 0.0                     # degrees, eased
var _shake_t := 0.0
var shake := Vector2.ZERO                 # what is applied now, degrees (x yaw, y pitch)
var _medicine: MeshInstance3D = null      # what you are applying (#771)
var _medicine_id := ""
var _medicine_age := 0.0
var _rag: Rag = null                      # wound round the hand while the arms are hurt (#773)
var _torch_axis := []                     # [point, direction, barrel radius] in the skeleton's space, from the fist measurement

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
	_throw_hand = ThrowHand.new()
	add_child(_throw_hand)
	_throw_hand.build(MODEL, mat, HANDS_LAYER)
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
	_pose.set("hide_left", _throw_hand.busy())   # never two left hands
	_ap.play(PUSH_CLIP)
	return an.length * 0.5

func lens_position() -> Vector3:
	return _torch.lens_position()

## Wall pull-back (player.gd casts a sphere ahead): 0 = free, 1 = wall touching (arms slide back and tilt up).
func set_pullback(amount: float) -> void:
	_pull = amount

func set_walk(amount: float, phase: float) -> void:
	_walk_amt = amount
	_walk_phase = phase

## Shows the medicine `id` being wound on ("" = put away). The same model as in the bag (bag_sack_items.gd).
func hold_medicine(id: String) -> void:
	if _medicine != null:
		_medicine.queue_free()
		_medicine = null
	if id == "":
		return
	_medicine_id = id
	_medicine_age = 0.0
	_medicine = _medicine_model(id)
	add_child(_medicine)

func _medicine_model(id: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "Medicine"
	m.mesh = SackItems.mesh_of(id)
	m.material_override = SackItems.material()
	m.layers = HANDS_LAYER
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = MEDICINE_AT
	return m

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
	if _medicine != null and _medicine_id == "splint":  # long slats: held along the leg, worked a little as the rag is tied
		var tie := sin(_time * 4.0) * 0.012
		_medicine.transform = Transform3D(Basis(Vector3.RIGHT, 0.45) * Basis(Vector3.UP, 1.15) * Basis(Vector3.RIGHT, tie * 6.0), MEDICINE_AT + Vector3(0.02, tie - 0.03, -0.06))
	elif _medicine != null and _medicine_id == "vodka":  # held up, then tipped neck first towards your mouth
		_medicine_age += delta
		var up := smoothstep(0.2, 1.3, _medicine_age)
		_medicine.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + up * 1.2), MEDICINE_AT + Vector3(0.04, -0.02 + up * 0.07, up * 0.03))
	elif _medicine != null:  # turned over and over, as if being wound round
		var wind := Vector3(cos(_time * 5.0), sin(_time * 5.0), 0.0) * 0.018
		_medicine.transform = Transform3D(Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, _time * 5.0), MEDICINE_AT + wind)
	if not _captured and _frame >= 2:
		_capture()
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
		_beam.rotation = Vector3(deg_to_rad(shake.y), deg_to_rad(shake.x), 0.0)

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

# Smallest distance from the axis (point c, direction d) to any vertex whose position along the axis is within [lo, hi] of c.
# The axis must really be INSIDE the closed fist: the vertices around it (within 4.5 cm) must surround it, no empty angle wider than
# 150 degrees. Otherwise (the axis slid out of the fist, or the window is empty) the clearance is 0.
func _clearance(verts: PackedVector3Array, c: Vector3, d: Vector3, lo: float, hi: float) -> float:
	var best := 1e9
	var n := 0
	var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := d.cross(e1)
	var angles: Array[float] = []
	for v in verts:
		var u := v - c
		var t := u.dot(d)
		if t < lo or t > hi:
			continue
		n += 1
		var r := (u - d * t).length()
		if r < best:
			best = r
		if r < 0.045:
			angles.append(atan2(u.dot(e2), u.dot(e1)))
	if n < 40 or angles.size() < 12:
		return 0.0
	angles.sort()
	var gap := angles[0] + TAU - angles[angles.size() - 1]
	for i in angles.size() - 1:
		gap = maxf(gap, angles[i + 1] - angles[i])
	return best if gap <= deg_to_rad(150.0) else 0.0

func _count_inside(verts: PackedVector3Array, c: Vector3, d: Vector3, r: float, lo: float, hi: float) -> int:
	var n := 0
	for v in verts:
		var u := v - c
		var t := u.dot(d)
		if t >= lo and t <= hi and (u - d * t).length() < r:
			n += 1
	return n

# The widest cylinder axis that fits inside the closed fist: hill climbing on (centre, direction) to maximise the clearance.
func _fit_hole(verts: PackedVector3Array, c0: Vector3, d0: Vector3, lo: float, hi: float, lean_to := Vector3.ZERO, lean := 0.0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 385
	var best_c := c0
	var best_d := d0.normalized()
	var best_r := _clearance(verts, best_c, best_d, lo, hi)
	var best_score := best_r - lean * best_c.distance_to(lean_to)
	for it in 900:
		var f := 1.0 - 0.95 * float(it) / 900.0
		var c := best_c + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.006 * f
		if c.distance_to(c0) > MAX_AXIS_DRIFT:
			continue
		var d := (best_d + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.12 * f).normalized()
		var r := _clearance(verts, c, d, lo, hi)
		var sc := r - lean * c.distance_to(lean_to)
		if r > 0.0 and sc > best_score:
			best_score = sc
			best_r = r
			best_c = c
			best_d = d
	return [best_c, best_d, best_r]

func _apply_snapshot(snap: Dictionary) -> void:
	for b in snap:
		var s: Array = snap[b]
		_skel.set_bone_pose_position(b, s[0])
		_skel.set_bone_pose_rotation(b, s[1])
		_skel.set_bone_pose_scale(b, s[2])

# Take the frozen right-arm pose from the clip, MEASURE the fist, size the torch to it, turn the arm so the torch points forward.
#  1. the widest cylinder that fits inside the closed fist (touching the inner finger and palm surfaces): axis and radius;
#  2. if the hole is too small for a believable torch, curl the four fingers open (one bone axis, the same amount for all) until it fits;
#  3. torch barrel radius = fitted radius - 2 mm, torch axis = the fitted axis, Grip marker at the fitted centre (the socket);
#  4. turn the whole arm about the shoulder so that axis points forward; count the hand vertices inside the barrel (must be 0).
func _capture() -> void:
	_captured = true
	var snap := {}
	for b in _pose.get("right_bones"):
		snap[b] = [_skel.get_bone_pose_position(b), _skel.get_bone_pose_rotation(b), _skel.get_bone_pose_scale(b)]
	var P := func(n: String) -> Vector3:
		return _skel.get_bone_global_pose(_skel.find_bone(n)).origin
	var across: Vector3 = (P.call("f_index.01.R") - P.call("f_pinky.01.R")).normalized()
	var centre: Vector3 = (P.call("f_middle.01.R") + P.call("f_middle.02.R") + P.call("f_middle.03.R")) / 3.0
	var lens_dir := -across                          # the lens toward the pinky side (the model faces +Z, we turn it by 180 degrees)
	var tail_lens := Vector2(-0.075, 0.185)           # the torch spans this far behind / ahead of the Grip along its axis
	_apply_snapshot(snap)
	var verts := _hand_vertices()
	var thumb_base: Vector3 = P.call("thumb.01.R")
	var fit := _fit_hole(verts, centre, lens_dir, tail_lens.x, tail_lens.y, thumb_base, THUMB_LEAN)
	_log(["FIT clip fist: hole radius ", snappedf(float(fit[2]) * 1000.0, 0.1), " mm"])
	# Too small for a torch? Curl the fingers open: one curl axis for all four fingers, the same amount.
	var opened := 0.0
	if float(fit[2]) < MIN_HOLE_RADIUS:
		var curl_axis: Vector3 = _curl_axis()[0]
		var fingers: Array[int] = []
		for f in ["index", "middle", "ring", "pinky"]:
			for j in ["01", "02", "03"]:
				fingers.append(_skel.find_bone("f_%s.%s.R" % [f, j]))
		var base := snap.duplicate(true)
		while float(fit[2]) < OPEN_TO_RADIUS and opened < MAX_OPEN:
			opened += 3.0
			for b in fingers:
				var s0: Array = base[b]
				snap[b] = [s0[0], (s0[1] as Quaternion) * Quaternion(curl_axis, deg_to_rad(opened)), s0[2]]
			_apply_snapshot(snap)
			verts = _hand_vertices()
			fit = _fit_hole(verts, fit[0], fit[1], tail_lens.x, tail_lens.y, thumb_base, THUMB_LEAN)
		_log(["FIT opened the fingers by ", opened, " degrees about ", curl_axis, " -> hole radius ", snappedf(float(fit[2]) * 1000.0, 0.1), " mm"])
	var c: Vector3 = fit[0]
	var d: Vector3 = fit[1]
	if d.dot(lens_dir) < 0.0:
		d = -d
	var radius := minf(float(fit[2]) - 0.002, 0.03)
	var rb := Basis(Vector3.UP, PI)
	var want := (rb.inverse() * TORCH_AIM.normalized()).normalized()
	# Roll the forearm about its own axis (pronation / supination, the arm stays attached and natural) until, with the torch pointing
	# forward, the THUMB lies on top of the barrel and the fingers go under it (like the reference photo of a hammer-fist torch grip).
	var forearm := _skel.find_bone("forearm.R")
	var twist_axis := _skel.get_bone_rest(_hand_bone).origin.normalized()
	var pivot0: Vector3 = _skel.get_bone_global_pose(_skel.find_bone("upper_arm.R")).origin
	_apply_snapshot(snap)
	var hand0 := _skel.get_bone_global_pose(_hand_bone)
	var best_phi := 0.0
	var best_score := -1e9
	for step in range(-15, 16):
		var phi := step * 10.0
		var snap_t := snap.duplicate(true)
		snap_t[forearm] = [snap[forearm][0], (snap[forearm][1] as Quaternion) * Quaternion(twist_axis, deg_to_rad(phi)), snap[forearm][2]]
		_apply_snapshot(snap_t)
		var tt := _skel.get_bone_global_pose(_hand_bone) * hand0.affine_inverse()
		var d1 := (tt.basis * d).normalized()
		var qq := Quaternion(d1, want)
		var turn_t := Transform3D(Basis(qq), pivot0 - Basis(qq) * pivot0)
		var cc := turn_t * (tt * c)
		var dd := qq * d1
		var thumb_p_unused := turn_t * _skel.get_bone_global_pose(_skel.find_bone("thumb.03.R")).origin - cc
		var mid_p := turn_t * _skel.get_bone_global_pose(_skel.find_bone("f_middle.03.R")).origin - cc
		var idx_p := turn_t * _skel.get_bone_global_pose(_skel.find_bone("f_index.01.R")).origin - cc
		mid_p -= dd * mid_p.dot(dd)
		idx_p -= dd * idx_p.dot(dd)
		# The model stays upright (+Y up, and its +X is the VIEW's left): fingertips under the barrel, knuckles to the right of it,
		# a small preference for less twist. (The thumb is placed on top afterwards, by bone rotations.)
		var score := -mid_p.normalized().y - 0.5 * idx_p.normalized().x - 0.3 * absf(phi) / 150.0
		if score > best_score:
			best_score = score
			best_phi = phi
	snap[forearm] = [snap[forearm][0], (snap[forearm][1] as Quaternion) * Quaternion(twist_axis, deg_to_rad(best_phi)), snap[forearm][2]]
	_apply_snapshot(snap)
	var roll_t := _skel.get_bone_global_pose(_hand_bone) * hand0.affine_inverse()
	c = roll_t * c
	d = (roll_t.basis * d).normalized()
	_log(["FIT forearm rolled by ", best_phi, " degrees (thumb up, fingers under)"])
	# Turn the whole arm about the shoulder joint (off screen) by the shortest rotation that makes the axis point where we want.
	var q := Quaternion(d, want)
	var upper := _skel.find_bone("upper_arm.R")
	var pivot: Vector3 = _skel.get_bone_global_pose(upper).origin
	var upper_g := _skel.get_bone_global_pose(upper).basis.orthonormalized()
	var parent_g := _skel.get_bone_global_pose(_skel.get_bone_parent(upper)).basis.orthonormalized()
	snap[upper] = [snap[upper][0], (parent_g.inverse() * Basis(q) * upper_g).get_rotation_quaternion(), snap[upper][2]]
	_pose.set("snapshot", snap)
	var turn := Transform3D(Basis(q), pivot - Basis(q) * pivot)
	var hand_g := turn * _skel.get_bone_global_pose(_hand_bone)
	c = turn * c
	d = q * d
	# The torch, at the measured radius; its tail and lens extents along the axis decide which vertices count.
	_torch.call("set_barrel_radius", radius)
	var ext: Vector2 = _torch.call("extent_from_grip")
	# Check: pose the skeleton as the modifier will, and count the hand vertices inside the barrel cylinder. Must be 0.
	_apply_snapshot(snap)
	var final_verts := _hand_vertices()
	var inside := _count_inside(final_verts, c, d, radius, ext.x, ext.y)
	var tries := 0
	while inside > 0 and tries < 10:
		radius -= 0.001
		tries += 1
		_torch.call("set_barrel_radius", radius)
		ext = _torch.call("extent_from_grip")
		inside = _count_inside(final_verts, c, d, radius, ext.x, ext.y)
	var thumb_gap_unused := _place_thumb(snap, c, d, radius, ext.x, ext.y)
	_pose.set("snapshot", snap)
	_apply_snapshot(snap)
	final_verts = _hand_vertices()
	inside = _count_inside(final_verts, c, d, radius, ext.x, ext.y)
	var thumb_gap := _min_dist(_hand_vertices(true), c, d, ext.x, ext.y) - radius
	for nm in ["thumb.03.R", "f_middle.03.R", "f_index.01.R", "f_pinky.01.R", "hand.R"]:
		var pv: Vector3 = _skel.get_bone_global_pose(_skel.find_bone(nm)).origin - c
		pv -= d * pv.dot(d)
		_log(["FIT dir around the torch (view space x right, y up) ", nm, " ", snappedf((rb * pv.normalized()).x, 0.01), " ", snappedf((rb * pv.normalized()).y, 0.01)])
	_log(["FIT thumb placed on top of the barrel, gap thumb surface to barrel ", snappedf(thumb_gap * 1000.0, 0.1), " mm"])
	_log(["FIT torch barrel radius ", snappedf(radius * 1000.0, 0.1), " mm (hole ", snappedf(float(fit[2]) * 1000.0, 0.1), " mm), axis ", d,
		", hand vertices inside the barrel: ", inside, " of ", final_verts.size()])
	# Torch frame in skeleton space: lens (-z of the torch) along d; the Grip marker (on the torch's z axis) at the fitted centre.
	var z := -d
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x).normalized()
	var body_skel := Transform3D(Basis(x, y, z), c) * Transform3D(Basis.IDENTITY, -_torch.call("grip_position") as Vector3)
	_socket.transform = hand_g.affine_inverse() * body_skel
	_torch_axis = [c, d, radius]
	_torch.global_transform = _socket.global_transform
	_set_layers(_torch, HANDS_LAYER, false)
	_torch.visible = true

func _log(parts: Array) -> void:
	if print_fit:
		print("".join(parts.map(func(x): return str(x))))

func _min_dist(verts: PackedVector3Array, c: Vector3, d: Vector3, lo: float, hi: float) -> float:
	var best := 1e9
	for v in verts:
		var u := v - c
		var t := u.dot(d)
		if t >= lo and t <= hi:
			best = minf(best, (u - d * t).length())
	return best

# Put the thumb ON TOP of the barrel, lying along it toward the lens, the pad resting on the barrel (the pack's fist has it tucked over the
# fingers). Hill-climb on small rotations of the three thumb bones (within +-75 degrees each) so that the thumb's joints reach points above
# the barrel, never letting a hand vertex get inside the barrel. Returns the final gap between the thumb surface and the barrel.
func _place_thumb(snap: Dictionary, c: Vector3, d: Vector3, radius: float, lo: float, hi: float) -> float:
	var thumb: Array[int] = [_skel.find_bone("thumb.01.R"), _skel.find_bone("thumb.02.R"), _skel.find_bone("thumb.03.R")]
	var up := (Vector3.UP - d * Vector3.UP.dot(d)).normalized()
	var thumb_r := 0.0105
	var above := c + up * (radius + thumb_r)
	var targets: Array[Vector3] = [above + d * 0.012, above + d * 0.035]     # the middle joint and the pad (tip) of the thumb
	var base: Array[Quaternion] = []
	for b in thumb:
		base.append(snap[b][1])
	var off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var rng := RandomNumberGenerator.new()
	rng.seed = 385
	var cost_of := func(o: Array[Vector3]) -> float:
		var trial := snap.duplicate(true)
		for i in 3:
			trial[thumb[i]] = [snap[thumb[i]][0], base[i] * Quaternion.from_euler(o[i]), snap[thumb[i]][2]]
		_apply_snapshot(trial)
		var p2 := _skel.get_bone_global_pose(thumb[1]).origin
		var p3 := _skel.get_bone_global_pose(thumb[2]).origin
		var tip := p3 + (p3 - p2).normalized() * 0.022      # the thumb tip is about 2 cm beyond the last joint
		var cost := 0.5 * p3.distance_to(targets[0]) + tip.distance_to(targets[1])
		var along := (p3 - p2).normalized()
		cost += 0.04 * (1.0 - along.dot(d))
		var inside := _count_inside(_hand_vertices(), c, d, radius, lo, hi)
		cost += 0.02 * float(inside)
		return cost
	var best: float = cost_of.call(off)
	_log(["THUMB base ", _skel.get_bone_global_pose(thumb[0]).origin, " j2 ", _skel.get_bone_global_pose(thumb[1]).origin, " j3 ", _skel.get_bone_global_pose(thumb[2]).origin, " targets ", targets, " start cost ", best, " c ", c, " d ", d])
	for it in 900:
		var f := 1.0 - 0.9 * float(it) / 900.0
		var i := rng.randi_range(0, 2)
		var trial_off := off.duplicate()
		var e: Vector3 = trial_off[i]
		e += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.18 * f
		e = Vector3(clampf(e.x, -1.6, 1.6), clampf(e.y, -1.6, 1.6), clampf(e.z, -1.6, 1.6))
		trial_off[i] = e
		var cst: float = cost_of.call(trial_off)
		if cst < best:
			best = cst
			off = trial_off
	for i in 3:
		snap[thumb[i]] = [snap[thumb[i]][0], base[i] * Quaternion.from_euler(off[i]), snap[thumb[i]][2]]
	_apply_snapshot(snap)
	_log(["THUMB end cost ", best, " offsets ", off, " j2 ", _skel.get_bone_global_pose(thumb[1]).origin, " j3 ", _skel.get_bone_global_pose(thumb[2]).origin])
	return _min_dist(_hand_vertices(true), c, d, lo, hi) - radius

# Which local axis curls the finger bones, and the sign that closes them: the one that moves the tip of the middle finger the most.
func _curl_axis() -> Array:
	var bone := _skel.find_bone("f_middle.02.R")
	var tip := _skel.find_bone("f_middle.03.R")
	var rest := _skel.get_bone_pose_rotation(bone)
	var before := _skel.get_bone_global_pose(tip).origin
	var best: Array = [Vector3.RIGHT, 0.0]
	for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		_skel.set_bone_pose_rotation(bone, rest * Quaternion(axis, deg_to_rad(10.0)))
		var moved := _skel.get_bone_global_pose(tip).origin.distance_to(before)
		if moved > float(best[1]):
			best = [axis, moved]
	_skel.set_bone_pose_rotation(bone, rest)
	# Sign: opening moves the tip away from the palm (the knuckle bone of the same finger's palm side), checked by distance.
	var palm := _skel.get_bone_global_pose(_skel.find_bone("palm.02.R")).origin
	var d0 := before.distance_to(palm)
	_skel.set_bone_pose_rotation(bone, rest * Quaternion(best[0], deg_to_rad(10.0)))
	var d1 := _skel.get_bone_global_pose(tip).origin.distance_to(palm)
	_skel.set_bone_pose_rotation(bone, rest)
	var axis_v: Vector3 = best[0]
	return [(axis_v if d1 > d0 else -axis_v)]

func _place(_delta: float) -> void:
	var rb := Basis(Vector3.UP, PI)
	var cam := _skel.get_bone_global_pose(_cam_bone).origin
	var sway := Vector3(sin(_walk_phase) * 0.006, absf(sin(_walk_phase * 2.0)) * -0.006, 0.0) * _walk_amt
	sway += Vector3(sin(_time * 0.9) * 0.0012, sin(_time * 1.6) * 0.0016, 0.0)
	var ease_s := _slide * _slide * (3.0 - 2.0 * _slide)
	var w: Dictionary = (load("res://scripts/game_data.gd") as GDScript).load_data("player")["HANDS"]
	var back := float(w.get("armsWallBack", 0.25)) * _pull
	var off := OFFSET + sway + Vector3(0.0, -SLIDE_DOWN * ease_s - 0.4 * back, back)
	var tilt := deg_to_rad(float(w.get("armsWallTilt", 35.0))) * _pull
	rb = Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, -tilt * 0.4) * rb
	var wobble := Basis(Vector3.UP, deg_to_rad(shake.x)) * Basis(Vector3.RIGHT, deg_to_rad(shake.y))   # about the eyes
	_model.transform = Transform3D(wobble, Vector3.ZERO) * Transform3D(rb, off - rb * cam)
	if _captured:
		_torch.global_transform = _socket.global_transform
