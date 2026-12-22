# Depot 6, stage 6c part A1 (#507): the rooms of the office (biuro) on its three floors and of both gatehouses, from
# godot/data/depot6/office.json. Solid partitions with door gaps, green oil-paint lamperia under whitewash on every inside
# face (flat quads 0.01 off the wall, no colliders), floor finishes (flat quads on the slabs) and the two gate barriers.
# Furniture (part A2): depot6_office_props.gd / depot6_office_parts.gd, the "props" of each room in the data.
# #618: one plan on all floors; the shell faces get their window cut-outs from shells.json "windowRows" (the same list the
# facade builds the windows from), and the WC gets tile instead of lamperia.
class_name Depot6Office
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# zone_of: Callable(zone id String) -> Depot6Zone. Returns what the tests read: partitions, solids, barriers, quad counts.
static func build(zone_of: Callable) -> Dictionary:
	var d: Dictionary = GameData.load_data("depot6/office")
	var info := {"partitions": [], "solids": [], "barriers": [], "lamperia_quads": 0, "floor_quads": 0, "rooms": d["rooms"], "faces": []}
	Depot6OfficeSkin.setup(d)
	var floors: Array = d["floors"]
	var oz: Depot6Zone = zone_of.call(String(d["zone"]))
	var faces: Array = []  # every lamperia face: {zone, axis, c, side, a0, a1, y, top, open}
	var wseed := float(hash(String(d["seed"])) % 1000) / 1000.0  # one tone per building, like emit_walls (#501)
	var win_rows: Dictionary = ((GameData.load_data("depot6/shells").get("windowRows", {}) as Dictionary).get(String(d["zone"]), {}) as Dictionary)
	for fi in floors.size():
		var fl: Dictionary = floors[fi]
		var y := float(fl["y"])
		for w in d["walls"]:
			if not on_floor(w, fi):
				continue
			_partition(oz, d, fl, fi, w, wseed, info, faces)
		for f in d["lamperia"]["faces"]:
			if not on_floor(f, fi):
				continue
			var cuts: Array = (f.get("open", []) as Array).duplicate()
			if f.has("windows"):  # the window openings of this side on this floor, from the facade's own list
				cuts.append_array(_window_cuts(win_rows, String(f["windows"]), fi, y))
			faces.append({"zone": String(f.get("zone", d["zone"])), "axis": f["axis"], "c": float(f["c"]), "side": float(f["side"]), "a0": float(f["a"][0]), "a1": float(f["a"][1]),
				"y": y, "top": float(f.get("top", fl["shellTop"])), "open": cuts, "id": String(f["id"])})
		for r in d["rooms"]:
			_floor(oz, d, r, y, info)
	for s in d["solids"]:
		var b: Array = s["box"]
		oz.box(b[0], b[1], b[2], b[3], b[4], b[5], String(s["colour"]), true)
		info["solids"].append({"id": s["id"], "aabb": AABB(Vector3(b[0], b[2], b[4]), Vector3(b[1] - b[0], b[3] - b[2], b[5] - b[4]))})
	faces = _split_wet(faces, d)
	for f in faces:
		_face(zone_of.call(f["zone"]), d["lamperia"], f, info)
	info["faces"] = faces
	for c in d["ceilings"]:  # the undersides of the roofs: without them you look up at bare tar
		var cr: Array = c["rect"]
		oz.box(cr[0], cr[1], float(c["y"]), float(c["top"]), cr[2], cr[3], "concrete", false)
	Depot6OfficeSkin.quads(oz, d)
	Depot6OfficeShell.build(oz, d, info)  # the 1950s front, door frames, sign
	Depot6OfficeProps.place(zone_of, d, info)  # part A2: furniture, after the partitions are known (#507)
	for b in d["barriers"]:
		_barrier(zone_of.call(String(b["zone"])), d["barrier"], b, info)
	return info

