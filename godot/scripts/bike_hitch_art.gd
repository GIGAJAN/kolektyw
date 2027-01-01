# The home-made hitch that joins the scrap cart to the folding bike (#1184). Two meshes, one small baked picture
# (materials/bike/bike_hitch.png, tools/bake_bike_hitch.gd), one material:
#   the bracket, always on the bike: a length of flat steel hammered into a U round the rear wheel, held by the two
#     axle bolts (no two alike); on its back an upright of flat steel off an old bed frame, crooked, braced to the tail
#     of the rack with a bent rod wired on; at its top half of an old door hinge with a big bent nail through the knuckle;
#   the link, only while the cart is hitched: a short thick water pipe lashed along the cart's handle with two wide
#     wraps of inner tube and a wire twist, elbowed towards the bike and nearly level, its end hammered flat and holed
#     to drop over the nail.
#   the torch's strap, only while somebody rides (#1181, bike_hands.gd lays the torch across the bar): two turns of
#     inner tube round the torch and the bar and a twist of wire. It is drawn with the dynamo, as one mesh: both
#     turn with the bar.
#   the bottle dynamo by the front tyre (#1182, bike_lamp.gd): a dented ribbed bottle on a strip of tin, its twisted
#     wire taped to the fork and run up to the lamp. Its own mesh, built where the front stands when it is not turned.
# The bracket is built in the bike's space (+X forward, y 0 the ground), the link in the cart's (handle towards +Z).
# The nail stands on the line the cart turns about (bike.json TOW.hitchBackM), so the holed end stays on it at any fold.
# Geometry and picture pieces come from folding_bike.gd's own patch builder, so the pixels are as fat as the bike's.
extends RefCounted

const Bike := preload("res://scripts/folding_bike.gd")
const CartDims := preload("res://scripts/cart_dims.gd")

const PICTURE := "res://materials/bike/bike_hitch.png"
const ROWS := 128           # the picture is Bike.SIZE wide and this tall
const SEED := 1184
const PIN := Vector3(-0.80, 0.780, 0.0)     # bike space: where the link's holed end sits on the nail
const EYE := Vector3(0.0, 0.780, CartDims.HANDLE_Z)   # cart space: the hole in the link's flat end, at the drawbar's length
const GRIP := Vector3(-0.10, 0.852, 0.771)   # cart space: the pipe where it is lashed to the handle
const AXLE_R := Vector3(-0.50, 0.2576, 0.0758)   # the two bolts through the arms
const AXLE_L := Vector3(-0.50, 0.2559, -0.0743)
const LIFT := Vector3(0.0, 0.55, 0.0)       # the hinge and the nail were first tried low on the U: this is how far up the upright they went
const FOOT_BOLT := Vector2(-0.037, 0.207)   # z, y: the one bolt that holds the upright on the U

enum { FLAT, UPRIGHT, ROD, LEAF, BARREL, NAIL, NUT, THREAD, PIPE, TAB, RUBBER, RUBBER_PATCHED, WIRE, BOTTLE, CABLE, TAPE }

static var _cache := {}     # "bracket", "link", "strap", "dynamo", "dynamo_strap": ArrayMesh; "patches": for the painter

# ---- what the game calls ----

# The bracket on a bike model built by folding_bike.gd (it leans and rides with the bike's mesh). Safe to call twice.
static func attach(bike_model: Node3D) -> Node3D:
	var host := bike_model.get_node_or_null("Look") as Node3D
	if host == null:
		return null
	if host.has_node("Hitch"):
		return host.get_node("Hitch") as Node3D
	var mi := MeshInstance3D.new()
	mi.name = "Hitch"
	mi.mesh = _mesh("bracket")
	mi.material_override = _material()
	var pin := Marker3D.new()
	pin.name = "Pin"
	pin.position = PIN
	mi.add_child(pin)
	host.add_child(mi)
	return mi

# The link for a cart hitched to `bike_model`; it lives on the cart and holds on to the bike's nail. Null without a bracket.
static func link(bike_model: Node3D, cart: Node3D) -> Node3D:
	var pin := bike_model.get_node_or_null("Look/Hitch/Pin") as Node3D if bike_model != null else null
	if pin == null:
		return null
	var mi: MeshInstance3D = (load("res://scripts/bike_hitch_link.gd") as GDScript).new()
	mi.name = "HitchLink"
	mi.mesh = _mesh("link")
	mi.material_override = _material()
	mi.set("pin", pin)
	var home := cart.get_node_or_null("Look") as Node3D
	(home if home != null else cart).add_child(mi)
	mi.call("pose")
	return mi

