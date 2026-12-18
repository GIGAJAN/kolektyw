# Depot 6 "ground map" (#559): a world map (0.25 m per pixel) of WHAT KIND of ground lies where, built at load from the map data
# like the character map (#492), no asset file. One 8-bit weight image per kind (0..1): ballast, cinder, asphalt, dirt (trodden
# earth: works yards, paths, fans in front of doors and gates), mud, thicket, allotment. shaders/ground_wear.gdshader reads them
# and makes the ragged, texel-snapped edges, so the shapes here are smooth gradients, not final edges. Stage 2 adds more kinds
# (gravel apron, coal dust, oil, puddles) as more images in KINDS. Numbers: data/depot6/ground.json.
# The ground material is ONE shared ShaderMaterial; its map parameters are set on install() and cleared in _exit_tree.
class_name Depot6GroundMap
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const KINDS := ["ballast", "cinder", "asphalt", "dirt", "mud", "thicket", "allotment"]
# palette colour -> shader uniform (the shader draws every kind itself, no tile textures)
const COLORS := {"c_grass_dull": "GRASS_DULL", "c_grass_dark": "GRASS_DARK", "c_grass_light": "GRASS_LIGHT", "c_dirt": "DIRT",
	"c_mud": "MUD", "c_ballast": "BALLAST", "c_cinder": "CINDER", "c_asphalt": "ASPHALT", "c_rust": "RUST"}

static var on := false  # mirror of map_on (the headless renderer cannot read it back): read by the tests
static var images := {}  # kind -> Image (L8)
static var rect := Vector4()  # min x, min z, 1/width, 1/depth (metres)
static var _mat: ShaderMaterial

# The one material of every ground piece. Without a map (map_on = 0) it shows plain dull grass.
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/ground_wear.gdshader") as Shader
		var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
		for k in COLORS:
			_mat.set_shader_parameter(k, pal[COLORS[k]])
		var sh: Dictionary = GameData.load_data("depot6/ground")["shader"]
		for k in sh:
			if not String(k).begins_with("_"):
				_mat.set_shader_parameter(k, sh[k])
	return _mat

