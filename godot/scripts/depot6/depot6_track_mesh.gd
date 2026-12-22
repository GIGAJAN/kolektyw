# The visible ballast, sleepers and rails of depot 6 (#699) as their own meshes, one draw call per 40 m of a zone. Same boxes as before,
# but every point also knows WHERE ON ITS TRACK it lies, so shaders/track_photo.gdshader can put oil and rust between the rails, weeds
# at the edge and plates under the rails. Visual only, no colliders. Pictures: tools/bake_photo_rolling.py, numbers: data/track_photo.json.
#   UV = (metres along the track, metres from its middle), a sleeper: (from its own middle along the track, from the track's middle)
#   UV2 = (part, value): 0 ballast (seed of the track; 2 = a loose stone), 1 rail (1 = trains still run here), 2 sleeper (its own seed)
class_name Depot6TrackMesh
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADER := preload("res://shaders/track_photo.gdshader")
const TEX := "res://textures/photo/track_%s.png"
const LAYERS := ["ballast", "ballast_oil", "ballast_rust", "weeds", "rail_rust", "rail_head", "sleeper", "sleeper_dry"]  # the shader's order
const CELL := 40.0
# The middle of the ballast lies this much higher than its edge. Where two tracks meet their beds overlap: the point nearer to a track's
# own middle is then always the one on top, instead of the two beds flickering through each other.
const CROWN := 0.012
enum End {JOIN, WALL, FREE}  # how a stretch of ballast ends: into another bed / at a floor, a plate, the table pit / in the open

static var _of := {}  # zone -> Depot6TrackMesh
static var _mat: ShaderMaterial
static var _seed := 0.0
static var _used := 0.0

var _b := {}  # cell -> {v, n, uv, uv2, lo, hi}
var _beds: Array = []  # stretches of uneven ballast waiting for lay(): {pts, top, seed}
var _noise: FastNoiseLite
var _sleepers: Array = []  # [middle, direction of the track], in the order they were laid: the loose stones lie by them
var _rails := {}  # 2 m square -> [[a, b]] middle lines of the rails, so no stone touches one
var _level: PackedVector2Array = []  # where a bed meets a floor or a plate: no stones there

static func start() -> void:
	_of = {}

static func begin_track(id: String) -> void:
	_seed = float(absi(hash(id)) % 1000) / 1000.0
	_used = 1.0 if (GameData.load_data("track_photo")["used"] as Array).has(id) else 0.0

static func of(zone: Depot6Zone) -> Depot6TrackMesh:
	if not _of.has(zone):
		_of[zone] = Depot6TrackMesh.new()
	return _of[zone]

static func finish() -> void:
	for zone: Depot6Zone in _of:
		(_of[zone] as Depot6TrackMesh)._emit(zone)
	_of = {}

static func material() -> ShaderMaterial:
	if _mat == null:
		var pics: Array[Image] = []
		for n in LAYERS:
			pics.append((load(TEX % n) as Texture2D).get_image())
		var stack := Texture2DArray.new()
		stack.create_from_images(pics)
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("pics", stack)
		_mat.set_shader_parameter("masks", load("res://textures/photo/wall_masks.png"))
		var cfg: Dictionary = GameData.load_data("track_photo")["shader"]
		for k: String in cfg:
			if k != "_comment":
				_mat.set_shader_parameter(k, float(cfg[k]))
	return _mat

# One straight run of uneven ballast (#898). Runs that go on from each other are laid as ONE bed by lay(), so a curve has no seams.
# The half metre missing between goodsLink and goods in the map data is filled the same way.
func ballast(a: Vector2, b: Vector2, top: float) -> void:
	var gap := (_beds[-1]["pts"] as PackedVector2Array)[-1].distance_to(a) if not _beds.is_empty() else INF
	if gap < 1.0:
		if gap > 0.001:
			_beds[-1]["pts"].append(a)
		_beds[-1]["pts"].append(b)
	else:
		_beds.append({"pts": PackedVector2Array([a, b]), "top": top, "seed": _seed})

