# Depot 6, stage 5 (#464): the levels of godot/data/depot6/levels.json. Walkways and mezzanines (ELEVATED) as steel slabs
# with posts and pipe railings (Depot6Rails; their colliders are solid slabs), stairs up (STAIRS_UP) and down (UNDER.stairs) as a tilted collider the player walks plus
# visual treads, ladders (LADDERS, scripts/ladder.gd), the inspection pits between the rails of the hall tracks and the
# tunnel 2.5 m down that links them. Slabs and floors are colliders, so they also block every ray (guards' sight later).
# Numbers: shells.json "levels". The ground gets HOLES over pits, the tunnel and stairs down (holes()), the tunnel gets its
# own ceiling slab back where nothing opens into it.
class_name Depot6Levels
extends RefCounted

static func rect(d: Dictionary) -> Rect2:
	return Rect2(float(d["x0"]), float(d["z0"]), float(d["x1"]) - float(d["x0"]), float(d["z1"]) - float(d["z0"]))

# Inspection pits: [Rect2] of the tracks that have "pit" (a straight hall track along x, the pit between its rails).
static func pits(tracks: Array) -> Array:
	var out := []
	for tr in tracks:
		if not tr.has("pit"):
			continue
		var p: Dictionary = tr["pit"]
		var z := float(tr["pts"][0]["z"])
		var h := float(p["half"])
		out.append(Rect2(float(p["x0"]), z - h, float(p["x1"]) - float(p["x0"]), 2.0 * h))
	return out

# Pits a machine stands in, away from any track (UNDER.pits, #609): built like an inspection pit, ramp at the x0 end.
static func machine_pits(lv: Dictionary) -> Array:
	return (lv["UNDER"].get("pits", []) as Array).map(func(p: Dictionary) -> Rect2: return rect(p["rect"]))

# Everything dug out below the floor: the tunnels, and the cellars (#945: the foot of a stair down that does not lead to a tunnel).
static func _dug(lv: Dictionary) -> Array:
	return (lv["UNDER"]["tunnels"] as Array) + (lv["UNDER"].get("cellars", []) as Array)

# Holes in the ground. all = pits + tunnels + stairs down (the ground colliders); open = what you can see into from the
# floor (pits and stairs down; the tunnel is covered by its own ceiling, so floors above it stay whole);
# cellars = those of `open` that cut only the floor they lie in: stairs down to a cellar, machine pits.
static func holes(lv: Dictionary, tracks: Array) -> Dictionary:
	var open := pits(tracks) + machine_pits(lv)
	for s in lv["UNDER"]["stairs"]:
		open.append(rect(s["rect"]))
	var all := open.duplicate()
	for t in _dug(lv):
		all.append(rect(t["rect"]))
	var ids := (lv["UNDER"].get("cellars", []) as Array).map(func(t: Dictionary) -> String: return t["id"])
	var cellars := (lv["UNDER"]["stairs"] as Array).filter(func(s: Dictionary) -> bool: return ids.has(s["tunnel"])).map(func(s: Dictionary) -> Rect2: return rect(s["rect"])) + machine_pits(lv)
	return {"all": all, "open": open, "cellars": cellars}

# Holes cut into the ceiling of the back rooms (the antresola): stairs up that stand inside `r`.
# Stair rects that open a hole in a slab of height h: only flights that LAND on it (an office floor must not get a hole
# over the flight below, #507).
static func stairs_in(lv: Dictionary, r: Rect2, h: float) -> Array:
	var out := []
	for s in lv["STAIRS_UP"]:
		var sr := rect(s["rect"])
		if r.intersects(sr) and absf(float(s["to"]) - h) < 0.05:
			out.append(sr)
	return out