# ---- painting: each op is [weight, Rect2i in pixels]; sorted by weight and drawn with fill_rect, so overlapping shapes
# keep the MAXIMUM weight (fill_rect overwrites, ascending order makes it a max). Native fill = fast.
class Painter:
	var org := Vector2()
	var res := 4.0
	var bands := 6
	var ops := {}  # kind -> Array of [float, Rect2i]
	var imgs := {}

	func _init(o: Vector2, size: Vector2, r: float, nb: int) -> void:
		org = o
		res = r
		bands = nb
		for k in KINDS:
			ops[k] = []
			var im := Image.create(int(ceil(size.x * res)), int(ceil(size.y * res)), false, Image.FORMAT_L8)
			im.fill(Color(0, 0, 0, 1))
			imgs[k] = im

	func px(x0: float, z0: float, x1: float, z1: float) -> Rect2i:
		var a := Vector2i(int(floor((x0 - org.x) * res)), int(floor((z0 - org.y) * res)))
		var b := Vector2i(int(ceil((x1 - org.x) * res)), int(ceil((z1 - org.y) * res)))
		return Rect2i(a, b - a)

	func rect(kind: String, x0: float, z0: float, x1: float, z1: float, w: float) -> void:
		if x1 > x0 and z1 > z0 and w > 0.0:
			ops[kind].append([w, px(x0, z0, x1, z1)])

	# Weight `w` inside the rect, fading to 0 over `spill` metres outside it (bands: weight 1 - j/(n+1) at j/(n+1) * spill).
	func grow(kind: String, x0: float, z0: float, x1: float, z1: float, w: float, spill: float) -> void:
		for j in range(0, bands + 1):
			var e := spill * float(j) / float(bands + 1)
			rect(kind, x0 - e, z0 - e, x1 + e, z1 + e, w * (1.0 - float(j) / float(bands + 1)))

	# Weight rising from 0 at the edge to 1 at `depth` metres inside.
	func inset(kind: String, x0: float, z0: float, x1: float, z1: float, depth: float) -> void:
		for k in range(1, bands + 1):
			var d := depth * float(k) / float(bands)
			rect(kind, x0 + d, z0 + d, x1 - d, z1 - d, float(k) / float(bands))

	# A fan in front of a door: from the wall line `o` out along `n`, depth metres, half-width h0 + widen per metre.
	func fan(kind: String, o: Vector2, n: Vector2, h0: float, depth: float, widen: float) -> void:
		for j in range(0, bands + 1):
			var dj := depth * float(j + 1) / float(bands + 1)
			var hw := h0 + widen * dj
			var c := o + n * dj * 0.5
			var ex := absf(n.x) * dj * 0.5 + absf(n.y) * hw
			var ez := absf(n.y) * dj * 0.5 + absf(n.x) * hw
			rect(kind, c.x - ex, c.y - ez, c.x + ex, c.y + ez, 1.0 - float(j) / float(bands + 1))

	# Slanted track pieces (curves): per pixel, weight 1 up to `plateau` metres from the segment, 0 at plateau + spill.
	func segment(kind: String, a: Vector2, b: Vector2, plateau: float, spill: float) -> void:
		var r := plateau + spill
		var p := px(minf(a.x, b.x) - r, minf(a.y, b.y) - r, maxf(a.x, b.x) + r, maxf(a.y, b.y) + r)
		var im: Image = imgs[kind]
		var ab := b - a
		var l2 := maxf(ab.length_squared(), 1e-6)
		for y in range(maxi(p.position.y, 0), mini(p.end.y, im.get_height())):
			for x in range(maxi(p.position.x, 0), mini(p.end.x, im.get_width())):
				var q := Vector2(org.x + (x + 0.5) / res, org.y + (y + 0.5) / res)
				var d := q.distance_to(a + ab * clampf((q - a).dot(ab) / l2, 0.0, 1.0))
				if d < r:
					var w := 1.0 if d <= plateau else 1.0 - (d - plateau) / spill
					if w > im.get_pixel(x, y).r:
						im.set_pixel(x, y, Color(w, w, w, 1))

	func flush() -> void:
		for k in KINDS:
			var list: Array = ops[k]
			list.sort_custom(func(p, q): return p[0] < q[0])
			var im: Image = imgs[k]
			for o in list:
				var w: float = o[0]
				im.fill_rect(o[1], Color(w, w, w, 1))  # NOT max with the slanted segments: those run after, see build()

static func _hash(a: int, b: int) -> float:
	var h := (a * 374761393 + b * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10007) / 10007.0

# Straight runs of a track (collinear points merged), so a 200 m track is one rectangle, not 130.
static func _runs(pts: Array) -> Array:
	var out := []
	var start := Vector2(pts[0]["x"], pts[0]["z"])
	var dir := Vector2.ZERO
	var prev := start
	for i in range(1, pts.size()):
		var cur := Vector2(pts[i]["x"], pts[i]["z"])
		var d := (cur - prev).normalized()
		if dir != Vector2.ZERO and (absf(dir.cross(d)) > 0.001 or dir.dot(d) < 0.0):
			out.append([start, prev])
			start = prev
		dir = d
		prev = cur
	out.append([start, prev])
	return out

static func _strip_rect(a: Array, b: Array, w: float) -> Rect2:
	var h := w / 2.0  # same extents as Depot6Ground._strip: expanded on both axes
	return Rect2(minf(a[0], b[0]) - h, minf(a[1], b[1]) - h, absf(b[0] - a[0]) + w, absf(b[1] - a[1]) + w)

