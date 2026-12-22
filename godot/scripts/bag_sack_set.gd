# The open sack on the ground with the things in it (#678), seen only from the bag camera: no collisions. x is right, z comes
# towards you, the ground is y 0. The cloth is one mesh per side; it fills out and sags with the load (`f` = weight / limit).
extends Node3D

const Art := preload("res://scripts/bag_sack_art.gd")
const Items := preload("res://scripts/bag_sack_items.gd")
const Pile := preload("res://scripts/bag_sack_pile.gd")
const SEGS := 56

var things: Array = []  # in bag order: {id, node, rest (Transform3D), seen}
var cells: Array = []   # [position, bag index] of what lies on top
var fullness := -1.0
var size := 1.0         # a heavier load than 20 kg needs a bigger sack
var _cfg: Dictionary
var _bare: Dictionary
var _cloth: Node3D
var _mats := {}
var _leaving: Array = []  # [node, seconds, from]
var _folds := []

func setup(cfg: Dictionary) -> void:
	_bare = cfg
	_cfg = cfg
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg["sack"]["seed"])
	for k: int in [2, 5, 9, 14]:
		_folds.append([k, rng.randf() * TAU, rng.randf_range(0.7, 1.0)])
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(5.1, 3.4)
	q.orientation = PlaneMesh.FACE_Y
	g.mesh = q
	g.material_override = _mat("ground")
	g.position = Vector3(0, 0, -0.35)
	add_child(g)

func _mat(tex: String) -> StandardMaterial3D:
	if not _mats.has(tex):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(Art.DIR + tex + ".png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = tex != "ground"
		_mats[tex] = m
	return _mats[tex]

# Puts the bag's things in. Things that were already there slide to their new place, the rest just lies there.
func fill(bag: Array, f: float, kg: float) -> void:
	var big := 1.0 + maxf(0.0, kg - 20.0) * float(_bare["sack"]["perKgOver20"])
	if not is_equal_approx(f, fullness) or not is_equal_approx(big, size):
		fullness = f
		size = big
		_cfg = _bare.duplicate(true)
		for k: String in ["halfX", "halfZ", "rim"]:
			_cfg["sack"][k] = [_cfg["sack"][k][0] * size, _cfg["sack"][k][1] * size]
		_sew()
	var laid: Dictionary = Pile.lay(bag, f, _cfg)
	var old := {}
	for t: Dictionary in things:
		if not old.has(t["id"]):
			old[t["id"]] = []
		old[t["id"]].append(t["node"])
	things = []
	cells = laid["cells"]
	for t: Dictionary in laid["things"]:
		var have: Array = old.get(t["id"], [])
		var n: MeshInstance3D = have.pop_front() if not have.is_empty() else null
		if n == null:
			n = MeshInstance3D.new()
			n.mesh = Items.mesh_of(t["id"])
			n.material_override = Items.material()
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			n.transform = t["xform"]
			add_child(n)
		things.append({"id": t["id"], "node": n, "rest": t["xform"], "seen": t["seen"]})
	for id: String in old:
		for n: Node3D in old[id]:
			n.queue_free()

# The thing number `index` leaves the pile in your hand; call fill() with the smaller bag right after.
func take_out(index: int) -> void:
	var t: Dictionary = things[index]
	things.remove_at(index)
	_leaving.append([t["node"], 0.0, (t["node"] as Node3D).position])

# The chosen thing is nudged up, enough to show it when others lie on it; everything settles softly.
func animate(delta: float, chosen: int) -> void:
	var k := 1.0 - exp(-float(_cfg["settle"]) * delta)
	for i in things.size():
		var t: Dictionary = things[i]
		var n: Node3D = t["node"]
		var want: Transform3D = t["rest"]
		if i == chosen:
			want.origin += lift_of(i)
		n.transform = n.transform.interpolate_with(want, k)
	for l: Array in _leaving.duplicate():
		l[1] += delta / float(_cfg["takeSeconds"])
		var n: Node3D = l[0]
		var u := ease(minf(l[1], 1.0), 1.8)
		n.position = (l[2] as Vector3).lerp(Vector3(0.12, 0.95, 0.85), u)
		n.rotate_z(delta * 1.2)
		if l[1] >= 1.0:
			n.queue_free()
			_leaving.erase(l)

func lift_of(i: int) -> Vector3:
	var up := float(_cfg["lift"])
	if things[i]["seen"] < 0.6:  # buried: right over the top of the pile
		var top := 0.0
		for c: Array in cells:
			top = maxf(top, c[0].y)
		up = maxf(up, top - (things[i]["rest"] as Transform3D).origin.y + 0.01)
	return Vector3(0, up, up * 0.35)

# How far the sack bulges sideways, in metres (for the test: heavier = wider).
func girth() -> float:
	return Pile.radii(fullness, _cfg["sack"]).x * (1.05 + Pile.mix(_cfg["sack"]["belly"], fullness)) * 2.0

# ---- the cloth ----

# How deep in a crease the cloth is at the angle `a`: 0 on a ridge, 1 in the bottom. Pleats are sharp, not waves.
func _crease(a: float) -> float:
	var v := 0.0
	var all := 0.0
	for k: Array in _folds:
		v += absf(sin(a * k[0] * 0.5 + k[1] + 0.5 * sin(a * 2.0 + k[1]))) * k[2] / sqrt(k[0])
		all += k[2] / sqrt(k[0])
	return 1.0 - v / all

# How far the cloth is pushed out at the angle `a`: pleats, and the two corners every sewn sack has. Never inwards, or the
# things would poke through.
func _fold(a: float, f: float) -> float:
	var s: Dictionary = _cfg["sack"]
	return (1.0 - _crease(a)) * Pile.mix(s["folds"], f) + _ear(a) * Pile.mix(s["ears"], f)

func _ear(a: float) -> float:
	var v := 0.0
	for at: float in [0.12, PI - 0.05]:
		v += exp(-pow(angle_difference(a, at) / 0.2, 2.0))
	return v

func _rim_y(a: float, f: float) -> float:
	var s: Dictionary = _cfg["sack"]
	return Pile.mix(s["rim"], f) - 0.045 * _ear(a) - 0.025 * maxf(0.0, sin(a)) + (0.4 - _crease(a * 1.0 + 0.7)) * Pile.mix(s["folds"], f) * 0.38

# The bottom does not end in a clean ellipse.
func _flat(a: float) -> float:
	return float(_cfg["sack"]["flat"]) * (1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 7.0))

