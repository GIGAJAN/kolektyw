# Both hands on the bar while you ride the folding bike, and the torch strapped to the bar (#1181).
# The walking arms (fp_arms.gd) are drawn by their own camera with its own lens, so they cannot be lined up with a thing
# in the world. In the saddle they are hidden, and these arms stand in the WORLD instead: a child of the bike's model,
# drawn by the main camera, so they lean, turn and glide between ticks with the bike for free.
#   - The hands are the walking rig's own right hand (props/fp_arms/arms_rig.glb with our arms_grimy.png), closed by the
#     same grip as round the torch (data/player.json HANDS.torchHand: the bar's grips are as thick as the torch), skinned
#     once into a still mesh and laid on each grip, thumbs towards the stem; the left one is its mirror image.
#   - The sleeves are the walking rig's cloth (the same block of the same picture), a tube from each wrist over an elbow
#     to a shoulder point beside and below the eyes.
#   - The torch (scenes/torch.tscn, the very object you hold when walking) lies across the bar beside the stem, lens
#     forward; its strap of inner tube and wire is part of the hitch's picture (bike_hitch_art.gd). The player's own
#     light is moved to its lens every frame, so it shines where the BIKE points; stealth reads the same node as ever.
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
const SHOULDER := Vector3(0.0, -0.25, 0.20)    # from the eyes: down, and to each side
const ELBOW := Vector3(-0.24, 0.90, 0.17)      # the right one; tucked in and low, or the wrist would have to bend too far
const STUMP := 0.075                           # metres of bare wrist kept under the cuff
const SLEEVE_SIDES := 8
const TORCH_AT := Vector3(0.275, 0.944, 0.055) # across the bar, right of the stem; the torch's own middle
const TORCH_DIP_DEG := 5.0                     # the lens looks a little down: the pool of light lies on the road ahead
const ARMS_LAYER := 1 << 17                    # render layer 18, as well as the world's: only the fill light below looks for it
const FILL_AT := Vector3(-0.05, 1.40, 0.0)     # over the frame, between the bar and the chest
const FILL_ENERGY := 0.16                      # the weak warm light the walking hands have too (player.gd _setup_hands)
const FILL_RANGE := 1.1
const SEED := 1181

static var _cache := {}

var _player: Node3D
var _light: SpotLight3D      # the player's own torch light, borrowed while riding
var _torch: Node3D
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
	var arms := MeshInstance3D.new()
	arms.name = "Arms"
	arms.mesh = mesh(float(cfg["seatBackM"]), float(cfg["eyeHeight"]))
	arms.material_override = _material()
	arms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arms.layers |= ARMS_LAYER
	add_child(arms)
	_torch = TORCH_SCENE.instantiate() as Node3D
	_torch.name = "BarTorch"
	_torch.transform = torch_frame()
	add_child(_torch)
	# The night is dark and the torch looks away from you: without this the arms are two black shapes. It touches the
	# arms and the torch only, never the world.
	var fill := OmniLight3D.new()
	fill.name = "Fill"
	fill.light_color = Palette.TORCH_BULB
	fill.light_energy = FILL_ENERGY
	fill.omni_range = FILL_RANGE
	fill.light_specular = 0.0
	fill.light_cull_mask = ARMS_LAYER
	fill.position = FILL_AT
	add_child(fill)
	_light = player.get_node_or_null("Head/Camera3D/Flashlight") as SpotLight3D
	process_priority = 10   # after player.gd and fp_arms.gd have put the light where a hand would hold it

func _ready() -> void:
	for part: MeshInstance3D in _torch.find_children("*", "MeshInstance3D", true, false):
		part.layers |= ARMS_LAYER
	HitchArt.strap(get_parent() as Node3D, true)
	_lit = not _light.visible if is_instance_valid(_light) else false
	_aim()

func _process(_delta: float) -> void:
	_aim()

# The player's light sits in the strapped torch's glass and looks where the torch looks.
func _aim() -> void:
	if not is_instance_valid(_light) or not is_inside_tree():
		return
	var lens := global_transform * torch_frame() * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, TorchMesh.LENS_Z))
	_light.global_transform = lens.orthonormalized()
	if _lit != _light.visible:
		_lit = _light.visible
		_torch.call("light", _lit)