# The strap that holds the rider's torch on the bar: shown or not. It rides in the dynamo's own mesh (no draw call
# more), which turns with the bar as the strap must.
static func strap(bike_model: Node3D, on: bool) -> void:
	var mi := bike_model.get_node_or_null("Look/Lamp/Dynamo") as MeshInstance3D if bike_model != null else null
	if mi != null:
		mi.mesh = _mesh("dynamo_strap" if on else "dynamo")

static func triangles() -> Dictionary:
	return {"bracket": _count(_mesh("bracket")), "link": _count(_mesh("link")), "strap": _count(_mesh("strap")), "dynamo": _count(_mesh("dynamo"))}

static func _count(m: ArrayMesh) -> int:
	return (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3

static func _material() -> StandardMaterial3D:
	if not _cache.has("material"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(PICTURE)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.9
		m.metallic_specular = 0.15
		m.cull_mode = BaseMaterial3D.CULL_DISABLED   # the loose ends of the rubber strips are single sheets
		_cache["material"] = m
	return _cache["material"]

# ---- the parts ----

static func patches() -> Array:
	if not _cache.has("patches"):
		_build()
	return _cache["patches"]

static func _mesh(which: String) -> ArrayMesh:
	if not _cache.has(which):
		_build()
	return _cache[which]

static func _build() -> void:
	var t: RefCounted = Bike.new(0.0)   # only its patch builder is wanted: the bike's own parts are dropped
	t.patches.clear()
	_bracket(t)
	var split: int = t.patches.size()
	_link(t)
	var split2: int = t.patches.size()
	_strap(t)
	var split3: int = t.patches.size()
	_dynamo(t)
	t._pack()
	var rows := 0
	for q: Dictionary in t.patches:
		rows = maxi(rows, (q["at"] as Rect2i).end.y + 1)
	if rows > ROWS:
		push_error("bike hitch: the picture is too small (%d of %d rows)" % [rows, ROWS])
	var all: Array = t.patches
	for i in all.size():
		all[i]["of"] = "bracket" if i < split else "link" if i < split2 else "strap" if i < split3 else "dynamo"
	_cache["patches"] = all
	for which: String in ["bracket", "link", "strap", "dynamo", "dynamo_strap"]:
		t.patches = all.filter(func(q: Dictionary) -> bool: return q["of"] in which.split("_"))
		# the bike's builder lays UVs out for a square picture; ours is a strip of its top rows
		var arrays := (t.mesh() as ArrayMesh).surface_get_arrays(0)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			uv[i].y *= float(Bike.SIZE) / ROWS
		arrays[Mesh.ARRAY_TEX_UV] = uv
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_cache[which] = out

static func _bracket(t: RefCounted) -> void:
	# The U of flat steel, bent the easy way: arms on edge beside the wheel, the back plate behind the tyre.
	# [place, degrees it is twisted]: hammered by eye, so no two bends match and the left arm is bowed and shorter.
	var rings := []
	var way := [[Vector3(-0.452, 0.266, 0.0745), 3.0], [Vector3(-0.560, 0.247, 0.0775), -2.0], [Vector3(-0.772, 0.209, 0.064), 6.0],
			[Vector3(-0.7895, 0.207, 0.030), 2.0], [Vector3(-0.7895, 0.209, -0.034), -3.0], [Vector3(-0.768, 0.214, -0.068), -5.0],
			[Vector3(-0.640, 0.236, -0.0765), 2.0], [Vector3(-0.478, 0.259, -0.074), -4.0]]
	for i in way.size():
		var c: Vector3 = way[i][0]
		var d: Vector3 = ((way[mini(i + 1, way.size() - 1)][0] as Vector3) - (way[maxi(i - 1, 0)][0] as Vector3)).normalized()
		var o := d.cross(Vector3.UP).normalized()
		var u := o.cross(d).rotated(d, deg_to_rad(float(way[i][1])))
		o = d.cross(u)
		rings.append([c + u * 0.013 + o * 0.002, c + u * 0.013 - o * 0.002, c - u * 0.013 - o * 0.002, c - u * 0.013 + o * 0.002, c + u * 0.013 + o * 0.002])
	t._grid(FLAT, rings, true)
	for r: Array in [rings[0], rings[-1]]:
		t._grid(FLAT, [[r[0], r[3]], [r[1], r[2]]], false)
	# The upright on the back plate: flat steel, bowed and twisted, not plumb; it stops just under the link's flat end
	var post := []
	for q: Array in [[Vector3(-0.7935, 0.183, -0.036), 0.0], [Vector3(-0.803, 0.40, -0.050), 5.0], [Vector3(-0.7925, 0.66, -0.035), -4.0], [Vector3(-0.7895, 0.772, -0.028), 0.0]]:
		var c: Vector3 = q[0]
		var w := Vector3(0, 0, 0.013).rotated(Vector3.UP, deg_to_rad(float(q[1])))
		var f := Vector3(0.002, 0, 0).rotated(Vector3.UP, deg_to_rad(float(q[1])))
		post.append([c + w + f, c - w + f, c - w - f, c + w - f, c + w + f])
	t._grid(UPRIGHT, post, true)
	t._grid(UPRIGHT, [[post[3][0], post[3][3]], [post[3][1], post[3][2]]], false)
	# and its brace: a rod bent round the upright, forward over the mudguard, hooked along the tail of the rack
	t._tube(ROD, [Vector3(-0.7975, 0.602, -0.040), Vector3(-0.722, 0.588, -0.052), Vector3(-0.654, 0.553, -0.046), Vector3(-0.598, 0.561, -0.066)], [0.0045], 3)
	# Half of an old door hinge at the top, a little askew: its leaf, and the knuckle the nail goes through
	t._box(LEAF, Vector3(-0.7927, 0.207, -0.027) + LIFT, Vector3(0.0024, 0.044, 0.052), Vector3(4, 0, 0))
	t._tube(BARREL, [Vector3(-0.8005, 0.2265, 0.001) + LIFT, Vector3(-0.8005, 0.226, 0.001) + LIFT, Vector3(-0.8005, 0.186, 0.001) + LIFT, Vector3(-0.8005, 0.1855, 0.001) + LIFT], [0.0, 0.0078, 0.0078, 0.0], 5)
	# The nail: a flat head, the shank down through the knuckle and bent over underneath so that it cannot jump out
	t._tube(NAIL, [Vector3(-0.7995, 0.2475, 0.0015) + LIFT, Vector3(-0.7995, 0.247, 0.0015) + LIFT, Vector3(-0.7997, 0.2435, 0.0013) + LIFT, Vector3(-0.7997, 0.243, 0.0013) + LIFT], [0.0, 0.0105, 0.010, 0.0], 5)
	t._tube(NAIL, [Vector3(-0.7997, 0.243, 0.0013) + LIFT, Vector3(-0.8005, 0.172, 0.0) + LIFT, Vector3(-0.806, 0.158, 0.016) + LIFT, Vector3(-0.811, 0.156, 0.036) + LIFT, Vector3(-0.8112, 0.156, 0.0365) + LIFT], [0.004, 0.004, 0.004, 0.003, 0.0], 3)
	# The two bolts through the arms, by the axle: a hex nut on the right, a square nut on a bolt far too long on the left
	t._tube(NUT, [AXLE_R + Vector3(0, 0, 0.002), AXLE_R + Vector3(0, 0.0005, 0.0135), AXLE_R + Vector3(0, 0.0005, 0.014)], [0.012, 0.012, 0.0], 6)
	t._tube(NUT, [AXLE_L + Vector3(0, 0, -0.002), AXLE_L + Vector3(0.001, 0, -0.012), AXLE_L + Vector3(0.001, 0, -0.0125)], [0.0105, 0.0105, 0.0045], 4)
	t._tube(THREAD, [AXLE_L + Vector3(0.001, 0, -0.0125), AXLE_L + Vector3(0.002, 0.003, -0.038), AXLE_L + Vector3(0.002, 0.003, -0.0385)], [0.0045, 0.0042, 0.0], 4)

static func _link(t: RefCounted) -> void:
	# The pipe: along the handle, an elbow, then the short run to the hook, sagging a little; a dent half way
	t._tube(PIPE, [Vector3(-0.2505, 0.851, 0.771), Vector3(-0.25, 0.851, 0.771), Vector3(0.015, 0.853, 0.771), Vector3(0.047, 0.850, 0.790), Vector3(0.050, 0.842, 0.830),
			Vector3(0.030, 0.812, 0.950), Vector3(0.006, 0.789, 1.045), Vector3(0.0058, 0.7889, 1.0455)], [0.0, 0.016, 0.016, 0.016, 0.016, 0.0145, 0.014, 0.0], 5)
	# its end hammered flat and wide, a hole punched through for the nail (painted: the nail fills it); not quite in line
	var tab := []
	for q: Array in [[Vector3(0.008, 0.787, 1.035), 0.014], [Vector3(-0.001, EYE.y + 0.0005, 1.075), 0.024], [Vector3(0.002, EYE.y, 1.132), 0.021]]:
		var c: Vector3 = q[0]
		var w := Vector3(float(q[1]), 0.0, 0.0).rotated(Vector3.UP, 0.12)
		tab.append([c + w + Vector3(0, 0.003, 0), c - w + Vector3(0, 0.003, 0), c - w - Vector3(0, 0.003, 0), c + w - Vector3(0, 0.003, 0), c + w + Vector3(0, 0.003, 0)])
	t._grid(TAB, tab, true)
	t._grid(TAB, [[tab[2][0], tab[2][3]], [tab[2][1], tab[2][2]]], false)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	# Inner tube, two wide wraps of two turns each, the second turn over the first and askew; each leaves an end hanging.
	# One strip has an old patch on it.
	t._grid(RUBBER_PATCHED, [_wrap(rng, -0.232, 0.010, 0.003), _wrap(rng, -0.203, -0.006, 0.003)], true)
	t._grid(RUBBER, [_wrap(rng, -0.210, -0.012, 0.0065), _wrap(rng, -0.184, 0.008, 0.006)], true)
	t._grid(RUBBER, [[Vector3(-0.205, 0.836, 0.776), Vector3(-0.180, 0.835, 0.772)], [Vector3(-0.214, 0.775, 0.790), Vector3(-0.190, 0.781, 0.779)], [Vector3(-0.205, 0.728, 0.781), Vector3(-0.186, 0.741, 0.770)]], false)
	t._grid(RUBBER, [_wrap(rng, -0.078, -0.010, 0.003), _wrap(rng, -0.052, -0.012, 0.003)], true)
	t._grid(RUBBER, [_wrap(rng, -0.058, 0.016, 0.007), _wrap(rng, -0.030, 0.010, 0.006)], true)
	t._grid(RUBBER, [[Vector3(-0.050, 0.880, 0.742), Vector3(-0.030, 0.880, 0.750)], [Vector3(-0.072, 0.925, 0.722), Vector3(-0.058, 0.932, 0.738)]], false)
	# and between them a turn of fence wire, its two ends twisted together with pliers and left sticking out
	t._grid(WIRE, [_wrap(rng, -0.132, 0.006, 0.001), _wrap(rng, -0.126, 0.007, 0.001)], true)
	t._tube(WIRE, [Vector3(-0.129, 0.879, 0.740), Vector3(-0.121, 0.899, 0.730), Vector3(-0.136, 0.921, 0.736)], [0.0024, 0.0022, 0.0016], 3)

# Round the torch lying across the bar (bike_hands.gd TORCH_AT) and under the bar: bike space.
static func _strap(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 7
	var turn := func(x: float, slant: float, out: float) -> Array:
		var ring := []
		for q: Vector2 in [Vector2(0.055, 0.9625), Vector2(0.0725, 0.953), Vector2(0.0735, 0.930), Vector2(0.066, 0.899), Vector2(0.048, 0.894), Vector2(0.036, 0.922), Vector2(0.0375, 0.953)]:
			var o := (q - Vector2(0.055, 0.935)).normalized() * (out + rng.randf_range(0.0, 0.002))
			ring.append(Vector3(x + slant * (q.y - 0.93) / 0.03 + rng.randf_range(-0.0012, 0.0012), q.y + o.y, q.x + o.x))
		ring.append(ring[0])
		return ring
	t._grid(RUBBER, [turn.call(0.226, 0.006, 0.0015), turn.call(0.248, -0.004, 0.0015)], true)
	t._grid(RUBBER, [turn.call(0.243, -0.007, 0.004), turn.call(0.264, 0.005, 0.0035)], true)
	t._grid(RUBBER, [[Vector3(0.246, 0.900, 0.050), Vector3(0.262, 0.899, 0.060)], [Vector3(0.243, 0.868, 0.046), Vector3(0.255, 0.862, 0.058)]], false)
	t._grid(WIRE, [turn.call(0.289, 0.004, 0.0008), turn.call(0.2945, 0.005, 0.0008)], true)
	t._tube(WIRE, [Vector3(0.292, 0.963, 0.056), Vector3(0.298, 0.979, 0.064), Vector3(0.287, 0.992, 0.060)], [0.0022, 0.002, 0.0015], 3)

# The dynamo on the right fork blade (the bike's own picture has a plain stub there: this stands round it). Bike space.
static func _dynamo(t: RefCounted) -> void:
	# cap, ribbed body knocked in on one side, the knurled wheel that rubs the tyre
	t._tube(BOTTLE, [Vector3(0.3795, 0.4690, 0.048), Vector3(0.3793, 0.4685, 0.048), Vector3(0.376, 0.461, 0.048), Vector3(0.3665, 0.432, 0.0525), Vector3(0.352, 0.400, 0.050),
			Vector3(0.3517, 0.3993, 0.050), Vector3(0.343, 0.377, 0.050), Vector3(0.3428, 0.3765, 0.050)], [0.0, 0.008, 0.017, 0.0145, 0.017, 0.0125, 0.0125, 0.0], 5)
	# a strip of tin from the fork blade round the bottle
	var plate := []
	for q: Array in [[Vector3(0.409, 0.452, 0.0655), 8.0], [Vector3(0.383, 0.440, 0.0700), -6.0], [Vector3(0.357, 0.430, 0.0680), 14.0]]:
		var c: Vector3 = q[0]
		var up := Vector3(0.0, 0.0095, 0.0).rotated(Vector3.BACK, deg_to_rad(float(q[1])))
		plate.append([c + up + Vector3(0, 0, 0.0012), c + up - Vector3(0, 0, 0.0012), c - up - Vector3(0, 0, 0.0012), c - up + Vector3(0, 0, 0.0012), c + up + Vector3(0, 0, 0.0012)])
	t._grid(FLAT, plate, true)
	# two wires twisted together, up the fork blade and the head tube to the back of the lamp
	t._tube(CABLE, [Vector3(0.3795, 0.468, 0.048), Vector3(0.389, 0.492, 0.064), Vector3(0.377, 0.535, 0.067), Vector3(0.362, 0.640, 0.030), Vector3(0.364, 0.716, 0.004)], [0.0030], 3)
	# insulating tape round the blade and the wire, its end come unstuck
	var rings := []
	for y: float in [0.494, 0.510]:
		var ring := []
		for q: Vector2 in [Vector2(0.3905, 0.050), Vector2(0.386, 0.070), Vector2(0.368, 0.0715), Vector2(0.359, 0.052), Vector2(0.372, 0.0355)]:
			ring.append(Vector3(q.x + (0.502 - y) * 0.32, y + (q.y - 0.05) * 0.18, q.y))
		ring.append(ring[0])
		rings.append(ring)
	t._grid(TAPE, rings, true)
	t._grid(TAPE, [[Vector3(0.385, 0.497, 0.070), Vector3(0.383, 0.511, 0.071)], [Vector3(0.400, 0.490, 0.079), Vector3(0.402, 0.503, 0.082)]], false)

# One turn round the handle's grip and the pipe beside it, at `x`; `slant` = how far it runs askew, `out` = how loose.
static func _wrap(rng: RandomNumberGenerator, x: float, slant: float, out: float) -> Array:
	var ring := []
	var hull := [Vector2(0.722, 0.878), Vector2(0.758, 0.879), Vector2(0.789, 0.862), Vector2(0.789, 0.842), Vector2(0.770, 0.833), Vector2(0.722, 0.842)]
	var mid := Vector2(0.755, 0.857)
	for i in hull.size():
		var q: Vector2 = hull[i] + (hull[i] - mid).normalized() * (out + rng.randf_range(0.0, 0.0025))
		ring.append(Vector3(x + slant * (q.y - mid.y) / 0.017 * 0.5 + rng.randf_range(-0.0015, 0.0015), q.y, q.x))
	ring.append(ring[0])
	return ring

# ---- the picture ----

var _big := _noise(6.0, 0)
var _mid := _noise(24.0, 1)
var _fine := _noise(85.0, 2)

static func _noise(per_metre: float, i: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = SEED + i
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	n.frequency = per_metre
	return n

static func paint() -> Image:
	return (load("res://scripts/bike_hitch_art.gd") as GDScript).new()._paint()

func _paint() -> Image:
	var img := Image.create_empty(Bike.SIZE, ROWS, false, Image.FORMAT_RGBA8)
	img.fill(Palette.RUST)
	for q: Dictionary in patches():
		var at: Rect2i = q["at"]
		for y in range(-1, at.size.y + 1):
			for x in range(-1, at.size.x + 1):
				var uv := Vector2((x + 0.5) / at.size.x, (y + 0.5) / at.size.y)
				var w: Array = Bike.point(q, uv.x, uv.y)
				img.set_pixel(at.position.x + x, at.position.y + y, _colour(q["of"] == "bracket", q["m"], w[0], w[1], uv.x * q["size"].x, clampf(uv.y, 0.0, 1.0)))
	return img

static func _shade(c: Color, k: float) -> Color:
	return Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0), 1.0)

# p, n = place and direction (bike space for the bracket, cart space for the link); s = metres along, t = 0..1 round.
func _colour(on_bike: bool, m: int, p: Vector3, n: Vector3, s: float, t: float) -> Color:
	var big := _big.get_noise_3dv(p)
	var mid := _mid.get_noise_3dv(p)
	var fine := _fine.get_noise_3dv(p)
	var c: Color
	match m:
		FLAT:
			c = _flat_steel(p, n, big, mid, fine)
		UPRIGHT:
			c = _upright(p, n, big, mid, fine)
		ROD:  # ribbed bar, wired on at both ends
			c = Palette.RUST.lerp(Palette.SOOT, 0.55) if fposmod(s / 0.0134 + t, 1.0) < 0.42 else Palette.RUST.lerp(Palette.RUST_BRIGHT, clampf(0.3 + mid * 1.4, 0.0, 0.8))
			if s < 0.02 or (s > 0.135 and s < 0.16):
				c = Palette.PHONE_GREY if fposmod(s, 0.0067) < 0.0034 else Palette.LEAD_GREY.lerp(Palette.RUST, 0.4)
		LEAF:  # what is left of the door's cream oil paint, two screw holes, one still with a rusted-in screw
			c = Palette.PLASTER.lerp(Palette.DIRT, clampf(0.35 + mid * 0.8, 0.1, 0.8)) if big * 0.6 + mid + fine * 0.7 > -0.05 else Palette.RUST.lerp(Palette.SOOT, 0.3)
			if Vector2(p.z + 0.040, p.y - LIFT.y - 0.219).length() < 0.0055:
				c = Palette.NEAR_BLACK
			if Vector2(p.z + 0.019, p.y - LIFT.y - 0.196).length() < 0.007:
				c = Palette.RUST_BRIGHT if Vector2(p.z + 0.019, p.y - LIFT.y - 0.196).length() > 0.0035 else Palette.SOOT
			elif absf(p.z + 0.019 + fine * 0.004) < 0.0035 and p.y - LIFT.y < 0.196:  # rust running down from it
				c = c.lerp(Palette.RUST_BRIGHT, 0.75)
		BARREL:  # three knuckles of a five-knuckle hinge: dark gaps where the other half sat
			c = Palette.NEAR_BLACK if fposmod(p.y - LIFT.y - 0.186, 0.0134) > 0.0095 else Palette.STEEL_DARK.lerp(Palette.RUST, clampf(0.55 + mid * 1.5, 0.0, 1.0))
			if p.y - LIFT.y > 0.2255:  # the top, polished by the link riding on it
				c = Palette.LEAD_GREY.lerp(Palette.PHONE_GREY, clampf(0.4 + fine, 0.0, 1.0))
		NAIL:
			c = Palette.LEAD_GREY.lerp(Palette.PHONE_GREY, clampf(0.35 + fine * 0.9, 0.0, 1.0))
			if p.y - LIFT.y < 0.19 or mid + fine * 0.6 > 0.25:
				c = Palette.RUST.lerp(Palette.RUST_BRIGHT, clampf(0.15 + fine, 0.0, 0.7))
			if p.y - LIFT.y > 0.2465 and Vector2(p.x + 0.7995, p.z - 0.0015).length() < 0.0045:  # the hammer's dent in the head
				c = Palette.STEEL_DARK
		NUT:
			c = Palette.SOOT.lerp(Palette.RUST, clampf(0.5 + mid * 1.6, 0.0, 1.0))
			if absf(fposmod(t * (6.0 if p.z > 0.0 else 4.0), 1.0) - 0.5) > 0.36:  # the corners a spanner has rounded
				c = Palette.RUST_BRIGHT.lerp(Palette.LEAD_GREY, 0.25 if fine > 0.0 else 0.0)
			if Vector2(p.x - AXLE_R.x, p.y - AXLE_R.y).length() < 0.005 and p.z > 0.085:  # the axle's end in the nut
				c = Palette.NEAR_BLACK.lerp(Palette.LEAD_GREY, 0.5)
		THREAD:
			c = Palette.SOOT if fposmod(s + t * 0.0067, 0.0067) < 0.003 else Palette.RUST_BRIGHT.lerp(Palette.LEAD_GREY, clampf(0.3 + mid, 0.0, 0.7))
		PIPE, TAB:
			c = _pipe(m == TAB, p, s, t, big, mid, fine)
		RUBBER, RUBBER_PATCHED:
			c = _rubber(m == RUBBER_PATCHED, p, s, t, big, mid, fine)
		BOTTLE:  # black cap, cast ribs gone dull, a scraped dent, the knurled wheel
			if s < 0.009:
				c = Palette.FELT_BLACK.lerp(Palette.FELT_GREY, clampf(0.3 + fine, 0.0, 0.7))
			elif s > 0.076:
				c = Palette.NEAR_BLACK if fposmod(t * 12.0, 1.0) < 0.5 else Palette.LEAD_GREY.lerp(Palette.RUST, clampf(0.2 + mid, 0.0, 0.6))
			else:
				c = Palette.LEAD_GREY.lerp(Palette.STEEL_DARK, 0.5) if fposmod(s, 0.0067) < 0.0030 else Palette.LEAD_GREY.lerp(Palette.PHONE_GREY, clampf(0.35 + fine, 0.0, 0.8))
				if big + mid * 0.9 + fine * 0.4 > 0.22:
					c = Palette.RUST.lerp(Palette.RUST_BRIGHT, clampf(0.2 + fine, 0.0, 0.6))
				if Vector2(p.y - 0.432, p.x - 0.3665).length() < 0.012 and fine > -0.25:
					c = Palette.SOOT.lerp(Palette.PHONE_GREY, 0.5 if fine > 0.25 else 0.0)
		CABLE:  # one strand black, one that was red
			c = Palette.FELT_BLACK if fposmod(s / 0.010 + t, 1.0) < 0.5 else Palette.OXIDE_RED.lerp(Palette.DIRT, clampf(0.3 + mid, 0.0, 0.7))
		TAPE:
			c = Palette.FELT_BLACK.lerp(Palette.FELT_GREY, clampf(0.25 + mid * 1.2 + fine * 0.5, 0.0, 0.8))
			if fposmod(s, 0.0067) < 0.0012:
				c = Palette.NEAR_BLACK
		_:  # fence wire: galvanised once
			c = Palette.PHONE_GREY if fposmod(s / 0.009 + t, 1.0) < 0.5 else Palette.LEAD_GREY
			if mid + fine * 0.5 > 0.05:
				c = Palette.RUST.lerp(Palette.RUST_BRIGHT, 0.4)
	if on_bike:  # mud thrown up by the rear wheel, most of it low and on the inside
		var mud := clampf((0.235 - p.y) * 5.0 + mid * 0.6 + fine * 0.4 - 0.12, 0.0, 1.0)
		if mud > 0.2 and m != NAIL:
			c = c.lerp(Palette.DIRT if fine > -0.15 else Palette.MUD, 0.7 if mud > 0.42 else 0.4)
	return _shade(c, 0.95 + 0.16 * n.y + fine * 0.14 + big * 0.12)

# Flat bar that lay outside for years before somebody bent it: rust all over, black mill scale left in patches, bare
# bright dents where the hammer landed at the bends, a ring where each washer sat and rust running down from the bolts.
func _flat_steel(p: Vector3, n: Vector3, big: float, mid: float, fine: float) -> Color:
	var bend := clampf(1.0 - Vector2(p.x + 0.782, absf(p.z) - 0.058).length() / 0.035, 0.0, 1.0) if p.y < 0.25 else 0.0
	if bend > 0.25 and fine > 0.36 - bend * 0.25:
		return Palette.STEEL_DARK.lerp(Palette.PHONE_GREY, clampf(0.25 + bend * 0.3 + mid, 0.1, 0.55))
	for bolt: Vector3 in [AXLE_R, AXLE_L]:
		if signf(p.z) != signf(bolt.z) or absf(n.z) < 0.5 or (p.z > 0.0) != (n.z > 0.0):
			continue
		var r := Vector2(p.x - bolt.x, p.y - bolt.y).length()
		if r < 0.0165 and r > 0.011:   # the washer's print (one bolt never had one: a smaller, darker ring)
			return Palette.LEAD_GREY.lerp(Palette.RUST, 0.35) if bolt.z > 0.0 else Palette.SOOT
		if p.y < bolt.y and absf(p.x - bolt.x + mid * 0.006) < 0.0075:
			return Palette.RUST_BRIGHT.lerp(Palette.RUST, clampf((bolt.y - p.y) * 30.0, 0.0, 0.6))
	var r := 0.18 + big * 0.9 + mid * 0.7 + fine * 0.3
	if r > 0.52:
		return Palette.RUST_BRIGHT.lerp(Palette.RUST, 0.45)
	if r > 0.0:
		return Palette.RUST.lerp(Palette.SOOT, clampf(0.3 - mid * 0.9, 0.0, 0.7))
	if absf(n.y) > 0.6 and fine > -0.2:  # the edges, rubbed
		return Palette.RUST_BRIGHT.lerp(Palette.LEAD_GREY, 0.3)
	return Palette.STEEL_DARK.lerp(Palette.LEAD_GREY, clampf(0.2 + fine * 0.5, 0.0, 0.5))

# The upright was a rail of an iron bed: the same rusty flat bar, with flakes of its red primer left, the bolt that
# holds it on the U, the wire that binds the brace, and rust running down from the hinge.
func _upright(p: Vector3, n: Vector3, big: float, mid: float, fine: float) -> Color:
	var c := _flat_steel(p, n, big, mid, fine)
	if big * 0.7 - mid + fine * 0.4 > 0.12:
		c = Palette.OXIDE_RED.lerp(Palette.SOOT, clampf(0.25 + fine * 0.8, 0.0, 0.6))
	if p.y > 0.585 and p.y < 0.615:
		c = Palette.LEAD_GREY if fposmod(p.y + p.z * 0.4, 0.0067) < 0.0034 else Palette.SOOT.lerp(Palette.RUST, 0.5)
	elif p.y < 0.735 and p.y > 0.735 - 0.12 * (0.6 + mid) and absf(p.z + 0.03 + fine * 0.006) < 0.006:
		c = Palette.RUST_BRIGHT.lerp(Palette.RUST, clampf((0.735 - p.y) * 7.0, 0.0, 0.7))
	var bolt := Vector2(p.z - FOOT_BOLT.x, p.y - FOOT_BOLT.y).length()
	if n.x < -0.3 and bolt < 0.0105:
		c = Palette.SOOT if bolt > 0.0075 else Palette.LEAD_GREY.lerp(Palette.RUST_BRIGHT, 0.5 if fine > 0.0 else 0.15)
	elif n.x < -0.3 and p.y < FOOT_BOLT.y and absf(p.z - FOOT_BOLT.x) < 0.005:
		c = Palette.RUST_BRIGHT
	return c

# Galvanised water pipe from somebody's garden: the zinc is left in grey islands, the rest is rust, old and dark;
# pipe thread at the handle end, burnt black where it was heated to bend, bare dents on the flattened end round the hole.
func _pipe(tab: bool, p: Vector3, s: float, t: float, big: float, mid: float, fine: float) -> Color:
	var r := 0.2 + big * 1.1 + mid * 0.6 + fine * 0.25
	var c := Palette.LEAD_GREY.lerp(Palette.PHONE_GREY, clampf(0.1 + fine * 0.7, 0.0, 0.45)).lerp(Palette.SOOT, clampf(0.2 - mid, 0.0, 0.5))
	if r > 0.5:
		c = Palette.RUST.lerp(Palette.RUST_BRIGHT, clampf(0.25 + fine, 0.0, 0.8))
	elif r > 0.02:
		c = Palette.RUST.lerp(Palette.SOOT, clampf(0.45 - mid * 1.2, 0.0, 0.8))
	elif absf(_fine.get_noise_3d(p.x * 3.0, p.y * 0.25, p.z * 3.0)) < 0.06:   # a rust run down the zinc
		c = Palette.RUST
	if not tab and s < 0.035:
		c = Palette.SOOT if fposmod(s + t * 0.0067, 0.0067) < 0.0034 else Palette.RUST_BRIGHT.lerp(Palette.LEAD_GREY, 0.4)
	var burnt := 1.0 - Vector2(p.x - 0.045, p.z - 0.79).length() / 0.075   # the elbow
	if burnt + fine * 0.5 > 0.3:
		c = Palette.SOOT.lerp(Palette.STEEL_DARK, clampf(0.5 + mid * 2.0, 0.0, 1.0)).lerp(Palette.OXIDE_RED, 0.25 if fine > 0.2 else 0.0)
	if tab:
		var hole := Vector2(p.x - EYE.x, p.z - EYE.z).length()
		if hole < 0.0065:
			c = Palette.NEAR_BLACK
		elif fine > 0.1 or hole < 0.011:   # hammer marks, and the ring the nail's head has worn
			c = Palette.LEAD_GREY.lerp(Palette.PHONE_GREY, clampf(0.15 + mid * 1.5, 0.0, 0.45))
	return c

# Inner tube that has gone grey and hard: cracks across it, black at the cut edges, an old red patch on the wide strip.
func _rubber(patched: bool, p: Vector3, s: float, t: float, big: float, mid: float, fine: float) -> Color:
	var c := Palette.CONCRETE_DARK.lerp(Palette.CONCRETE, clampf(0.25 + big * 1.0 + mid * 0.8, 0.0, 0.6))
	if absf(s - 0.013) < 0.0025:   # the edge of the turn underneath
		c = Palette.FELT_GREY
	if absf(_mid.get_noise_3d(p.x * 0.3, p.y * 4.0, p.z * 4.0)) < 0.07:
		c = Palette.NEAR_BLACK
	elif fine > 0.38:
		c = Palette.FELT_GREY
	if patched and t > 0.06 and t < 0.36 and s > 0.005 and s < 0.027:
		c = Palette.OXIDE_RED.lerp(Palette.DIRT, clampf(0.3 + mid * 1.2, 0.0, 0.7))
		if t < 0.085 or t > 0.335 or s < 0.008 or s > 0.024:
			c = Palette.FELT_BLACK
	return c