# Builds everything. zone_at(x, z) -> Depot6Zone picks the zone (a hall cell, a building's zone or "levels").
# buildings = [{rect: Rect2, h: float}] of the shells (slabs outside a building are cut where a taller one stands).
# solids() -> every collider made so far, [centre, size, yaw, pitch]: a flight of stairs gets no railing where a wall closes its side.
# Returns info for the tests: slabs, stairs, ladders, pits, tunnels.
static func build(parent: Node3D, zone_at: Callable, lv: Dictionary, tracks: Array, buildings: Array, cfg: Dictionary, solids := Callable()) -> Dictionary:
	var c: Dictionary = cfg["levels"]
	var info := {"slabs": [], "stairs": [], "ladders": [], "pits": pits(tracks) + machine_pits(lv), "tunnels": []}
	var ground: Dictionary = holes(lv, tracks)
	var skins := {}  # hall id (or the thing's own id outside) -> Depot6GalleryPhoto: all steel of one hall is one mesh (#896)
	var skin_at := func(zone: Depot6Zone, at: Vector2, id: String, deck := Rect2(), trod := 0.0) -> Depot6GalleryPhoto:
		for b in buildings:
			if (b["rect"] as Rect2).has_point(at):
				id = String(b["id"])
				break
		if skins.has(id):
			(skins[id] as Depot6GalleryPhoto).resume(deck, trod)
		else:
			skins[id] = Depot6GalleryPhoto.begin(zone, deck, trod)
		return skins[id]
	var slabs := {}
	for e in lv["ELEVATED"]:
		var r := rect(e["rect"])
		var h := float(e["h"])
		slabs[e["id"]] = {"id": e["id"], "rect": r, "h": h}
		info["slabs"].append(slabs[e["id"]])
		if (c["noSlab"] as Array).has(e["id"]):
			continue
		r = off_facade(r, h, buildings, float(c["wallInset"]))
		slabs[e["id"]]["drawn"] = r
		var cuts := []
		var mid := r.get_center()
		for b in buildings:
			var br: Rect2 = b["rect"]
			if br.intersects(r) and not br.has_point(mid) and float(b["h"]) > h - 0.3 and not (e.get("spans", []) as Array).has(b["id"]):
				cuts.append(br)
		var ladder_gaps := []
		for l in lv["LADDERS"]:
			if is_equal_approx(float(l["to"]), h):
				var lr := rect(l["rect"])
				if lr.grow(0.05).intersects(r):
					var g := float(c["rail"]["ladderGap"])
					ladder_gaps.append(Rect2(_closest(r, lr.get_center()) - Vector2(g, g) * 0.5, Vector2(g, g)))
		var holes := stairs_in(lv, r, h)
		for q: Dictionary in e.get("holes", []):  # an open stairwell (#1164)
			holes.append(rect(q))
		for l in lv["LADDERS"]:  # a ladder that comes up THROUGH this deck (#607 roof landing): a hatch for its rails
			if is_equal_approx(float(l["to"]), h) and r.has_point(rect(l["rect"]).get_center()):
				holes.append(rect(l["rect"]).grow(0.1))
		var skin: Depot6GalleryPhoto = skin_at.call(zone_at.call(mid.x, mid.y), mid, String(e["id"]), r, float(e.get("trod", 0.0)))  # photo surfaces (#608, #896)
		_slab(zone_at.call(mid.x, mid.y), skin.pen(), r, h, cuts, ladder_gaps, holes, ground["all"], c, e)
		skin.pause(String(e["id"]))
		if e.has("surface"):
			_floor_plate(parent, r, h, String(e["surface"]))
	for s in lv["STAIRS_UP"]:
		var sr := rect(s["rect"])
		var mid := sr.get_center()
		var look := Depot6GalleryPhoto.look_of(s)
		var skin: Depot6GalleryPhoto = skin_at.call(zone_at.call(mid.x, mid.y), mid, String(s["id"]))
		info["stairs"].append(_stairs(zone_at.call(mid.x, mid.y), String(s["id"]), sr, String(s["up"]), float(s.get("from", 0.0)), float(s["to"]), false, c, Depot6GalleryPhoto.part(look, "tread", String(s.get("mat", "steel"))), Depot6GalleryPhoto.part(look, "post", "")))
		if String(s.get("mat", "steel")) != "concrete" or s.has("wall"):
			var si: Dictionary = info["stairs"][-1]
			si["rails"] = Depot6Rails.stairs(skin.pen(), si["lo"], si["hi"], si["w"], c["stairs"]["stringer"], (solids.call() if solids.is_valid() else []) + _wall_beside(s, si), c["rail"])
			_stair_rail_colliders(zone_at.call(mid.x, mid.y), si, c)
		skin.pause(String(s["id"]))
	var tunnels: Array = lv["UNDER"]["tunnels"]
	for s in lv["UNDER"]["stairs"]:
		var sr := rect(s["rect"])
		var depth := 0.0
		for t in _dug(lv):
			if t["id"] == s["tunnel"]:
				depth = float(t["depth"])
				var tr := rect(t["rect"])
				sr = _minus_along(sr, tr, String(s["up"]))  # the part over the tunnel is tunnel floor, not stairs
		var mid := sr.get_center()
		var zone: Depot6Zone = zone_at.call(mid.x, mid.y)
		info["stairs"].append(_stairs(zone, String(s["id"]), sr, String(s["up"]), -depth, 0.0, true, c))
		var skin: Depot6GalleryPhoto = skin_at.call(zone, mid, String(s["id"]))
		_hole_rails(zone, skin.pen(), rect(s["rect"]), String(s["up"]), c)
		skin.pause(String(s["id"]))
	for p in info["pits"]:
		var mid: Vector2 = (p as Rect2).get_center()
		var pz: Depot6Zone = zone_at.call(mid.x, mid.y)
		var skin: Depot6GalleryPhoto = skin_at.call(pz, mid, "pits_" + pz.zone_name)
		_pit(pz, p, tunnels, c)
		skin.pause("pits")
	for id: String in skins:
		(skins[id] as Depot6GalleryPhoto).end("Gallery_" + id)
	for t in tunnels:
		var tr := rect(t["rect"])
		var mid := tr.get_center()
		_tunnel(zone_at.call(mid.x, mid.y), tr, float(t["depth"]), info["pits"], lv["UNDER"]["stairs"], c, Depot6Under.joins_of(t["id"]))
		info["tunnels"].append({"id": t["id"], "rect": tr, "depth": float(t["depth"])})
	for t in lv["UNDER"].get("cellars", []):
		var tr := rect(t["rect"])
		var mid := tr.get_center()
		_tunnel(zone_at.call(mid.x, mid.y), tr, float(t["depth"]), [], lv["UNDER"]["stairs"], c, Depot6Under.joins_of(t["id"]))
	var holder := Node3D.new()
	holder.name = "Ladders"
	parent.add_child(holder)
	for l in lv["LADDERS"]:
		var li := _ladder(holder, l, slabs.values())
		if not li.is_empty():
			info["ladders"].append(li)
	return info

