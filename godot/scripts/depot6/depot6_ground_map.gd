# Depot 6 "ground map" (#559): a world map (0.25 m per pixel) of WHAT KIND of ground lies where, built at load from the map data
# like the character map (#492), no asset file. One 8-bit weight image per kind (0..1): ballast, cinder, asphalt, dirt (trodden
# earth: works yards, paths, fans in front of doors and gates), mud, thicket, allotment, apron (gravel/rubble under building walls),
# coal (dust round the heap and a trail toward the boiler house), oil (stains in front of hall doors), puddle. shaders/ground_wear.gdshader
# reads them and makes the ragged, texel-snapped edges, so the shapes here are smooth gradients, not final edges. Numbers: data/depot6/ground.json.
# The ground material is ONE shared ShaderMaterial; its map parameters are set on install() and cleared in _exit_tree.
class_name Depot6GroundMap
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const KINDS := ["ballast", "cinder", "asphalt", "dirt", "mud", "thicket", "allotment", "apron", "coal", "oil", "puddle"]
# palette colour -> shader uniform (only what the shader draws itself: the ballast, the paint of the crossing)
const COLORS := {"c_ballast": "BALLAST", "c_asphalt": "ASPHALT", "c_paint": "WHITEWASH_DARK", "c_paint_fresh": "WHITEWASH_LIGHT"}
# photo pictures (#692, tools/bake_photo_ground.py), in the order of the layer numbers in the shader
const TEX := "res://textures/photo/ground_%s.png"
const LAYERS := ["asphalt", "asphalt_wet", "asphalt_worn", "dirt", "dirt_damp", "mud", "mud_wet", "grass", "grass_dark", "grass_dead",
	"gravel", "gravel_damp", "cinder", "coal", "puddle"]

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
		var pics: Array[Image] = []
		for n in LAYERS:
			pics.append((load(TEX % n) as Texture2D).get_image())
		var stack := Texture2DArray.new()  # one texture for the shader instead of 15
		stack.create_from_images(pics)
		_mat.set_shader_parameter("pics", stack)
		_mat.set_shader_parameter("masks", load(TEX % "masks"))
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
	func segment(kind: String, a: Vector2, b: Vector2, plateau: float, spill: float, taper := 1.0) -> void:
		var r := plateau + spill
		var p := px(minf(a.x, b.x) - r, minf(a.y, b.y) - r, maxf(a.x, b.x) + r, maxf(a.y, b.y) + r)
		var im: Image = imgs[kind]
		var ab := b - a
		var l2 := maxf(ab.length_squared(), 1e-6)
		for y in range(maxi(p.position.y, 0), mini(p.end.y, im.get_height())):
			for x in range(maxi(p.position.x, 0), mini(p.end.x, im.get_width())):
				var q := Vector2(org.x + (x + 0.5) / res, org.y + (y + 0.5) / res)
				var t := clampf((q - a).dot(ab) / l2, 0.0, 1.0)
				var d := q.distance_to(a + ab * t)
				var k := lerpf(1.0, taper, t)  # taper: the far end is narrower
				if d < r * k:
					var w := 1.0 if d <= plateau * k else 1.0 - (d - plateau * k) / (spill * k)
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

# ---- stage 2 helpers
# All doors of the buildings as {id, a, b, mid, n (outward), hw, gate}: item doors, extraDoors of shells.json and the 2.4 m garage gaps.
static func _all_doors(bld: Dictionary) -> Array:
	var sh: Dictionary = GameData.load_data("depot6/shells")
	var extra: Dictionary = sh.get("extraDoors", {})
	var gd: Dictionary = sh["garageDoor"]
	var out := []
	for it in bld["ITEMS"]:
		var id := String(it["id"])
		var r: Dictionary = it["rect"]
		var centre := Vector2((r["x0"] + r["x1"]) * 0.5, (r["z0"] + r["z1"]) * 0.5)
		var raw: Array = (it.get("doors", []) as Array).duplicate()
		raw.append_array(extra.get(id, []))
		if raw.is_empty():
			for k in gd["side"]:
				if id.begins_with(k):
					var cz: float = r["z1"] if gd["side"][k] == "N" else r["z0"]
					var hw := float(gd["width"]) * 0.5
					raw.append([centre.x - hw, cz, centre.x + hw, cz])
		for d in raw:
			var a := Vector2(d[0], d[1])
			var b := Vector2(d[2], d[3])
			var mid := (a + b) * 0.5
			var n := Vector2(0, 1) if absf(a.y - b.y) < 1e-4 else Vector2(1, 0)
			if (mid - centre).dot(n) < 0.0:
				n = -n
			out.append({"id": id, "a": a, "b": b, "mid": mid, "n": n, "hw": maxf(a.distance_to(b) * 0.5, 0.5), "gate": d.size() > 4 and typeof(d[4]) == TYPE_STRING and d[4] == "gate"})
	return out

