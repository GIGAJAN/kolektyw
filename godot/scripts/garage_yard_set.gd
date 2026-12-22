# The garage yard (#687): a row of brick lock-ups at night, one bare bulb on a wire, wet ground, a drum with a tin for the money and
# one real vehicle for every vehicle in data/vehicles.json. Only looked at from one camera (nobody walks here): no collisions.
# x is right, z towards the player, the doors stand at z 0, the ground is y 0. Pictures: garage_yard_art.gd (materials/garage/).
extends "res://scripts/bench_set.gd"

const Art := preload("res://scripts/garage_yard_art.gd")
const Rides := preload("res://scripts/garage_yard_rides.gd")

const TIN_Y := 0.88  # the drum's lid

var rides := {}   # vehicle id -> Node3D at its place; its parts are in `bits`
var bits := {}    # vehicle id -> {owned, current, card (nodes or null), leaf, chain (of its garage)}
var tin: Node3D
var bulb: Node3D

func _init() -> void:
	dir = Art.DIR

func build(cfg: Dictionary) -> void:
	_rng.seed = 687
	_yard()
	_row(cfg)
	_wire(cfg["lamp"])
	_drum(cfg["drum"])
	for id: String in cfg["spots"]:
		_garage(id, cfg["spots"][id], cfg["garage"])
		_ride(id, cfg["spots"][id], cfg["headlamps"])
	hang_lamp(cfg)
	_lamp.spot_angle_attenuation = 0.7
	var moon := DirectionalLight3D.new()  # what the sky over a town gives: just enough to see where things stand
	moon.light_color = Palette.DAYLIGHT_COLD
	moon.light_energy = float(cfg["sky"]["energy"])
	moon.light_specular = 0.0
	moon.rotation_degrees = Vector3(cfg["sky"]["dir"][0], cfg["sky"]["dir"][1], 0.0)
	add_child(moon)

# The bulb hangs on a hook: it is pulled along the wire to the vehicle you use.
func lamp_over(x: float) -> void:
	_lamp_at.x = x
	_lamp_aim.x = x

func lamp_x() -> float:
	return _lamp_at.x

func animate(t: float, cfg: Dictionary) -> void:
	super.animate(t, cfg)
	if bulb != null:
		bulb.position = _lamp.position + Vector3(0, 0.1, 0)

# ---- the place ----

# An upright picture that faces the player; `r` in metres, `part` = the piece of the picture.
static func _front(st: SurfaceTool, r: Rect2, z: float, part := Rect2(0, 0, 1, 1)) -> void:
	_quad(st, Vector3(r.position.x, r.end.y, z), Vector3(r.end.x, r.end.y, z), Vector3(r.end.x, r.position.y, z), Vector3(r.position.x, r.position.y, z), part)

