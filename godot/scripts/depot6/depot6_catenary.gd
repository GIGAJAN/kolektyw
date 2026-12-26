# Overhead traction wires of depot 6 (#767): contact wire, carrying cable, droppers, concrete masts, lattice anchors with counterweights and
# two beams across the tracks. Scenery: masts have colliders, wires have none. Where things stand and how worn they are:
# data/depot6/catenary.json; real sizes: data/catenary.json; what and why: docs/TRACTION.md. The look: shaders/catenary_photo.gdshader.
# For the burn (#768, live_wire.gd): live_segments() gives the contact wire that hurts; wire_segments() every drawn piece.
class_name Depot6Catenary
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const SHADER := preload("res://shaders/catenary_photo.gdshader")
const TEX := "res://textures/photo/"
enum { CONCRETE, STEEL, PORCELAIN, CONTACT, CARRIER, PLATE, WEIGHT }  # as in the shader

static var _mat: ShaderMaterial
static var _layout := {}

static func cfg() -> Dictionary:
	return GameData.load_data("depot6/catenary")

static func sizes() -> Dictionary:
	return GameData.load_data("catenary")["CATENARY"]

static func rail_top() -> float:
	return float(GameData.load_data("depot6/shells")["tracks"]["railTop"])

# ---- where the wires run (pure data, no nodes)

# z of a track at x; tracks run along x here. NAN where there is no track.
static func track_z(id: String, x: float) -> float:
	for tr: Dictionary in GameData.load_data("depot6/tracks")["TRACKS"]:
		if tr["id"] != id:
			continue
		var pts: Array = tr["pts"]
		for i in range(pts.size() - 1):
			var a := Vector2(pts[i]["x"], pts[i]["z"])
			var b := Vector2(pts[i + 1]["x"], pts[i + 1]["z"])
			if x >= minf(a.x, b.x) and x <= maxf(a.x, b.x) and absf(b.x - a.x) > 1e-6:
				return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return NAN

# {"supports": id -> entry, "lines": [{id, track, points: [{support, zigzag, dead, dir, contact, carrier}],
#   spans: [{contact, carrier (PackedVector3Array of the same size), broken (Array[int]: 0 whole, 1 gone, 2 dangling)}]}]}
static func layout() -> Dictionary:
	if not _layout.is_empty():
		return _layout
	var c := cfg()
	var k := sizes()
	var hang: Dictionary = c["hang"]
	var y0 := rail_top()
	var supports := {}
	for s: Dictionary in c["supports"]:
		supports[s["id"]] = s
	var lines := []
	for l: Dictionary in c["lines"]:
		var at: Array = l["at"]
		var points := []
		for i in at.size():
			var s: Dictionary = supports[at[i][0]]
			var x := float(s["x"])
			var dead := i == 0 or i == at.size() - 1
			var p := {"support": s["id"], "zigzag": float(at[i][1]), "dead": dead, "dir": 0.0}
			var yw := y0 + float(s.get("y", k["wireY"]))
			var yc := y0 + float(s.get("yCarrier", k["carrierY"]))
			if dead:  # the wire stops at a chain of insulators in front of the mast or the wall
				var other: Dictionary = supports[at[1 if i == 0 else i - 1][0]]
				var dir := signf(float(other["x"]) - x)
				p["dir"] = dir
				x += dir * _dead_end(c, k, s)
				p["contact"] = Vector3(x, yw, s["z"])
				p["carrier"] = Vector3(x, yc, s["z"])
			else:
				var z := track_z(l["track"], x)
				p["contact"] = Vector3(x, yw, z + float(p["zigzag"]) * float(k["zigzag"]))
				p["carrier"] = Vector3(x, yc, z)
			points.append(p)
		var spans := []
		for i in range(points.size() - 1):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%s/%s/%d" % [hang["seed"], l["id"], i])
			spans.append(_span(points[i], points[i + 1], hang, k, rng))
		lines.append({"id": l["id"], "track": l["track"], "live": bool(l.get("live", false)), "points": points, "spans": spans})
	_layout = {"supports": supports, "lines": lines}
	return _layout

