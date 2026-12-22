# The visible ballast, sleepers and rails of depot 6 (#699) as their own meshes, one draw call per 40 m of a zone. Same boxes as before,
# but every point also knows WHERE ON ITS TRACK it lies, so shaders/track_photo.gdshader can put oil and rust between the rails, weeds
# at the edge and plates under the rails. Visual only, no colliders. Pictures: tools/bake_photo_rolling.py, numbers: data/track_photo.json.
#   UV = (metres along the track, metres from its middle), a sleeper: (from its own middle along the track, from the track's middle)
#   UV2 = (part, value): 0 ballast (seed of the track), 1 rail (1 = trains still run here), 2 sleeper (its own seed)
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

static var _of := {}  # zone -> Depot6TrackMesh
static var _mat: ShaderMaterial
static var _seed := 0.0
static var _used := 0.0

var _b := {}  # cell -> {v, n, uv, uv2, lo, hi}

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

func ballast(a: Vector2, b: Vector2, w: float, top: float) -> void:
	var hw := w * 0.5
	for sg in [1.0, -1.0]:  # two halves, highest in the middle
		_strip(a, b, 0.0, sg * hw, top + CROWN, top, Vector2(0.0, _seed))
		_side(a, b, sg * hw, sg, 0.0, top, Vector2(0.0, _seed))
	for e in [[a, -1.0], [b, 1.0]]:
		_end(a, b, e[0], e[1], -hw, hw, 0.0, top, Vector2(0.0, _seed))

func rail(a: Vector2, b: Vector2, c: float, w: float, y0: float, y1: float) -> void:
	var kind := Vector2(1.0, _used)
	_strip(a, b, c - w * 0.5, c + w * 0.5, y1, y1, kind)
	_side(a, b, c + w * 0.5, 1.0, y0, y1, kind)
	_side(a, b, c - w * 0.5, -1.0, y0, y1, kind)
	for e in [[a, -1.0], [b, 1.0]]:
		_end(a, b, e[0], e[1], c - w * 0.5, c + w * 0.5, y0, y1, kind)

func sleeper(p: Vector2, d: Vector2, half_l: float, half_w: float, y0: float, y1: float) -> void:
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

# Corners [plan position, height, uv] in order round the face, n = outward normal.
func _quad(q: Array, n: Vector3, kind: Vector2) -> void:
	var mid: Vector2 = (q[0][0] + q[2][0]) * 0.5
	var key := Vector2i(floori(mid.x / CELL), floori(mid.y / CELL))
	if not _b.has(key):
		_b[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "lo": Vector3.INF, "hi": -Vector3.INF}
	var b: Dictionary = _b[key]
	var p: Array[Vector3] = []
	for c in q:
		p.append(Vector3(c[0].x, c[1], c[0].y))
		b["lo"] = (b["lo"] as Vector3).min(p[-1])
		b["hi"] = (b["hi"] as Vector3).max(p[-1])
	var order := [0, 1, 2, 0, 2, 3]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0:  # Godot: the front face runs clockwise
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
