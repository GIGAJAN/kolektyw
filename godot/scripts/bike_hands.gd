# Both hands on the bar while you ride the folding bike, and the torch strapped to the bar (#1181).
# The walking arms (fp_arms.gd) are drawn by their own camera with its own lens, so they cannot be lined up with a thing
# in the world. In the saddle they are hidden, and these arms stand in the WORLD instead: a child of the bike's model,
# drawn by the main camera, so they lean, turn and glide between ticks with the bike for free.
#   - The fists are the walking rig's own right hand (props/fp_arms/arms_rig.glb with our arms_grimy.png), closed by the
#     same grip as round the torch (data/player.json HANDS.torchHand: the bar's grips are as thick as the torch), skinned
#     once into a still mesh and laid on each grip, thumbs towards the stem; the left one is its mirror image.
#     They and the torch stand on "Front", which copies the turn of the bike's bar (bike_front.gd) on every drawn frame.
#   - The sleeves are the walking rig's cloth (the same block of the same picture): from a shoulder point that stays
#     with the rider, over an elbow that hangs below and outside the line to the fist, to the wrist that moves with
#     the bar. Their rings are laid out again whenever the bar has turned (352 points; `sleeve_usec` = what it cost).
#     Cloth, not pipe: folds bunched inside the elbow and at the cuff, creases along the forearm, a seam underneath,
#     darker with dirt towards the cuff, the elbow and in the folds (vertex colours over the picture). Past the
#     shoulder point the cloth goes on as the jacket's shoulder, down and back to the body, and closes there: looking
#     back over the shoulder you see your own shoulder, never the open end of a tube.
#   - The torch (scenes/torch.tscn, the very object you hold when walking) lies across the bar beside the stem, lens
#     forward; its strap of inner tube and wire is part of the bike add-ons' picture (bike_hitch_art.gd). The player's
#     own light is moved to its lens every frame, so it shines where the BAR points; stealth reads the same node as ever.
# Built in the bike's space: +X forward, y up, +Z the rider's right. ride_bike.gd calls put_on() and take_off().
# Test: test/bike_hands_test.gd.
extends Node3D

const Bike := preload("res://scripts/folding_bike.gd")
const HitchArt := preload("res://scripts/bike_hitch_art.gd")
const Sleeve := preload("res://scripts/fp_sleeve.gd")
const GameData := preload("res://scripts/game_data.gd")
const MODEL := "res://props/fp_arms/arms_rig.glb"
const TEXTURE := "res://props/fp_arms/arms_grimy.png"
const TORCH_SCENE := preload("res://scenes/torch.tscn")
const TorchMesh := preload("res://scripts/fp_torch_mesh.gd")

# The grips of the bar as folding_bike.gd _bar builds them: [inner end, outer end]. The left one has slid half off.
const GRIP_R := [Vector3(0.216, 1.0225, 0.229), Vector3(0.13, 1.02, 0.27)]
const GRIP_L := [Vector3(0.204648, 1.02145, -0.234412), Vector3(0.1214, 1.01375, -0.2741)]
const FIST_ELBOW := Vector3(-0.24, 0.90, 0.17) # the fist is turned round its grip until the wrist looks this way (right side)
const STUMP := 0.075                           # metres of bare wrist kept under the cuff
const SIDES := 10
# The sleeve's rings from the closed bottom of the cuff's mouth to the shoulder:
# [0 = forearm / 1 = upper arm, how far along it, radius, how much the inside of the bend is pinched (-) or bunched (+), dirt 0..1]
const RINGS := [[0, 0.06, 0.022, 0.0, 0.9], [0, 0.0, 0.048, 0.0, 0.75], [0, 0.07, 0.037, 0.0, 0.85], [0, 0.14, 0.049, 0.0, 0.4],
	[0, 0.32, 0.038, 0.0, 0.7], [0, 0.48, 0.049, 0.0, 0.2], [0, 0.64, 0.039, 0.0, 0.65], [0, 0.84, 0.053, 0.25, 0.3],
	[0, 1.0, 0.042, -0.38, 0.9], [1, 0.11, 0.054, 0.30, 0.45], [1, 0.23, 0.043, -0.24, 0.75], [1, 0.60, 0.053, 0.0, 0.15], [1, 1.0, 0.056, 0.0, 0.3],
	# 2 = the jacket's shoulder: from the shoulder point down and back to the body, where it closes (the last ring is a point)
	[2, 0.28, 0.072, 0.0, 0.25], [2, 0.68, 0.078, 0.0, 0.4], [2, 1.0, 0.0, 0.0, 0.6]]