static func _dead_end(c: Dictionary, k: Dictionary, s: Dictionary) -> float:
	var parts: Dictionary = c["parts"]
	return float(k["discsAnchor"]) * float(parts["discH"]) + 0.2 + (0.0 if s["kind"] == "wall" else float(parts["latticeW"]) * 0.5)

static func _span(a: Dictionary, b: Dictionary, hang: Dictionary, k: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var ca: Vector3 = a["contact"]
	var cb: Vector3 = b["contact"]
	var ta: Vector3 = a["carrier"]
	var tb: Vector3 = b["carrier"]
	var span := ca.distance_to(cb)
	var n := pieces(span)
	var un := float(hang["uneven"])
	var low := float(k["sagPerM"]) * span * rng.randf_range(1.0 - un, 1.0 + un)
	var deep := float(hang["carrierSag"]) * span * span * rng.randf_range(1.0 - un * 0.5, 1.0 + un * 0.5)
	var off := rng.randf_range(-0.04, 0.04)  # the lowest point is not exactly in the middle
	var contact := PackedVector3Array()
	var carrier := PackedVector3Array()
	var broken: Array[int] = []
	for i in n + 1:
		var t := float(i) / float(n)
		var arc := 4.0 * t * (1.0 - t)
		arc *= 1.0 + off * 8.0 * (t - 0.5)
		var w := ca.lerp(cb, t)
		var m := ta.lerp(tb, t)
		var gone := 0
		if i > 0 and i < n and rng.randf() < float(hang["broken"]):
			gone = 1 if rng.randf() < 0.4 else 2
		w.y -= low * arc + (float(hang["brokenDrop"]) if gone > 0 else 0.0)
		m.y = maxf(m.y - deep * arc, w.y + float(hang["minDropper"]))
		contact.append(w)
		carrier.append(m)
		broken.append(gone)
	return {"contact": contact, "carrier": carrier, "broken": broken}

# How many straight pieces a wire has between two supports `span` metres apart (one per dropper).
static func pieces(span: float) -> int:
	return maxi(1, ceili(span / float(sizes()["dropperEvery"])))

# Every straight piece of live wire in world coordinates: [{"line": "main", "wire": "contact" | "carrier", "a": Vector3, "b": Vector3}].
# This is what the burn zone (#768) measures against; the drawn wires are made from the same points.
static func wire_segments() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in layout()["lines"]:
		for sp: Dictionary in l["spans"]:
			for wire: String in ["contact", "carrier"]:
				var p: PackedVector3Array = sp[wire]
				for i in range(p.size() - 1):
					out.append({"line": l["id"], "wire": wire, "a": p[i], "b": p[i + 1]})
	return out

# The contact wire of the lines marked live (#768, live_wire.gd): [Vector3 a, Vector3 b] pairs. The rest is scenery.
static func live_segments() -> Array:
	var out := []
	for l: Dictionary in layout()["lines"]:
		if not l["live"]:
			continue
		for sp: Dictionary in l["spans"]:
			var p: PackedVector3Array = sp["contact"]
			for i in range(p.size() - 1):
				out.append([p[i], p[i + 1]])
	return out

# ---- building

# Adds its own zone, so the builder's last step gives it nodes, colliders and the distance switch like every other zone.
static func build(zones: Dictionary, shells: Dictionary) -> void:
	var zone := Depot6Zone.new("catenary", shells, 0.0)
	zones["catenary"] = zone
	var parts: Dictionary = cfg()["parts"]
	var k := sizes()
	var lay := layout()
	var bag := {}  # chunk -> Shape
	var chunk := func(x: float) -> Shape:
		var key := floori(x / float(parts["chunk"]))
		if not bag.has(key):
			bag[key] = Shape.new()
		return bag[key]
	var plate := 0
	for id: String in lay["supports"]:
		var s: Dictionary = lay["supports"][id]
		var sh: Shape = chunk.call(float(s["x"]))
		sh.seed = float(absi(hash("mast" + id)) % 997) / 997.0
		match String(s["kind"]):
			"mast":
				_mast(sh, zone, s, parts, k, _faces(lay, s), plate)
			"lattice":
				_anchor(sh, zone, s, parts, k)
			"portal":
				_portal(sh, zone, s, parts, k, plate)
		if s.has("no"):
			plate += 1
	for l: Dictionary in lay["lines"]:
		for p: Dictionary in l["points"]:
			var sh: Shape = chunk.call((p["contact"] as Vector3).x)
			sh.seed = float(absi(hash(String(l["id"]) + String(p["support"]))) % 997) / 997.0
			_hold(sh, lay["supports"][p["support"]], p, parts, k)
		for i in (l["spans"] as Array).size():
			var sp: Dictionary = l["spans"][i]
			var contact: PackedVector3Array = sp["contact"]
			var carrier: PackedVector3Array = sp["carrier"]
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%s-%d" % [l["id"], i])
			var run := 0.0
			for j in range(contact.size() - 1):
				var sh: Shape = chunk.call((contact[j].x + contact[j + 1].x) * 0.5)
				sh.seed = float(absi(hash(l["id"])) % 997) / 997.0
				var r := float(k["wireThick"]) * 0.5
				sh.tube(contact[j], contact[j + 1], int(parts["wireSides"]), r, r, CONTACT, false, run)
				sh.tube(carrier[j], carrier[j + 1], int(parts["wireSides"]), r, r, CARRIER, false, run)
				run += contact[j].distance_to(contact[j + 1])
				if j > 0:
					_dropper(sh, carrier[j], contact[j], sp["broken"][j], float(parts["dropperW"]), rng)
	for key: int in bag:
		(bag[key] as Shape).commit(zone, "Catenary%d" % key, false)
		if (bag[key] as Shape).thick != null:
			(bag[key] as Shape).thick.commit(zone, "CatenaryMasts%d" % key, true)

# Which way (z) the tracks lie that a mast serves.
static func _faces(lay: Dictionary, s: Dictionary) -> float:
	for l: Dictionary in lay["lines"]:
		for p: Dictionary in l["points"]:
			if p["support"] == s["id"]:
				return signf((p["carrier"] as Vector3).z - float(s["z"]))
	return 1.0

# The middle of a leaning mast at height y above the ground.
static func _axis(s: Dictionary, y: float, h: float) -> Vector3:
	var lean: Array = s.get("lean", [0.0, 0.0])
	return Vector3(float(s["x"]) + float(lean[0]) * y / h, y, float(s["z"]) + float(lean[1]) * y / h)

static func _radius(k: Dictionary, y: float) -> float:
	return lerpf(float(k["poleR0"]), float(k["poleR1"]), y / float(k["poleH"]))

static func _mast(sh: Shape, zone: Depot6Zone, s: Dictionary, parts: Dictionary, k: Dictionary, side: float, plate: int) -> void:
	var h := float(k["poleH"])
	var up := rail_top()
	var foot := _axis(s, 0.0, h)
	sh.solid().tube(foot, _axis(s, h, h), 8, float(k["poleR0"]), float(k["poleR1"]), CONCRETE, false, 0.0, PI / 8.0)
	sh.tube(_axis(s, h - 0.02, h), _axis(s, h + 0.05, h), 8, float(k["poleR1"]) + 0.012, float(k["poleR1"]) - 0.01, STEEL, true, 0.0, PI / 8.0)
	for by in parts["bandY"]:  # clamps
		var y := float(by) + up
		sh.tube(_axis(s, y - 0.045, h), _axis(s, y + 0.045, h), 8, _radius(k, y) + 0.018, _radius(k, y) + 0.018, STEEL, false, 0.0, PI / 8.0)
	var flat := cos(PI / 8.0)
	var w := float(parts["strapW"]) * 0.5
	var ey := 9.0  # the earthing strap: down the pole, then along the ground to the rail
	var e0 := foot + Vector3(float(k["poleR0"]) * flat + 0.008, 0.05, 0.0)
	var e1 := _axis(s, ey, h) + Vector3(_radius(k, ey) * flat + 0.008, 0.0, 0.0)
	sh.bar(e0, e1, 0.005, w, STEEL, 0.0)
	var rail := Vector3(e0.x, 0.13, foot.z + side * 2.25)
	sh.bar(Vector3(e0.x, 0.05, foot.z), rail, w, 0.006, STEEL, 0.0)
	var face := func(y: float) -> Vector3: return _axis(s, y, h) + Vector3(0.0, 0.0, side * (_radius(k, y) * flat + 0.016))
	var look := Vector3(0, 0, side)
	var py := float(k["plateY"])
	_plate(sh, face.call(py), look, parts["signSize"], Rect2((plate % 2) * 128, (plate / 2 % 2) * 64, 128, 64))
	_plate(sh, face.call(py + 0.32), look, parts["plateSize"], Rect2(64 + (plate % 3) * 64, 128 + plate / 3 * 32, 64, 32))
	if plate % 2 == 0:  # stencilled straight onto the concrete
		var ts := float(parts["triangleSize"])
		var tp: Vector3 = _axis(s, 1.75, h) + Vector3(-_radius(k, 1.75) * flat - 0.004, 0.0, 0.0)
		sh.picture(tp, Vector3.LEFT, Vector2(ts, ts), Rect2(0, 128, 64, 64))
	var ch := float(parts["colliderHalf"])
	zone.collider(foot.x - ch, foot.x + ch, 0.0, h, foot.z - ch, foot.z + ch)

static func _plate(sh: Shape, at: Vector3, look: Vector3, size: Array, cell: Rect2) -> void:
	var sz := Vector2(size[0], size[1])
	sh.bar(at - Vector3(0, sz.y * 0.5, 0), at + Vector3(0, sz.y * 0.5, 0), sz.x * 0.5 if absf(look.z) > 0.5 else 0.005, 0.005 if absf(look.z) > 0.5 else sz.x * 0.5, STEEL, 0.0)
	sh.picture(at + look * 0.008, look, sz, cell)

static func _footing(sh: Shape, zone: Depot6Zone, at: Vector3) -> void:
	sh.tube(at, at + Vector3(0, 0.22, 0), 4, 0.52, 0.48, CONCRETE, true, 0.0, PI / 4.0)
	zone.collider(at.x - 0.36, at.x + 0.36, 0.0, 0.22, at.z - 0.36, at.z + 0.36)

static func _anchor(sh: Shape, zone: Depot6Zone, s: Dictionary, parts: Dictionary, k: Dictionary) -> void:
	var h := float(parts["latticeH"])
	var w := float(parts["latticeW"]) * 0.5
	var foot := _axis(s, 0.0, h)
	_footing(sh, zone, foot)
	sh.lattice(foot, _axis(s, h, h), Vector2(w, w), Vector2(1, 1) * float(parts["latticeTop"]) * 0.5, parts)
	zone.collider(foot.x - w, foot.x + w, 0.0, h, foot.z - w, foot.z + w)
	# the counterweights: a stack of discs on a rod, hung over a wheel at the top
	var side := float(s["weights"])
	var y := rail_top() + float(k["carrierY"])
	var top := _axis(s, y, h)
	var hang := Vector3(foot.x + side * float(parts["weightOff"]), 0.0, foot.z)
	var y0 := float(parts["weightFoot"])
	var y1 := y0 + float(parts["weightDiscs"]) * float(k["weightDisc"][1])
	var r := float(k["weightDisc"][0])
	sh.bar(top, Vector3(hang.x, y, hang.z), 0.04, 0.04, STEEL, 0.0)
	sh.tube(Vector3(hang.x, y - 0.1, hang.z - 0.05), Vector3(hang.x, y - 0.1, hang.z + 0.05), 6, 0.14, 0.14, STEEL, true)
	sh.tube(Vector3(hang.x, y1, hang.z), Vector3(hang.x, y - 0.1, hang.z), 3, 0.014, 0.014, STEEL, false)
	sh.solid().tube(Vector3(hang.x, y0, hang.z), Vector3(hang.x, y1, hang.z), 8, r, r, WEIGHT, true)
	sh.tube(Vector3(hang.x, y0 - 0.12, hang.z), Vector3(hang.x, y0, hang.z), 4, 0.03, 0.03, STEEL, true)
	zone.collider(hang.x - r, hang.x + r, y0, y1, hang.z - r, hang.z + r)

static func _portal(sh: Shape, zone: Depot6Zone, s: Dictionary, parts: Dictionary, k: Dictionary, plate: int) -> void:
	var cross: Dictionary = k["cross"]
	var x := float(s["x"])
	var low := rail_top() + float(cross["yLow"])
	var hw := Vector2(float(cross["wide"]), float(cross["deep"])) * 0.5
	var leg := float(parts["latticeW"]) * 0.5
	for lz: float in [float(s["z"]), float(s["z2"])]:
		var foot := Vector3(x, 0.0, lz)
		_footing(sh, zone, foot)
		sh.lattice(foot, Vector3(x, low + hw.y * 2.0, lz), Vector2(leg, leg), Vector2(leg, leg) * 0.8, parts)
		zone.collider(x - leg, x + leg, 0.0, low, lz - leg, lz + leg)
		var inwards := signf((float(s["z"]) + float(s["z2"])) * 0.5 - lz)
		var at := Vector3(x, float(k["plateY"]), lz + inwards * (leg + 0.02))
		_plate(sh, at, Vector3(0, 0, inwards), parts["signSize"], Rect2(((plate + 1) % 2) * 128, (plate / 2 % 2) * 64, 128, 64))
		_plate(sh, at + Vector3(0, 0.32, 0), Vector3(0, 0, inwards), parts["plateSize"], Rect2(64 + (plate % 3) * 64, 128 + plate / 3 * 32, 64, 32))
	var y := low + hw.y
	sh.lattice(Vector3(x, y, float(s["z"]) + leg), Vector3(x, y, float(s["z2"]) - leg), hw, hw, parts)

# What holds one pair of wires at one support.
static func _hold(sh: Shape, s: Dictionary, p: Dictionary, parts: Dictionary, k: Dictionary) -> void:
	var c: Vector3 = p["contact"]
	var t: Vector3 = p["carrier"]
	var dh := float(parts["discH"])
	if p["dead"]:
		var dir := float(p["dir"])
		for w: Vector3 in [c, t]:
			var to := Vector3(float(s["x"]), w.y, w.z)
			if s["kind"] == "wall":  # an iron plate bolted through the wall over the door
				to.x += dir * 0.032
				sh.bar(to - Vector3(0, 0.16, 0), to + Vector3(0, 0.16, 0), 0.03, 0.13, STEEL, 0.0)
			else:
				to = _axis(s, w.y, float(parts["latticeH"])) + Vector3(dir * float(parts["latticeW"]) * 0.36, 0, 0)
			_chain(sh, to, w, int(k["discsAnchor"]), parts)
		return
	var up := rail_top()
	if s["kind"] == "bridge":  # short: the cable on two discs, the contact wire on an arm from a bracket under the deck
		var under := float(s["under"])
		_chain(sh, Vector3(t.x, under + 0.12, t.z), t, 2, parts)
		var bz := c.z - float(p["zigzag"]) * 1.35
		var arm := Vector3(c.x, c.y + 0.3, bz)
		sh.bar(arm - Vector3(0, 0.08, 0), Vector3(c.x, under + 0.12, bz), 0.03, 0.03, STEEL, 0.0)
		var end := c + Vector3(0, 0.12, 0)
		var on := (end - arm).normalized()
		_chain(sh, arm, arm + on * (float(parts["discH"]) * 2.0 + 0.12), 2, parts)
		sh.tube(arm + on * (float(parts["discH"]) * 2.0 + 0.12), end, 4, float(k["armTubeR"]) * 0.75, float(k["armTubeR"]) * 0.75, STEEL, true)
		sh.tube(end, c, 3, 0.014, 0.014, STEEL, false)
		return
	var knot := t + Vector3(0, float(parts["hangLen"]), 0)
	_chain(sh, knot, t, int(k["discsSuspension"]), parts)
	var from: Vector3
	var r := float(k["armTubeR"])
	if s["kind"] == "portal":
		var away := -float(p["zigzag"])
		var z := c.z + away * 1.35
		var low := up + float(k["cross"]["yLow"])
		sh.bar(Vector3(c.x, up + float(parts["registerY"]) - 0.12, z), Vector3(c.x, low, z), 0.03, 0.03, STEEL, 0.0)
		from = Vector3(c.x, up + float(parts["registerY"]), z)
	else:
		var h := float(k["poleH"])
		var a := _axis(s, up + float(parts["bracketY"]), h)
		var out := Vector3(knot.x - a.x, 0, knot.z - a.z).normalized()
		sh.tube(a, knot + (knot - a).normalized() * 0.14, 4, r, r, STEEL, true)
		sh.tube(_axis(s, up + float(parts["tieY"]), h), knot, 3, r * 0.7, r * 0.7, STEEL, false)
		from = _axis(s, up + float(parts["registerY"]), h) + out * _radius(k, up + float(parts["registerY"]))
	var tip := c + Vector3(0, float(parts["registerY"]) - float(k["wireY"]) - 0.05, 0)
	var way := (tip - from).normalized()
	var ins := from + way * (dh * 2.0 + 0.12)
	_chain(sh, from, ins, 2, parts)
	tip -= way * 0.2
	sh.tube(ins, tip, 4, r * 0.75, r * 0.75, STEEL, true)
	sh.tube(tip, c, 3, 0.014, 0.014, STEEL, false)

# Porcelain discs in a row on a thin rod, from the earthed end to the live one.
static func _chain(sh: Shape, a: Vector3, b: Vector3, count: int, parts: Dictionary) -> void:
	var d := (b - a).normalized()
	var dh := float(parts["discH"])
	var r := float(parts["discR"])
	sh.tube(a, b, 3, 0.013, 0.013, STEEL, false)
	var p := a + d * ((a.distance_to(b) - dh * count) * 0.5)
	for i in count:
		var keep := sh.seed
		sh.seed = fposmod(keep + 0.37 * (i + 1), 1.0)
		sh.tube(p, p + d * dh * 0.45, 4, 0.04, 0.045, STEEL, false)
		sh.tube(p + d * dh * 0.4, p + d * dh * 0.75, 6, 0.055, r, PORCELAIN, false)
		sh.tube(p + d * dh * 0.75, p + d * dh * 0.92, 6, r, 0.03, PORCELAIN, false)
		sh.seed = keep
		p += d * dh

static func _dropper(sh: Shape, top: Vector3, low: Vector3, state: int, w: float, rng: RandomNumberGenerator) -> void:
	if state == 1:
		return
	if state == 2:  # snapped: the upper half still dangles, bent by the wind
		var mid := top + Vector3(rng.randf_range(-0.08, 0.08), -(top.y - low.y) * rng.randf_range(0.25, 0.45), rng.randf_range(-0.08, 0.08))
		sh.tube(top, mid, 3, w * 0.5, w * 0.5, STEEL, false)
		sh.tube(mid, mid + Vector3(rng.randf_range(-0.16, 0.16), -0.12, rng.randf_range(-0.16, 0.16)), 3, w * 0.5, w * 0.5, STEEL, false)
		return
	sh.tube(top, low, 3, w * 0.5, w * 0.5, STEEL, false)

static func material() -> ShaderMaterial:
	if _mat != null:
		return _mat
	var cast: Array[Image] = []
	for f in ["hall_cast_base", "hall_cast_pale", "hall_cast_wet", "hall_cast_grime"]:
		cast.append((load(TEX + f + ".png") as Texture2D).get_image())
	var metal: Array[Image] = []
	for f in ["rolling_steel", "rolling_rust"]:  # four pictures of 256 px in each file
		var img := (load(TEX + f + ".png") as Texture2D).get_image()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGB8)
		for i in 4:
			var one := img.get_region(Rect2i((i % 2) * 256, i / 2 * 256, 256, 256))
			one.generate_mipmaps()
			metal.append(one)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	for pair: Array in [["cast", cast], ["metal", metal]]:
		var stack := Texture2DArray.new()
		stack.create_from_images(pair[1])
		_mat.set_shader_parameter(pair[0], stack)
	_mat.set_shader_parameter("plates", load(TEX + "catenary_plates.png"))
	_mat.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	var by: Array = cfg()["parts"]["bandY"]
	var up := rail_top()
	_mat.set_shader_parameter("clamps", Vector4(float(by[0]) + up, float(by[1]) + up, float(by[2]) + up, float(sizes()["poleH"])))
	_mat.set_shader_parameter("disc_h", float(sizes()["weightDisc"][1]))
	var look: Dictionary = cfg()["look"]
	for name: String in look:
		if name != "_comment":
			_mat.set_shader_parameter(name, float(look[name]))
	for pair: Array in [["c_moss", Pal.MOSS], ["c_moss_light", Pal.MOSS_LIGHT], ["c_crack", Pal.STEEL_DARK], ["c_lime", Pal.WHITEWASH_LIGHT], ["c_lime_old", Pal.WHITEWASH_DARK],
			["c_glaze", Pal.PLASTER], ["c_glaze_dark", Pal.CONCRETE_DARK], ["c_copper", Pal.COPPER], ["c_copper_dark", Pal.COPPER_DARK], ["c_oxide", Pal.RUST]]:
		_mat.set_shader_parameter(pair[0], pair[1])
	return _mat