func _sew() -> void:
	if _cloth != null:
		_cloth.queue_free()
	_cloth = Node3D.new()
	add_child(_cloth)
	var f := fullness
	var s: Dictionary = _cfg["sack"]
	var ab := Pile.radii(f, s)
	var rim := Pile.mix(s["rim"], f)
	# Inside: the wall is one picture running round, its middle on the far side; the bottom one from above
	var wall := []
	var shade := []
	for t: float in [1.0, 0.95, 0.85, 0.7, 0.5, 0.25, 0.0]:
		var ring := PackedVector3Array()
		var dark := PackedFloat32Array()
		for k in SEGS + 1:
			var a := PI * 0.5 + TAU * k / SEGS
			var q := lerpf(_flat(a), 1.0, t)
			var out := 1.0 + _fold(a, f) * t * t
			var y := Pile.cloth_y(q, f, s) + (_rim_y(a, f) - rim) * t
			ring.append(Vector3(cos(a) * ab.x * q * out, y, sin(a) * ab.y * q * out))
			dark.append(1.0 - 0.6 * (1.0 - _crease(a)) * sqrt(t) * (1.3 - f))  # pushed out = away from the light
		wall.append(ring)
		shade.append(dark)
	_skin("cloth_in", wall, 0.0, 1.0, shade)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		for k in SEGS:
			for e: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
				var a := PI * 0.5 + TAU * e.y / SEGS
				var q := _flat(a) * e.x / 3.0
				var d := Vector2.from_angle(a) * q
				st.set_color(Color.WHITE)
				st.set_uv(Vector2(0.5, 0.5) + d * 0.6)
				st.add_vertex(Vector3(d.x * ab.x, Pile.cloth_y(q, f, s) - (0.0 if e.x == 3 else 0.004 + 0.006 * (1.0 - f) * sin(a * 5.0)), d.y * ab.y))
	st.index()
	st.generate_normals()
	_add(st.commit(), _mat("cloth_floor"))
	# Outside: the rim is rolled over once, wider here and narrower there; under it hangs the flank, bulging with the load
	var belly := Pile.mix(s["belly"], f)
	var out_rings := []
	for p: Array in [[1.0, 0.0], [1.025, 0.012], [1.06, 0.004], [1.085, -0.03], [1.07, -0.075]]:
		out_rings.append(_ring(ab, p[0], p[1], 0.0, f, 1.0))
	_skin("cloth_out", out_rings, 0.0, 0.24, [])
	var flank := []
	for p: Array in [[1.02, 0.84, 0.0], [1.02, 0.68, 0.6], [1.04, 0.5, 0.92], [1.05, 0.28, 1.0], [1.06, 0.1, 0.85], [1.03, 0.0, 0.66]]:
		flank.append(_ring(ab, p[0] + belly * p[2], 0.0, p[1], f, 0.8 + 0.3 * (1.0 - p[1])))
	_skin("cloth_out", flank, 0.24, 1.0, [])
	_loose_ends(ab, f)