# A deck that ends exactly on the outer face of its building lies in the same plane as the bricks and flickers through them:
# such an edge is pulled `inset` metres back, into the wall. Edges against another building (shared or open walls) stay.
static func off_facade(r: Rect2, h: float, buildings: Array, inset: float) -> Rect2:
	var mid := r.get_center()
	var out := r
	for b in buildings:
		var br: Rect2 = b["rect"]
		if not br.has_point(mid) or float(b["h"]) < h:
			continue
		for q: Array in [[SIDE_LEFT, r.position.x, br.position.x, Vector2(r.position.x - 0.2, mid.y)], [SIDE_RIGHT, r.end.x, br.end.x, Vector2(r.end.x + 0.2, mid.y)],
				[SIDE_TOP, r.position.y, br.position.y, Vector2(mid.x, r.position.y - 0.2)], [SIDE_BOTTOM, r.end.y, br.end.y, Vector2(mid.x, r.end.y + 0.2)]]:
			if absf(q[1] - q[2]) < 0.01 and not buildings.any(func(o: Dictionary) -> bool: return (o["rect"] as Rect2).has_point(q[3])):
				out = out.grow_side(q[0], -inset)
	return out

static func _closest(r: Rect2, p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))

# A deck with "surface" (stealth.json SURFACES) sounds like that under your feet (#1163). The zone has one collider body for all its
# boxes, so the deck gets a thin body of its own, 2 mm proud of the slab: the ray under the feet meets it first. No hatches: such a
# deck has no hole in it.
static func _floor_plate(parent: Node3D, r: Rect2, h: float, surface: String) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(r.size.x, 0.02, r.size.y)
	var shape := CollisionShape3D.new()
	shape.shape = box
	var body := StaticBody3D.new()
	body.name = "DeckFloor"
	body.position = Vector3(r.get_center().x, h - 0.008, r.get_center().y)
	body.set_meta("surface", surface)
	body.add_child(shape)
	parent.add_child(body, true)

