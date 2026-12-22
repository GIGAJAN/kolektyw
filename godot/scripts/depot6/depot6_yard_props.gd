# Depot 6 scrap yard, tank farm and pump house (#506 stage B): dresses the plain grey props of depot6_props.gd. Numbers:
# data/depot6/foundry_zone.json. Same safety rule as the halls: a SOLID piece that would block a door front, a ladder foot,
# a road, the bund gap lane or another solid is dropped (listed in the result "dropped"), so the data can never close a way.
# Big things (heaps, skips, crane base, pumps, wheelset, pipe posts) get one box collider; rings, pipes, valves are visual.
class_name Depot6YardProps
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# ctx: {"outs": Array[Rect2], "obst": Array[Rect2], "placed": Array[Rect2], "dropped": Array, "gap": float, "rects": Array, "counts": Dictionary}
static func _try(ctx: Dictionary, id: String, r: Rect2, inside := "") -> bool:
	var why := ""
	if inside != "":
		for b in ctx["rects"]:
			if b["id"] == inside:
				var br := Rect2(float(b["x0"]), float(b["z0"]), float(b["x1"]) - float(b["x0"]), float(b["z1"]) - float(b["z0"]))
				if not br.grow(-0.3).encloses(r):
					why = "not inside %s" % inside
	for o in ctx["outs"]:
		if why == "" and (o as Rect2).intersects(r):
			why = "blocks a way %s" % str(o)
	if why == "":
		for b in ctx["rects"]:
			if b["id"] == inside:
				continue
			if Rect2(float(b["x0"]), float(b["z0"]), float(b["x1"]) - float(b["x0"]), float(b["z1"]) - float(b["z0"])).intersects(r):
				why = "inside building %s" % b["id"]
				break
	if why == "":
		for q in ctx["obst"]:
			if (q as Rect2).grow(float(ctx["gap"])).intersects(r):
				why = "touches an existing prop"
				break
	if why == "":
		for q in ctx["placed"]:
			if (q as Rect2).grow(float(ctx["gap"])).intersects(r):
				why = "overlaps another prop"
				break
	if why != "":
		(ctx["dropped"] as Array).append("%s %s: %s" % [id, str(r), why])
		return false
	(ctx["placed"] as Array).append(r)
	return true

static func _rect_of(it: Dictionary) -> Rect2:
	var r: Dictionary = it["rect"]
	return Rect2(float(r["x0"]), float(r["z0"]), float(r["x1"]) - float(r["x0"]), float(r["z1"]) - float(r["z0"]))

# Road bands (Rect2) from areas.json ROADS: polylines of width w, or plain rects.
static func road_rects(roads: Array) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for rd in roads:
		if rd.has("rect"):
			out.append(_rect_of(rd))
			continue
		var pts: Array = rd["pts"]
		var h := float(rd["w"]) / 2.0
		for i in pts.size() - 1:
			var a := Vector2(float(pts[i][0]), float(pts[i][1]))
			var b := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
			var rr := Rect2(a, Vector2.ZERO).expand(b)
			out.append(Rect2(rr.position - Vector2(h, h), rr.size + Vector2(h, h) * 2.0))
	return out

static func keep_outs(doors: Array, lv: Dictionary, roads: Array, k: Dictionary, fz: Dictionary) -> Array[Rect2]:
	var outs: Array[Rect2] = []
	var front := float(fz["doorFront"])
	var side := float(fz["doorSide"])
	for d in doors:
		var a := float(d["a"]) - side
		var w := float(d["b"]) - float(d["a"]) + 2.0 * side
		if d["axis"] == "z":  # the wall runs along z at x = c
			outs.append(Rect2(float(d["c"]) - front, a, 2.0 * front, w))
		else:
			outs.append(Rect2(a, float(d["c"]) - front, w, 2.0 * front))
	for l in lv["LADDERS"]:
		outs.append(_rect_of(l).grow(float(fz["ladderFoot"])))
	for rr in road_rects(roads):
		outs.append(rr)
	for e in fz["keepOut"]:
		var q: Array = e["rect"]
		outs.append(Rect2(float(q[0]), float(q[2]), float(q[1]) - float(q[0]), float(q[3]) - float(q[2])))
	return outs