static func _oil_of(profiles: Dictionary, buildings: Dictionary, id: String) -> float:
	for k in buildings:
		var ks := String(k)
		if ks == id or (ks.ends_with("*") and id.begins_with(ks.trim_suffix("*"))):
			return float((profiles[buildings[k]] as Dictionary).get("oil", 0.0))
	return 0.0

# Gravel/rubble band along the outside of the walls, in chunks of changing depth, none in front of doors.
static func _apron(p: Painter, bld: Dictionary, doors: Array, g: Dictionary) -> void:
	var ag: Dictionary = g["apron"]
	var chunk := float(ag["chunk"])
	var pad := float(ag["doorPad"])
	for it in bld["ITEMS"]:
		if not String(it["kind"]) in (ag["kinds"] as Array):
			continue
		var r: Dictionary = it["rect"]
		var id := String(it["id"])
		var mine := doors.filter(func(d): return d["id"] == id)
		for face in 4:  # 0 south (z0), 1 north (z1: +Z is north, as doors "N" above, roofs and tracks), 2 west (x0), 3 east (x1)
			var along_x := face < 2
			var a0: float = r["x0"] if along_x else r["z0"]
			var a1: float = r["x1"] if along_x else r["z1"]
			var wall: float = [r["z0"], r["z1"], r["x0"], r["x1"]][face]
			var sgn := -1.0 if face % 2 == 0 else 1.0
			var n := maxi(1, int(round((a1 - a0) / chunk)))
			for i in n:
				var s0 := lerpf(a0, a1, float(i) / n)
				var s1 := lerpf(a0, a1, float(i + 1) / n)
				var blocked := false
				for d in mine:
					var da: float = (d["a"] as Vector2).x if along_x else (d["a"] as Vector2).y
					var db: float = (d["b"] as Vector2).x if along_x else (d["b"] as Vector2).y
					var wall_of_d: float = (d["a"] as Vector2).y if along_x else (d["a"] as Vector2).x
					if absf(wall_of_d - wall) < 0.05 and minf(da, db) - pad < s1 and maxf(da, db) + pad > s0:
						blocked = true
				if blocked:
					continue
				var dep := lerpf(float(ag["depthMin"]), float(ag["depthMax"]), _hash(i + face * 17 + int(wall * 10.0), int(ag["seed"])))
				var wgt := float(ag["southW"])
				if face == 1:
					dep *= float(ag["northMul"])
					wgt = 1.0
				var q0 := wall if sgn > 0.0 else wall - dep
				var q1 := wall + dep if sgn > 0.0 else wall
				if along_x:
					p.grow("apron", s0, q0, s1, q1, wgt, float(ag["spill"]))
				else:
					p.grow("apron", q0, s0, q1, s1, wgt, float(ag["spill"]))

# A rough two-rect patch (so it is not a plain box) of `kind` centred at c.
static func _patch(p: Painter, kind: String, c: Vector2, sx: float, sz: float, spill: float, h: float) -> void:
	p.grow(kind, c.x - sx * 0.5, c.y - sz * 0.5, c.x + sx * 0.5, c.y + sz * 0.5, 1.0, spill)
	var o := Vector2(sx * (h - 0.5), sz * (0.5 - h))
	p.grow(kind, c.x + o.x - sx * 0.3, c.y + o.y - sz * 0.3, c.x + o.x + sx * 0.3, c.y + o.y + sz * 0.3, 1.0, spill)

static func _door_patches(p: Painter, kind: String, d: Dictionary, count: int, dmin: float, dmax: float, smin: float, smax: float, spill: float, seed_: int) -> void:
	var t := Vector2(-d["n"].y, d["n"].x)
	var k0 := int(d["mid"].x * 10.0) * 31 + int(d["mid"].y * 10.0)
	for i in count:
		var dist := lerpf(dmin, dmax, _hash(k0 + i * 3, seed_))
		var lat := lerpf(-1.0, 1.0, _hash(k0 + i * 3 + 1, seed_)) * (float(d["hw"]) + 0.3)
		var sx := lerpf(smin, smax, _hash(k0 + i * 3 + 2, seed_ + 1))
		var sz := lerpf(smin, smax, _hash(k0 + i * 5 + 1, seed_ + 2))
		_patch(p, kind, d["mid"] + d["n"] * dist + t * lat, sx, sz, spill, _hash(k0 + i, seed_ + 3))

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