# The old level strip, for the stretch outside the fence that is too far away to see any relief.
func ballast_flat(a: Vector2, b: Vector2, w: float, top: float) -> void:
	var hw := w * 0.5
	for sg in [1.0, -1.0]:  # two halves, highest in the middle
		_strip(a, b, 0.0, sg * hw, top + CROWN, top, Vector2(0.0, _seed))
		_side(a, b, sg * hw, sg, 0.0, top, Vector2(0.0, _seed))
	for e in [[a, -1.0], [b, 1.0]]:
		_end(a, b, e[0], e[1], -hw, hw, 0.0, top, Vector2(0.0, _seed))

# Builds every waiting bed. Called by finish(); whoever reads _b without it calls this first.
func lay() -> void:
	if _beds.is_empty():
		return
	for bed in _beds:
		_lay(bed)
	_beds = []
	_stones()
	_sleepers = []

# -1..1, the same for everyone who asks about the same spot; `size` = metres from hump to hump, `layer` = which of the patterns.
func _wave(p: Vector2, size: float, layer: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		_noise.frequency = 1.0
		_noise.seed = int(GameData.load_data("track_photo")["bed"]["seed"])
	return clampf(_noise.get_noise_3d(p.x / size, p.y / size, layer * 17.3) * 1.5, -1.0, 1.0)

# Height of the bed at plan point p, `across` metres from the middle of its track; relief = 0 (level) .. 1 (full relief).
func bed_y(p: Vector2, across: float, top: float, relief: float) -> float:
	var g: Dictionary = GameData.load_data("track_photo")["bed"]
	var y := top + CROWN * (1.0 - minf(absf(across) / float(g["shoulder"]), 1.0))
	y += relief * (float(g["broad"]) * _wave(p, float(g["broad_m"]), 0.0) + float(g["small"]) * _wave(p, float(g["small_m"]), 1.0))
	return clampf(y, float(g["lo"]), float(g["hi"]))

# What stands at the end e of a bed. Only the map edge and the points join another bed; everything a track is cut at is a WALL.
static func end_kind(e: Vector2) -> End:
	var trk := GameData.load_data("depot6/tracks")
	var pit: Dictionary = trk["TABLE"]
	if e.x > float(pit["x0"]) - 0.1 and e.x < float(pit["x1"]) + 0.1 and e.y > float(pit["z0"]) - 0.1 and e.y < float(pit["z1"]) + 0.1:
		return End.WALL
	var own := false
	for tr in trk["TRACKS"]:
		var pts := Depot6Tracks.vec_pts(tr["pts"])
		var last := pts.size() - 1
		if minf(pts[0].distance_to(e), pts[last].distance_to(e)) < 0.01:
			own = true
			if absf(e.x) > float(trk["MAP"]["maxX"]):
				return End.JOIN  # the track goes on outside the map (depot6_surroundings.gd)
			continue
		for i in range(1, pts.size()):
			if Geometry2D.get_closest_point_to_segment(e, pts[i - 1], pts[i]).distance_to(e) < 0.01:
				if own or _starts_at(trk["TRACKS"], e):
					return End.JOIN
				break
	return End.FREE if own else End.WALL

static func _starts_at(tracks: Array, e: Vector2) -> bool:
	for tr in tracks:
		for q in [tr["pts"][0], tr["pts"][-1]]:
			if Vector2(q["x"], q["z"]).distance_to(e) < 0.01:
				return true
	return false

# A bed as rows of facets: columns across the track, then the shoulder and the wandering foot of the slope on each side.
func _lay(bed: Dictionary) -> void:
	var g: Dictionary = GameData.load_data("track_photo")["bed"]
	var pts: PackedVector2Array = bed["pts"]
	var kind := Vector2(0.0, bed["seed"])
	var length := Depot6Tracks.length_of(pts)
	var ends: Array[End] = [end_kind(pts[0]), end_kind(pts[-1])]
	var count := maxi(1, roundi(length / float(g["row"])))
	var rows: Array = []
	for i in count + 1:
		var s := length * i / count
		var mid := Depot6Tracks.at(pts, s)[0] as Vector2
		if i > 0 and i < count:
			s = clampf(s + float(g["row_jitter"]) * _wave(mid, 0.3, 2.0), 0.0, length)
			mid = Depot6Tracks.at(pts, s)[0]
		# across the track, turned evenly through a curve instead of jumping from run to run
		var d := ((Depot6Tracks.at(pts, minf(s + 0.4, length))[0] as Vector2) - (Depot6Tracks.at(pts, maxf(s - 0.4, 0.0))[0] as Vector2)).normalized()
		var relief := 1.0
		if ends[0] == End.WALL:
			relief *= smoothstep(0.0, float(g["fade"]), s)
		if ends[1] == End.WALL:
			relief *= smoothstep(0.0, float(g["fade"]), length - s)
		rows.append(_row(g, mid, d, s, float(bed["top"]), relief))
	for k in 2:
		if ends[k] == End.WALL:
			_level.append(pts[0] if k == 0 else pts[-1])
		var row: Array = rows[0] if k == 0 else rows[-1]
		var out := (pts[0] - pts[1]).normalized() if k == 0 else (pts[-1] - pts[-2]).normalized()
		if ends[k] == End.WALL:
			for j in range(1, row.size()):  # where the bed is cut off, seen from the table pit
				_quad([[row[j - 1][0], float(g["foot_y"]), row[j - 1][2]], [row[j][0], float(g["foot_y"]), row[j][2]], row[j], row[j - 1]], Vector3(out.x, 0.0, out.y), kind)
		elif ends[k] == End.FREE:
			var slope: Array = []
			for c in row:
				var at := c[0] as Vector2
				var pull := at.lerp(pts[0] if k == 0 else pts[-1], 0.1)
				slope.append([pull + out * float(g["end"]) * (1.0 + 0.5 * _wave(at, 0.5, 3.0)), float(g["foot_y"]), c[2]])
			if k == 0:
				rows.push_front(slope)
			else:
				rows.append(slope)
	for i in range(1, rows.size()):
		for j in range(1, (rows[i] as Array).size()):
			_facets(rows[i - 1][j - 1], rows[i][j - 1], rows[i][j], rows[i - 1][j], kind)

# One row across the track: [plan position, height, uv] from the foot on one side to the foot on the other.
func _row(g: Dictionary, mid: Vector2, d: Vector2, s: float, top: float, relief: float) -> Array:
	var side := Vector2(-d.y, d.x)
	var halves := [[], []]
	for h in 2:
		var sg := -1.0 if h == 0 else 1.0
		for c: float in g["cols"]:
			if c == 0.0 and h == 0:
				continue
			var x := sg * c + float(g["col_jitter"]) * _wave(mid + side * sg * c, 0.3, 4.0)
			halves[h].append([mid + side * x, bed_y(mid + side * x, x, top, relief), Vector2(s, x)])
		var x1 := sg * (float(g["shoulder"]) + float(g["shoulder_wander"]) * _wave(mid + side * sg * 1.35, 0.9, 5.0))
		halves[h].append([mid + side * x1, bed_y(mid + side * x1, x1, top, relief), Vector2(s, x1)])
		var x2 := sg * _foot(g, mid + side * sg * 1.6)
		halves[h].append([mid + side * x2, float(g["foot_y"]), Vector2(s, x2)])
	halves[0].reverse()
	return halves[0] + halves[1]

# How far from the middle the slope reaches the ground beside plan point `at` (1.6 m from the middle).
func _foot(g: Dictionary, at: Vector2) -> float:
	var far := clampf(0.75 * _wave(at, float(g["foot_m"]), 6.0) + 0.45 * _wave(at, 0.45, 7.0), -1.0, 1.0)
	return lerpf(float(g["foot"][0]), float(g["foot"][1]), 0.5 + 0.5 * far)

# Loose stones, dealt out sleeper by sleeper. The seed is the sleeper's place, so a rebuilt track has the same stones.
func _stones() -> void:
	var g: Dictionary = GameData.load_data("track_photo")["bed"]
	var st: Dictionary = GameData.load_data("track_photo")["stones"]
	var top := float(GameData.load_data("depot6/shells")["tracks"]["ballastTop"])
	var rng := RandomNumberGenerator.new()
	for i in _sleepers.size():
		var p: Vector2 = _sleepers[i][0]
		var d: Vector2 = _sleepers[i][1]
		var side := Vector2(-d.y, d.x)
		rng.seed = hash(Vector2i((p * 20.0).round()))
		if rng.randf() < float(st["on_sleeper"]):
			var c := rng.randf_range(-1.2, 1.2)
			_stone(st, rng, p + d * rng.randf_range(-0.07, 0.07) + side * c, c, 0.14)
		if i + 1 >= _sleepers.size() or p.distance_to(_sleepers[i + 1][0]) > 0.7:
			continue  # the last one of a stretch
		if rng.randf() < float(st["between"]):
			var c := rng.randf_range(-1.25, 1.25)
			var q := p + d * rng.randf_range(0.24, 0.41) + side * c
			_stone(st, rng, q, c, bed_y(q, c, top, 1.0))
		for sg: float in [-1.0, 1.0]:
			if rng.randf() < float(st["shoulder"]):
				var c := rng.randf_range(1.3, 1.85)
				var q := p + d * rng.randf_range(0.0, 0.65) + side * sg * c
				var edge := float(g["shoulder"])
				var down := clampf((c - edge) / (_foot(g, q) - edge), 0.0, 1.0)
				_stone(st, rng, q, sg * c, maxf(lerpf(bed_y(q, edge, top, 1.0), 0.0, down), 0.0))

# One stone: a crooked lump with a wide belt, a smaller shifted top ring and a ridge, 10 triangles, a bit sunk into the bed.
func _stone(st: Dictionary, rng: RandomNumberGenerator, p: Vector2, across: float, y: float) -> void:
	var r := 0.5 * lerpf(float(st["size"][0]), float(st["size"][1]), sqrt(rng.randf()))
	var h := r * rng.randf_range(0.9, 1.4)
	var yaw := rng.randf() * TAU
	var lean := Vector2(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.15, 0.15)) * r
	var low: Array = []
	var high: Array = []
	for k in 4:
		var way := Vector2.from_angle(yaw + k * PI * 0.5 + rng.randf_range(-0.35, 0.35))
		low.append([p + way * r * rng.randf_range(0.75, 1.0), y - 0.012, Vector2(0.0, across)])
		high.append([p + lean + way * r * rng.randf_range(0.35, 0.6), y + h * rng.randf_range(0.7, 1.0), Vector2(0.0, across)])
	if not _clear(p, r + float(st["rail_clear"])):
		return
	var kind := Vector2(0.0, 2.0)
	for k in 4:
		var m := (k + 1) % 4
		_tri(low[k], low[m], high[k], kind)
		_tri(low[m], high[m], high[k], kind)
	_tri(high[0], high[1], high[2], kind)
	_tri(high[0], high[2], high[3], kind)