# True when the data entry e applies on floor fi ("floors" missing = all). JSON numbers are floats and Array.has(int) is false for
# them in Godot, so this compares as ints: before #618 every "floors": [0] entry (gate wall, vestibule wall, keep-outs) was silently ignored.
static func on_floor(e: Dictionary, fi: int) -> bool:
	if not e.has("floors"):
		return true
	for v in e["floors"]:
		if int(v) == fi:
			return true
	return false

# The room behind a window of building id at `a` along wall s on floor fi: {rect (Rect2 in x, z), y}, or {} (the stairwell).
static func room_behind(id: String, fi: int, s: Dictionary, a: float) -> Dictionary:
	var d: Dictionary = GameData.load_data("depot6/office")
	if id != String(d["zone"]):
		return {}
	var inner := float(s["c"]) + (1.0 if s["side"] in ["W", "S"] else -1.0) * (float(s["T"]) + 0.3)
	var p := Vector2(inner, a) if s["axis"] == "z" else Vector2(a, inner)
	for r in d["rooms"]:
		var q: Array = r["rect"]
		var rect := Rect2(q[0], q[2], q[1] - q[0], q[3] - q[2])
		if rect.has_point(p):
			return {"rect": rect, "y": float(d["floors"][fi]["y"])}
	return {}

# Lamperia cut-outs [a, b, top, bottom] (metres from the floor) for the windows of one side on floor fi.
static func _window_cuts(rows: Dictionary, side: String, fi: int, floor_y: float) -> Array:
	var out := []
	var half := float(rows["w"]) * 0.5
	var band: Array = rows["bands"][fi]
	for e in rows.get(side, []):
		if e is Dictionary and not on_floor(e, fi):
			continue
		var c := float(e["x"]) if e is Dictionary else float(e)
		out.append([c - half, c + half, float(band[1]) - floor_y, float(band[0]) - floor_y])
	return out

# Faces on the boundary of a wet room (the WC) are cut into pieces so the part inside it gets the tile bands ("bands" of the face).
static func _split_wet(faces: Array, d: Dictionary) -> Array:
	var wet: Dictionary = d["lamperia"].get("wet", {})
	if wet.is_empty():
		return faces
	var out := []
	for f in faces:
		var parts := [[float(f["a0"]), float(f["a1"]), false]]
		for r in d["rooms"]:
			if not (wet["rooms"] as Array).has(r["id"]):
				continue
			var rc: Array = r["rect"]
			var c := float(f["c"])
			var s := float(f["side"])
			var lo: float
			var hi: float
			var on: bool
			if f["axis"] == "x":  # the face runs along x: the room's south edge faces +z, its north edge -z
				on = (absf(c - float(rc[2])) < 0.02 and s > 0.0) or (absf(c - float(rc[3])) < 0.02 and s < 0.0)
				lo = float(rc[0])
				hi = float(rc[1])
			else:
				on = (absf(c - float(rc[0])) < 0.02 and s > 0.0) or (absf(c - float(rc[1])) < 0.02 and s < 0.0)
				lo = float(rc[2])
				hi = float(rc[3])
			if not on:
				continue
			var next := []
			for p in parts:
				var m0 := maxf(float(p[0]), lo)
				var m1 := minf(float(p[1]), hi)
				if m1 - m0 < 0.01:
					next.append(p)
					continue
				if m0 - float(p[0]) > 0.01:
					next.append([p[0], m0, p[2]])
				next.append([m0, m1, true])
				if float(p[1]) - m1 > 0.01:
					next.append([m1, p[1], p[2]])
			parts = next
		for p in parts:
			var g: Dictionary = f.duplicate()
			g["a0"] = p[0]
			g["a1"] = p[1]
			if p[2]:
				g["bands"] = wet["bands"]
			out.append(g)
	return out

# Door gaps of a wall as [[a, b], ...] sorted: a number = centre of a doorW wide door, [a, b] = explicit.
static func _gaps(w: Dictionary, door_w: float) -> Array:
	var out := []
	for dr in w.get("doors", []):
		if dr is Array:
			out.append([float(dr[0]), float(dr[1])])
		else:
			out.append([float(dr) - door_w / 2.0, float(dr) + door_w / 2.0])
	out.sort_custom(func(p, q): return p[0] < q[0])
	return out

