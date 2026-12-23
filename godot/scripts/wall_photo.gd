# The photo brick wall recipe (#660, every outer red brick wall of depot 6 since #691). The same pictures and numbers for every wall;
# a wall only tells the shader how high it is and where its openings are. Walls with the same answers share one material.
# Pictures: tools/bake_photo_wall.py, shader: shaders/wall_photo.gdshader, numbers and exceptions: data/wall_photo.json.
class_name WallPhoto
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADER := preload("res://shaders/wall_photo.gdshader")
const TEX := "res://textures/photo/"
const STATES := ["clean", "soot1", "soot2", "soot3", "damp1", "damp2", "wash1", "wash2"]  # the shader's order
const PREFIX := "wallphoto:"
const MAX_HOLES := 16
const INSIDE := "js:js_brick_red"  # the hall side of the same wall keeps the old brick
# Grey brick and plaster walls (#714): ONE material for all of them, SHARED; a wall is a row in its table (shaders/wall_photo.gdshaderinc).
const SHARED := "wallphoto:shared"
const GREY := 0.0
const RED := 1.0
const PLASTER := 2.0
const KINDS := {"silicate": GREY, "plaster": PLASTER}
const INSIDES := {"silicate": "js:js_silicate", "plaster": "js:js_plaster_wall"}
const PLASTERS := ["hall_plaster_pale", "hall_plaster_base", "hall_plaster_grime", "hall_plaster_soot", "hall_plaster_damp",
	"hall_cast_pale", "hall_cast_base", "hall_cast_grime", "hall_cast_soot", "hall_cast_wet"]
const ROW_HOLES := 40
const SKIN := 0.02  # thickness of that inner side; its ends stay this far from the wall's ends, or they would show in the outer face of the next wall
const NO_LINTEL := 1000.0  # top of an arched window: no upright bricks over it, the arch has its own band

static var walls: Array = []  # the built brick walls: {id, side ("" = no outside), c, face (c of its outer face), a0, a1, from, h, mat, along_z, between (it stands between two houses, on the line c), top, gaps (its real openings, seen from either side), joins (see joins_of)}; rebuilt with the map (reset())
static var _materials := {}
static var _rows: Array[PackedVector4Array] = []  # the table behind SHARED
static var _shown := -1  # rows already in the picture the shader reads

static func reset() -> void:
	walls = []
	_rows = []
	_shown = -1

# One wall for the shared material; returns its row. top = its roof edge, foot = height of the cast concrete at its foot (0 = none),
# last = how much cleaner than the others it is (0..1, wall_photo.json "tidy"), + 2 for pale cast mouldings; the warehouse: height of a picture pixel step in its cut-out.
static func add_row(kind: float, along_z: bool, a0: float, a1: float, from: float, top: float, turn: float, holes: Array, lintel := Vector2.ZERO, foot := 0.0, last := 0.0) -> int:
	if holes.size() > ROW_HOLES:
		push_warning("wall photo: %d openings in a wall, the table takes %d" % [holes.size(), ROW_HOLES])
	var row := PackedVector4Array([Vector4(a0, a1, from, top), Vector4(turn, kind, 1.0 if along_z else 0.0, mini(holes.size(), ROW_HOLES)), Vector4(lintel.x, lintel.y, foot, last)])
	for h: Vector4 in holes.slice(0, ROW_HOLES):
		row.append(h)
	row.resize(3 + ROW_HOLES)
	_rows.append(row)
	return _rows.size() - 1


# The numbers every corner of a shared wall carries (UV2), or `other` for walls with a material of their own.
static func corner_data(key: String, other: Vector2) -> Vector2:
	if key == "" or not walls[int(key.trim_prefix(PREFIX))].has("row"):
		return other
	return Vector2(float(walls[int(key.trim_prefix(PREFIX))]["row"]), 0.0)