# Whether plan point p is at least `air` from every rail and well away from floors and plates.
func _clear(p: Vector2, air: float) -> bool:
	var fade := float(GameData.load_data("track_photo")["bed"]["fade"])
	for q in _level:
		if p.distance_to(q) < fade + 1.9:
			return false
	for line in _rails.get(Vector2i((p / 2.0).floor()), []):
		if Geometry2D.get_closest_point_to_segment(p, line[0], line[1]).distance_to(p) < air:
			return false
	return true

# Two flat triangles between four neighbouring points, cut along the diagonal with the smaller height difference.
func _facets(a: Array, b: Array, c: Array, d: Array, kind: Vector2) -> void:
	if absf(a[1] - c[1]) < absf(b[1] - d[1]):
		_tri(a, b, c, kind)
		_tri(a, c, d, kind)
	else:
		_tri(b, c, d, kind)
		_tri(b, d, a, kind)

# A flat triangle that is seen from above.
func _tri(a: Array, b: Array, c: Array, kind: Vector2) -> void:
	var p := Vector3(a[0].x, a[1], a[0].y)
	var q := Vector3(b[0].x, b[1], b[0].y)
	var r := Vector3(c[0].x, c[1], c[0].y)
	var n := (r - p).cross(q - p)  # Godot: the front face runs clockwise
	var t1: Vector2 = b[2]
	var t2: Vector2 = c[2]
	if n.y < 0.0:
		n = -n
		var turned := q
		q = r
		r = turned
		t1 = c[2]
		t2 = b[2]
	n = n.normalized()
	var to := _cell((p.x + q.x + r.x) / 3.0, (p.z + q.z + r.z) / 3.0)
	to["lo"] = (to["lo"] as Vector3).min(p).min(q).min(r)
	to["hi"] = (to["hi"] as Vector3).max(p).max(q).max(r)
	to["v"].append_array([p, q, r])
	to["n"].append_array([n, n, n])
	to["uv"].append_array([a[2], t1, t2])
	to["uv2"].append_array([kind, kind, kind])

