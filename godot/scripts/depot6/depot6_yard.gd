# Depot 6 stage 6d (#508): the warehouse yard. Props of the weigher's hut and the warehouse interior (data/depot6/yard.json),
# the ramp edge and its steps, the wagon weighbridge plate in the siding, a window on the hut. The loco shed uses the same
# prop engine (props(), zone "shed") from depot6_shed.gd. Call before the zones are finished (Depot6Zone.finish).
# A prop that would block a track corridor, a pit, a door/gate front or an `outs` rectangle of its area is DROPPED (counted in
# "skipped"), exactly like the hall interiors (depot6_halls.gd), so the data can never close a way.
class_name Depot6Yard
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# Props of every area of yard.json whose zone is `zone_name`. Returns {boxes: {id: [[centre, size]...]}, props: {id: n},
# skipped: {id: [text]}, floors: {id: y}, outs: {id: [{r: Rect2, what: String}]}}.
static func props(zone: Depot6Zone, zone_name: String, tracks: Array, lv: Dictionary, lh: Dictionary, doors: Array, cfg: Dictionary, old_models: Dictionary) -> Dictionary:
	var yd := GameData.load_data("depot6/yard")
	var inter := GameData.load_data("depot6/interiors")
	var defs: Dictionary = (inter["defs"] as Dictionary).duplicate()
	defs.merge(yd["defs"])
	var res := {"boxes": {}, "props": {}, "skipped": {}, "floors": {}, "outs": {}}
	for id in yd["areas"]:
		var a: Dictionary = yd["areas"][id]
		if String(a["zone"]) != zone_name:
			continue
		var rect: Rect2
		var fl := float(a.get("floor", 0.0))
		var junk := []  # what the old model already has standing on its floor (crates...): props keep clear of it
		if a.has("model"):
			var m: Dictionary = old_models.get(String(a["model"]), {})
			if m.is_empty():
				push_warning("depot6 yard: model %s is not placed" % a["model"])
				continue
			rect = (m["rect"] as Rect2).grow(float(a.get("grow", 0.0)))
			fl = _floor_top(m["boxes"])
			for bx in m["boxes"]:
				if float(bx[1]) >= fl - 0.01 and float(bx[1]) <= fl + 0.3 and float(bx[2]) <= fl + 3.5:
					junk.append({"r": (bx[0] as Rect2).grow(0.05), "what": "a prop of the old model"})
		else:
			rect = Rect2(float(a["rect"][0]), float(a["rect"][2]), float(a["rect"][1]) - float(a["rect"][0]), float(a["rect"][3]) - float(a["rect"][2]))
		var hall := {"rect": [rect.position.x, rect.end.x, rect.position.y, rect.end.y]}
		var own_tracks := []  # keep_outs reads the corridor of tracks whose "host" is the area id
		for tr in tracks:
			if (a["tracks"] as Array).has(tr["id"]):
				var c: Dictionary = (tr as Dictionary).duplicate()
				c["host"] = id
				own_tracks.append(c)
		var outs := Depot6Halls.keep_outs(String(id), hall, own_tracks, lv, lh, doors, cfg, inter["keepOut"])
		var named: Array = []
		for o in a["outs"]:
			named.append({"r": Rect2(float(o["r"][0]), float(o["r"][1]), float(o["r"][2]), float(o["r"][3])), "what": String(o["what"])})
		named.append_array(junk)
		for n in named:
			outs.append(n["r"])
		var walks := Depot6Halls.walkways(hall, lv, cfg)
		var inner := rect.grow(-float(a.get("inset", inter["inset"])))
		var first := zone.boxes.size()
		zone.merge.remap = inter.get("ps1", {})
		var placed: Array[Rect2] = []
		var skipped := []
		var count := 0
		for p0 in a["props"]:
			for p in Depot6Halls.expand(p0):
				var fp := Depot6HallParts.footprint(p, defs, fl)
				var r: Rect2 = fp[0]
				if r.size != Vector2.ZERO:
					var why := Depot6Halls.why_not(r, float(fp[1]), inner, outs, walks, placed, float(inter["headroom"]), inter["keepOut"])
					if why != "":
						skipped.append("%s at %.1f,%.1f: %s" % [p["k"], p["x"], p["z"], why])
						continue
					placed.append(r)
				zone.merge.prop_pt = Vector2(float(p["x"]), float(p["z"]))
				Depot6YardParts.make(zone, p, defs, fl)
				zone.merge.prop_pt = Vector2(INF, INF)
				count += 1
		zone.merge.remap = {}
		var bx := []
		for i in range(first, zone.boxes.size()):
			bx.append([zone.boxes[i][0], zone.boxes[i][1]])
		res["boxes"][id] = bx
		res["props"][id] = count
		res["skipped"][id] = skipped
		res["floors"][id] = fl
		res["outs"][id] = named
	return res