# A walkway: slab (top = h), posts down to the ground, handrails on both long sides (gaps where ladders land).
# Optional per entry `e` (office floors, #507): "mat" (deck material), "rails" (sides that get a handrail, of
# "x0","x1","z0","z1"; default the two long sides), "posts": false (the floor rests on the building's walls),
# "railGaps" (rects {x0,x1,z0,z1} where the handrails are left out, #606), "postsAt": where along the deck its pairs of posts stand (default every postStep m), "girder": side beams for a long free span (#724), "spans": ids of buildings the slab is NOT cut
# round, because they are open to the building it stands in (the foreman's gallery runs from the loco hall on into the
# workshops, one open space under columns, #608), "surface": what it sounds like under your feet, "hang": thin rods [x, z, top y] that hold a landing from the roof (#612), "look": see Depot6GalleryPhoto.look_of (photo steel unless the deck is concrete; also for stairs and ladders).
static func _slab(zone: Depot6Zone, pen: Depot6GalleryPhoto.Pen, r: Rect2, h: float, cuts: Array, gaps: Array, stair_holes: Array, ground_holes: Array, c: Dictionary, e := {}) -> void:
	var t := float(c["slabT"])
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var look := Depot6GalleryPhoto.look_of(e)
	zone.box_cut(x0, x1, h - t, h, z0, z1, Depot6GalleryPhoto.part(look, "deck", String(e.get("mat", "steel"))), cuts + stair_holes)
	var rl: Dictionary = c["rail"]
	var rt := float(rl["t"])
	var rh := float(rl["h"])
	var along_x := r.size.x >= r.size.y
	var rail_cuts: Array = cuts + gaps + stair_holes
	for g in e.get("railGaps", []):  # where a landing joins the walkway (workshop balcony, #606)
		rail_cuts.append(rect(g))
	var sides: Array = e.get("rails", ["z0", "z1"] if along_x else ["x0", "x1"])
	var first := zone.boxes.size()  # the colliders of the railings; the pipes are drawn along them
	if sides.has("z0"):
		zone.box_cut(x0, x1, h, h + rh, z0, z0 + rt, "", rail_cuts)
	if sides.has("z1"):
		zone.box_cut(x0, x1, h, h + rh, z1 - rt, z1, "", rail_cuts)
	if sides.has("x0"):
		zone.box_cut(x0, x0 + rt, h, h + rh, z0, z1, "", rail_cuts)
	if sides.has("x1"):
		zone.box_cut(x1 - rt, x1, h, h + rh, z0, z1, "", rail_cuts)
	Depot6Rails.along(pen, zone.boxes.slice(first), h, rl)
	for q: Array in e.get("hang", []):
		zone.box(float(q[0]) - 0.03, float(q[0]) + 0.03, h - t, float(q[2]), float(q[1]) - 0.03, float(q[1]) + 0.03, Depot6GalleryPhoto.part(look, "post", "prop:beam"), false)
	if e.has("girder"):  # a long free span (the footbridge, #724): a beam under each long side, level with the deck
		var gd: Dictionary = e["girder"]
		var gt := float(gd["t"])
		var gy := h - float(gd["down"])
		for a: float in ([z0, z1 - gt] if along_x else [x0, x1 - gt]):
			if along_x:
				zone.box(x0, x1, gy, h - t, a, a + gt, Depot6GalleryPhoto.part(look, "post", "prop:beam"), false)
			else:
				zone.box(a, a + gt, gy, h - t, z0, z1, Depot6GalleryPhoto.part(look, "post", "prop:beam"), false)
	if h > float(c["postMaxH"]) or not bool(e.get("posts", true)):
		return  # crane walkways hang from the hall, the tank walkway sits on the tanks
	var ps := float(c["post"])
	var length := r.size.x if along_x else r.size.y
	var n := maxi(1, ceili(length / float(c["postStep"])))
	var at: Array = e.get("postsAt", [])
	if at.is_empty():
		for i in n + 1:
			at.append((x0 if along_x else z0) + ps * 0.5 + (length - ps) * float(i) / float(n))
	for a: float in at:
		for side in [0, 1]:
			var p: Vector2
			if along_x:
				p = Vector2(a, z0 + ps * 0.5 if side == 0 else z1 - ps * 0.5)
			else:
				p = Vector2(x0 + ps * 0.5 if side == 0 else x1 - ps * 0.5, a)
			var skip := false
			for hr in cuts + ground_holes + stair_holes:
				skip = skip or (hr as Rect2).grow(ps).has_point(p)
			if not skip:
				zone.box(p.x - ps * 0.5, p.x + ps * 0.5, 0.0, h - t, p.y - ps * 0.5, p.y + ps * 0.5, Depot6GalleryPhoto.part(look, "post", "prop:beam"))

# The low and high end of a stair rect rising towards `up` ("+x", "-x", "+z", "-z"): [low Vector2, high Vector2, width].
static func _ends(r: Rect2, up: String) -> Array:
	var m := r.get_center()
	match up:
		"+x": return [Vector2(r.position.x, m.y), Vector2(r.end.x, m.y), r.size.y]
		"-x": return [Vector2(r.end.x, m.y), Vector2(r.position.x, m.y), r.size.y]
		"+z": return [Vector2(m.x, r.position.y), Vector2(m.x, r.end.y), r.size.x]
		_: return [Vector2(m.x, r.end.y), Vector2(m.x, r.position.y), r.size.x]