func _ring(ab: Vector2, r: float, dy: float, share: float, f: float, crumple: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for k in SEGS + 1:
		var a := PI * 1.5 - TAU * k / SEGS
		var out := r + _fold(a, f) * crumple
		var y := _rim_y(a, f) * share
		if share == 0.0 and r < 1.09 and crumple == 1.0:
			y = _rim_y(a, f) + dy * (1.0 if dy > -0.02 else 1.0 + 0.45 * sin(a * 2.0 + 0.8) + 0.25 * sin(a * 5.0))
		else:  # it slumps in creases across, more when there is little inside
			out += (1.2 - f) * 0.035 * sin(share * 23.0 + 2.5 * sin(a * 3.0))
		ring.append(Vector3(cos(a) * ab.x * out, y, sin(a) * ab.y * out))
	return ring

func _skin(tex: String, rings: Array, v0: float, v1: float, shade: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := rings.size() - 1
	for i in n:
		for k in SEGS:
			for e: Vector2i in [Vector2i(i, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1), Vector2i(i, k), Vector2i(i + 1, k + 1), Vector2i(i + 1, k)]:
				st.set_color(Color.WHITE if shade.is_empty() else Color.WHITE.darkened(1.0 - shade[e.x][e.y]))
				st.set_uv(Vector2(float(e.y) / SEGS, lerpf(v0, v1, float(e.x) / n)))
				st.add_vertex(rings[e.x][e.y])
	st.index()
	st.generate_normals()
	_add(st.commit(), _mat(tex))

func _add(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_cloth.add_child(mi)
	return mi

# Threads hanging off the rolled rim, and the bolt nobody ever took out.
func _loose_ends(ab: Vector2, f: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6780
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := Art.rect("string")
	for i in 70:
		var a := rng.randf() * TAU
		var o := 1.075 + _fold(a, f)
		var p := Vector3(cos(a) * ab.x * o, _rim_y(a, f) - 0.055, sin(a) * ab.y * o)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.0022
		var tip := p + Vector3(cos(a) * 0.018, -rng.randf_range(0.02, 0.06), sin(a) * 0.018) + side * rng.randf_range(-6, 6)
		st.set_normal(Vector3(0, 0.9, 0.45))  # lit like the cloth they hang from
		for v: Array in [[p + side, 0.0, 1.0], [p - side, 0.0, 0.0], [tip, 0.4, 0.5]]:
			st.set_uv(r.position + r.size * Vector2(v[1], v[2]))
			st.add_vertex(v[0])
	_add(st.commit(), Items.material())
	var bolt := _add(Items.mesh_of("_bolt"), Items.material())
	bolt.position = Vector3(0.09, Pile.cloth_y(0.3, f, _cfg["sack"]), 0.05)
	bolt.rotation.y = 0.7