# A material of the shared recipe: SHARED itself, or one for the warehouse (its own shader and wear numbers).
static func shared(shader: Shader, recipe: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("pics", _stack(STATES.map(func(n: String) -> String: return "wall_grey_" + n) + STATES.map(func(n: String) -> String: return "wall_brick_" + n)))
	m.set_shader_parameter("plasters", _stack(PLASTERS))
	m.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	var data := GameData.load_data("wall_photo")
	for part: Dictionary in [data["recipe"], data["grey"] if recipe == "grey" else data["warehouse"]["wear"]]:
		for k: String in part:
			m.set_shader_parameter(k, float(part[k]))
	return m

static var _stacks := {}

static func _stack(names: Array) -> Texture2DArray:
	var id := "|".join(names)
	if not _stacks.has(id):
		var pics: Array[Image] = []
		for n: String in names:
			pics.append((load(TEX + n + ".png") as Texture2D).get_image())
		var t := Texture2DArray.new()
		t.create_from_images(pics)
		_stacks[id] = t
	return _stacks[id]

# The table as a picture, four numbers per texel.
static func sheet() -> ImageTexture:
	var img := Image.create_empty(3 + ROW_HOLES, maxi(_rows.size(), 1), false, Image.FORMAT_RGBAF)
	for y in _rows.size():
		for x in _rows[y].size():
			var v := _rows[y][x]
			img.set_pixel(x, y, Color(v.x, v.y, v.z, v.w))
	return ImageTexture.create_from_image(img)

# Where an E or S wall starts counting its bricks (x + z of a corner): the end of the whole straight row it stands in, so halls side by
# side share one pattern and it runs on round the corner to the N or W wall. segs = all wall segments (Depot6Walls.layout).
static func _turn(w: Dictionary, segs: Array) -> float:
	var at_end: bool = w["side"] == "E"
	var e: float = w["a1"] if at_end else w["a0"]
	var moved := true
	while moved:
		moved = false
		for s: Dictionary in segs:
			if s["kind"] == "outer" and s["side"] == w["side"] and s["color"] == w["color"] and absf(float(s["c"]) - float(w["c"])) < 0.01:
				var near: float = s["a0"] if at_end else s["a1"]
				var far: float = s["a1"] if at_end else s["a0"]
				if absf(near - e) < 0.05 and absf(far - e) > 0.05:
					e = far
					moved = true
	return e + float(w["c"])

# Colour key of a brick wall segment for Depot6Zone.wall(), or "" when it keeps the old brick. The wall gets photo bricks where it
# looks outside: all of an outer wall, and of a wall between two houses the part over the lower roof.
# ops = its doors and see-through windows, wins = its other windows (Depot6Walls.emit_walls).
static func key_for(s: Dictionary, ops: Array, wins: Array, cfg: Dictionary, segs: Array) -> String:
	var is_shared := KINDS.has(s["color"])
	if s["color"] != "brick" and not is_shared:
		return ""
	var data := GameData.load_data("wall_photo")
	var w := {"id": s["owner"]["id"], "side": "", "c": s["c"], "face": s["c"], "a0": s["a0"], "a1": s["a1"], "from": s["base"], "h": s["h"], "mat": "", "color": s["color"], "inside": INSIDES.get(s["color"], INSIDE), "top": s["h"], "along_z": s["axis"] == "z", "between": s["kind"] != "outer"}
	if s["kind"] == "outer":
		w["side"] = s["side"]
	else:  # built from the W or S house, whose E or N side it is
		var r: Dictionary = s["r"]
		var o: Dictionary = s["other"]
		w["from"] = minf(r["h"], o["h"])
		if float(s["h"]) > float(w["from"]) + 0.05:
			var up: bool = r["h"] > o["h"]
			w["id"] = r["id"] if up else o["id"]
			w["side"] = ("E" if up else "W") if s["axis"] == "z" else ("N" if up else "S")
			w["face"] = float(s["c"]) + float(s["T"]) * (0.5 if up else -0.5)
	w["joins"] = joins_of(s, segs, cfg)
	w["gaps"] = ops.map(func(o: Dictionary) -> Vector4: return Vector4(o["a"], o["b"], s["base"] + float(o.get("bottom", 0.0)), s["base"] + float(o["top"])))
	for v: Dictionary in wins:
		if v.get("kind", "flat") != "flat":
			w["gaps"].append(Vector4(v["a0"], v["a1"], v["y0"], v["y1"]))
	if (data["skip"] as Array).has([w["id"], w["side"]]) or (is_shared and w["side"] == ""):
		return ""
	if w["side"] != "":
		var holes: Array[Vector4] = []
		for o in ops:
			holes.append(Vector4(o["a"], o["b"], s["base"] + float(o.get("bottom", 0.0)), s["base"] + float(o["top"])))
		for v in wins:
			var fr := float(cfg["facade"]["frame"]) if is_shared and v.get("kind", "flat") == "flat" else 0.0  # its lintel lies on the frame
			holes.append(Vector4(v["a0"], v["a1"], float(v["y0"]) - fr, float(v["y1"]) + fr))
		var gable := Vector3.ZERO
		if w["id"] == "odlewnia":  # the foundry draws its own windows and gables (Depot6Foundry)
			var f: Dictionary = cfg["foundry"]
			for v: Array in f["windows"]:
				if v[0] == w["side"] and absf(float(v[1]) - float(w["c"])) < 0.5 and float(v[2]) > w["a0"] and float(v[2]) < w["a1"]:
					holes.append(Vector4(float(v[2]) - float(v[3]) * 0.5, float(v[2]) + float(v[3]) * 0.5, v[4], NO_LINTEL if int(v[6]) == 1 else float(v[5])))
			var hall: Dictionary = f["hall"]
			if s["axis"] == "x" and s["kind"] == "outer" and float(w["a0"]) < float(hall["ridgeX"]) and float(w["a1"]) > float(hall["ridgeX"]):
				gable = Vector3(hall["ridgeX"], float(hall["eave"]) + float(hall["rise"]), float(hall["rise"]) / (float(hall["x1"]) - float(hall["ridgeX"])))
		w["holes"] = holes
		w["cut"] = ops.size() + wins.filter(func(v: Dictionary) -> bool: return v.get("kind", "flat") != "flat").size()  # real holes; flat windows lie on the wall
		w["turn"] = _turn(w, segs) if w["side"] in ["E", "S"] else -1000.0
		if is_shared:
			var foot := float(cfg["facade"]["plinthH"]) if s["color"] == "silicate" else float(data["plasterFoot"])
			w["row"] = add_row(KINDS[s["color"]], s["axis"] == "z", w["a0"], w["a1"], w["from"], s["h"], w["turn"], holes,
				Vector2(float(cfg["facade"]["lintelH"]), float(cfg["facade"]["lintelExtra"])) if s["color"] == "silicate" else Vector2.ZERO, foot if w["from"] < 0.01 else 0.0, float((data["tidy"] as Dictionary).get(w["id"], 0.0)))
			w["mat"] = SHARED
			walls.append(w)
			return "%s%d" % [PREFIX, walls.size() - 1]
		if holes.size() > MAX_HOLES:
			push_warning("wall photo: %s has %d openings, the shader takes %d" % [w["id"], holes.size(), MAX_HOLES])
			holes.resize(MAX_HOLES)
		w["mat"] = _make({
			"turn_m": w["turn"], "along_z": s["axis"] == "z", "wall": Vector4(0.0, 0.0, w["from"], maxf(s["h"], gable.y)), "holes": holes, "gable": gable,
			"lintel_h": float(cfg["facade"]["lintelH"]), "lintel_extra": float(cfg["facade"]["lintelExtra"])})
	walls.append(w)
	return "%s%d" % [PREFIX, walls.size() - 1]

# The colour key of the photo bricks of a wall (for its pilasters, lintels, cornice), "" for an inside wall.
static func skin_of(key: String) -> String:
	return walls[int(key.trim_prefix(PREFIX))]["mat"]

# The photo bricks of the wall that stands at c (0.5 m) on this side of a house, `along` metres along it, or `other`.
static func skin_at(id: String, side: String, c: float, along: float, other: String) -> String:
	for w: Dictionary in walls:
		if w["id"] == id and w["side"] == side and absf(float(w["c"]) - c) < 0.5 and along > float(w["a0"]) - 0.01 and along < float(w["a1"]) + 0.01:
			return w["mat"]
	return other

# Photo bricks round a body (chimney, water tower) from the ground to h: soot from the top, damp at the foot, no openings.
static func round_skin(x: float, z: float, r: float, h: float) -> String:
	return _make({"wall": Vector4(0.0, 0.0, 0.0, h), "round_at": Vector3(x, z, r)})

# Old models (signal box, #554): photo bricks for the outer faces, no openings known.
static func plain_skin(h: float) -> String:
	return _make({"wall": Vector4(0.0, 0.0, 0.0, h)})

# One material per different set of numbers; the recipe is the same for all.
static func _make(own: Dictionary) -> String:
	var key := "%sm%d" % [PREFIX, hash(own)]
	if _materials.has(key):
		return key
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("bricks", STATES.map(func(n: String) -> Texture2D: return load(TEX + "wall_brick_%s.png" % n)))
	m.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	var recipe: Dictionary = GameData.load_data("wall_photo")["recipe"]
	for k: String in recipe:
		m.set_shader_parameter(k, float(recipe[k]))
	for k: String in own:
		if k != "holes":
			m.set_shader_parameter(k, own[k])
	var holes: Array = (own.get("holes", []) as Array).duplicate()
	m.set_shader_parameter("hole_count", holes.size())
	while holes.size() < MAX_HOLES:
		holes.append(Vector4.ZERO)
	m.set_shader_parameter("holes", holes)
	_materials[key] = m
	return key

static func material(key: String) -> ShaderMaterial:
	if key == SHARED:
		if not _materials.has(key):
			_materials[key] = shared(preload("res://shaders/wall_shared_photo.gdshader"), "grey")
		if _shown != _rows.size():
			_shown = _rows.size()
			(_materials[key] as ShaderMaterial).set_shader_parameter("sheet", sheet())
	return _materials[key]

# The visual boxes of one wall piece: photo brick outside and on the edges of openings, the old brick on the hall side.
# Where the wall simply runs on as another wall in the same line: {a0, a1: Array of [y0, y1] that the next wall covers}, and a0_corner, a1_corner: the same for a corner turning outwards. The inner sides of
# both stop SKIN short of their ends, which left a 4 cm slit to look out through.
static func joins_of(s: Dictionary, segs: Array, cfg: Dictionary) -> Dictionary:
	var out := {"a0": [], "a1": [], "a0_corner": [], "a1_corner": []}
	var mine := _depth(s)
	for q: Dictionary in segs:  # corners turning outwards: the two walls touch in one point and neither covers the other's end
		if s["kind"] != "outer" or q["kind"] != "outer" or q["axis"] == s["axis"]:
			continue
		var top := minf(s["h"], q["h"])
		var foot := maxf(s["base"], q["base"])
		var its := _depth(q)
		if top - foot < 0.01 or minf(mine.y, q["a1"]) - maxf(mine.x, q["a0"]) > 0.01 or minf(its.y, s["a1"]) - maxf(its.x, s["a0"]) > 0.01:
			continue
		if minf(absf(float(q["a0"]) - float(s["c"])), absf(float(q["a1"]) - float(s["c"]))) > 0.01:
			continue
		for e: String in ["a0", "a1"]:
			if absf(float(q["c"]) - float(s[e])) < 0.01:
				out[e + "_corner"].append([foot, top])
	for q: Dictionary in segs:
		if is_same(q, s) or q["axis"] != s["axis"] or not Depot6Walls.open_wall(q, cfg).is_empty() or float(q["h"]) <= float(q["base"]):
			continue
		var its := _depth(q)
		var y0 := maxf(s["base"], q["base"])
		var y1 := minf(s["h"], q["h"])
		if minf(mine.y, its.y) - maxf(mine.x, its.x) < SKIN * 2.0 or y1 - y0 < 0.01:
			continue
		if absf(float(q["a1"]) - float(s["a0"])) < 0.01:
			out["a0"].append([y0, y1])
		if absf(float(q["a0"]) - float(s["a1"])) < 0.01:
			out["a1"].append([y0, y1])
	return out

# From where to where a wall is thick, across its line (as Depot6Walls.emit_walls builds it).
static func _depth(s: Dictionary) -> Vector2:
	var c := float(s["c"])
	var t := float(s["T"])
	if s["kind"] != "outer":
		return Vector2(c - t * 0.5, c + t * 0.5)
	return Vector2(c, c + t) if s["side"] in ["W", "S"] else Vector2(c - t, c)

# Closes the slit at the ends of the wall (joins_of): the inner side runs on to the very end there, as high as the next wall stands.
static func _close(mg: Depot6Merge, w: Dictionary, axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float, hidden := INF) -> void:
	for e: String in ["a0", "a1"]:
		var from := _end(w, e, a, b)
		if is_nan(from):
			continue
		for j: Array in w["joins"][e]:
			var lo := maxf(y0, j[0])
			var hi := minf(y1, j[1])
			if hi - lo > 0.005:
				_strip(mg, axis, from, from + SKIN, c0, c1, lo, hi, w["inside"], hidden)

# At a corner turning outwards the wall's end is seen from inside: a post fills it through the whole wall (`photo` = the outer face, drawn already).
static func _close_corner(mg: Depot6Merge, w: Dictionary, axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float, photo: float) -> void:
	var at := func(u: float, c: float, y: float) -> Vector3: return Vector3(c, y, u) if axis == "z" else Vector3(u, y, c)
	for e: String in ["a0", "a1"]:
		var from := _end(w, e, a, b)
		if is_nan(from):
			continue
		var end := float(w[e])
		for j: Array in w["joins"][e + "_corner"]:
			var lo := maxf(y0, j[0])
			var hi := minf(y1, j[1])
			if hi - lo > 0.005:
				_strip(mg, axis, from, from + SKIN, c0, c1, lo, hi, w["inside"], photo)
				mg.quad(at.call(end, c0, lo), at.call(end, c1, lo), at.call(end, c1, hi), at.call(end, c0, hi), at.call(-1.0 if e == "a0" else 1.0, 0.0, 0.0), w["inside"])

# Where the last SKIN of the wall begins at its end `e`; NAN when the piece a..b does not reach that end.
static func _end(w: Dictionary, e: String, a: float, b: float) -> float:
	var from := float(w[e]) if e == "a0" else float(w[e]) - SKIN
	return NAN if from < a - 0.001 or from + SKIN > b + 0.001 else from

# The two sides and the top of a box: its ends would lie unseen inside the wall, and so would the side at `hidden` (behind the photo face).
static func _strip(mg: Depot6Merge, axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float, col: String, hidden: float) -> void:
	var at := func(u: float, c: float, y: float) -> Vector3: return Vector3(c, y, u) if axis == "z" else Vector3(u, y, c)
	for c: float in [c0, c1]:
		if c == hidden:
			continue
		mg.quad(at.call(a, c, y0), at.call(b, c, y0), at.call(b, c, y1), at.call(a, c, y1), at.call(0.0, -1.0 if c == c0 else 1.0, 0.0), col)
	mg.quad(at.call(a, c0, y1), at.call(b, c0, y1), at.call(b, c1, y1), at.call(a, c1, y1), Vector3.UP, col)

static func piece(mg: Depot6Merge, key: String, axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float) -> void:
	var w: Dictionary = walls[int(key.trim_prefix(PREFIX))]
	if a > float(w["a1"]) - 0.001 or b < float(w["a0"]) + 0.001:  # a post past the wall's end, in a corner turning outwards (Depot6Skins.plugs): seen only from inside
		_box(mg, axis, a, b, c0, c1, y0, y1, w["inside"])
		return
	var ia := maxf(a, float(w["a0"]) + SKIN)
	var ib := minf(b, float(w["a1"]) - SKIN)
	var from: float = minf(y1, w["from"]) if w["side"] != "" else y1
	if from > y0 + 0.005:
		_box(mg, axis, ia, ib, c0, c1, y0, from, w["inside"])
		_close(mg, w, axis, a, b, c0, c1, y0, from)
		y0 = from
	if y1 < y0 + 0.005:
		return
	var low: bool = w["side"] in ["W", "S"]  # the outside is the c0 face
	var cut := c1 - SKIN if low else c0 + SKIN
	var was := mg.wall_data
	mg.wall_data = corner_data(key, was)
	_photo(mg, axis, a, b, ia, ib, c0 if low else c1, cut, y0, y1, w["mat"])
	mg.wall_data = was
	_box(mg, axis, ia, ib, cut if low else c0, c1 if low else cut, y0, y1, w["inside"])
	_close(mg, w, axis, a, b, cut if low else c0, c1 if low else cut, y0, y1, cut)
	if w["side"] != "":
		_close_corner(mg, w, axis, a, b, c0, c1, y0, y1, c0 if low else c1)

# Outer face, top, bottom and the two ends. At the ends of the wall the end faces stand back (ia, ib): in the plane of the next wall's
# face they would flicker through it.
static func _photo(mg: Depot6Merge, axis: String, a: float, b: float, ia: float, ib: float, face: float, back: float, y0: float, y1: float, col: String) -> void:
	var at := func(u: float, c: float, y: float) -> Vector3: return Vector3(c, y, u) if axis == "z" else Vector3(u, y, c)
	var along: Vector3 = at.call(1.0, 0.0, 0.0)
	mg.quad(at.call(a, face, y0), at.call(b, face, y0), at.call(b, face, y1), at.call(a, face, y1), at.call(0.0, signf(face - back), 0.0), col)
	mg.quad(at.call(ia, face, y0), at.call(ia, back, y0), at.call(ia, back, y1), at.call(ia, face, y1), -along, col)
	mg.quad(at.call(ib, face, y0), at.call(ib, back, y0), at.call(ib, back, y1), at.call(ib, face, y1), along, col)
	mg.quad(at.call(a, face, y1), at.call(b, face, y1), at.call(b, back, y1), at.call(a, back, y1), Vector3.UP, col)
	if y0 > 0.001:
		mg.quad(at.call(a, face, y0), at.call(b, face, y0), at.call(b, back, y0), at.call(a, back, y0), Vector3.DOWN, col)

static func _box(mg: Depot6Merge, axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float, col: String) -> void:
	if b - a < 0.005:
		return
	if axis == "z":
		mg.box(c0, c1, y0, y1, a, b, col)
	else:
		mg.box(a, b, y0, y1, c0, c1, col)