func _yard() -> void:
	for q: Array in [["ground", 0.0], ["puddle", 0.006]]:
		var st := _st()
		var a := Art.YARD.position
		var b := Art.YARD.end
		_quad(st, Vector3(a.x, q[1], a.y), Vector3(b.x, q[1], a.y), Vector3(b.x, q[1], b.y), Vector3(a.x, q[1], b.y))
		_done(st, q[0]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := mat("puddle")  # the only thing here that shines: the bulb and the headlamps lie on it
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	water.roughness = 0.22
	water.metallic_specular = 0.7
	var st := _st()
	_front(st, Rect2(-19, -1, 38, 13), -14.0)
	_done(st, "sky").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat("sky").shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _row(cfg: Dictionary) -> void:
	var g: Dictionary = cfg["garage"]
	var half: float = g["half"]
	var top: float = g["top"]
	var open: Array = (cfg["spots"] as Dictionary).values().map(func(s: Dictionary) -> float: return s["garage"])
	# The wall: one picture, the gates cut out of it
	var cuts: Array = open + cfg["shut"]
	cuts.sort()
	var st := _st()
	var x := -8.0
	for c: float in cuts:
		_wall_bit(st, x, c - half, 0.0)
		_wall_bit(st, maxf(c - half, -8.0), minf(c + half, 8.0), top)
		x = c + half
	_wall_bit(st, x, 8.0, 0.0)
	_done(st, "row")
	st = _st()
	_quad(st, Vector3(-8, 2.72, 0.22), Vector3(8, 2.76, 0.22), Vector3(8, 2.5, 0.22), Vector3(-8, 2.47, 0.22))
	_quad(st, Vector3(-8, 3.0, -5.6), Vector3(8, 3.0, -5.6), Vector3(8, 2.76, 0.22), Vector3(-8, 2.72, 0.22), Rect2(0, 0, 1, 0.4))
	_quad(st, Vector3(-8, 2.47, 0.22), Vector3(8, 2.5, 0.22), Vector3(8, 2.5, 0.0), Vector3(-8, 2.47, 0.0), Rect2(0, 0.8, 1, 0.2))
	_done(st, "eaves")
	for i in (cfg["shut"] as Array).size():  # the neighbours' garages, shut for the winter
		st = _st()
		_front(st, Rect2(cfg["shut"][i] - half, 0, half * 2.0, top), -0.05)
		_done(st, "door%d" % [0, 4][i % 2])

func _wall_bit(st: SurfaceTool, x0: float, x1: float, y0: float) -> void:
	if x1 - x0 > 0.01:
		_front(st, Rect2(x0, y0, x1 - x0, 2.75 - y0), 0.0, Rect2((x0 + 8.0) / 16.0, 0.0, (x1 - x0) / 16.0, 1.0 - y0 / 2.75))

# The bay behind an open gate and its two leaves. The price is chalked on the inner side of the leaf that swings right back.
func _garage(id: String, s: Dictionary, g: Dictionary) -> void:
	var c: float = s["garage"]
	var half: float = g["half"]
	var top: float = g["top"]
	var deep: float = g["depth"]
	var st := _st()
	_front(st, Rect2(c - half - 0.2, 0, half * 2.0 + 0.4, top + 0.15), -deep)
	for side: float in [-1.0, 1.0]:
		var x := c + side * (half + 0.2)
		_quad(st, Vector3(x, top + 0.15, 0), Vector3(x, top + 0.15, -deep), Vector3(x, 0, -deep), Vector3(x, 0, 0), Rect2(0, 0, 0.5, 1))
		_quad(st, Vector3(c + side * half, top, 0), Vector3(c + side * half, top, -0.25), Vector3(c + side * half, 0, -0.25), Vector3(c + side * half, 0, 0), Rect2(0.7, 0, 0.1, 1))
	_quad(st, Vector3(c - half, top + 0.15, -deep), Vector3(c + half, top + 0.15, -deep), Vector3(c + half, top + 0.15, 0), Vector3(c - half, top + 0.15, 0), Rect2(0, 0, 0.3, 0.3))
	_done(st, "inside")
	st = _st()  # its floor is the same poured concrete as the apron outside
	_quad(st, Vector3(c - half - 0.2, 0, -deep), Vector3(c + half + 0.2, 0, -deep), Vector3(c + half + 0.2, 0, -0.95), Vector3(c - half - 0.2, 0, -0.95), Rect2((c + 6.5) / 16.0, 0.0, 0.18, 0.13))
	_done(st, "ground")
	var pic := "door%d" % (1 + (rides.size() % 3))
	var price_side := 0 if float(s["leaves"][0]) > float(s["leaves"][1]) else 1
	bits[id] = {"owned": null, "current": null, "card": null, "leaf": null, "chain": null}
	for i in 2:
		var away := -1.0 if i == 1 else 1.0  # from the hinge towards the middle of the gate
		var leaf := Node3D.new()
		leaf.position = Vector3(c - away * half, 0.03, 0.02)
		leaf.rotation.y = deg_to_rad(float(s["leaves"][i])) * -away
		add_child(leaf)
		st = _st()
		var x0 := minf(0.0, away * half)
		_front(st, Rect2(x0, 0, half, top), 0.02, Rect2(0.5 * i, 0, 0.5, 1))
		_done(st, pic, leaf)
		st = _st()  # as seen from inside, the hinges on the left (or the picture turned over)
		var a := Vector3(0, top, -0.02)
		var b := Vector3(away * half, top, -0.02)
		if i == price_side and i == 0:  # its writing must not come out as in a mirror: the hinges are on the right here
			_quad(st, b, a, Vector3(a.x, 0, -0.02), Vector3(b.x, 0, -0.02))
		else:
			_quad(st, a, b, Vector3(b.x, 0, -0.02), Vector3(a.x, 0, -0.02))
		var back := _done(st, "door_in", leaf)
		st = _st()
		_quad(st, Vector3(away * half, top, 0.02), Vector3(away * half, top, -0.02), Vector3(away * half, 0, -0.02), Vector3(away * half, 0, 0.02), Rect2(0, 0, 0.03, 1))
		_done(st, "door_in", leaf)
		if i == price_side:
			back.material_override = _new_mat(null)
			bits[id]["leaf"] = back
	st = _st()  # the chain across the gate hangs through
	for i in 8:
		var k0 := i / 8.0
		var k1 := (i + 1) / 8.0
		var y0 := 0.72 - sin(k0 * PI) * 0.22
		var y1 := 0.72 - sin(k1 * PI) * 0.22
		_quad(st, Vector3(c - half + k0 * 2.0 * half, y0 + 0.06, 0.06), Vector3(c - half + k1 * 2.0 * half, y1 + 0.06, 0.06), Vector3(c - half + k1 * 2.0 * half, y1 - 0.06, 0.06), Vector3(c - half + k0 * 2.0 * half, y0 - 0.06, 0.06), Rect2(k0, 0, 0.125, 1))
	bits[id]["chain"] = _done(st, "chain")
	mat("chain").transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR

func _wire(l: Dictionary) -> void:
	var st := _st()
	var pts := []
	for i in 13:
		var x := -9.0 + i * 1.5
		pts.append(Vector3(x, float(l["pos"][1]) + 0.28 + 0.0035 * x * x, float(l["pos"][2])))
	_tube(st, pts, 0.012, 3)
	_done(st, "res://materials/title/steel.png")
	bulb = Node3D.new()
	add_child(bulb)
	st = _st()
	_tube(st, [Vector3(0, 0.22, 0), Vector3(0.01, 0.1, 0), Vector3(0, 0.0, 0)], 0.01, 3)
	_cy(st, _at(Vector3(0, -0.06, 0)), 0.035, 0.028, 0.09, 6)
	_done(st, "res://materials/title/steel.png", bulb).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	st = _st()
	_cy(st, _at(Vector3(0, -0.13, 0)), 0.03, 0.055, 0.05, 7)
	_cy(st, _at(Vector3(0, -0.08, 0)), 0.055, 0.03, 0.04, 7)
	var glass := _done(st, "res://materials/lombard/bulb.png", bulb)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.material_override = _glow_mat("res://materials/lombard/bulb.png")

func _glow_mat(tex: String) -> StandardMaterial3D:
	var m := _new_mat(load(tex))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Palette.GUARD_LENS
	return m

func _drum(c: Dictionary) -> void:
	var at := Vector3(c["pos"][0], c["pos"][1], c["pos"][2])
	var st := _st()
	_cy(st, _at(at, Vector3(0, 40, 0)), 0.29, 0.29, TIN_Y, 14, true, false)
	_done(st, "drum")
	st = _st()
	for i in 14:  # the lid lies a little below the rim
		st.set_normal(Vector3.UP)
		for q: Vector3 in [Vector3.ZERO, Vector3(cos((i + 1) * TAU / 14), 0, -sin((i + 1) * TAU / 14)) * 0.288, Vector3(cos(i * TAU / 14), 0, -sin(i * TAU / 14)) * 0.288]:
			st.set_uv(Vector2(0.5, 0.5) + Vector2(q.x, q.z) / 0.6)
			st.add_vertex(at + q + Vector3(0, TIN_Y - 0.012, 0))
	_done(st, "drum_top")
	tin = Node3D.new()
	tin.position = at + Vector3(0.02, TIN_Y - 0.01, 0.02)
	tin.rotation.y = 0.4
	add_child(tin)
	st = _st()
	_cy(st, Transform3D.IDENTITY, 0.085, 0.09, 0.1, 9, false, false)
	_done(st, MONEY + "tin.png", tin)

# ---- the vehicles ----

func _ride(id: String, s: Dictionary, beam: Dictionary) -> void:
	var kind: String = s["model"]
	var k: Dictionary = Rides.KINDS[kind]
	var n := Node3D.new()
	n.name = id.capitalize()
	add_child(n)
	rides[id] = n
	var mi := MeshInstance3D.new()
	mi.mesh = Rides.mesh(kind)
	mi.material_override = mat(kind)
	n.add_child(mi)
	var mine := Node3D.new()
	var used := Node3D.new()
	n.add_child(mine)
	n.add_child(used)
	bits[id]["owned"] = mine
	bits[id]["current"] = used
	if kind == "bike":
		_bike_bits(n, used, k)
	else:
		_door(mine, kind, k)
		_card(id, n, k)
	if kind == "car":
		_bonnet(used)
	_sack(mine, k["roof"], 0.6 if kind == "bike" else 1.0)
	# Lit headlamps: the lenses glow and one tired beam lies on the ground
	var l: Vector4 = k["lamps"]
	var st := _st()
	for z: float in ([0.0] if is_zero_approx(l.z) else [-l.z, l.z]):
		var p := Rides.lean(kind, Vector3(l.x, l.y, z)) + Vector3(0.035, 0, 0)
		if kind == "car":
			_quad(st, p + Vector3(0, l.w, l.w), p + Vector3(0, l.w, -l.w), p + Vector3(0, -l.w, -l.w), p + Vector3(0, -l.w, l.w))
		else:
			_cy(st, Transform3D(Basis(Vector3.BACK, -PI * 0.5), p), l.w, l.w, 0.01, 8)
	var lens := _done(st, "res://materials/lombard/bulb.png", used)
	lens.material_override = _glow_mat("res://materials/lombard/bulb.png")
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var b := SpotLight3D.new()
	b.light_color = Palette.TORCH_BULB
	b.light_energy = float(beam["energy"]) * (0.5 if kind == "bike" else 1.0)
	b.spot_range = float(beam["range"])
	b.spot_angle = float(beam["angle"])
	b.position = Vector3(l.x + 0.1, l.y, 0.0)
	b.rotation_degrees = Vector3(-float(beam["down"]), -90.0, 0.0)
	used.add_child(b)

# The driver's door stands open: a black hole in the body, the leaf swung out with the keys left in its lock.
func _door(to: Node3D, kind: String, k: Dictionary) -> void:
	var r: Rect2 = k["door"]
	var z := -float(k["side"])
	var st := _st()
	for i in 2:  # the body leans inwards above the belt line, so the hole has two halves
		var y0 := lerpf(r.position.y, r.end.y, 0.5 * i)
		var y1 := lerpf(r.position.y, r.end.y, 0.5 * (i + 1))
		var c := []
		for q: Vector2 in [Vector2(r.end.x, y1), Vector2(r.position.x, y1), Vector2(r.position.x, y0), Vector2(r.end.x, y0)]:
			c.append(Rides.lean(kind, Vector3(q.x, q.y, z)) + Vector3(0, 0, -0.012))
		_quad(st, c[0], c[1], c[2], c[3], Rect2(0.02, 0.84, 0.3, 0.05))
	_done(st, "bay", to)
	var leaf := Node3D.new()
	leaf.position = Vector3(r.end.x, 0, z - 0.02)
	leaf.rotation.y = -deg_to_rad(62.0)
	to.add_child(leaf)
	var size := Rides.sheet_size(k)
	var a := Rides.place(k, Vector3(r.position.x, r.end.y, 0), 0) / size
	var b := Rides.place(k, Vector3(r.end.x, r.position.y, 0), 0) / size
	st = _st()
	_quad(st, Vector3(-r.size.x, r.end.y, 0.06), Vector3(0, r.end.y, 0.06), Vector3(0, r.position.y, 0), Vector3(-r.size.x, r.position.y, 0), Rect2(a, b - a))
	_done(st, kind, leaf)
	st = _st()
	_bx(st, _at(Vector3(-r.size.x + 0.1, r.position.y + r.size.y * 0.36, -0.03), Vector3(0, 0, 12)), Vector3(0.035, 0.1, 0.02))
	_done(st, "res://materials/scrapyard/brass.png", leaf)

# The price card on the windscreen; it is a node of its own, so it can fall off.
func _card(id: String, to: Node3D, k: Dictionary) -> void:
	var p: Vector4 = k["screen"]
	var c := Node3D.new()
	c.position = Vector3(p.x, p.y, p.z)
	c.basis = Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -deg_to_rad(p.w)) * Basis(Vector3.BACK, 0.06)
	to.add_child(c)
	var st := _st()
	_front(st, Rect2(-0.36, -0.2, 0.72, 0.4), 0.0)
	var m := _done(st, "card", c)
	m.material_override = _new_mat(null)
	bits[id]["card"] = c