# Where the strapped torch lies, in the bike's space: its lens (-z) forward and a little down.
static func torch_frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, -deg_to_rad(TORCH_DIP_DEG)), TORCH_AT)

static func grip_centres() -> Array:
	return [(GRIP_R[0] + GRIP_R[1]) * 0.5, (GRIP_L[0] + GRIP_L[1]) * 0.5]

# Where the two fists' middles ended up (the point of the fist the grip's axis runs through), in the bike's space.
static func fist_centres(seat_back: float, eye: float) -> Array:
	mesh(seat_back, eye)
	return _cache["fists"]

static func triangles(seat_back: float, eye: float) -> Dictionary:
	var arms := (mesh(seat_back, eye).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var torch := 0
	for m: ArrayMesh in [TorchMesh.body(), TorchMesh.lens()]:
		var a := m.surface_get_arrays(0)
		torch += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return {"arms": arms, "hands": _cache["hand_triangles"], "torch": torch, "strap": HitchArt.triangles()["strap"]}

static func _material() -> StandardMaterial3D:
	if not _cache.has("material"):
		var mat := StandardMaterial3D.new()   # as fp_arms.gd: our picture on the pack's UVs
		mat.albedo_texture = load(TEXTURE) as Texture2D
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mat.roughness = 1.0
		mat.metallic_specular = 0.0
		_cache["material"] = mat
	return _cache["material"]

# ---- the still mesh: two fists and two sleeves ----

static func mesh(seat_back: float, eye: float) -> ArrayMesh:
	var key := "mesh %.3f %.3f" % [seat_back, eye]
	if not _cache.has(key):
		_cache[key] = _make(seat_back, eye)
	return _cache[key]

static func _make(seat_back: float, eye: float) -> ArrayMesh:
	var hand := _fist()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var fists := []
	var count := 0
	for side: float in [1.0, -1.0]:
		var grip: Array = GRIP_R if side > 0.0 else GRIP_L
		var mirror := Basis.from_scale(Vector3(side, 1.0, 1.0))   # the left hand is the right one seen in a mirror
		var c: Vector3 = mirror * hand["c"]
		var d: Vector3 = mirror * hand["d"]
		var wrist: Vector3 = mirror * hand["wrist"]
		var fore: Vector3 = mirror * hand["fore"]
		var centre: Vector3 = (grip[0] + grip[1]) * 0.5
		var out: Vector3 = (grip[1] - grip[0]).normalized()
		var elbow := Vector3(ELBOW.x, ELBOW.y, ELBOW.z * side)
		var shoulder := Vector3(-seat_back + SHOULDER.x, eye + SHOULDER.y, SHOULDER.z * side)
		# The grip's axis in the fist along the bar's grip (thumb towards the stem), then turned round the grip until the
		# wrist looks towards the elbow as nearly as it can.
		var q := Quaternion(d, out)
		q = Quaternion(out, (q * fore).slide(out).signed_angle_to((elbow - centre).slide(out), out)) * q
		var to_bike := Transform3D(Basis(q), centre - q * c)
		fists.append(to_bike * c)
		var v: PackedVector3Array = hand["v"]
		var n: PackedVector3Array = hand["n"]
		var uv: PackedVector2Array = hand["uv"]
		for i in range(0, v.size(), 3):
			for k: int in ([0, 1, 2] if side > 0.0 else [0, 2, 1]):   # a mirror turns the faces inside out: turn them back
				st.set_normal(to_bike.basis * (mirror * n[i + k]))
				st.set_uv(uv[i + k])
				st.add_vertex(to_bike * (mirror * v[i + k]))
			count += 1
		_sleeve(st, rng, to_bike * wrist, (to_bike.basis * fore).normalized(), elbow, shoulder)
	_cache["fists"] = fists
	_cache["hand_triangles"] = count
	return st.commit()

# The pack's right hand with its fingers closed, skinned once: triangles (in the skeleton's space) of the hand and a
# little of the wrist, the point and line the thing it holds runs through, the wrist and the way to the elbow.
static func _fist() -> Dictionary:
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
	return {"v": out_v, "n": out_n, "uv": out_uv, "wrist": wrist, "fore": fore,
			"c": frame * Vector3(grip["at"][0], grip["at"][1], grip["at"][2]),
			"d": (frame.basis * Vector3(grip["along"][0], grip["along"][1], grip["along"][2])).normalized()}

# The jacket sleeve: loose cloth from the cuff over the wrist, round the elbow, to the shoulder. The same block of the
# arms' picture as the walking sleeve (fp_sleeve.gd): the cuff at its true size, the long plain cloth above it drawn out.
static func _sleeve(st: SurfaceTool, rng: RandomNumberGenerator, wrist: Vector3, fore: Vector3, elbow: Vector3, shoulder: Vector3) -> void:
	# [place on the arm, radius]; the first is the closed bottom of the cuff's mouth, inside the arm
	var cuff := wrist + fore * 0.048
	var low := wrist + fore * 0.11
	var to_elbow := (elbow - low).normalized()
	var to_shoulder := (shoulder - elbow).normalized()
	var path := [[wrist + fore * 0.066, 0.024], [cuff, 0.040], [wrist + fore * 0.060, 0.043], [low, 0.040],
			[low.lerp(elbow, 0.45) - Vector3(0, 0.012, 0), 0.047], [elbow - to_elbow * 0.045, 0.051], [elbow, 0.041], [elbow + to_shoulder * 0.05, 0.052],
			[elbow.lerp(shoulder, 0.55) + Vector3(0, 0.015, 0), 0.047], [shoulder, 0.054], [shoulder + to_shoulder * 0.03, 0.03]]
	var rows := []
	var along := []
	var length := 0.0
	var up := Vector3.UP
	for i in path.size():
		var here: Vector3 = path[i][0]
		var d: Vector3 = ((path[mini(i + 1, path.size() - 1)][0] as Vector3) - (path[maxi(i - 1, 1)][0] as Vector3)).normalized()
		if i < 3:
			d = fore   # the cuff stands square on the wrist
		var e1 := up.slide(d).normalized()
		var e2 := d.cross(e1)
		var row := []
		for j in SLEEVE_SIDES + 1:
			var a := TAU * (j % SLEEVE_SIDES) / SLEEVE_SIDES
			var r: float = float(path[i][1]) * (1.0 + (rng.randf_range(-0.07, 0.07) if j < SLEEVE_SIDES and i > 1 else 0.0))
			var ragged := 0.004 * sin(a * 3.0 + 1.0) * cos(a * 2.0) if i == 1 else 0.0
			row.append(here + d * ragged + (e1 * cos(a) * 1.08 + e2 * sin(a) * 0.92) * r)
		row[SLEEVE_SIDES] = row[0]
		if i > 0:
			length += here.distance_to(path[i - 1][0])
		rows.append(row)
		along.append(length)
	for i in path.size() - 1:
		for j in SLEEVE_SIDES:
			var q := []
			for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var s: float = along[i + k.y]
				var share := s / 0.27 if s < 0.12 else 0.444 + (s - 0.12) / (length - 0.12) * 0.556
				q.append([rows[i + k.y][j + k.x], (Sleeve.CLOTH.position + Sleeve.CLOTH.size * Vector2(1.0 - share, (j + k.x) / float(SLEEVE_SIDES))) / Sleeve.SHEET])
			var middle: Vector3 = ((path[i][0] as Vector3) + (path[i + 1][0] as Vector3)) * 0.5
			var face: Vector3 = ((q[1][0] as Vector3) - (q[0][0] as Vector3)).cross((q[2][0] as Vector3) - (q[0][0] as Vector3))
			var flip := face.dot(((q[0][0] as Vector3) + (q[1][0] as Vector3)) * 0.5 - middle) * (-1.0 if i == 0 else 1.0) > 0.0
			for t in 2:
				for k: int in ([0, 2, 1] if flip else [0, 1, 2]):
					var corner: Array = q[t * 3 + k]
					st.set_normal(((corner[0] as Vector3) - (path[i + (1 if (corner[0] as Vector3).distance_to(path[i + 1][0]) < (corner[0] as Vector3).distance_to(path[i][0]) else 0)][0] as Vector3)).normalized() * (-1.0 if i == 0 else 1.0))
					st.set_uv(corner[1])
					st.add_vertex(corner[0])