# Called once from the builder. zones: name -> Depot6Zone. Returns {props, solids, dropped, routes, ...} for the tests.
static func build(zones: Dictionary, items: Array, rects: Array, doors: Array, lv: Dictionary, areas: Dictionary, bld: Dictionary, built_ladders: Array, cfg: Dictionary) -> Dictionary:
	var fz := GameData.load_data("depot6/foundry_zone")
	var ps1: Dictionary = GameData.load_data("depot6/interiors").get("ps1", {})
	var ctx := {"outs": keep_outs(doors, lv, areas["ROADS"], cfg, fz), "obst": [], "placed": [], "dropped": [], "gap": float(fz["gap"]), "rects": rects, "counts": {"yard": 0, "farm": 0, "pumphouse": 0, "pipes": 0}}
	for it in items:
		if (fz["obstacles"] as Array).has(it["id"]):
			ctx["obst"].append(_rect_of(it))
	for t in bld["TANKS"]:
		ctx["obst"].append(Rect2(float(t[0]) - float(t[2]), float(t[1]) - float(t[2]), 2.0 * float(t[2]), 2.0 * float(t[2])))
	var tz: Depot6Zone = zones["tanks"]
	for zn in ["tanks", "strip", "foundry"]:
		(zones[zn] as Depot6Zone).merge.remap = ps1  # PS1 textures on prop surfaces only, like the halls (#472)
	_yard(tz, fz["yard"], ctx)
	_farm(tz, fz["farm"], bld["TANKS"], cfg, ctx, built_ladders, lv)
	_pump_house(tz, fz["pumpHouse"], ctx)
	var routes: Array = []
	var pk: Dictionary = fz["pipes"]
	var accept := func(r: Rect2, id: String) -> bool: return _try(ctx, id, r)
	for rt in pk["routes"]:
		var n := Depot6Pipes.route(zones[rt["zone"]], rt, pk, accept)
		ctx["counts"]["pipes"] += n
		routes.append({"route": rt, "underside": Depot6Pipes.underside(rt, pk), "rect": Depot6Pipes.footprint(rt)})
	for zn in ["tanks", "strip", "foundry"]:
		(zones[zn] as Depot6Zone).merge.remap = {}
	return {"counts": ctx["counts"], "solids": (ctx["placed"] as Array).size(), "dropped": ctx["dropped"], "routes": routes, "roads": road_rects(areas["ROADS"]), "placed": ctx["placed"], "data": fz}