static func _road(p: Painter, rc: Rect2, g: Dictionary, salt: int) -> void:
	var rd: Dictionary = g["road"]
	p.inset("asphalt", rc.position.x, rc.position.y, rc.end.x, rc.end.y, float(rd["crumble"]))
	var along_x := rc.size.x >= rc.size.y
	var length := rc.size.x if along_x else rc.size.y
	var n := maxi(1, int(round(length / float(rd["chunk"]))))
	for i in n:  # a shoulder width of its own per chunk
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var s := lerpf(float(rd["shoulderMin"]), float(rd["shoulderMax"]), _hash(i + salt, int(rd["seed"])))
		var c := Rect2(rc.position.x + (rc.size.x * t0 if along_x else 0.0), rc.position.y + (0.0 if along_x else rc.size.y * t0),
			rc.size.x * (t1 - t0) if along_x else rc.size.x, rc.size.y if along_x else rc.size.y * (t1 - t0))
		p.grow("cinder", c.position.x, c.position.y, c.end.x, c.end.y, 1.0, 2.0 * s)

# bld = buildings.json, trk = tracks.json, areas = areas.json, g = ground.json. Returns {images, rect}.
static func build(bld: Dictionary, trk: Dictionary, areas: Dictionary, g: Dictionary) -> Dictionary:
	var m: Dictionary = trk["MAP"]
	var mg := float(g["margin"])
	var org := Vector2(float(m["minX"]) - mg, float(m["minZ"]) - mg)
	var size := Vector2(float(m["maxX"]) - float(m["minX"]) + 2.0 * mg, float(m["maxZ"]) - float(m["minZ"]) + 2.0 * mg)
	var p := Painter.new(org, size, float(g["pxPerM"]), int(g["bands"]))
	# 1. areas: works yards are dirt, the ditch is mud, thickets and allotments tint the grass (the shader decides the shade)
	var kind_of := {"works": "dirt", "ditch": "mud", "thicket": "thicket", "allotment": "allotment"}
	for a in areas["AREAS"]:
		if kind_of.has(a["kind"]):
			var r: Dictionary = a["rect"]
			p.grow(kind_of[a["kind"]], r["x0"], r["z0"], r["x1"], r["z1"], 1.0, 2.0 * float((g["areaSpill"] as Dictionary).get(a["kind"], 0.5)))
	# 2. roads: asphalt with a crumbling edge over cinder that reaches out as a shoulder
	var salt := 0
	for rd in areas["ROADS"]:
		salt += 31
		if rd.has("rect"):
			var q: Dictionary = rd["rect"]
			_road(p, Rect2(q["x0"], q["z0"], q["x1"] - q["x0"], q["z1"] - q["z0"]), g, salt)
		else:
			var pts: Array = rd["pts"]
			for i in range(1, pts.size()):
				_road(p, _strip_rect(pts[i - 1], pts[i], float(rd["w"])), g, salt + i)
	# 3. paths: trodden dirt, not full weight so the grass pokes through the middle, ragged brim
	var pg: Dictionary = g["path"]
	for pa in areas["PATHS"]:
		var pts2: Array = pa["pts"]
		for i in range(1, pts2.size()):
			var rc := _strip_rect(pts2[i - 1], pts2[i], float(pa["w"]))
			p.grow("dirt", rc.position.x, rc.position.y, rc.end.x, rc.end.y, float(pg["inner"]), float(pg["spill"]))
	# 4. doors and gates: a fan of trodden dirt, mud right in front of gates
	var dg: Dictionary = g["door"]
	for it in bld["ITEMS"]:
		var r2: Dictionary = it["rect"]
		var centre := Vector2((r2["x0"] + r2["x1"]) * 0.5, (r2["z0"] + r2["z1"]) * 0.5)
		for d in it.get("doors", []):
			var a := Vector2(d[0], d[1])
			var b := Vector2(d[2], d[3])
			var mid := (a + b) * 0.5
			var n := Vector2(0, 1) if absf(a.y - b.y) < 1e-4 else Vector2(1, 0)  # doors lie on axis-aligned walls
			if (mid - centre).dot(n) < 0.0:
				n = -n
			var gate: bool = d.size() > 4 and String(d[4]) == "gate"
			var hw := maxf(a.distance_to(b) * 0.5, 0.5)
			var depth := float(dg["gateDepth"] if gate else dg["depth"])
			p.fan("dirt", mid, n, hw, depth, float(dg["widen"]))
			if gate:
				p.fan("mud", mid, n, hw, depth * float(dg["mudShare"]), float(dg["widen"]) * float(dg["mudWidenShare"]))
	var fg: Dictionary = g["fenceGate"]
	for f in areas["FENCES"]:
		for gt in f.get("gates", []):
			if gt.get("kind", "") == "hole":
				continue
			var c: Vector2
			var w: float
			if gt.has("span"):
				c = (Vector2(gt["span"][0][0], gt["span"][0][1]) + Vector2(gt["span"][1][0], gt["span"][1][1])) * 0.5
				w = Vector2(gt["span"][0][0], gt["span"][0][1]).distance_to(Vector2(gt["span"][1][0], gt["span"][1][1]))
			else:
				c = Vector2(gt["at"][0], gt["at"][1])
				w = float(gt["w"])
			var h := w * 0.4
			p.grow("dirt", c.x - h, c.y - h, c.x + h, c.y + h, 1.0, 2.0 * float(fg["radius"]))
			p.grow("mud", c.x - h * 0.6, c.y - h * 0.6, c.x + h * 0.6, c.y + h * 0.6, 1.0, 2.0 * float(fg["radius"]) * float(fg["mudShare"]))
	# 5. tracks: ballast under the rails and ~1 m beside them, scattering into the grass at the brim
	var tr: Dictionary = g["track"]
	var full := float(tr["full"])
	var spill := float(tr["spill"]) - full
	var slanted := []
	for t in trk["TRACKS"]:
		for run in _runs(t["pts"]):
			var a2: Vector2 = run[0]
			var b2: Vector2 = run[1]
			if absf(a2.x - b2.x) < 1e-4 or absf(a2.y - b2.y) < 1e-4:
				p.grow("ballast", minf(a2.x, b2.x) - full, minf(a2.y, b2.y) - full, maxf(a2.x, b2.x) + full, maxf(a2.y, b2.y) + full, 1.0, spill)
			else:
				slanted.append([a2, b2])
	p.flush()  # rectangles first, then the slanted pieces keep the max themselves
	for s in slanted:
		p.segment("ballast", s[0], s[1], full, spill)
	return {"images": p.imgs, "rect": Vector4(org.x, org.y, 1.0 / size.x, 1.0 / size.y)}