# `r` without the part that overlaps `cut` at its LOW end (stairs that end in the tunnel).
static func _minus_along(r: Rect2, cut: Rect2, up: String) -> Rect2:
	if not r.intersects(cut):
		return r
	match up:
		"+x": return Rect2(Vector2(maxf(r.position.x, cut.end.x), r.position.y), Vector2(r.end.x - maxf(r.position.x, cut.end.x), r.size.y))
		"-x": return Rect2(r.position, Vector2(minf(r.end.x, cut.position.x) - r.position.x, r.size.y))
		"+z": return Rect2(Vector2(r.position.x, maxf(r.position.y, cut.end.y)), Vector2(r.size.x, r.end.y - maxf(r.position.y, cut.end.y)))
		_: return Rect2(r.position, Vector2(r.size.x, minf(r.end.y, cut.position.y) - r.position.y))

# A ramp collider whose TOP surface runs from (lo, y0) up to (hi, y1), `w` wide, `t` thick.
# Rotation (pitch, yaw, 0) = Ry(yaw) * Rx(pitch): local +z is turned onto the plan direction lo -> hi, pitch -a tilts it up.
static func ramp(zone: Depot6Zone, lo: Vector2, hi: Vector2, y0: float, y1: float, w: float, t: float) -> void:
	var d := hi - lo
	var run := d.length()
	var a := atan2(y1 - y0, run)
	var u := d / run
	var n := Vector3(-sin(a) * u.x, cos(a), -sin(a) * u.y)  # top normal
	var mid := Vector3((lo.x + hi.x) * 0.5, (y0 + y1) * 0.5, (lo.y + hi.y) * 0.5)
	zone.boxes.append([mid - n * (t * 0.5), Vector3(w, t, sqrt(run * run + (y1 - y0) * (y1 - y0))), atan2(u.x, u.y), -a])

# Stairs in rect `r` rising towards `up` from y0 to y1. Up = steel treads held between two side beams (stringers),
# or concrete steps on a sloped slab (mat "concrete"); down = a solid concrete flight with walls on both long sides of the
# hole. Returns {id, lo: Vector3, hi: Vector3, w, treads, support} for the tests (treads / support: see _support, up only).
# Up stairs: "from" (start height, default 0: office flights between floors, #507) and "mat" (tread material) in the data;
# beam_mat = the side beams, when they wear something else than the treads (photo surfaces, #608).
static func _stairs(zone: Depot6Zone, id: String, r: Rect2, up: String, y0: float, y1: float, down: bool, c: Dictionary, mat := "steel", beam_mat := "") -> Dictionary:
	var st: Dictionary = c["stairs"]
	var e := _ends(r, up)
	var lo: Vector2 = e[0]
	var hi: Vector2 = e[1]
	var w: float = e[2]
	var wt := float(st["wallT"]) if down else 0.0
	ramp(zone, lo, hi, y0, y1, w - 2.0 * wt, float(st["slabT"]))
	var run := lo.distance_to(hi)
	var n := maxi(2, roundi(run / float(st["tread"])))
	var u := (hi - lo) / run
	var rise := (y1 - y0) / float(n)
	var solid_flight := not down and mat == "concrete"
	var beam: Dictionary = st["stringer"]
	var inset := 0.0 if down or solid_flight else float(beam["t"])  # steel treads end at the inner face of the beams
	var across := Vector2(-u.y, u.x) * ((w - 2.0 * wt) * 0.5 - inset)
	var treads := []
	var deck := y1 - float(c["slabT"]) if solid_flight else y1  # underside of the floor a concrete flight lands on
	for i in n:
		var top := y0 + (y1 - y0) * (float(i) + 0.5) / float(n)
		var a := lo + u * (run * float(i) / float(n))
		var b := lo + u * (run if down else run * float(i + 1) / float(n))
		var p0 := a + across
		var p1 := b - across
		var bottom := y0 if down else (maxf(y0, minf(top - 0.06, maxf(top - rise, deck if i == n - 1 else y0))) if solid_flight else top - 0.06)
		treads.append([run * float(i) / float(n), run * float(i + 1) / float(n), bottom, top])
		zone.box(minf(p0.x, p1.x), maxf(p0.x, p1.x), bottom, top, minf(p0.y, p1.y), maxf(p0.y, p1.y), "concrete" if down else mat, false)
	if down:  # side walls of the hole
		var side := Vector2(-u.y, u.x) * (w * 0.5)
		for sg in [1.0, -1.0]:
			var q0: Vector2 = lo + side * sg
			var q1: Vector2 = hi + side * sg - Vector2(-u.y, u.x) * (wt * sg)
			zone.box(minf(q0.x, q1.x), maxf(q0.x, q1.x), y0, 0.0, minf(q0.y, q1.y), maxf(q0.y, q1.y), "concrete")
	var info := {"id": id, "lo": Vector3(lo.x, y0, lo.y), "hi": Vector3(hi.x, y1, hi.y), "w": w - 2.0 * wt}
	if not down:
		info["treads"] = treads
		info["support"] = _support(zone, lo, hi, y0, y1, w, rise, solid_flight, st, beam_mat if beam_mat != "" else mat, deck)
	return info