static func _partition(oz: Depot6Zone, d: Dictionary, fl: Dictionary, fi: int, w: Dictionary, wseed: float, info: Dictionary, faces: Array) -> void:
	var y := float(fl["y"])
	var h := float(w.get("h", fl["h"]))
	var gaps := _gaps(w, float(d["doorW"]))
	var openings := []
	var cut := []  # lamperia cut-outs [a, b, top, bottom]
	for g in gaps:
		openings.append({"a": g[0], "b": g[1], "top": float(d["doorTop"])})
		cut.append([g[0], g[1], float(d["doorTop"]), 0.0])
	var c0 := float(w["c"][0])
	var c1 := float(w["c"][1])
	var a0 := float(w["a"][0])
	var a1 := float(w["a"][1])
	oz.wall_seed = wseed
	oz.wall(String(w["axis"]), a0, a1, c0, c1, h, String(d["partColor"]), openings, true, y)
	oz.wall_seed = 0.5
	var bb := AABB(Vector3(c0, y, a0), Vector3(c1 - c0, h, a1 - a0)) if w["axis"] == "z" else AABB(Vector3(a0, y, c0), Vector3(a1 - a0, h, c1 - c0))
	info["partitions"].append({"id": w["id"], "floor": fi, "aabb": bb, "gaps": gaps, "axis": w["axis"]})
	var lam := String(w.get("lam", "both"))
	if lam == "both" or lam == "lo":
		faces.append({"zone": String(d["zone"]), "axis": w["axis"], "c": c0, "side": -1.0, "a0": a0, "a1": a1, "y": y, "top": minf(y + h, float(fl["shellTop"])), "open": cut, "id": String(w["id"]) + "-"})
	if lam == "both" or lam == "hi":
		faces.append({"zone": String(d["zone"]), "axis": w["axis"], "c": c1, "side": 1.0, "a0": a0, "a1": a1, "y": y, "top": minf(y + h, float(fl["shellTop"])), "open": cut, "id": String(w["id"]) + "+"})

# --- lamperia -----------------------------------------------------------------------------------------------------

static func _face(z: Depot6Zone, lam: Dictionary, f: Dictionary, info: Dictionary) -> void:
	var y := float(f["y"])
	var top := float(f["top"])
	var ops: Array = (f["open"] as Array).duplicate()
	ops.sort_custom(func(p, q): return float(p[0]) < float(q[0]))
	var from := float(f["a0"])
	for o in ops:
		var oa := maxf(float(o[0]), from)
		var ob := minf(float(o[1]), float(f["a1"]))
		if ob <= oa:
			continue
		_strip(z, lam, f, from, oa, y, top, info)
		_strip(z, lam, f, oa, ob, y, y + float(o[3]), info)  # under a window sill
		_strip(z, lam, f, oa, ob, y + float(o[2]), top, info)  # above a door or window
		from = ob
	_strip(z, lam, f, from, float(f["a1"]), y, top, info)

# The bands of lamperia between heights ya..yb over the stretch a..b of a face.
static func _strip(z: Depot6Zone, lam: Dictionary, f: Dictionary, a: float, b: float, ya: float, yb: float, info: Dictionary) -> void:
	if b - a < 0.01 or yb - ya < 0.01:
		return
	var by := float(f["y"])
	for band in (f["bands"] if f.has("bands") else lam["bands"]):
		var by1 := float(f["top"]) if not band.has("h") else minf(by + float(band["h"]), float(f["top"]))
		var lo := maxf(by, ya)
		var hi := minf(by1, yb)
		if hi - lo > 0.005:
			_quad(z, f, a, b, lo, hi, float(lam["off"]), String(band.get("look", band["colour"])))
			info["lamperia_quads"] += 1
		by = by1