const SEAM := 7                                # the column of points the seam runs along (underneath)
const ARMS_LAYER := 1 << 17                    # render layer 18, as well as the world's: only the fill light below looks for it
# Where the shoulders and elbows are, where the torch lies and the weak light on the arms: data/bike.json HANDS.
const SEED := 1181

static var _cache := {}

var sleeve_usec := 0         # what the last laying-out of the sleeves cost, microseconds
var _player: Node3D
var _light: SpotLight3D      # the player's own torch light, borrowed while riding
var _torch: Node3D
var _front: Node3D           # turns with the bar: the fists and the torch
var _sleeves: ArrayMesh
var _arrays := []
var _shoulders := []         # [right, left], bike space
var _torsos := []            # where each shoulder of the jacket ends, closed
var _hang := Vector2.ZERO    # the elbow: metres down, metres out
var _elbows := [Vector3.ZERO, Vector3.ZERO]
var _wrists := [Vector3.ZERO, Vector3.ZERO]
var _wobble := PackedFloat32Array()
var _laid := Transform3D(Basis.IDENTITY, Vector3(INF, 0, 0))
var _lit := false

# ---- what ride_bike.gd calls ----

# Getting on: the walking arms go, these come. `bike_model` is the model that leans (ride_bike.gd `look`).
static func put_on(bike_model: Node3D, player: Node3D, cfg: Dictionary) -> Node3D:
	var hands: Node3D = (load("res://scripts/bike_hands.gd") as GDScript).new()
	hands.name = "BikeHands"
	hands.call("_build", player, cfg)
	bike_model.add_child(hands)
	return hands

# Getting off: the torch is back in the hand, the walking arms are back.
func take_off() -> void:
	if is_instance_valid(_light):
		_light.rotation = Vector3.ZERO   # player.gd and fp_arms.gd place it from the next frame on
	if is_instance_valid(_player) and _player.has_method("show_arms"):
		_player.call("show_arms", true)
	HitchArt.strap(get_parent() as Node3D, false)
	get_parent().remove_child(self)
	queue_free()

func _build(player: Node3D, cfg: Dictionary) -> void:
	_player = player
	if player.has_method("show_arms"):
		player.call("show_arms", false)
	var eye := Vector3(-float(cfg["seatBackM"]), float(cfg["eyeHeight"]), 0.0)
	var own: Dictionary = data()
	var shoulder := _v3(own["shoulder"])
	var torso := _v3(own["torso"])
	_shoulders = [eye + shoulder, eye + shoulder * Vector3(1, 1, -1)]
	_torsos = [_shoulders[0] + torso, _shoulders[1] + torso * Vector3(1, 1, -1)]
	_hang = Vector2(float(own["elbowDown"]), float(own["elbowOut"]))
	_front = Node3D.new()
	_front.name = "Front"
	add_child(_front)
	var fists := MeshInstance3D.new()
	fists.name = "Fists"
	fists.mesh = fists_mesh()
	fists.material_override = _material(false)
	fists.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fists.layers |= ARMS_LAYER
	_front.add_child(fists)
	var sleeves := MeshInstance3D.new()
	sleeves.name = "Sleeves"
	_sleeves = ArrayMesh.new()
	sleeves.mesh = _sleeves
	sleeves.material_override = _material(true)
	sleeves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sleeves.layers |= ARMS_LAYER
	sleeves.extra_cull_margin = 0.5   # its box is not kept up to date as the bar turns
	add_child(sleeves)
	_still_arrays()
	_torch = TORCH_SCENE.instantiate() as Node3D
	_torch.name = "BarTorch"
	_torch.transform = torch_frame()
	_front.add_child(_torch)
	# The night is dark and the torch looks away from you: without this the arms are two black shapes. It touches the
	# arms and the torch only, never the world.
	var fill := OmniLight3D.new()
	fill.name = "Fill"
	fill.light_color = Palette.TORCH_BULB
	fill.light_energy = float(own["fillEnergy"])
	fill.omni_range = float(own["fillRangeM"])
	fill.light_specular = 0.0
	fill.light_cull_mask = ARMS_LAYER
	fill.position = _v3(own["fillAt"])
	add_child(fill)
	_light = player.get_node_or_null("Head/Camera3D/Flashlight") as SpotLight3D
	process_priority = 10   # after player.gd and fp_arms.gd have put the light where a hand would hold it, and after the bar has turned

