# The cast-iron manhole (#1128): looks only, no logic and no colliders. Origin = the middle of the hole on the ground, except the lid,
# whose origin is the middle of its underside, so it lies on whatever it is put on. In its seat: y = lid_closed_y().
# The ground is solid: hole() is a disc whose shader shows the shaft. Add it only while the lid is off. Numbers: data/manhole.json.
extends RefCounted

const Worn := preload("res://scripts/worn_mesh.gd")
const Paint := preload("res://scripts/manhole_paint.gd")
const GameData := preload("res://scripts/game_data.gd")

static var _made := {}
static var _skin: StandardMaterial3D
static var _shaft: ShaderMaterial

static func _cfg() -> Dictionary:
	return GameData.load_data("manhole")["MANHOLE"]

static func material() -> StandardMaterial3D:
	if _skin == null:
		_skin = Worn.skin(Paint.DIR + "manhole.png")
	return _skin

# Where the lid's node goes over the ground when it lies in its frame.
static func lid_closed_y() -> float:
	return float(_cfg()["top"]) - float(_cfg()["lid"]["thick"])

# The iron frame in its rough concrete collar.
static func ring() -> MeshInstance3D:
	return _node("Ring", ring_mesh())

static func lid() -> MeshInstance3D:
	return _node("Lid", lid_mesh())

# The open shaft: goes into the ring, same origin.
static func hole() -> MeshInstance3D:
	var mi := _node("Hole", hole_mesh())
	mi.position.y = float(_cfg()["shaft"]["y"])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _node(title: String, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = mesh
	return mi

# The part of the picture that is a circle of radius r round the middle (lathe() keeps one pixel off its edge).
static func _round(r: float) -> Rect2:
	var half := Vector2.ONE * (r * Paint.PPM + 1.0)
	return Rect2(Rect2(Paint.PLATE).get_center() - half, half * 2.0)

static func lid_mesh() -> ArrayMesh:
	if not _made.has("lid"):
		var c: Dictionary = _cfg()["lid"]
		var r := float(c["r"])
		var h := float(c["thick"])
		var low := h - float(c["sunk"])
		var rim := r - float(c["rim"])
		var w := Worn.new(512, 0)
		var sides := int(c["sides"])
		w.lathe([[0.0, low], [rim - 0.004, low], [rim, h], [r - 0.003, h], [r, h - 0.003]], sides, Rect2(Paint.EDGE), Rect2(), Rect2(), 0.0, Vector2.ONE, _round(r))
		w.rng.seed = 0  # the same turn: its corners must meet the top's
		w.lathe([[r, h - 0.003], [r, 0.004], [r - 0.006, 0.0]], sides, Rect2(Paint.EDGE), Rect2(), Rect2(Paint.UNDER))
		_made["lid"] = w.mesh(material())
	return _made["lid"]

static func ring_mesh() -> ArrayMesh:
	if not _made.has("ring"):
		var c := _cfg()
		var top := float(c["top"])
		var a := float(c["frame"]["in"])
		var b := float(c["frame"]["out"])
		var sides := int(c["lid"]["sides"])
		var high := float(c["collar"]["high"])
		var w := Worn.new(512, 0)
		w.lathe([[a - 0.014, 0.0025], [a, 0.0025], [a, top], [b - 0.002, top], [b, high - 0.004]], sides, Rect2(Paint.EDGE), Rect2(), Rect2(), 0.0, Vector2.ONE, _round(b))
		# The collar: a slab poured by hand, its edge broken off here and there, sloping into the asphalt
		w.rng.seed = int(c["collar"]["seed"])
		var mid := Rect2(Paint.PLATE).get_center()
		var rings := [[], [], []]
		var n := 26
		for k in n:
			var ang := TAU * (k + w.rng.randf_range(-0.28, 0.28)) / n
			var far := w.rng.randf_range(float(c["collar"]["edgeMin"]), float(c["collar"]["edgeMax"]))
			if k in [4, 5, 17]:
				far -= 0.022  # broken corners
			var d := Vector3(cos(ang), 0, sin(ang))
			rings[0].append(d * (b - 0.006) + Vector3.UP * (high - 0.001))
			rings[1].append(d * (far - 0.018) + Vector3.UP * (high + w.rng.randf_range(-0.004, 0.002)))
			rings[2].append(d * far - Vector3.UP * 0.004)
		for i in 2:
			for k in n:
				var p := [rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k]]
				var uv := p.map(func(v: Vector3) -> Vector2: return mid + Vector2(v.x, v.z) * Paint.PPM)
				var up: Vector3 = Vector3.UP if i == 0 else (Vector3.UP + (p[3] as Vector3).normalized() * 0.5).normalized()
				w.tri([p[0], p[1], p[2]], [uv[0], uv[1], uv[2]], [up, up, up], up)
				w.tri([p[0], p[2], p[3]], [uv[0], uv[2], uv[3]], [up, up, up], up)
		_made["ring"] = w.mesh(material())
	return _made["ring"]

