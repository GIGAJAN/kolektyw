# The character's left forearm with a wristwatch (#675), raised into view in the world itself: a cheap mechanical watch with a
# scratched glass on a cracked leather strap, the greasy cuff of a padded jacket. Built in code; the bare hand is the left one of
# the arms the player already has (props/fp_arms), frozen half open. Paint: wristwatch_art.gd, numbers: data/menu.json "wristwatch".
# Reusable outside the pause (#676):
#   var w := Wristwatch.new(); w.setup(cfg); w.wear(player)    then w.show_time(minutes), w.raise(), w.lower(), w.is_up()
# It hangs on the player's camera and is drawn by his hands camera (player.gd): over the place, under the retro pass, in its light.
# Space of `arm`: the wrist is 0, x towards the fingers, y = 12 o'clock, z out of the dial.
extends Node3D

signal raised
signal lowered

const GameData := preload("res://scripts/game_data.gd")
const Art := preload("res://scripts/wristwatch_art.gd")
const Kit := preload("res://scripts/prop_kit.gd")
const FpArms := preload("res://scripts/fp_arms.gd")
const LAYER := FpArms.HANDS_LAYER
const FOV := 75.0            # of the hands camera (player.gd HANDS_FOV)
const CLIP := "relax"        # fingers a little open, nothing in them
const CLIP_TIME := 1.0
const SKIN_ENDS := 0.56      # below this line of the arms' texture the pack paints a sleeve: that part is not taken
const WRIST := Vector3(-0.012, 0.0015, 0.0275)   # the back of the watch

var arm: Node3D
var hold: Node3D             # whatever comes up together with the arm (the page of the pause) goes under here
var light: SpotLight3D       # the torch in the other hand
var aim := Vector3.ZERO      # where that torch points, in the space of this node
var _cfg: Dictionary
var _lift: Node3D
var _hour: Node3D
var _minute: Node3D
var _second: Node3D
var _ring: Array = []        # the open end of the bare hand: [place, u], once round the wrist
var _k := 0.0
var _want := 0.0
var _own_view: SubViewport   # only when nobody is there to wear it
var _arms: Node             # the player's own arms (fp_arms.gd)
var _covers: Node3D          # cuffed hands (cuffs.gd) that wait below while the arm is up