func _ready() -> void:
	for part: MeshInstance3D in _torch.find_children("*", "MeshInstance3D", true, false):
		part.layers |= ARMS_LAYER
	HitchArt.strap(get_parent() as Node3D, true)
	_lit = not _light.visible if is_instance_valid(_light) else false
	follow()

func _process(_delta: float) -> void:
	follow()

# The fists and the torch go where the bar is now, the sleeves after them, the light into the torch's glass.
func follow() -> void:
	var bar := get_parent().get_node_or_null("Look/Front") as Node3D if get_parent() != null else null
	_front.transform = bar.transform if bar != null else Transform3D.IDENTITY
	if not _front.transform.is_equal_approx(_laid):
		_laid = _front.transform
		var t0 := Time.get_ticks_usec()
		_lay_sleeves()
		sleeve_usec = Time.get_ticks_usec() - t0
	_aim()

# The player's light sits in the strapped torch's glass and looks where the torch looks.
func _aim() -> void:
	if not is_instance_valid(_light) or not is_inside_tree():
		return
	var lens := _front.global_transform * torch_frame() * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, TorchMesh.LENS_Z))
	_light.global_transform = lens.orthonormalized()
	if _lit != _light.visible:
		_lit = _light.visible
		_torch.call("light", _lit)

# Where the strapped torch lies on the bar (in the front's space, the bar not turned): its lens (-z) forward and a little down.
static func torch_frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, -deg_to_rad(float(data()["torchDipDeg"]))), _v3(data()["torchAt"]))

static func data() -> Dictionary:
	return GameData.load_data("bike")["HANDS"]

static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func grip_centres() -> Array:
	return [(GRIP_R[0] + GRIP_R[1]) * 0.5, (GRIP_L[0] + GRIP_L[1]) * 0.5]

# Where the two fists' middles are (the point of the fist the grip's axis runs through), on the bar not turned.
static func fist_centres() -> Array:
	fists_mesh()
	return _cache["fists"]

# [shoulder, elbow, wrist, where the jacket's shoulder closes] of one arm as it lies now, in the bike's space. side 0 = right, 1 = left.
func arm(side: int) -> Array:
	return [_shoulders[side], _elbows[side], _wrists[side], _torsos[side]]