func rail(a: Vector2, b: Vector2, c: float, w: float, y0: float, y1: float) -> void:
	var kind := Vector2(1.0, _used)
	var off := (b - a).normalized().orthogonal() * -c  # to the same side as _strip puts it
	var line := [a + off, b + off]
	var seen := {}
	for i in ceili(a.distance_to(b)) + 1:
		var at := line[0].move_toward(line[1], float(i)) as Vector2
		for corner: Vector2 in [Vector2(-0.6, -0.6), Vector2(0.6, -0.6), Vector2(-0.6, 0.6), Vector2(0.6, 0.6)]:
			seen[Vector2i(((at + corner) / 2.0).floor())] = true
	for key: Vector2i in seen:
		if not _rails.has(key):
			_rails[key] = []
		_rails[key].append(line)
	_strip(a, b, c - w * 0.5, c + w * 0.5, y1, y1, kind)
	_side(a, b, c + w * 0.5, 1.0, y0, y1, kind)
	_side(a, b, c - w * 0.5, -1.0, y0, y1, kind)
	for e in [[a, -1.0], [b, 1.0]]:
		_end(a, b, e[0], e[1], c - w * 0.5, c + w * 0.5, y0, y1, kind)

func sleeper(p: Vector2, d: Vector2, half_l: float, half_w: float, y0: float, y1: float) -> void:
	_sleepers.append([p, d])
	var a := p - d * half_l
	var b := p + d * half_l
	var kind := Vector2(2.0, float(absi(hash(Vector2i((p * 20.0).round()))) % 997) / 997.0)
	var at := -half_l
	_strip(a, b, -half_w, half_w, y1, y1, kind, at)
	for sg in [1.0, -1.0]:
		_side(a, b, sg * half_w, sg, y0, y1, kind, at)
		_end(a, b, b if sg > 0.0 else a, sg, -half_w, half_w, y0, y1, kind, at)