# Weight 0..1 of one kind at a world position (tests and tools); 0 outside the map or with no map.
static func sample(kind: String, x: float, z: float) -> float:
	if not images.has(kind):
		return 0.0
	var im: Image = images[kind]
	var px := int(floor((x - rect.x) * rect.z * im.get_width()))
	var py := int(floor((z - rect.y) * rect.w * im.get_height()))
	if px < 0 or py < 0 or px >= im.get_width() or py >= im.get_height():
		return 0.0
	return im.get_pixel(px, py).r

# Depot 6 calls this on load: builds the map and hands it to the ground shader.
static func install() -> void:
	var out := build(GameData.load_data("depot6/buildings"), GameData.load_data("depot6/tracks"), GameData.load_data("depot6/areas"), GameData.load_data("depot6/ground"))
	images = out["images"]
	rect = out["rect"]
	var mat := material()
	for k in KINDS:
		mat.set_shader_parameter("map_" + k, ImageTexture.create_from_image(images[k]))
	mat.set_shader_parameter("map_rect", rect)
	mat.set_shader_parameter("map_on", 1.0)
	on = true

# Depot 6 calls this when it leaves the tree: the material falls back to plain grass.
static func clear() -> void:
	if _mat != null:
		_mat.set_shader_parameter("map_on", 0.0)
		for k in KINDS:
			_mat.set_shader_parameter("map_" + k, null)
	on = false
	images = {}