# What carries a flight of stairs up (visual only, the ramp is the collider): two steel side beams the treads sit between, or
# one sloped concrete slab under the steps. It stands on the floor at y0 and meets the deck at y1.
# Returns the side profile, points (distance along the run, height).
static func _support(zone: Depot6Zone, lo: Vector2, hi: Vector2, y0: float, y1: float, w: float, rise: float, slab: bool, st: Dictionary, mat: String, deck: float) -> PackedVector2Array:
	var beam: Dictionary = st["stringer"]
	var up := -rise * 0.5 if slab else float(beam["up"])  # top edge above the walking line (a slab stays inside its steps)
	var dn := float(st["slabT"]) if slab else float(beam["down"])
	var run := lo.distance_to(hi)
	var m := (y1 - y0) / run
	var prof := PackedVector2Array([Vector2(dn / m, y0), Vector2(run, y1 - dn)])
	if up > 0.0:  # cut level with the deck at the top, upright at the foot
		prof.append_array([Vector2(run, y1), Vector2(run - up / m, y1), Vector2(0.0, y0 + up), Vector2(0.0, y0)])
	else:
		prof.append_array([Vector2(run, deck), Vector2(run, y1 + up), Vector2(-up / m, y0)])  # split at the deck's underside: below it the end shows in the lower room
	var u := (hi - lo) / run
	var along_x := absf(u.x) > 0.5
	var pts := PackedVector2Array()
	for p in prof:
		pts.append(Vector2((lo.x + u.x * p.x) if along_x else (lo.y + u.y * p.x), p.y))
	var mid := lo.y if along_x else lo.x
	var axis := "z" if along_x else "x"
	if slab:  # 1 cm in from the step ends, so the two side faces do not flicker
		zone.merge.extrude(pts, axis, mid - w * 0.5 + 0.01, mid + w * 0.5 - 0.01, zone.palette_name(mat))
	else:
		var t := float(beam["t"])
		zone.merge.extrude(pts, axis, mid - w * 0.5, mid - w * 0.5 + t, zone.palette_name(mat))
		zone.merge.extrude(pts, axis, mid + w * 0.5 - t, mid + w * 0.5, zone.palette_name(mat))
	return prof

# What stops the player at a stair railing (#896): a row of short UPRIGHT boxes going up with the handrail (only the upper `band` of the
# railing, so consecutive ones overlap). Never one box tilted along the slope: a capsule that rubs along a tilted box at the foot or
# the head of the flight gets stuck, Godot blocks the move but reports only the floor, so there is nothing to slide on.
# No ledges to catch on either: the inner face is flush with the railings of the landing (both `rail.t` thick), and a side with a
# railing is solid over the whole flight, also where the railing is left out because a wall a few cm further out closes it.
static func _stair_rail_colliders(zone: Depot6Zone, si: Dictionary, c: Dictionary) -> void:
	var lo: Vector3 = si["lo"]
	var d: Vector3 = (si["hi"] as Vector3) - lo
	var run := Vector2(d.x, d.z).length()
	var u := Vector2(d.x, d.z) / run
	var t := float(c["rail"]["t"])
	var band := float(c["rail"]["stairBand"])
	var n := maxi(1, ceili(run / float(c["stairs"]["tread"])))
	var across := Vector2(absf(u.y), absf(u.x)) * (t * 0.5)  # flights run along x or z
	var sides := {}
	for r: Dictionary in si["rails"]:
		sides[float(r["side"])] = true
	for side: float in sides:
		var line := Vector2(lo.x, lo.z) + Vector2(-u.y, u.x) * side * (float(si["w"]) * 0.5 - t * 0.5)
		for i in n:
			var s := run * (float(i) + 0.5) / n
			var p := line + u * maxf(0.0, s - run / n * 0.5 - 0.01)  # 1 cm into the next box: a ray must not slip through the joint
			var q := line + u * minf(run, s + run / n * 0.5 + 0.01)
			var top := lo.y + d.y * s / run + float(c["rail"]["h"])
			zone.collider(minf(p.x, q.x) - across.x, maxf(p.x, q.x) + across.x, top - band, top, minf(p.y, q.y) - across.y, maxf(p.y, q.y) + across.y)