# Triangles of one stretch of the line. Every point knows where on its part it lies (metres round, metres along), what it is made of and its seed.
class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var seed := 0.0
	var thick: Shape = null  # the parts that throw a shadow (poles, corner bars, weights): wires and thin bars would cost their triangles twice more

	func solid() -> Shape:
		if thick == null:
			thick = Shape.new()
		thick.seed = seed
		return thick

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, ta: Vector2, tb: Vector2, tc: Vector2, td: Vector2, kind: int) -> void:
		var nn := (b - a).cross(d - a)
		if nn.length_squared() < 1e-12:
			nn = (c - b).cross(d - b)
		nn = nn.normalized()
		var p := [a, b, c, a, c, d]
		var t := [ta, tb, tc, ta, tc, td]
		if nn.dot(out) > 0.0:  # Godot's front side is clockwise
			p = [a, c, b, a, d, c]
			t = [ta, tc, tb, ta, td, tc]
		else:
			nn = -nn
		for i in 6:
			v.append(p[i])
			n.append(nn)
			uv.append(t[i])
			uv2.append(Vector2(kind, seed))

	func _fan(ring: PackedVector3Array, out: Vector3, kind: int, along: float) -> void:
		for i in range(1, ring.size() - 1):
			var p := [ring[0], ring[i], ring[i + 1]]
			if (p[1] - p[0]).cross(p[2] - p[0]).dot(out) > 0.0:
				p = [ring[0], ring[i + 1], ring[i]]
			for q: Vector3 in p:
				v.append(q)
				n.append(out)
				uv.append(Vector2(q.x + q.z, along + q.x - q.z))
				uv2.append(Vector2(kind, seed))

	static func _frame(d: Vector3) -> Array:
		var s := d.cross(Vector3.RIGHT if absf(d.y) > 0.9 else Vector3.UP).normalized()
		return [s, s.cross(d).normalized()]

	# A tube or cone with flat sides. `from` = metres along the part at a.
	func tube(a: Vector3, b: Vector3, sides: int, ra: float, rb: float, kind: int, caps := false, from := 0.0, turn := 0.0) -> void:
		var d := (b - a).normalized()
		var f := _frame(d)
		var ringa := PackedVector3Array()
		var ringb := PackedVector3Array()
		for i in sides + 1:
			var g := turn + TAU * float(i) / float(sides)
			var o: Vector3 = f[0] * cos(g) + f[1] * sin(g)
			ringa.append(a + o * ra)
			ringb.append(b + o * rb)
		var side := maxf(ra, rb) * 2.0 * sin(PI / float(sides))
		var to := from + a.distance_to(b)
		for i in sides:
			var out := (ringa[i] + ringa[i + 1] + ringb[i] + ringb[i + 1]) * 0.25 - (a + b) * 0.5
			var u0 := side * float(i)
			quad(ringa[i], ringa[i + 1], ringb[i + 1], ringb[i], out, Vector2(u0, from), Vector2(u0 + side, from), Vector2(u0 + side, to), Vector2(u0, to), kind)
		if caps:
			_fan(ringa.slice(0, sides), -d, kind, from)
			_fan(ringb.slice(0, sides), d, kind, to)

	# A flat bar: hs, ht = half sizes across it. Upright: along x and along z. Lying: across it on the level, and upwards.
	func bar(a: Vector3, b: Vector3, hs: float, ht: float, kind: int, from: float, u := 0.0) -> void:
		var d := (b - a).normalized()
		var s: Vector3
		var t: Vector3
		if absf(d.y) > 0.9:
			t = d.cross(Vector3.RIGHT).normalized()
			s = t.cross(d).normalized()
		else:
			s = d.cross(Vector3.UP).normalized()
			t = s.cross(d).normalized()
		slat(a, b, s * hs, t * ht, kind, from, u)

	func slat(a: Vector3, b: Vector3, s: Vector3, t: Vector3, kind: int, from: float, u := 0.0, ends := true) -> void:
		var o := [s + t, s - t, -s - t, -s + t]
		var to := from + a.distance_to(b)
		for i in 4:
			var p: Vector3 = o[i]
			var q: Vector3 = o[(i + 1) % 4]
			var wide := p.distance_to(q)
			quad(a + p, a + q, b + q, b + p, p + q, Vector2(u, from), Vector2(u + wide, from), Vector2(u + wide, to), Vector2(u, to), kind)
			u += wide
		if not ends:
			return
		var d := (b - a).normalized()
		quad(a + o[0], a + o[1], a + o[2], a + o[3], -d, Vector2(u, from), Vector2(u, from), Vector2(u, from), Vector2(u, from), kind)
		quad(b + o[0], b + o[1], b + o[2], b + o[3], d, Vector2(u, to), Vector2(u, to), Vector2(u, to), Vector2(u, to), kind)

	# Four corner bars and a zigzag of flat bars on each side. ha, hb = half sizes at both ends.
	func lattice(a: Vector3, b: Vector3, ha: Vector2, hb: Vector2, parts: Dictionary) -> void:
		var d := (b - a).normalized()
		var s: Vector3
		var t: Vector3
		if absf(d.y) > 0.9:
			t = d.cross(Vector3.RIGHT).normalized()
			s = t.cross(d).normalized()
		else:
			s = d.cross(Vector3.UP).normalized()
			t = s.cross(d).normalized()
		var hp := float(parts["post"]) * 0.5
		var hw := float(parts["brace"]) * 0.5
		var hk := float(parts["braceT"]) * 0.5
		var length := a.distance_to(b)
		var corner := func(i: int, f: float) -> Vector3:
			var h := ha.lerp(hb, f)
			var sx := 1.0 if i == 0 or i == 3 else -1.0
			var tx := 1.0 if i < 2 else -1.0
			return a.lerp(b, f) + s * (h.x - hp) * sx + t * (h.y - hp) * tx
		for i in 4:
			solid().slat(corner.call(i, 0.0), corner.call(i, 1.0), s * hp, t * hp, STEEL, 0.0, float(i) * 0.7, false)
		var bays := maxi(2, roundi(length / float(parts["panel"])))
		for i in 4:
			var face := t if i % 2 == 0 else s
			for j in bays:
				var f0 := float(j) / float(bays)
				var f1 := float(j + 1) / float(bays)
				var p: Vector3 = corner.call(i if (j + i) % 2 == 0 else (i + 1) % 4, f0)
				var q: Vector3 = corner.call((i + 1) % 4 if (j + i) % 2 == 0 else i, f1)
				var across := (q - p).normalized().cross(face).normalized()
				slat(p, q, across * hw, face * hk, STEEL, length * f0, float(i) * 0.7 + 0.3, false)

	# One cell (px) of the plates picture, `look` = the way it faces.
	func picture(at: Vector3, look: Vector3, size: Vector2, cell: Rect2) -> void:
		var right := Vector3.UP.cross(look).normalized() * size.x * 0.5
		var up := Vector3.UP * size.y * 0.5
		var t0 := (cell.position + Vector2(0.5, 0.5)) / 256.0
		var t1 := (cell.end - Vector2(0.5, 0.5)) / 256.0
		quad(at - right + up, at + right + up, at + right - up, at - right - up, look, t0, Vector2(t1.x, t0.y), t1, Vector2(t0.x, t1.y), PLATE)

	func commit(zone: Depot6Zone, name: String, shadow: bool) -> void:
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for p in v:
			lo = lo.min(p)
			hi = hi.max(p)
		var mid := (lo + hi) * 0.5
		for i in v.size():
			v[i] -= mid
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, Depot6Catenary.material())
		zone.custom_meshes.append({"mesh": mesh, "pos": mid, "radius": (hi - lo).length() * 0.5, "tris": v.size() / 3, "name": name, "shadow": shadow})