# Metres along the track at point p of the run a -> b: read from world position, so every run of one track goes on where the last ended.
static func _along(d: Vector2, p: Vector2) -> float:
	return p.dot(d)

func _strip(a: Vector2, b: Vector2, c0: float, c1: float, y0: float, y1: float, kind: Vector2, at := INF) -> void:
	var d := (b - a).normalized()
	var s := Vector2(-d.y, d.x)
	var u0 := _along(d, a) if at == INF else at
	var u1 := u0 + a.distance_to(b)
	_quad([[a + s * c0, y0, Vector2(u0, c0)], [b + s * c0, y0, Vector2(u1, c0)], [b + s * c1, y1, Vector2(u1, c1)], [a + s * c1, y1, Vector2(u0, c1)]], Vector3.UP, kind)

func _side(a: Vector2, b: Vector2, c: float, sg: float, y0: float, y1: float, kind: Vector2, at := INF) -> void:
	var d := (b - a).normalized()
	var s := Vector2(-d.y, d.x)
	var u0 := _along(d, a) if at == INF else at
	var u1 := u0 + a.distance_to(b)
	var n := Vector3(s.x * sg, 0.0, s.y * sg)
	_quad([[a + s * c, y0, Vector2(u0, c)], [b + s * c, y0, Vector2(u1, c)], [b + s * c, y1, Vector2(u1, c)], [a + s * c, y1, Vector2(u0, c)]], n, kind)