static func triangles() -> Dictionary:
	var hands := (fists_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var torch := 0
	for m: ArrayMesh in [TorchMesh.body(), TorchMesh.lens()]:
		var a := m.surface_get_arrays(0)
		torch += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return {"hands": hands, "sleeves": 2 * (RINGS.size() - 1) * SIDES * 2, "torch": torch, "strap": HitchArt.triangles()["strap"]}

static func _material(cloth: bool) -> StandardMaterial3D:
	var key := "cloth" if cloth else "skin"
	if not _cache.has(key):
		var mat := StandardMaterial3D.new()   # as fp_arms.gd: our picture on the pack's UVs
		mat.albedo_texture = load(TEXTURE) as Texture2D
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.roughness = 1.0
		mat.metallic_specular = 0.0
		if cloth:   # dirt and wear by place on the arm, over the same picture; seen from inside at the cuff's mouth
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_cache[key] = mat
	return _cache[key]

# ---- the sleeves, laid out again when the bar has turned ----

# What never changes: which points make which triangle, their place on the picture, their dirt.
func _still_arrays() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var uv := PackedVector2Array()
	var colour := PackedColorArray()
	var index := PackedInt32Array()
	var cols := SIDES + 1
	# along the picture: the cuff at its true size, the long plain cloth above it drawn out (fp_sleeve.gd lays the same block)
	var shares := []
	for q: Array in RINGS:
		var s: float = float(q[1]) * 0.36 if int(q[0]) == 0 else 0.36 + float(q[1]) * 0.38 if int(q[0]) == 1 else 0.74 - float(q[1]) * 0.3   # the shoulder runs back over the plain cloth
		shares.append(clampf(s / 0.27 if s < 0.12 else 0.444 + (s - 0.12) / 0.62 * 0.556, 0.0, 1.0))
	for side in 2:
		for i in RINGS.size():
			for j in cols:
				var col := j % SIDES
				_wobble.append(rng.randf_range(-0.05, 0.05) if j < SIDES and i > 1 else 0.0)
				uv.append((Sleeve.CLOTH.position + Sleeve.CLOTH.size * Vector2(1.0 - float(shares[i]), j / float(SIDES))) / Sleeve.SHEET)
				var dirt: float = float(RINGS[i][4]) * 0.5 + (0.3 if col == SEAM else 0.0) + (0.12 if col in [SEAM - 1, SEAM + 1] and i % 2 == 0 else 0.0) + rng.randf_range(-0.08, 0.08)
				if float(RINGS[i][3]) != 0.0 and col in [0, 1, SIDES - 1]:   # inside the bend the folds keep the dirt
					dirt += 0.2
				colour.append(Palette.SOOT.lerp(Color.WHITE, 1.0 - clampf(dirt, 0.0, 0.85)))
		var base := side * RINGS.size() * cols
		for i in RINGS.size() - 1:
			for j in SIDES:
				var a := base + i * cols + j
				for k: int in [a, a + cols, a + cols + 1, a, a + cols + 1, a + 1]:
					index.append(k)
	_arrays.resize(Mesh.ARRAY_MAX)
	_arrays[Mesh.ARRAY_TEX_UV] = uv
	_arrays[Mesh.ARRAY_COLOR] = colour
	_arrays[Mesh.ARRAY_INDEX] = index

func _lay_sleeves() -> void:
	fists_mesh()
	var places: Array = _cache["wrists"]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var cols := SIDES + 1
	for side in 2:
		var sign := 1.0 if side == 0 else -1.0
		var wrist: Vector3 = _front.transform * (places[side][0] as Vector3)
		var fore: Vector3 = (_front.transform.basis * (places[side][1] as Vector3)).normalized()
		var shoulder: Vector3 = _shoulders[side]
		var cuff := wrist + fore * 0.045
		var hang := Vector3(0.0, -_hang.x, _hang.y * sign)
		var elbow := shoulder.lerp(cuff, 0.5) + hang
		_wrists[side] = wrist
		_elbows[side] = elbow
		var lead := cuff + fore * minf(0.10, cuff.distance_to(elbow) * 0.35)   # the cuff stands square on the wrist, then the cloth turns to the elbow
		var inside := -hang.normalized()                                        # the hollow of the elbow looks back at the line shoulder-fist
		for i in RINGS.size():
			var q: Array = RINGS[i]
			var t := float(q[1])
			var here: Vector3
			var d: Vector3
			if int(q[0]) == 0:
				here = cuff.lerp(lead, t).lerp(lead.lerp(elbow, t), t)
				d = (lead - cuff).lerp(elbow - lead, t).normalized()
				if t > 0.9:
					d = (d + (shoulder - elbow).normalized()).normalized()   # the ring at the elbow halves the bend
			elif int(q[0]) == 1:
				here = elbow.lerp(shoulder, t) + Vector3(0.0, -0.012 * sin(t * PI), 0.0)
				d = (shoulder - elbow).normalized()
				if t > 0.9:
					d = (d + ((_torsos[side] as Vector3) - shoulder).normalized()).normalized()   # the ring at the shoulder halves that bend too
			else:
				here = shoulder.lerp(_torsos[side], t)
				d = ((_torsos[side] as Vector3) - shoulder).normalized()
			var e1 := inside.slide(d).normalized()
			var e2 := d.cross(e1)
			for j in cols:
				var col := j % SIDES
				var a := TAU * col / SIDES
				var r := float(q[2]) * (1.0 + _wobble[(side * RINGS.size() + i) * cols + col] + float(q[3]) * maxf(0.0, cos(a)))
				if col == SEAM and i > 1:
					r *= 1.07   # the seam stands up a little
				if i == 1:   # the cuff's edge is ragged
					r *= 1.0 + 0.06 * sin(a * 3.0 + 1.0)
				var out := (e1 * cos(a) * 0.94 + e2 * sin(a) * 1.06)
				v.append(here + out * r)
				n.append(out.normalized())
	_arrays[Mesh.ARRAY_VERTEX] = v
	_arrays[Mesh.ARRAY_NORMAL] = n
	_sleeves.clear_surfaces()
	_sleeves.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)