static func hole_mesh() -> ArrayMesh:
	if not _made.has("hole"):
		var sides := int(_cfg()["lid"]["sides"])
		var r := float(_cfg()["frame"]["in"]) / cos(PI / sides)  # its corners reach under the frame, so no ground shows
		var w := Worn.new(512, 0)
		w.lathe([[0.0, 0.0], [r, 0.0]], sides, Rect2(Paint.EDGE))
		_made["hole"] = w.mesh(_shaft_material())
	return _made["hole"]

static func _shaft_material() -> ShaderMaterial:
	if _shaft == null:
		var c: Dictionary = _cfg()["shaft"]
		_shaft = ShaderMaterial.new()
		_shaft.shader = load("res://shaders/manhole_shaft.gdshader")
		var rungs := Vector4(-1, -1, -1, -1)
		for i in mini(4, (c["rungs"] as Array).size()):
			rungs[i] = float(c["rungs"][i])
		var tall := float(Paint.SIZE["shaft"].y)
		for q: Array in [["wall_tex", load(Paint.DIR + "shaft.png")], ["dark", Palette.NEAR_BLACK], ["mouth", float(_cfg()["frame"]["in"])], ["neck", float(c["neck"])], ["ledge", float(c["ledge"])],
				["deep", float(c["deep"])], ["fade_from", float(c["fadeFrom"])], ["fade_steps", float(c["fadeSteps"])], ["rungs", rungs], ["rung_half", float(c["rungHalf"])], ["rung_out", float(c["rungOut"])],
				["rung_thick", float(c["rungThick"])], ["wall_v", Paint.WALL.size.y / tall], ["iron_v", Rect2(Paint.IRON).get_center().y / tall]]:
			_shaft.set_shader_parameter(q[0], q[1])
	return _shaft

# The lid on the anvil: about half its size like the other big scrap there, cracked across, the halves slid apart. Lies on y 0.
static func broken(parent: Node3D) -> MeshInstance3D:
	if not _made.has("broken"):
		var r := 0.155
		var h := 0.024
		var k := float(_cfg()["lid"]["r"]) / r
		var crack := [Vector2(-0.155, 0.012), Vector2(-0.104, 0.021), Vector2(-0.071, -0.004), Vector2(-0.022, 0.009), Vector2(0.018, -0.013), Vector2(0.063, 0.004), Vector2(0.109, -0.016), Vector2(0.1545, -0.008)]
		var w := Worn.new(512, 1128)
		for s: float in [-1.0, 1.0]:
			var o := PackedVector2Array(crack)
			var a0 := (crack[-1] as Vector2).angle()
			var a1 := (crack[0] as Vector2).angle()
			var turn := wrapf(a1 - a0, 0.0, TAU) if s > 0.0 else -wrapf(a0 - a1, 0.0, TAU)
			for i in range(1, 13):
				o.append(Vector2.from_angle(a0 + turn * i / 13.0) * r)
			w.at = Transform3D(Basis.from_euler(Vector3(0.05, 0.05, 0.02)), Vector3(0.004, 0.0015, 0.012)) if s > 0.0 else Transform3D(Basis.from_euler(Vector3(0.0, -0.07, -0.05)), Vector3(-0.012, 0.009, -0.011))
			_half(w, o, crack.size(), h, k, s)
		_made["broken"] = w.mesh(material())
	var mi := _node("Lid", _made["broken"])
	parent.add_child(mi)
	return mi

static func _half(w: Worn, o: PackedVector2Array, cracked: int, h: float, k: float, s: float) -> void:
	var mid := Rect2(Paint.PLATE).get_center()
	var under := Rect2(Paint.UNDER)
	var idx := Geometry2D.triangulate_polygon(o)
	for i in range(0, idx.size(), 3):
		var q := [o[idx[i]], o[idx[i + 1]], o[idx[i + 2]]]
		for y: float in [h, 0.0]:
			var n := Vector3.UP if y > 0.0 else Vector3.DOWN
			w.tri(q.map(func(v: Vector2) -> Vector3: return Vector3(v.x, y, v.y)),
				q.map(func(v: Vector2) -> Vector2: return mid + v * k * Paint.PPM * 0.995 if y > 0.0 else under.get_center() + v / 0.155 * 53.0), [n, n, n], n)
	for i in o.size():
		var a := o[i]
		var b := o[(i + 1) % o.size()]
		var n2 := (b - a).orthogonal().normalized()
		var fresh := i < cracked - 1
		if (n2.y * s > 0.0) if fresh else (n2.dot(a + b) < 0.0):
			n2 = -n2
		var r := Rect2(Paint.BREAK) if fresh else Rect2(Paint.EDGE)
		var cut := Rect2(r.position.x + (14.0 * i if fresh else 30.0 * i), r.position.y, 14.0 if fresh else 28.0, r.size.y)
		w.quad(Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(b.x, 0, b.y), Vector3(a.x, 0, a.y), cut, Vector3(n2.x, 0, n2.y))