static func _heap(zone: Depot6Zone, h: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> void:
	var cols := ["RUST", "STEEL_DARK", "OXIDE_RED", "RUST_BRIGHT"]
	var W := float(h["w"])
	var D := float(h["d"])
	var H := float(h["h"])
	var x := float(h["x"])
	var z := float(h["z"])
	if not _try(ctx, "heap", Rect2(x - W / 2.0, z - D / 2.0, W, D)):
		return
	for i in 9:
		var dx := (rng.randf() - 0.5) * W * 0.6
		var dz := (rng.randf() - 0.5) * D * 0.6
		var f := 1.0 - maxf(absf(dx) / (W / 2.0), absf(dz) / (D / 2.0))
		var hh := H * (0.25 + 0.75 * f) * (0.8 + 0.4 * rng.randf())
		var w := W * (0.3 + 0.25 * rng.randf())
		var d := D * (0.3 + 0.25 * rng.randf())
		var cx := clampf(x + dx, x - W / 2.0 + w / 2.0, x + W / 2.0 - w / 2.0)
		var cz := clampf(z + dz, z - D / 2.0 + d / 2.0, z + D / 2.0 - d / 2.0)
		zone.merge.box(cx - w / 2.0, cx + w / 2.0, 0.0, hh, cz - d / 2.0, cz + d / 2.0, cols[i % cols.size()])
	for i in 4:  # sheets and plates sticking out of the pile
		var px := x + (rng.randf() - 0.5) * W * 0.7
		var pz := z + (rng.randf() - 0.5) * D * 0.7
		var py := H * (0.5 + 0.4 * rng.randf())
		zone.merge.box(px - 0.7, px + 0.7, py, py + 0.06, pz - 0.35, pz + 0.35, "STEEL_DARK")
	zone.collider(x - W / 2.0, x + W / 2.0, 0.0, H * 0.9, z - D / 2.0, z + D / 2.0)
	ctx["counts"]["yard"] += 1

static func _yard(zone: Depot6Zone, y: Dictionary, ctx: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(y["seed"])
	for h in y["heaps"]:
		_heap(zone, h, rng, ctx)
	for s in y["skips"]:  # open scrap skip: a tapering steel box with a rust rim
		var l := float(s["l"])
		var d := float(s["d"])
		var h := float(s["h"])
		var x := float(s["x"])
		var z := float(s["z"])
		if not _try(ctx, "skip", Rect2(x - l / 2.0, z - d / 2.0, l, d)):
			continue
		zone.merge.box(x - l / 2.0, x + l / 2.0, 0.12, h, z - d / 2.0, z + d / 2.0, "prop:container")
		zone.merge.box(x - l / 2.0 - 0.05, x + l / 2.0 + 0.05, h - 0.08, h, z - d / 2.0 - 0.05, z + d / 2.0 + 0.05, "STEEL_DARK")
		zone.merge.box(x - l / 2.0 + 0.1, x + l / 2.0 - 0.1, h - 0.3, h + 0.15, z - d / 2.0 + 0.2, z + d / 2.0 - 0.2, "STEEL_DARK")  # scrap showing over the rim
		zone.merge.box(x - l / 2.0 + 0.1, x - l / 2.0 + 0.3, 0.0, 0.12, z - d / 2.0, z + d / 2.0, "STEEL_DARK")  # runners
		zone.merge.box(x + l / 2.0 - 0.3, x + l / 2.0 - 0.1, 0.0, 0.12, z - d / 2.0, z + d / 2.0, "STEEL_DARK")
		zone.collider(x - l / 2.0, x + l / 2.0, 0.0, h, z - d / 2.0, z + d / 2.0)
		ctx["counts"]["yard"] += 1
	var ws: Dictionary = y["wheelset"]
	var wl := float(ws["l"])
	var wr := float(ws["r"])
	for w in y["wheelsets"]:  # old wheelset lying on the ground, axle along x
		var x := float(w["x"])
		var z := float(w["z"])
		if not _try(ctx, "wheelset", Rect2(x - wl / 2.0, z - wr, wl, 2.0 * wr)):
			continue
		for s in [-1.0, 1.0]:
			Depot6HallParts.disc(zone, x + s * (wl / 2.0 - 0.1), wr, z, "x", wr, 0.14, "STEEL_DARK")
			Depot6HallParts.disc(zone, x + s * (wl / 2.0 - 0.1), wr, z, "x", wr * 0.45, 0.2, "RUST")
		zone.merge.box(x - wl / 2.0, x + wl / 2.0, wr - 0.06, wr + 0.06, z - 0.06, z + 0.06, "RUST")
		zone.collider(x - wl / 2.0, x + wl / 2.0, 0.0, 2.0 * wr, z - wr, z + wr)
		ctx["counts"]["yard"] += 1
	var c: Dictionary = y["cart"]  # hand cart: visual only
	var cx := float(c["x"])
	var cz := float(c["z"])
	zone.merge.box(cx - 0.5, cx + 0.5, 0.45, 0.52, cz - 0.7, cz + 0.7, "WOOD_DARK")
	zone.merge.box(cx - 0.5, cx + 0.5, 0.52, 0.8, cz - 0.7, cz - 0.64, "WOOD_DARK")
	zone.merge.box(cx - 0.5, cx + 0.5, 0.52, 0.8, cz + 0.64, cz + 0.7, "WOOD_DARK")
	zone.merge.box(cx - 0.04, cx + 0.04, 0.8, 0.86, cz + 0.7, cz + 1.5, "STEEL_DARK")
	for s in [-1.0, 1.0]:
		Depot6HallParts.disc(zone, cx + s * 0.55, 0.25, cz, "x", 0.25, 0.06, "STEEL_DARK")
	zone.merge.box(cx - 0.5, cx + 0.5, 0.2, 0.28, cz - 0.03, cz + 0.03, "STEEL_DARK")
	var sh: Dictionary = y["sheets"]  # stacked steel sheets: visual only
	for i in 6:
		var o := 0.06 * float(i % 3)
		zone.merge.box(float(sh["x"]) - float(sh["w"]) / 2.0 + o, float(sh["x"]) + float(sh["w"]) / 2.0 + o, 0.12 * i + 0.1, 0.12 * i + 0.22, float(sh["z"]) - float(sh["d"]) / 2.0, float(sh["z"]) + float(sh["d"]) / 2.0, "STEEL_DARK" if i % 2 == 0 else "RUST")
	zone.merge.box(float(sh["x"]) - 0.7, float(sh["x"]) + 0.7, 0.0, 0.1, float(sh["z"]) - 0.7, float(sh["z"]) + 0.7, "WOOD_DARK")
	_crane(zone, y["crane"], ctx)

# Static scrap crane: a post, a jib and an electromagnet hanging on a cable over a heap. Only the post is solid.
static func _crane(zone: Depot6Zone, cr: Dictionary, ctx: Dictionary) -> void:
	var x := float(cr["x"])
	var z := float(cr["z"])
	var mast := float(cr["mast"])
	if not _try(ctx, "crane", Rect2(x - 0.4, z - 0.4, 0.8, 0.8)):
		return
	zone.merge.box(x - 0.4, x + 0.4, 0.0, 0.5, z - 0.4, z + 0.4, "CONCRETE_DARK")
	zone.merge.box(x - 0.2, x + 0.2, 0.5, mast, z - 0.2, z + 0.2, "STEEL_DARK")
	zone.collider(x - 0.4, x + 0.4, 0.0, mast, z - 0.4, z + 0.4)
	var jy := float(cr["jibY"])
	var jf := float(cr["jibFrom"])
	zone.merge.box(jf, x + float(cr["counter"]), jy, jy + 0.3, z - 0.15, z + 0.15, "STEEL_DARK")
	zone.merge.box(x + 0.2, x + float(cr["counter"]), jy - 0.1, jy + 0.6, z - 0.3, z + 0.3, "RUST")  # counterweight
	zone.merge.box(x - 0.35, x + 0.1, jy - 0.9, jy, z - 0.3, z + 0.3, "OXIDE_RED")  # operator cab
	zone.merge.box(x - 0.25, x - 0.1, jy - 0.7, jy - 0.3, z - 0.31, z + 0.31, "GLASS_DIRTY")
	var mx := float(cr["magnetX"])
	var my := float(cr["magnetY"])
	zone.merge.box(mx - 0.04, mx + 0.04, my + 0.5, jy, z - 0.04, z + 0.04, "STEEL_DARK")  # cable
	Depot6HallParts.cyl(zone, mx, z, my, my + 0.35, 0.7, "STEEL_DARK", 12)  # the disc magnet
	Depot6HallParts.cyl(zone, mx, z, my + 0.35, my + 0.5, 0.3, "RUST", 8)
	zone.merge.box(x - 0.3, x + 0.3, jy - 0.9, jy - 0.8, z - 0.05, z + 0.05, "STEEL_DARK")
	ctx["counts"]["yard"] += 1

static func _farm(zone: Depot6Zone, f: Dictionary, tanks: Array, cfg: Dictionary, ctx: Dictionary, built: Array, lv: Dictionary) -> void:
	var th := float(cfg["tankVH"])
	for t in tanks:  # rusty bands, a concrete foot ring, a manhole and a vent on the roof
		var tx := float(t[0])
		var tz := float(t[1])
		var tr := float(t[2])
		Depot6HallParts.cyl(zone, tx, tz, 0.0, 0.3, tr + 0.12, "CONCRETE_DARK", 12)
		for ry in f["tankRings"]:
			if float(ry) < th - 0.5:
				Depot6HallParts.cyl(zone, tx, tz, float(ry), float(ry) + 0.25, tr + 0.07, "STEEL_DARK", 12)
		ctx["counts"]["farm"] += 1
	for m in f["tankManholes"]:
		var mx := float(m[2])
		var mz := float(m[3])
		Depot6HallParts.cyl(zone, mx, mz, th, th + 0.3, 0.55, "STEEL_DARK", 8)
		Depot6HallParts.cyl(zone, mx + 0.9, mz + 0.6, th, th + 0.9, 0.1, "RUST_BRIGHT", 6)
		ctx["counts"]["farm"] += 1
	var tr_h := float(cfg["tankHR"])
	var thr := _tankh(tanks, ctx)
	if not thr.is_empty():
		var cz: float = thr["z"]
		for bx in f["tankHBands"]:
			var prof := PackedVector2Array()
			for i in 12:
				var an := TAU * i / 12.0
				prof.append(Vector2(cz + cos(an) * (tr_h + 0.06), tr_h + sin(an) * (tr_h + 0.06)))
			var bxx: float = float(thr["x"]) + float(bx)
			zone.merge.extrude(prof, "x", bxx - 0.12, bxx + 0.12, zone.palette_name("steel"))
		Depot6HallParts.cyl(zone, float(thr["x"]) + float(f["tankHManhole"]), cz, tr_h * 2.0, tr_h * 2.0 + 0.3, 0.4, "STEEL_DARK", 8)
		ctx["counts"]["farm"] += 1
	# roof walkway: drawn only, no collider (the player cannot stand on it in this stage)
	var w: Dictionary = f["walkway"]
	var wy := float(w["y"])
	zone.merge.box(float(w["x0"]), float(w["x1"]), wy, wy + 0.08, float(w["z0"]), float(w["z1"]), "STEEL_DARK")
	zone.merge.box(float(w["x0"]), float(w["x1"]), float(w["railY"]), float(w["railY"]) + 0.05, float(w["z0"]), float(w["z0"]) + 0.05, "STEEL_DARK")
	for px in w["posts"]:
		zone.merge.box(float(px) - 0.025, float(px) + 0.025, wy + 0.08, float(w["railY"]) + 0.05, float(w["z0"]), float(w["z0"]) + 0.05, "STEEL_DARK")
	# pumps, pipes and valves
	var ps: Array = f["pumpSize"]
	for p in f["pumps"]:
		_pump(zone, float(p["x"]), float(p["z"]), ps, "farm", ctx, "")
	for pp in f["pipes"]:
		Depot6Pipes.pipe(zone, String(pp["axis"]), float(pp["a"]), float(pp["b"]), float(pp["c"]), float(pp["y"]), float(pp["r"]), String(pp["pal"]))
		ctx["counts"]["farm"] += 1
	for v in f["valves"]:
		Depot6Pipes.valve(zone, float(v[0]), float(v[1]), float(v[2]), String(v[3]))
	# the tanker filling stand (drNal, 3.4 m): a deck on four posts, drawn only
	var sd: Dictionary = f["standDeck"]
	var sy := float(sd["y"])
	zone.merge.box(float(sd["x0"]), float(sd["x1"]), sy - 0.1, sy, float(sd["z0"]), float(sd["z1"]), "STEEL_DARK")
	for px in [float(sd["x0"]) + 0.1, float(sd["x1"]) - 0.1]:
		for pz in [float(sd["z0"]) + 0.1, float(sd["z1"]) - 0.1]:
			zone.merge.box(px - 0.07, px + 0.07, 0.0, sy - 0.1, pz - 0.07, pz + 0.07, "STEEL_DARK")
	# ladders that the walkway code did not build (no walkway at that height): drawn only, so they still lead somewhere
	for l in f["ladders"]:
		if built.has(String(l["id"])):
			continue
		for lad in lv["LADDERS"]:
			if lad["id"] == l["id"]:
				var r: Dictionary = lad["rect"]
				var plane := float(r["x1"]) - 0.1 if l["id"] != "drNal" else float(r["x0"]) + 0.1
				var wx := float(l["wallX"])
				Depot6Pipes.ladder_visual(zone, r, float(lad["to"]), plane, wx)
				if l.has("landing"):  # the heat pipe rack starts here: a small landing at the ladder top
					zone.merge.box(float(l["landing"][0]), float(l["landing"][1]), float(lad["to"]) - 0.1, float(lad["to"]), float(r["z0"]), float(r["z1"]), "STEEL_DARK")
				ctx["counts"]["farm"] += 1

static func _tankh(tanks: Array, ctx: Dictionary) -> Dictionary:
	for o in ctx["obst"]:  # the horizontal tank is the obstacle that is long in x and 3 m wide
		var q := o as Rect2
		if q.size.x > 10.0 and q.size.y < 4.0:
			return {"x": q.position.x + q.size.x / 2.0, "z": q.position.y + q.size.y / 2.0}
	return {}

# A pump: base plate, motor drum along x, volute, with one box collider. `inside` = building id it must stand in.
static func _pump(zone: Depot6Zone, x: float, z: float, size: Array, group: String, ctx: Dictionary, inside: String) -> void:
	var l := float(size[0])
	var d := float(size[1])
	var h := float(size[2])
	if not _try(ctx, "pump", Rect2(x - l / 2.0, z - d / 2.0, l, d), inside):
		return
	zone.merge.box(x - l / 2.0, x + l / 2.0, 0.0, 0.12, z - d / 2.0, z + d / 2.0, "CONCRETE_DARK")
	Depot6Pipes.pipe(zone, "x", x - l / 2.0 + 0.1, x + 0.1, z, 0.12 + 0.3, 0.26, "OXIDE_RED")  # motor
	zone.merge.box(x + 0.1, x + l / 2.0 - 0.05, 0.14, h - 0.1, z - 0.3, z + 0.3, "STEEL_DARK")  # pump casing
	Depot6HallParts.cyl(zone, x + 0.3, z, h - 0.1, h, 0.18, "RUST", 8)
	zone.collider(x - l / 2.0, x + l / 2.0, 0.0, h, z - d / 2.0, z + d / 2.0)
	ctx["counts"][group] += 1

static func _pump_house(zone: Depot6Zone, ph: Dictionary, ctx: Dictionary) -> void:
	var inside := String(ph["in"])
	for p in ph["pumps"]:
		_pump(zone, float(p["x"]), float(p["z"]), [1.2, 0.8, 0.9], "pumphouse", ctx, inside)
	var rs: Dictionary = ph["riser"]  # the oil riser along the door-side of the pumps, with stubs to each pump
	Depot6Pipes.pipe(zone, "z", float(rs["z0"]), float(rs["z1"]), float(rs["x"]), 0.45, 0.1, "RUST_BRIGHT")
	for p in ph["pumps"]:
		Depot6Pipes.pipe(zone, "x", float(rs["x"]), float(p["x"]) - 0.6, float(p["z"]), 0.45, 0.07, "RUST_BRIGHT")
		Depot6Pipes.valve(zone, float(rs["x"]), 0.8, float(p["z"]), "x")
	var pn: Dictionary = ph["panel"]  # valve panel on the east wall
	zone.merge.box(float(pn["x0"]), float(pn["x1"]), float(pn["y0"]), float(pn["y1"]), float(pn["z0"]), float(pn["z1"]), "STEEL_DARK")
	for i in 3:
		var vz := float(pn["z0"]) + 0.2 + 0.28 * float(i)
		Depot6HallParts.disc(zone, float(pn["x0"]) - 0.04, 1.5, vz, "x", 0.1, 0.04, "OXIDE_RED")
	zone.merge.box(float(pn["x0"]) - 0.03, float(pn["x0"]), 1.75, 1.85, float(pn["z0"]) + 0.1, float(pn["z1"]) - 0.1, "SAFETY_YELLOW_FADED")
	ctx["counts"]["pumphouse"] += 1