# ---- the still mesh of the two fists ----

static func fists_mesh() -> ArrayMesh:
	if not _cache.has("mesh"):
		_cache["mesh"] = _make()
	return _cache["mesh"]

static func _make() -> ArrayMesh:
	var hand := _fist()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fists := []
	var wrists := []
	for side: float in [1.0, -1.0]:
		var grip: Array = GRIP_R if side > 0.0 else GRIP_L
		var mirror := Basis.from_scale(Vector3(side, 1.0, 1.0))   # the left hand is the right one seen in a mirror
		var c: Vector3 = mirror * hand["c"]
		var d: Vector3 = mirror * hand["d"]
		var wrist: Vector3 = mirror * hand["wrist"]
		var fore: Vector3 = mirror * hand["fore"]
		var centre: Vector3 = (grip[0] + grip[1]) * 0.5
		var out: Vector3 = (grip[1] - grip[0]).normalized()
		var elbow := Vector3(FIST_ELBOW.x, FIST_ELBOW.y, FIST_ELBOW.z * side)
		# The grip's axis in the fist along the bar's grip (thumb towards the stem), then turned round the grip until the
		# wrist looks towards the elbow as nearly as it can.
		var q := Quaternion(d, out)
		q = Quaternion(out, (q * fore).slide(out).signed_angle_to((elbow - centre).slide(out), out)) * q
		var to_bike := Transform3D(Basis(q), centre - q * c)
		fists.append(to_bike * c)
		wrists.append([to_bike * wrist, (to_bike.basis * fore).normalized()])
		var v: PackedVector3Array = hand["v"]
		var n: PackedVector3Array = hand["n"]
		var uv: PackedVector2Array = hand["uv"]
		for i in range(0, v.size(), 3):
			for k: int in ([0, 1, 2] if side > 0.0 else [0, 2, 1]):   # a mirror turns the faces inside out: turn them back
				st.set_normal(to_bike.basis * (mirror * n[i + k]))
				st.set_uv(uv[i + k])
				st.add_vertex(to_bike * (mirror * v[i + k]))
	_cache["fists"] = fists
	_cache["wrists"] = wrists
	return st.commit()