# One flat panel on a wall face, normal pointing into the room.
static func _quad(z: Depot6Zone, f: Dictionary, a: float, b: float, y0: float, y1: float, off: float, colour: String) -> void:
	var s := float(f["side"])
	var c := float(f["c"]) + s * off
	var p: Array
	var n: Vector3
	if f["axis"] == "x":  # runs along x at z = c
		p = [Vector3(a, y0, c), Vector3(b, y0, c), Vector3(b, y1, c), Vector3(a, y1, c)]
		n = Vector3(0, 0, s)
	else:
		p = [Vector3(c, y0, a), Vector3(c, y0, b), Vector3(c, y1, b), Vector3(c, y1, a)]
		n = Vector3(s, 0, 0)
	z.tri(p[0], p[1], p[2], n, colour)
	z.tri(p[0], p[2], p[3], n, colour)

# --- floors -------------------------------------------------------------------------------------------------------

static func _floor(z: Depot6Zone, d: Dictionary, r: Dictionary, y: float, info: Dictionary) -> void:
	var rc: Array = r["rect"]
	var yy := y + float(d["floorLift"] if y > 0.0 else d.get("floorLift0", d["floorLift"]))  # the ground floor lies over the yard's ground
	var col := Depot6OfficeSkin.key(d, String(r["floor"]))
	var up := Vector3.UP
	z.tri(Vector3(rc[0], yy, rc[2]), Vector3(rc[1], yy, rc[2]), Vector3(rc[1], yy, rc[3]), up, col)
	z.tri(Vector3(rc[0], yy, rc[2]), Vector3(rc[1], yy, rc[3]), Vector3(rc[0], yy, rc[3]), up, col)
	info["floor_quads"] += 1

# --- barriers -----------------------------------------------------------------------------------------------------

# Post + arm, both solid; the visible part is striped yellow / black in 0.5 m pieces, one collider each.
static func _barrier(z: Depot6Zone, bd: Dictionary, b: Dictionary, info: Dictionary) -> void:
	var hs := float(bd["post"]) / 2.0
	var px := float(b["post"][0])
	var pz := float(b["post"][1])
	var cols: Array = bd["colours"]
	var ph := float(bd["postH"])
	var bands := 4
	for i in bands:  # warning stripes round the post, from the bottom up
		z.box(px - hs, px + hs, ph * i / bands, ph * (i + 1) / bands, pz - hs, pz + hs, String(cols[i % 2]), false)
	z.collider(px - hs, px + hs, 0.0, ph, pz - hs, pz + hs)
	var a0 := float(b["arm"][0])
	var a1 := float(b["arm"][1])
	var c := float(b["c"])
	var ht := float(bd["armT"]) / 2.0
	var y0 := float(bd["armY"][0])
	var y1 := float(bd["armY"][1])
	var n := maxi(1, roundi((a1 - a0) / float(bd["stripe"])))
	for i in n:
		var s0 := a0 + (a1 - a0) * i / n
		var s1 := a0 + (a1 - a0) * (i + 1) / n
		var col := String(cols[i % 2])
		if b["axis"] == "x":
			z.box(s0, s1, y0, y1, c - ht, c + ht, col, false)
		else:
			z.box(c - ht, c + ht, y0, y1, s0, s1, col, false)
	var arm_box := AABB()
	if b["axis"] == "x":
		z.collider(a0, a1, y0, y1, c - ht, c + ht)
		arm_box = AABB(Vector3(a0, y0, c - ht), Vector3(a1 - a0, y1 - y0, 2.0 * ht))
	else:
		z.collider(c - ht, c + ht, y0, y1, a0, a1)
		arm_box = AABB(Vector3(c - ht, y0, a0), Vector3(2.0 * ht, y1 - y0, a1 - a0))
	info["barriers"].append({"id": b["id"], "post": AABB(Vector3(px - hs, 0.0, pz - hs), Vector3(2.0 * hs, ph, 2.0 * hs)), "arm": arm_box})