# Coal dust round the heap plus a tapering trail toward the boiler house (per-pixel, so after flush()).
static func _coal(p: Painter, bld: Dictionary, g: Dictionary) -> void:
	var cg: Dictionary = g["coal"]
	for it in bld["ITEMS"]:
		if String(it["id"]) == String(cg["heap"]):
			var r: Dictionary = it["rect"]
			p.grow("coal", r["x0"], r["z0"], r["x1"], r["z1"], 1.0, 2.0 * float(cg["reach"]))
			var im: Image = p.imgs["coal"]  # grow() ops need a flush of their own: coal is painted after the main one
			var list: Array = p.ops["coal"]
			list.sort_custom(func(a, b): return a[0] < b[0])
			for o in list:
				im.fill_rect(o[1], Color(o[0], o[0], o[0], 1))
	var pts: Array = cg["trail"]
	for i in range(1, pts.size()):
		p.segment("coal", Vector2(pts[i - 1][0], pts[i - 1][1]), Vector2(pts[i][0], pts[i][1]), float(cg["trailPlateau"]), float(cg["trailSpill"]), float(cg["trailTaper"]) if i == pts.size() - 1 else 1.0)

# Footprints of the buildings: a bend may not run into a wall.
static func _solids(bld: Dictionary) -> Array:
	var out := []
	for it in bld["ITEMS"]:
		for q in it.get("parts", [it.get("rect")]):
			if q != null:
				out.append(Rect2(q["x0"], q["z0"], q["x1"] - q["x0"], q["z1"] - q["z0"]))
	return out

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
	var strips := []
	for rd in areas["ROADS"]:
		salt += 31
		if rd.has("rect"):
			var q: Dictionary = rd["rect"]
			strips.append(Rect2(q["x0"], q["z0"], q["x1"] - q["x0"], q["z1"] - q["z0"]))
			_road(p, strips[-1], g, salt)
		else:
			var pts: Array = rd["pts"]
			for i in range(1, pts.size()):
				strips.append(_strip_rect(pts[i - 1], pts[i], float(rd["w"])))
				_road(p, strips[-1], g, salt + i)
	for j: Rect2 in Depot6RoadBends.joints(strips, float(g["road"]["crumble"])):
		p.rect("asphalt", j.position.x, j.position.y, j.end.x, j.end.y, 1.0)
	# 3. paths: trodden dirt, not full weight so the grass pokes through the middle, ragged brim
	var pg: Dictionary = g["path"]
	for pa in areas["PATHS"]:
		if pa.get("winds", false):
			continue  # drawn by Depot6GroundBlend
		var pts2: Array = pa["pts"]
		for i in range(1, pts2.size()):
			var rc := _strip_rect(pts2[i - 1], pts2[i], float(pa["w"]))
			p.grow("dirt", rc.position.x, rc.position.y, rc.end.x, rc.end.y, float(pg["inner"]) * float(pa.get("weight", 1.0)), float(pg["spill"]))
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
			var gate: bool = d.size() > 4 and (d[4] is float or String(d[4]) == "gate")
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
			for i in int(g["puddle"]["perFenceGate"]):
				_patch(p, "puddle", c + Vector2(_hash(int(c.x * 10.0) + i, 5) - 0.5, _hash(int(c.y * 10.0) + i, 6) - 0.5) * w * 0.8, 0.9, 0.9, float(g["puddle"]["spill"]), 0.5)
	# 4b. stage 2: gravel apron under the walls, oil in front of hall doors, puddles in the gate mud
	var doors := _all_doors(bld)
	_apron(p, bld, doors, g)
	var og: Dictionary = g["oil"]
	var ch: Dictionary = GameData.load_data("depot6/character")
	for d in doors:
		if _oil_of(ch["profiles"], ch["buildings"], String(d["id"])) >= float(og["minOil"]):
			_door_patches(p, "oil", d, int(og["perDoor"]), float(og["distMin"]), float(og["distMax"]), float(og["sizeMin"]), float(og["sizeMax"]), float(og["spill"]), int(og["seed"]))
	var pu: Dictionary = g["puddle"]
	for d in doors:
		if d["gate"]:
			var gdepth := float(dg["gateDepth"])
			_door_patches(p, "puddle", d, int(pu["perGate"]), float(pu["fanMin"]) * gdepth, float(pu["fanMax"]) * gdepth * 0.5, float(pu["sizeMin"]), float(pu["sizeMax"]), float(pu["spill"]), int(pu["seed"]))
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
	Depot6RoadBends.paint(p.imgs["asphalt"], p.imgs["cinder"], org, p.res, Depot6RoadBends.corners(strips, _solids(bld), g["bend"]), g["road"])
	for s in slanted:
		p.segment("ballast", s[0], s[1], full, spill)
	_coal(p, bld, g)
	var y := Depot6YardSlabs.yard_rect(areas)  # slabs cover the warehouse yard: no asphalt, shoulder or apron shows (or sounds) there
	for k in KINDS:
		if k != "ballast":
			(p.imgs[k] as Image).fill_rect(p.px(y.position.x, y.position.y, y.end.x, y.end.y), Color.BLACK)
	if g.has("blend") and (areas["PATHS"] as Array).any(func(q: Dictionary) -> bool: return q.get("winds", false)):  # only depot 6 itself: other places borrow these numbers, not its paths (#1147)
		var plots := GameData.load_data("depot6/wild_plots")
		Depot6GroundBlend.paint(p, areas, trk["TRACKS"], g, plots["beds"], plots["earth"])
		Depot6Relief.paint(p)
		Depot6Infra.paint(p, g)
		Depot6Pond.paint(p, g)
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