# The floor of a model interior = the top of its biggest collider (the raised warehouse floor, 1.1 m).
static func _floor_top(boxes: Array) -> float:
	var best := 0.0
	var top := 0.0
	for bx in boxes:
		var r: Rect2 = bx[0]
		if r.size.x * r.size.y > best:
			best = r.size.x * r.size.y
			top = float(bx[2])
	return top

# Everything of the yard that is not a prop: ramp edge + steps + rail, the weighbridge plate, the hut window, then the props
# of the yard zone. `items` = buildings.json ITEMS. Returns props() plus {steps: stairs info, plate: Rect2, ramp: Rect2}.
static func build(zone: Depot6Zone, items: Array, tracks: Array, lv: Dictionary, lh: Dictionary, doors: Array, cfg: Dictionary, old_models: Dictionary) -> Dictionary:
	var yd := GameData.load_data("depot6/yard")
	var res := props(zone, "yard", tracks, lv, lh, doors, cfg, old_models)
	var ramp := _rect_of(items, "rampa")
	var plate := _rect_of(items, "waga")
	res["ramp"] = ramp
	res["plate"] = plate
	res["steps"] = ramp_details(zone, ramp, yd["ramp"], cfg)
	scale_plate(zone, plate, yd["plate"])
	hut_window(zone, yd["hutWindow"], cfg)
	res["hut_floor"] = hut_floor(zone, yd["hutFloor"])
	Depot6OldSkin.hut(zone)  # its walls, roof and furniture from photos (#713)
	return res

static func _rect_of(items: Array, id: String) -> Rect2:
	for it in items:
		if it["id"] == id:
			var r: Dictionary = it["rect"]
			return Rect2(float(r["x0"]), float(r["z0"]), float(r["x1"]) - float(r["x0"]), float(r["z1"]) - float(r["z0"]))
	push_error("depot6 yard: no item %s" % id)
	return Rect2()

# Worn yellow/black strip along the track-side edge of the dock, and steps up at its west end (a walkable ramp collider with
# visual treads, the same as the hall stairs) with a pipe handrail on the dock side.
static func ramp_details(zone: Depot6Zone, ramp: Rect2, rd: Dictionary, cfg: Dictionary) -> Dictionary:
	var top := float(cfg["dockH"])
	var e: Dictionary = rd["edge"]
	var n := int(ramp.size.x / float(e["seg"]))
	for i in n:
		if i % int(e["wornEvery"]) == int(e["wornEvery"]) - 2:
			continue  # a missing piece: worn off
		var x0 := ramp.position.x + float(e["seg"]) * float(i)
		zone.box(x0, x0 + float(e["seg"]), top, top + float(e["lift"]), ramp.position.y + 0.02, ramp.position.y + 0.02 + float(e["w"]), "yellow" if i % 2 == 0 else "warnBlack", false)
	var s: Dictionary = rd["steps"]
	var sr := Rect2(float(s["x0"]), float(s["z0"]), float(s["x1"]) - float(s["x0"]), float(s["z1"]) - float(s["z0"]))
	var info := Depot6Levels._stairs(zone, "rampa", sr, "+x", 0.0, top, false, cfg["levels"])
	var rl: Dictionary = rd["rail"]
	var t := float(rl["t"])
	var rise := top / sr.size.x  # height per metre along the steps
	var rh := float(rl["h"])
	for off in [0.0, 0.45]:  # top pipe and a middle pipe, following the slope
		var y0: float = rh - float(off)
		zone.merge.extrude(PackedVector2Array([Vector2(sr.position.x, y0), Vector2(sr.end.x, y0 + top), Vector2(sr.end.x, y0 + top + t), Vector2(sr.position.x, y0 + t)]), "z", float(rl["z"]), float(rl["z"]) + t, zone.palette_name("steel"))
	var ps := float(rl["post"])
	for x in [sr.position.x + 0.05, (sr.position.x + sr.end.x) * 0.5, sr.end.x - 0.05]:
		var yb: float = (x - sr.position.x) * rise
		zone.box(x - ps * 0.5, x + ps * 0.5, yb, yb + rh, float(rl["z"]), float(rl["z"]) + ps, "steel", false)
	return info