# The pack's right hand with its fingers closed, skinned once: triangles (in the skeleton's space) of the hand and a
# little of the wrist, the point and line the thing it holds runs through, the wrist and the way to the elbow.
static func _fist() -> Dictionary:
	if _cache.has("hand"):
		return _cache["hand"]
	var rig := (load(MODEL) as PackedScene).instantiate() as Node3D
	var skel := rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var mi := rig.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var grip: Dictionary = GameData.load_data("player")["HANDS"]["torchHand"]
	# every bone at rest (the pack's straight hand), the finger joints bent by the grip: as fp_arms.gd close_fist
	var local := []
	for b in skel.get_bone_count():
		local.append(skel.get_bone_rest(b))
	var bend := func(bone: String, turn: Quaternion) -> void:
		var b := skel.find_bone(bone)
		var rest := skel.get_bone_rest(b)
		local[b] = Transform3D(Basis(rest.basis.get_rotation_quaternion() * turn).scaled(rest.basis.get_scale()), rest.origin)
	for j in 3:
		for f in 4:
			bend.call("f_%s.0%d.R" % [["index", "middle", "ring", "pinky"][f], j + 1], Quaternion(Vector3.RIGHT, deg_to_rad(grip["fingers"][f][j])))
		var t: Array = grip["thumb"][j]
		bend.call("thumb.0%d.R" % (j + 1), Quaternion.from_euler(Vector3(t[0], t[1], t[2]) * PI / 180.0))
	var pose := []   # parents come before their children in the pack's rig
	for b in skel.get_bone_count():
		var parent := skel.get_bone_parent(b)
		pose.append(local[b] if parent < 0 else pose[parent] * local[b])
	var at := func(bone: String) -> Vector3: return (pose[skel.find_bone(bone)] as Transform3D).origin
	var knuckle: Vector3 = at.call("f_middle.01.R")
	var wrist: Vector3 = at.call("hand.R")
	var ahead := (knuckle - wrist).normalized()
	var thumb: Vector3 = ((at.call("f_index.01.R") - at.call("f_pinky.01.R")) as Vector3).slide(ahead).normalized()
	var frame := Transform3D(Basis(thumb, thumb.cross(ahead), ahead), knuckle)   # fp_arms.gd right_frame
	var fore: Vector3 = ((at.call("forearm.R") as Vector3) - wrist).normalized()
	# CPU skinning with the mesh's own bind poses
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var mats: Array[Transform3D] = []
	var right: Array[bool] = []
	for i in mi.skin.get_bind_count():
		var bi := mi.skin.get_bind_bone(i)
		if bi < 0:
			bi = skel.find_bone(mi.skin.get_bind_name(i))
		mats.append((pose[bi] as Transform3D) * mi.skin.get_bind_pose(i))
		right.append(skel.get_bone_name(bi).ends_with(".R"))
	var stride := bones.size() / verts.size()
	var p := PackedVector3Array()
	var nn := PackedVector3Array()
	var keep := PackedByteArray()
	for v in verts.size():
		var at_v := Vector3.ZERO
		var n_v := Vector3.ZERO
		var ours := 0.0
		for k in stride:
			var w := weights[v * stride + k]
			if w <= 0.0:
				continue
			var m := mats[bones[v * stride + k]]
			at_v += (m * verts[v]) * w
			n_v += (m.basis * normals[v]) * w
			if right[bones[v * stride + k]]:
				ours += w
		p.append(at_v)
		nn.append(n_v.normalized())
		keep.append(1 if ours >= 0.5 and (at_v - wrist).dot(fore) < STUMP else 0)
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_uv := PackedVector2Array()
	for i in range(0, index.size(), 3):
		if keep[index[i]] + keep[index[i + 1]] + keep[index[i + 2]] < 3:
			continue
		for k in 3:
			out_v.append(p[index[i + k]])
			out_n.append(nn[index[i + k]])
			out_uv.append(uvs[index[i + k]])
	rig.free()
	_cache["hand"] = {"v": out_v, "n": out_n, "uv": out_uv, "wrist": wrist, "fore": fore,
			"c": frame * Vector3(grip["at"][0], grip["at"][1], grip["at"][2]),
			"d": (frame.basis * Vector3(grip["along"][0], grip["along"][1], grip["along"][2])).normalized()}
	return _cache["hand"]