# The bonnet stands open, hinged at the nose as on the real one, with the engine under it.
func _bonnet(to: Node3D) -> void:
	var lift := Vector3(0, 0.015, 0)
	var a := Rides.lean("car", Vector3(0.93, 0.93, 0)) + lift
	var b := Rides.lean("car", Vector3(1.98, 0.93, 0)) + lift
	var w := 0.7
	var st := _st()
	_quad(st, a + Vector3(0, 0, -w), b + Vector3(0, 0, -w), b + Vector3(0, 0, w), a + Vector3(0, 0, w))
	_done(st, "bay", to)
	var k: Dictionary = Rides.KINDS["car"]
	var size := Rides.sheet_size(k)
	var u := Rides.place(k, Vector3(0.93, 0, -w), 2) / size
	var v := Rides.place(k, Vector3(1.98, 0, w), 2) / size
	var tip := b + Vector3(-cos(deg_to_rad(66.0)), sin(deg_to_rad(66.0)), 0) * a.distance_to(b)
	st = _st()
	_quad(st, tip + Vector3(0, 0, -w), b + Vector3(0, 0, -w), b + Vector3(0, 0, w), tip + Vector3(0, 0, w), Rect2(u, v - u))
	_tube(st, [b.lerp(a, 0.55) + Vector3(0, 0, -0.6), b.lerp(tip, 0.62) + Vector3(0, 0, -0.6)], 0.012, 3)
	_done(st, "car", to)

