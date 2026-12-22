# A sausage in the air (#324): flies like the stone (thrown_stone.gd) but lands flat, is much quieter (data/throwing.json SAUSAGE)
# and the nearest dog runs to it (DogBrain.lure, data/dog.json).
# The mesh is made in ONE place, build_mesh() + material(), so it can be repainted without touching the rest.
class_name ThrownSausage
extends ThrownStone

const ARC := 0.95        # radians to each side: how bent it is
const BEND := 0.1        # metres: radius of that bend (about 19 cm of sausage)
const SEGS := 10
const SIDES := 7

var lured: Node = null   # the dog that went for it
var _sc: Dictionary

static func material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# A bent cylinder lying along x in the xz plane, centred on the origin, pinched and tied with string at both ends.
static func build_mesh() -> ArrayMesh:
	var r := float((GameData.load_data("throwing")["SAUSAGE"] as Dictionary)["radius"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 324
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path := PackedVector3Array()
	var radii := []
	for i in SEGS + 1:
		var a := lerpf(-ARC, ARC, float(i) / SEGS)
		path.append(Vector3(sin(a) * BEND, 0.0, BEND * 0.8 - cos(a) * BEND))
		radii.append(r * (0.35 if i == 0 or i == SEGS else (0.85 if i == 1 or i == SEGS - 1 else 1.0)))
	_tube(st, rng, path, radii, Palette.SAUSAGE)
	for e: Array in [[0, 1], [SEGS, SEGS - 1]]:
		var end: Vector3 = path[e[0]]
		var d := (end - path[e[1]]).normalized()
		_tube(st, rng, PackedVector3Array([end - d * 0.004, end + d * 0.008]), [r * 0.45, r * 0.45], Palette.PAPER)   # the knot
		_tube(st, rng, PackedVector3Array([end + d * 0.008, end + d * 0.028 + Vector3.DOWN * 0.012]), [r * 0.12, r * 0.12], Palette.PAPER)   # the loose end
	st.generate_normals()
	return st.commit()

# Rings along the path; every corner gets its own shade so no face is one flat colour.
static func _tube(st: SurfaceTool, rng: RandomNumberGenerator, path: PackedVector3Array, radii: Array, col: Color) -> void:
	var rings := []
	var cols := []
	for i in path.size():
		var d := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var x := d.cross(Vector3.UP).normalized()
		var y := x.cross(d)
		var ring := []
		var shade := []
		for k in SIDES:
			var a := TAU * k / SIDES
			ring.append(path[i] + (x * cos(a) + y * sin(a)) * float(radii[i]))
			var v := rng.randf()
			shade.append(col.lerp(Palette.PAPER, 0.3) if v > 0.88 else col.lerp(Palette.WOOD_DARK, v * 0.4))
		rings.append(ring)
		cols.append(shade)
	for i in path.size() - 1:
		for k in SIDES:
			var n := (k + 1) % SIDES
			for c: Array in [[i, k], [i + 1, k], [i + 1, n], [i, k], [i + 1, n], [i, n]]:
				st.set_color(cols[c[0]][c[1]])
				st.add_vertex(rings[c[0]][c[1]])

func _ready() -> void:
	_sc = GameData.load_data("throwing")["SAUSAGE"] as Dictionary
	super()

func _shape(m: MeshInstance3D) -> void:
	m.mesh = build_mesh()
	m.material_override = material()

func _radius() -> float:
	return float(_sc["radius"])

func _level_of(row: Dictionary) -> float:
	return float(row["level"]) * float(_sc["noiseFactor"])

func _ring(_row: Dictionary) -> void:
	StoneSound.play_at(get_tree(), String(_sc["sound"]), land_pos, float(_sc["volume"]))

func _land(hit: Dictionary) -> void:
	super(hit)
	_mesh.rotation = Vector3(0.0, randf() * TAU, 0.0)   # flat on the ground, any which way
	var best: Node3D = null
	var near := INF
	for d in get_tree().get_nodes_in_group("dog"):
		var dog := d as DogBrain
		if dog == null:
			continue
		var dist := dog.global_position.distance_to(land_pos)
		if dist < near and dist <= float(dog.cfg["sausageRange"]):
			near = dist
			best = dog
	if best != null and (best as DogBrain).lure(land_pos):
		lured = best