func _end(a: Vector2, b: Vector2, p: Vector2, sg: float, c0: float, c1: float, y0: float, y1: float, kind: Vector2, at := INF) -> void:
	var d := (b - a).normalized()
	var s := Vector2(-d.y, d.x)
	var u := _along(d, p) if at == INF else at + a.distance_to(p)
	_quad([[p + s * c0, y0, Vector2(u, c0)], [p + s * c1, y0, Vector2(u, c1)], [p + s * c1, y1, Vector2(u, c1)], [p + s * c0, y1, Vector2(u, c0)]], Vector3(d.x * sg, 0.0, d.y * sg), kind)

func _cell(x: float, z: float) -> Dictionary:
	var key := Vector2i(floori(x / CELL), floori(z / CELL))
	if not _b.has(key):
		_b[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "lo": Vector3.INF, "hi": -Vector3.INF}
	return _b[key]

# Corners [plan position, height, uv] in order round the face, n = outward normal.
func _quad(q: Array, n: Vector3, kind: Vector2) -> void:
	var mid: Vector2 = (q[0][0] + q[2][0]) * 0.5
	var b := _cell(mid.x, mid.y)
	var p: Array[Vector3] = []
	for c in q:
		p.append(Vector3(c[0].x, c[1], c[0].y))
		b["lo"] = (b["lo"] as Vector3).min(p[-1])
		b["hi"] = (b["hi"] as Vector3).max(p[-1])
	var order := [0, 1, 2, 0, 2, 3]
	if (p[2] - p[0]).cross(p[3] - p[1]).dot(n) > 0.0:  # Godot: the front face runs clockwise (diagonals: a corner may be doubled)
		order = [0, 2, 1, 0, 3, 2]
	var v: PackedVector3Array = b["v"]  # not `b["v"] as ...`: a cast would append to a copy
	var nn: PackedVector3Array = b["n"]
	var uv: PackedVector2Array = b["uv"]
	var uv2: PackedVector2Array = b["uv2"]
	for i in order:
		v.append(p[i])
		nn.append(n)
		uv.append(q[i][2])
		uv2.append(kind)

func _emit(zone: Depot6Zone) -> void:
	lay()
	for key in _b:
		var b: Dictionary = _b[key]
		var centre: Vector3 = (b["lo"] + b["hi"]) * 0.5
		var v: PackedVector3Array = b["v"]
		for i in v.size():
			v[i] -= centre
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = b["n"]
		arrays[Mesh.ARRAY_TEX_UV] = b["uv"]
		arrays[Mesh.ARRAY_TEX_UV2] = b["uv2"]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material())
		zone.custom_meshes.append({"mesh": mesh, "pos": centre, "radius": (b["hi"] - b["lo"]).length() * 0.5, "tris": v.size() / 3, "name": "Track_%s_%d_%d" % [zone.zone_name, key.x, key.y]})