# The wagon weighbridge: a steel plate IN the track (the track's flushX stretch has no ballast and no sleepers), a thin
# concrete frame round it, ribs, edge angles and a rusty cover. The plate collides (a 0.115 m step), the frame does not.
static func scale_plate(zone: Depot6Zone, r: Rect2, pd: Dictionary) -> void:
	var f := float(pd["frame"])
	var top := float(pd["plateTop"])
	zone.box(r.position.x - f, r.end.x + f, 0.0, float(pd["frameTop"]), r.position.y - f, r.end.y + f, "concrete", false)
	zone.box(r.position.x, r.end.x, 0.0, top, r.position.y, r.end.y, "steel")
	var lift := float(pd["ribLift"])
	var rib := float(pd["rib"])
	var x := r.position.x + float(pd["ribStep"]) * 0.5
	while x < r.end.x - 0.2:
		zone.box(x - rib * 0.5, x + rib * 0.5, top, top + lift, r.position.y + 0.1, r.end.y - 0.1, "rust", false)
		x += float(pd["ribStep"])
	var ed := float(pd["edge"])
	for z0 in [r.position.y, r.end.y - ed]:
		zone.box(r.position.x, r.end.x, top, top + lift * 2.0, z0, z0 + ed, "rust", false)
	var c: Dictionary = pd["cover"]
	zone.box(float(c["x"]), float(c["x"]) + float(c["w"]), top, top + float(c["lift"]), float(c["z0"]), float(c["z1"]), "rust", false)
	for bx in [float(c["x"]) + 0.1, float(c["x"]) + float(c["w"]) - 0.18]:  # four bolt heads
		for bz in [float(c["z0"]) + 0.08, float(c["z1"]) - 0.16]:
			zone.box(bx, bx + 0.08, top + float(c["lift"]), top + float(c["lift"]) + 0.03, bz, bz + 0.08, "steel", false)

# Board floor of the weigher's hut and the sill in its doorway. Visual only: feet stay on the flat floor box. It lies above every yard
# slab (their tops end below 0.08), so no slab or joint shows inside. Returns {rect, sill, top} for the tests.
static func hut_floor(zone: Depot6Zone, f: Dictionary) -> Dictionary:
	var out := {"top": float(f["top"])}
	for k in ["rect", "sill"]:
		var r: Array = f[k]
		zone.box(r[0], r[1], 0.0, out["top"], r[2], r[3], "hutBoards", false)
		out[k] = Rect2(float(r[0]), float(r[2]), float(r[1]) - float(r[0]), float(r[3]) - float(r[2]))
	return out

# The hole of that window in the hut's wall mesh, for Depot6Facade.plan_windows (kind "own": the facade only cuts it, hut_window draws it).
static func hut_hole(s: Dictionary) -> Array:
	var w: Dictionary = GameData.load_data("depot6/yard")["hutWindow"]
	if s["r"]["id"] != "budkaWag" or s["kind"] != "outer" or s["side"] != "S":
		return []
	return [{"a0": float(w["x0"]), "a1": float(w["x1"]), "y0": float(w["y0"]), "y1": float(w["y1"]), "kind": "own"}]