# What the raid's bicycle leaves out: spokes, cranks and pedals; the dynamo lamp shines when you ride it.
func _bike_bits(to: Node3D, _used: Node3D, _k: Dictionary) -> void:
	var frame := Node3D.new()
	frame.rotation.x = 0.12  # leans on its stand like the model
	to.add_child(frame)
	var st := _st()
	for x: float in [-0.58, 0.58]:
		_quad(st, Vector3(x - 0.35, 0.71, 0), Vector3(x + 0.35, 0.71, 0), Vector3(x + 0.35, 0.01, 0), Vector3(x - 0.35, 0.01, 0))
	_done(st, "spokes", frame)
	mat("spokes").transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	st = _st()
	_cy(st, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.34, 0.035)), 0.09, 0.09, 0.01, 10)
	_bx(st, _at(Vector3(0.06, 0.28, 0.06), Vector3(0, 0, 45)), Vector3(0.17, 0.025, 0.02))
	_bx(st, _at(Vector3(-0.06, 0.4, -0.06), Vector3(0, 0, 45)), Vector3(0.17, 0.025, 0.02))
	_bx(st, _at(Vector3(0.12, 0.22, 0.11)), Vector3(0.09, 0.025, 0.09))
	_bx(st, _at(Vector3(-0.12, 0.46, -0.11)), Vector3(0.09, 0.025, 0.09))
	_bx(st, _at(Vector3(0.0, 0.2, -0.06), Vector3(24, 0, 0)), Vector3(0.025, 0.42, 0.02))  # the stand
	_bx(st, _at(Vector3(0.56, 0.8, 0)), Vector3(0.08, 0.09, 0.09))
	_bx(st, _at(Vector3(0.45, 0.83, 0), Vector3(0, 0, -40)), Vector3(0.03, 0.12, 0.03))
	_done(st, "res://materials/title/steel.png", frame)

# Your sack: canvas, tied at the neck, sagging to one side.
func _sack(to: Node3D, at: Vector3, size: float) -> void:
	var st := _st()
	var rings := []
	for q: Array in [[0.0, 0.2, 0.0], [0.05, 0.27, 0.0], [0.17, 0.25, 0.02], [0.28, 0.15, 0.05], [0.33, 0.05, 0.08], [0.4, 0.09, 0.1]]:
		var ring := []
		for i in 8:
			var a := i * TAU / 8.0
			ring.append(at + Vector3(cos(a) * q[1] * 1.15 + q[2], q[0], -sin(a) * q[1] * 0.85) * size * Vector3(1, _rng.randf_range(0.94, 1.06), 1))
		rings.append(ring)
	for r in rings.size() - 1:
		for i in 8:
			var j := (i + 1) % 8
			_quad(st, rings[r + 1][i], rings[r + 1][j], rings[r][j], rings[r][i], Rect2(i / 8.0, 1.0 - (r + 1) / 5.0, 0.125, 0.2))
	_done(st, "res://materials/bag/cloth_out.png", to)