func setup(cfg: Dictionary) -> void:
	_cfg = cfg
	process_mode = Node.PROCESS_MODE_ALWAYS   # it also comes up over a paused game
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved per drawn frame (#701)
	_lift = Kit.node(self, Vector3.ZERO)
	arm = Kit.node(_lift, _v(cfg["arm"]["at"]), _v(cfg["arm"]["turn"]))
	hold = Kit.node(_lift, Vector3.ZERO)
	_hand()
	_wrist()
	_sleeve()
	_strap()
	_watch()
	Kit.merge(arm, [_hour, _minute, _second])
	light = SpotLight3D.new()
	light.light_color = Palette.FLASHLIGHT
	light.light_specular = 0.0
	light.spot_range = 1.5
	light.spot_attenuation = 0.6
	light.spot_angle = float(cfg["light"]["angle"])
	light.spot_angle_attenuation = 1.6
	light.shadow_enabled = true
	light.shadow_bias = 0.01
	light.light_cull_mask = LAYER
	light.position = _v(cfg["light"]["at"])
	add_child(light)
	aim = _v(cfg["arm"]["at"])
	dress()
	_place()

# Everything under the arm is seen by the hands camera only. Call it again after hanging something new on `hold`.
func dress() -> void:
	for g: Node in find_children("*", "VisualInstance3D", true, false):
		(g as VisualInstance3D).layers = LAYER

# On the player's arm; without a player (a test, an empty screen) in a small picture of its own on `stand_in`.
func wear(player: Node3D, stand_in: Node = null) -> void:
	if player != null:
		_arms = player.get("_hands")
		player.get_node("Head/Camera3D").add_child(self)
		var cuffs: Variant = player.get("cuffs")
		if cuffs != null and cuffs.get("cuffed"):
			_covers = cuffs.get("_hands")
			if _covers != null:
				_covers.visible = false
		return
	var box := SubViewportContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_own_view = SubViewport.new()
	_own_view.own_world_3d = true
	_own_view.transparent_bg = true
	box.add_child(_own_view)
	var cam := Camera3D.new()
	cam.fov = FOV
	cam.near = 0.02
	_own_view.add_child(cam)
	cam.add_child(self)
	stand_in.add_child(box)

func _exit_tree() -> void:
	if is_instance_valid(_covers):
		_covers.visible = true
	_covers = null

# ---- what it does ----

func raise(now := false) -> void:
	_want = 1.0
	if now:
		_k = 1.0
	_place()

func lower(now := false) -> void:
	_want = 0.0
	if now:
		_k = 0.0
	_place()

func is_up() -> bool:
	return _k >= 1.0 and _want == 1.0

func is_going_down() -> bool:
	return _want == 0.0

# Minutes since midnight; the second hand shows their fraction, so it stands still when the world does.
func show_time(minutes: float) -> void:
	_hour.rotation.z = -fposmod(minutes / 60.0, 12.0) / 12.0 * TAU
	_minute.rotation.z = -fposmod(floorf(minutes), 60.0) / 60.0 * TAU
	_second.rotation.z = -floorf(fposmod(minutes, 1.0) * 60.0) / 60.0 * TAU

# What the hands say: hours 0..12 and minutes 0..60 (for tests).
func reads() -> Vector2:
	return Vector2(fposmod(-_hour.rotation.z, TAU) / TAU * 12.0, fposmod(-_minute.rotation.z, TAU) / TAU * 60.0)

func _process(delta: float) -> void:
	if _k != _want:
		_k = move_toward(_k, _want, delta / float(_cfg["raiseSeconds" if _want > 0.0 else "lowerSeconds"]))
		if _k == _want:
			(raised if _want > 0.0 else lowered).emit()
	_place()
	_keep_torch()

# A stopped tree drops the physics body of the held torch to where it was born: in front of the eyes. Back into the fist with it.
func _keep_torch() -> void:
	if get_tree().paused and is_instance_valid(_arms) and _arms.has_method("holding") and _arms.holding() and _arms.get("_captured"):
		(_arms.get("_torch") as Node3D).global_transform = (_arms.get("_socket") as Node3D).global_transform

func _place() -> void:
	visible = _k > 0.0 or _want > 0.0
	var k := 1.0 - pow(1.0 - _k, 3.0)
	_lift.position = _v(_cfg["lowered"]["at"]) * (1.0 - k)
	_lift.rotation_degrees = _v(_cfg["lowered"]["turn"]) * (1.0 - k)
	light.light_energy = float(_cfg["light"]["energy"]) * k
	light.basis = Basis.looking_at(aim - light.position)

# Where a point of the space of this node stands on the picture, 0..1 from the top left corner. `wide` = width / height.
static func on_picture(p: Vector3, wide: float) -> Vector2:
	var t := tan(deg_to_rad(FOV * 0.5)) * -p.z
	return Vector2(p.x / (t * wide), -p.y / t) * 0.5 + Vector2(0.5, 0.5)

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _m(n: String, cut := false) -> StandardMaterial3D:
	return Kit.mat(Art.DIR + n + ".png", cut)

# ---- the arm ----

# The left hand of the pack, posed once by its own clip and frozen: only the bare skin, turned into the space of the wrist.
func _hand() -> void:
	var model := (load(FpArms.MODEL) as PackedScene).instantiate() as Node3D
	add_child(model)
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	ap.play(CLIP)
	ap.seek(CLIP_TIME, true)
	ap.pause()
	var at := func(bone: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(bone)).origin
	var x: Vector3 = (at.call("hand.L") - at.call("forearm.L")).normalized()
	var z: Vector3 = (at.call("f_index.01.L") - at.call("f_pinky.01.L")).cross(x).normalized()
	var to_wrist := Transform3D(Basis(x, z.cross(x), z), at.call("hand.L")).affine_inverse()
	var mi := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var a := mi.mesh.surface_get_arrays(0)
	var bones: Array[Transform3D] = []
	var left: Array[bool] = []
	for i in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(i)
		if b < 0:
			b = sk.find_bone(mi.skin.get_bind_name(i))
		bones.append(to_wrist * sk.get_bone_global_pose(b) * mi.skin.get_bind_pose(i))
		left.append(sk.get_bone_name(b).ends_with(".L"))
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var per := (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / verts.size()
	var out := PackedVector3Array()
	var normals := PackedVector3Array()
	var ours: Array[bool] = []
	for v in verts.size():
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		var mine := 0.0
		for j in per:
			var w: float = a[Mesh.ARRAY_WEIGHTS][v * per + j]
			var b: int = a[Mesh.ARRAY_BONES][v * per + j]
			if w > 0.0:
				p += bones[b] * verts[v] * w
				n += bones[b].basis * (a[Mesh.ARRAY_NORMAL][v] as Vector3) * w
				mine += w if left[b] else 0.0
		out.append(p)
		normals.append(n.normalized())
		ours.append(mine > 0.5 and uvs[v].y < SKIN_ENDS)
	var s := Kit.st()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var rim := {}
	for i in range(0, idx.size(), 3):
		if ours[idx[i]] and ours[idx[i + 1]] and ours[idx[i + 2]]:
			for j in 3:
				var v := idx[i + j]
				s.set_normal(normals[v])
				s.set_uv(uvs[v])
				s.add_vertex(out[v])
				if uvs[v].y > 0.5525 and out[v].x < 0.017:
					rim[uvs[v].x] = out[v]
	Kit.done(s, _skin(), arm)
	var us := rim.keys()
	us.sort()
	for u: float in us:
		_ring.append([rim[u], u])
	remove_child(model)
	model.free()

func _skin() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(FpArms.TEXTURE)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# A ring round the wrist at `x`, `grow` metres off the skin: [place, share of the way round, u of the skin]
func _round(x: float, grow: float) -> Array:
	var out := []
	for i in _ring.size():
		var p: Vector3 = _ring[i][0]
		var flat := Vector3(0.0, p.y, p.z)
		out.append([Vector3(x, 0.0, 0.0) + flat + flat.normalized() * grow, float(i) / (_ring.size() - 1), _ring[i][1]])
	return out

# Skin between the hand and the cuff. The pack ends its skin at the wrist, so its lowest rows go on up the arm.
func _wrist() -> void:
	var s := Kit.st()
	var rows := [[], _round(-0.045, 0.0), _round(-0.12, 0.004)]
	for i in _ring.size():
		rows[0].append([_ring[i][0], 0.0, _ring[i][1]])
	var v := [0.5555, 0.615, 0.56]
	for r in 2:
		for i in _ring.size() - 1:
			var c := []
			for q: Array in [[r, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
				var e: Array = rows[q[0]][q[1]]
				c.append([e[0], Vector2(e[2], v[q[0]]), Vector3(0.0, e[0].y, e[0].z).normalized()])
			Kit.four(s, c)
	Kit.done(s, _skin(), arm)

# The padded sleeve: soft rolls between the quilting seams, folds pushed together above the cuff, open at the front.
func _sleeve() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 675
	var c: Dictionary = _cfg["sleeve"]
	var front := float(c["from"])
	var sides := 26
	# [how far up the arm, how thick]: rolled lip, cuff band, a pinch, then the padding in folds
	var rings := [[0.012, 0.036], [0.002, 0.039], [0.0, 0.043], [0.004, 0.0455], [0.028, 0.0465], [0.032, 0.0435], [0.040, 0.050]]
	var y := 0.040
	var fold := 0
	while y < 0.40:
		y += rng.randf_range(0.018, 0.027)
		fold += 1
		rings.append([y, 0.050 + y * 0.055 + (0.0035 if fold % 2 else -0.002) * (1.0 - y) + rng.randf_range(-0.001, 0.001)])
	var pts := []
	for r in rings.size():
		var row := []
		for i in sides + 1:
			var a := TAU * i / sides
			var rad: float = rings[r][1]
			if r > 5:
				rad += 0.0024 * absf(sin(a * 5.0)) - 0.0012 + 0.003 * sin(a * 2.0 + r * 1.7) + 0.002 * sin(a * 3.0 - r * 0.9)
			var lean := 0.006 * sin(a + r * 0.8) if r > 5 else 0.0015 * sin(a * 3.0)
			row.append(Vector3(front - rings[r][0] + lean, sin(PI * 0.5 - a) * rad * 1.08 - 0.001, cos(PI * 0.5 - a) * rad * 0.94 - 0.003))
		pts.append(row)
	var normal := func(r: int, i: int) -> Vector3:
		var along: Vector3 = pts[mini(r + 1, pts.size() - 1)][i] - pts[maxi(r - 1, 0)][i]
		var round: Vector3 = pts[r][(i + 1) % sides] - pts[r][posmod(i - 1, sides)]
		var n := round.cross(along).normalized()
		return n if r < 2 or n.dot(Vector3(0.0, pts[r][i].y, pts[r][i].z)) > 0.0 else -n
	var s := Kit.st()
	for r in rings.size() - 1:
		for i in sides:
			var q := []
			for e: Array in [[r, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
				q.append([pts[e[0]][e[1]], Vector2(float(e[1]) / sides, float(rings[e[0]][0]) / 0.42), normal.call(e[0], e[1])])
			Kit.four(s, q)
	Kit.done(s, _m("sleeve"), arm)

func _strap() -> void:
	var half := 0.0085
	var s := Kit.st()
	var edge := [_round(WRIST.x - half, 0.0005), _round(WRIST.x - half + 0.0008, 0.0028), _round(WRIST.x + half - 0.0008, 0.0028), _round(WRIST.x + half, 0.0005)]
	var v := [0.0, 0.05, 0.95, 1.0]
	for r in 3:
		for i in _ring.size() - 1:
			var q := []
			for e: Array in [[r, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
				var p: Array = edge[e[0]][e[1]]
				q.append([p[0], Vector2(p[1], v[e[0]]), Vector3(0.0, p[0].y, p[0].z).normalized()])
			Kit.four(s, q)
	Kit.done(s, _m("strap"), arm)
	# The keeper with the end of the strap, a little askew, below the case
	Kit.bar(_m("strap"), WRIST + Vector3(-half - 0.001, -0.026, -0.0035), WRIST + Vector3(half + 0.0012, -0.0252, -0.0035), 0.0048, arm, Rect2(0.3, 0, 0.1, 1))

func _watch() -> void:
	var w := Kit.node(arm, WRIST, Vector3(0.0, 0.0, -3.0))   # it has slipped a little round the wrist
	var steel := _m("case")
	Kit.turned(steel, [[0.0, 0.0165], [0.002, 0.0188], [0.0062, 0.0190], [0.0082, 0.0176], [0.0088, 0.0163], [0.0072, 0.0158]], 20, w)
	Kit.cut(_m("dial"), Kit.round_outline(0.0160, 20), 0.0070, Rect2(-0.018, -0.018, 0.036, 0.036), w)
	Kit.cut(_m("glass", true), Kit.round_outline(0.0160, 20), 0.0090, Rect2(-0.018, -0.018, 0.036, 0.036), w).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x: float in [-1.0, 1.0]:   # lugs
		for y: float in [-1.0, 1.0]:
			Kit.bar(steel, Vector3(x * 0.0098, y * 0.0145, 0.0042), Vector3(x * 0.0106, y * 0.0225, 0.0008), 0.0034, w, Rect2(0.2, 0.3, 0.1, 0.6))
	Kit.bar(steel, Vector3(0.0185, 0.0006, 0.0042), Vector3(0.0222, 0.0006, 0.0042), 0.0046, w, Rect2(0.5, 0.2, 0.2, 0.8))   # the crown
	# The hour hand short and fat, the minute hand long and thin: at arm's length on fat pixels only the shape tells them apart
	_hour = _needle(w, [Vector2(-0.0011, -0.003), Vector2(-0.0021, 0.0052), Vector2(0, 0.0092), Vector2(0.0021, 0.0052), Vector2(0.0011, -0.003)], 0.0075, 0.0)
	_minute = _needle(w, [Vector2(-0.0008, -0.004), Vector2(-0.0011, 0.008), Vector2(0, 0.0150), Vector2(0.0011, 0.008), Vector2(0.0008, -0.004)], 0.0079, 0.0)
	_second = _needle(w, [Vector2(-0.0004, -0.005), Vector2(-0.0003, 0.0146), Vector2(0.0003, 0.0146), Vector2(0.0004, -0.005)], 0.0083, 0.67)
	Kit.turned(steel, [[0.0072, 0.0011], [0.0086, 0.0010], [0.0087, 0.0]], 8, w, Rect2(0.7, 0.5, 0.1, 0.3))

func _needle(w: Node3D, shape: Array, z: float, u: float) -> Node3D:
	var n := Kit.node(w, Vector3.ZERO)
	var mi := Kit.cut(_m("hands"), PackedVector2Array(shape), z, Rect2(-0.002 - u * 0.012, -0.006, 0.012, 0.022), n)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n