# A window on the hut's wall facing the plate: see-through, two panes of the halls' dirty glass between a wooden frame outside and one
# inside, boards along the sides of the hole. Visual only: the wall collider stays whole. The right pane has lost a corner.
static func hut_window(zone: Depot6Zone, w: Dictionary, cfg: Dictionary) -> void:
	var x0 := float(w["x0"])
	var x1 := float(w["x1"])
	var y0 := float(w["y0"])
	var y1 := float(w["y1"])
	var f := float(w["frame"])
	var o := float(w["out"])
	var z0 := float(w["z"])
	var z1 := z0 + float(w["wall"])
	var mid := (x0 + x1) * 0.5
	for face in [[z0 - o, z0], [z1, z1 + o]]:
		var za: float = face[0]
		var zb: float = face[1]
		zone.box(x0 - f, x1 + f, y1, y1 + f, za, zb, "woodDark", false)
		zone.box(x0 - f, x1 + f, y0 - f, y0, za, zb, "woodDark", false)
		zone.box(x0 - f, x0, y0, y1, za, zb, "woodDark", false)
		zone.box(x1, x1 + f, y0, y1, za, zb, "woodDark", false)
		zone.box(mid - 0.025, mid + 0.025, y0, y1, za, zb, "woodDark", false)  # the middle bar
	var t := float(w["lining"])
	zone.box(x0, x0 + t, y0, y1, z0, z1, "woodDark", false)
	zone.box(x1 - t, x1, y0, y1, z0, z1, "woodDark", false)
	zone.box(x0 + t, x1 - t, y0, y0 + t, z0, z1, "woodDark", false)
	zone.box(x0 + t, x1 - t, y1 - t, y1, z0, z1, "woodDark", false)
	# glass, as Depot6SteelWindows draws it: one layer just behind the outer frame
	var s := {"side": "S", "axis": "x", "c": z0, "T": float(w["wall"])}
	var SW: Dictionary = cfg["steelWindow"]
	var g := Depot6SteelWindows._bucket(zone, Depot6SteelWindows.META_GLASS)
	var out := Vector3(0, 0, -1)
	var deep := -float(w["glassIn"])
	var glass: Color = Palette.GLASS_DIRTY
	Depot6SteelWindows._glass_pane(g, s, SW, glass, 29, 0, 1, 3, x0 + t, mid, y0 + t, y1 - t, deep, out, int(SW["seed"]))
	var col := Depot6SteelWindows._pane_color(SW, glass, 29, 1, 1, 3, int(SW["seed"]))
	var step: float = (x1 - t - mid) / (w["missing"] as Array).size()
	for i in (w["missing"] as Array).size():  # in upright strips, each begins where the break ends: a stepped edge, hard pixels
		var a := mid + i * step
		var low := y0 + t + float(w["missing"][i])
		var p := func(x: float, y: float) -> Vector3: return Depot6SteelWindows._p(s, x, deep, y)
		Depot6SteelWindows._quad(g, p.call(a, low), p.call(a + step, low), p.call(a + step, y1 - t), p.call(a, y1 - t), out, col)
	var crack := glass * 1.25
	crack.a = 0.8
	for c: Array in w["cracks"]:  # [strip, height over the foot, length up]
		var a := mid + (float(c[0]) + 0.5) * step - 0.006
		var q := func(x: float, y: float) -> Vector3: return Depot6SteelWindows._p(s, x, deep + 0.004, y0 + t + y)
		Depot6SteelWindows._quad(g, q.call(a, float(c[1])), q.call(a + 0.0125, float(c[1])), q.call(a + 0.0125, float(c[1]) + float(c[2])), q.call(a, float(c[1]) + float(c[2])), out, crack)
	Depot6FoundryGlass._face_out(g)
	Depot6SteelWindows.flush(zone)
	zone.box(x0 - 0.15, x1 + 0.15, y0 - f - 0.06, y0 - f, float(w["z"]) - o - 0.1, float(w["z"]), "concrete", false)