# What the joints of the warehouse yard's slabs show (yard_slabs.json "under"). Only in the picture: `images` keeps the yard empty, so
# a step there still sounds like concrete (Depot6Surface).
static func _under_slabs(kind: String, im: Image) -> Image:
	var w := float((GameData.load_data("depot6/yard_slabs")["under"] as Dictionary).get(kind, 0.0))
	if w <= 0.0:
		return im
	var y := Depot6YardSlabs.yard_rect(GameData.load_data("depot6/areas"))
	var out := im.duplicate() as Image
	var res := rect.z * im.get_width()
	out.fill_rect(Rect2i(Vector2i(roundi((y.position.x - rect.x) * res), roundi((y.position.y - rect.y) * res)), Vector2i(y.size * res)), Color(w, w, w))
	return out

# Depot 6 calls this on load: builds the map and hands it to the ground shader.
static func install() -> void:
	var out := build(GameData.load_data("depot6/buildings"), GameData.load_data("depot6/tracks"), GameData.load_data("depot6/areas"), GameData.load_data("depot6/ground"))
	images = out["images"]
	rect = out["rect"]
	var mat := material()
	for k in KINDS:
		mat.set_shader_parameter("map_" + k, ImageTexture.create_from_image(_under_slabs(k, images[k])))
	mat.set_shader_parameter("map_rect", rect)
	_crossing(mat, GameData.load_data("depot6/ground")["crossing"])
	_blend(mat, GameData.load_data("depot6/ground").get("blend", {}))
	mat.set_shader_parameter("map_on", 1.0)
	on = true

# The worn pedestrian crossing at the east gatehouse (#724). Only depot 6 sets it: everywhere else its size stays 0 = no paint.
static func _crossing(mat: ShaderMaterial, c: Dictionary) -> void:
	var a: Array = c["min"]
	var b: Array = c["max"]
	mat.set_shader_parameter("cross_rect", Vector4(a[0], a[1], b[0] - a[0], b[1] - a[1]))
	mat.set_shader_parameter("cross_tracks", Vector2(c["tracks"][0], c["tracks"][1]))
	for k: String in ["stripe", "period", "track_w", "left", "track_wear", "dirty", "seed"]:
		mat.set_shader_parameter("cross_" + k, float(c[k]))

# Real stones instead of the plain ballast colour, inside one rect (#1147): the pictures of the bed under the rails, so there is no join.
static func _blend(mat: ShaderMaterial, b: Dictionary) -> void:
	if b.is_empty():
		return
	var r: Array = b["rect"]
	mat.set_shader_parameter("blend_rect", Vector4(r[0], r[1], r[2], r[3]))
	mat.set_shader_parameter("track_pics", Depot6TrackMesh.material().get_shader_parameter("pics"))
	for k: String in b["shader"]:
		mat.set_shader_parameter("blend_" + k, float(b["shader"][k]))

# Depot 6 calls this when it leaves the tree: the material falls back to plain grass.
static func clear() -> void:
	if _mat != null:
		_mat.set_shader_parameter("map_on", 0.0)
		_mat.set_shader_parameter("cross_rect", Vector4())
		_mat.set_shader_parameter("blend_rect", Vector4())
		for k in KINDS:
			_mat.set_shader_parameter("map_" + k, null)
	on = false
	images = {}