# A concrete flight in a stairwell (#1164) has railings like the steel ones: "wall" = the z of the wall it runs along, which is built
# later, so it is told here that this side is closed.
static func _wall_beside(s: Dictionary, si: Dictionary) -> Array:
	if not s.has("wall"):
		return []
	var lo: Vector3 = si["lo"]
	var hi: Vector3 = si["hi"]
	var m := (lo + hi) * 0.5
	return [[Vector3(m.x, m.y, float(s["wall"])), Vector3(absf(hi.x - lo.x), absf(hi.y - lo.y) + 4.0, 0.1), 0.0, 0.0]]

# Handrails round a hole with stairs down: both long sides and the low end (the high end is where you walk in).
static func _hole_rails(zone: Depot6Zone, pen: Depot6GalleryPhoto.Pen, r: Rect2, up: String, c: Dictionary) -> void:
	var rl: Dictionary = c["rail"]
	var t := float(rl["t"])
	var h := float(rl["h"])
	var first := zone.boxes.size()
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	if up == "+x" or up == "-x":
		zone.collider(x0, x1, 0.0, h, z0, z0 + t)
		zone.collider(x0, x1, 0.0, h, z1 - t, z1)
		var xe := x0 if up == "+x" else x1 - t
		zone.collider(xe, xe + t, 0.0, h, z0, z1)
	else:
		zone.collider(x0, x0 + t, 0.0, h, z0, z1)
		zone.collider(x1 - t, x1, 0.0, h, z0, z1)
		var ze := z0 if up == "+z" else z1 - t
		zone.collider(x0, x1, 0.0, h, ze, ze + t)
	Depot6Rails.along(pen, zone.boxes.slice(first), 0.0, rl)

# An inspection pit: floor, walls inside the rect, steps out at the west end. Open where a tunnel crosses below.
static func _pit(zone: Depot6Zone, r: Rect2, tunnels: Array, c: Dictionary) -> void:
	var p: Dictionary = c["pit"]
	var d := float(p["depth"])
	var wt := float(p["wallT"])
	var tun := []
	for t in tunnels:
		tun.append(rect(t["rect"]))
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	zone.box_cut(x0, x1, -d - float(p["floorT"]), -d, z0, z1, "darkConcrete", tun)
	zone.box_cut(x0, x1, -d, 0.0, z0, z0 + wt, "js:js_concrete_wall", tun)
	zone.box_cut(x0, x1, -d, 0.0, z1 - wt, z1, "js:js_concrete_wall", tun)
	zone.box(x0, x0 + wt, -d, 0.0, z0 + wt, z1 - wt, "js:js_concrete_wall")
	zone.box(x1 - wt, x1, -d, 0.0, z0 + wt, z1 - wt, "js:js_concrete_wall")
	var sr := Rect2(x0 + wt, z0 + wt, float(p["rampRun"]), r.size.y - 2.0 * wt)
	_stairs(zone, "", sr, "-x", -d, 0.0, false, {"stairs": {"tread": c["stairs"]["tread"], "slabT": c["stairs"]["slabT"], "wallT": 0.0, "stringer": c["stairs"]["stringer"]}}, Depot6GalleryPhoto.part(Depot6GalleryPhoto.look_of({}), "tread", "steel"), Depot6GalleryPhoto.part(Depot6GalleryPhoto.look_of({}), "post", ""))

# The tunnel: floor at -depth, side walls, a ceiling slab (the ground above) open where pits and stairs come in,
# end walls where no stairs come in. Side walls are open into the pits it crosses above the pit floor.
static func _tunnel(zone: Depot6Zone, r: Rect2, depth: float, pit_list: Array, stairs: Array, c: Dictionary, joins := []) -> void:
	var tc: Dictionary = c["tunnel"]
	var wt := float(tc["wallT"])
	var pd := float(c["pit"]["depth"])
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var crossing := []
	for p in pit_list:
		if (p as Rect2).intersects(r):
			crossing.append(p)
	var stair_rects := []
	for s in stairs:
		stair_rects.append(rect(s["rect"]))
	zone.box(x0, x1, -depth - float(tc["floorT"]), -depth, z0, z1, "darkConcrete")
	zone.box_cut(x0, x1, -float(tc["ceilT"]), 0.0, z0, z1, "darkConcrete", crossing + stair_rects)
	for side in [0, 1]:  # west, east
		var wa := x0 if side == 0 else x1 - wt
		var cuts: Array = crossing + joins
		for sr in stair_rects:  # a stair that comes in from this side opens the wall
			var s: Rect2 = sr
			if s.intersects(r) and ((side == 0 and s.position.x < x0 - 0.01) or (side == 1 and s.end.x > x1 + 0.01)):
				cuts.append(s)
		zone.box_cut(wa, wa + wt, -depth, 0.0, z0, z1, "js:js_concrete_wall", cuts)
		for p in crossing:  # below the pit floor the wall goes on
			zone.box(wa, wa + wt, -depth, -pd, (p as Rect2).position.y, (p as Rect2).end.y, "js:js_concrete_wall")
	for ze in [[z0, z0 + wt], [z1 - wt, z1]]:
		var open := false  # a stair that runs on beyond this end of the tunnel
		for sr in stair_rects:
			var s: Rect2 = sr
			var beyond: bool = s.position.y < z0 - 0.01 if ze[0] == z0 else s.end.y > z1 + 0.01
			open = open or (s.position.x < x1 and s.end.x > x0 and beyond)
		if not open:
			zone.box_cut(x0, x1, -depth, 0.0, ze[0], ze[1], "js:js_concrete_wall", joins)

# A ladder from the ground to the slab with the same height it touches. An "exit" with three numbers [x, y, z] needs no slab: it
# steps off onto a sloping roof, lower than the edge it climbs over. Returns {id, base, top, exit} or {} (no slab).
static func _ladder(holder: Node3D, l: Dictionary, slabs: Array) -> Dictionary:
	var lr := rect(l["rect"])
	var to := float(l["to"])
	var best: Variant = null
	var best_d := INF
	var m := lr.get_center()
	if (l.get("exit", []) as Array).size() == 3:
		var e: Array = l["exit"]
		return _put_ladder(holder, l, Vector3(m.x, float(l.get("from", 0.0)), m.y), Vector3(float(l["face"][0]), 0.0, float(l["face"][1])), Vector3(float(e[0]), float(e[1]), float(e[2])))
	for s in slabs:
		if not is_equal_approx(float(s["h"]), to):
			continue
		var dd := m.distance_to(_closest(s["rect"], m))
		if dd < best_d:
			best_d = dd
			best = s
	if best == null or best_d > 1.5:
		push_warning("depot6: ladder %s has no walkway at %.1f m" % [l["id"], to])
		return {}
	var edge := _closest(best["rect"], m)
	var dir := edge - m
	var face := Vector3(dir.x, 0.0, dir.y).normalized() if dir.length() > 0.01 else Vector3.FORWARD
	if l.has("face"):  # optional: rungs side (a ladder on a wall, #607)
		face = Vector3(float(l["face"][0]), 0.0, float(l["face"][1])).normalized()
	var sr: Rect2 = best["rect"]  # step off well inside the walkway (a narrow one: on its middle line)
	var ins := Vector2(minf(0.4, sr.size.x * 0.5), minf(0.4, sr.size.y * 0.5))
	var exit2 := _closest(Rect2(sr.position + ins, sr.size - ins * 2.0), edge + Vector2(face.x, face.z) * 0.6)
	if l.has("exit"):  # optional: where you step off (default: inside the walkway, past its edge)
		exit2 = Vector2(float(l["exit"][0]), float(l["exit"][1]))
	var base := Vector3(m.x, float(l.get("from", 0.0)), m.y)  # optional "from": the ladder starts on a roof, not the ground (#607)
	return _put_ladder(holder, l, base, face, Vector3(exit2.x, to, exit2.y))

static func _put_ladder(holder: Node3D, l: Dictionary, base: Vector3, face: Vector3, exit: Vector3) -> Dictionary:
	var to := float(l["to"])
	var ladder := Ladder.make(holder, base, to, face, exit)
	Depot6GalleryPhoto.ladder(ladder)
	return {"id": l["id"], "base": base, "top": to, "exit": exit}
