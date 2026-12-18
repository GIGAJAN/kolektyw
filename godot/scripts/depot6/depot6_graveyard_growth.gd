# Depot 6 wagon graveyard (#558): the old rolling-stock yard is overgrown, not paved. Tall grass tufts and more bushes over the
# whole cemetery area, one vertex-coloured mesh per cell (same material and flat look as the groves, depot6_trees.gd). No colliders:
# you wade through it. Nothing grows inside a wagon, the loco skeleton or a wheelset / sleeper stack; between the rails it is
# lower and sparser. Every number is in shells.json "graveyardGrowth".
class_name Depot6GraveyardGrowth
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
static var _trk: Array = []

static func build(zone: Depot6Zone, areas: Dictionary, gy: Dictionary, cfg: Dictionary) -> Dictionary:
	var g: Dictionary = cfg["graveyardGrowth"]
	var rc := Rect2()
	for a in areas["AREAS"]:
		if a["kind"] == "cemetery":
			var q: Dictionary = a["rect"]
			rc = Rect2(float(q["x0"]), float(q["z0"]), float(q["x1"]) - float(q["x0"]), float(q["z1"]) - float(q["z0"]))
	if rc.size == Vector2.ZERO:
		return {}
	var out := generate(rc, gy, g)
	var cell := float(g["cell"])
	var tris := 0
	var meshes := 0
	for key in out["cells"]:
		var b: Depot6Trees.Batch = out["cells"][key]
		if b.v.is_empty():
			continue
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for p in b.v:
			lo = lo.min(p)
			hi = hi.max(p)
		var centre := (lo + hi) * 0.5
		for i in b.v.size():
			b.v[i] -= centre
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.v
		arrays[Mesh.ARRAY_NORMAL] = b.n
		arrays[Mesh.ARRAY_COLOR] = b.c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, Depot6Trees.material())
		zone.custom_meshes.append({"mesh": mesh, "pos": centre, "radius": (hi - lo).length() * 0.5, "tris": b.v.size() / 3, "shadow": false})  # thousands of thin blades: no shadow pass, hardly visible at night anyway
		tris += b.v.size() / 3
		meshes += 1
	return {"tufts": out["tufts"], "bushes": out["bushes"], "meshes": meshes, "tris": tris, "cell": cell, "tuft_list": out["tuft_list"]}

# Plans and grows everything: {cells: {key: Batch}, tufts: n, bushes: n, tuft_list: [[x, z]]}.
static func generate(rc: Rect2, gy: Dictionary, g: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = int(g["seed"])
	var solids := _solids(gy, g)
	var cells := {}
	var cell := float(g["cell"])
	var t: Dictionary = g["tufts"]
	var tufts := 0
	var tuft_list: Array = []
	var tries := 0
	while tufts < int(t["count"]) and tries < int(t["count"]) * 6:
		tries += 1
		var x := rc.position.x + r.randf() * rc.size.x
		var z := rc.position.y + r.randf() * rc.size.y
		if _blocked(solids, x, z, float(t["margin"])):
			continue
		var scale := 1.0
		if _between_rails(gy, x, z, float(t["railHalf"])):
			if r.randf() > float(t["railChance"]):
				continue
			scale = float(t["railScale"])
		var h := lerpf(float(t["h"][0]), float(t["h"][1]), r.randf()) * scale
		_tuft(_batch(cells, x, z, cell), x, z, h, r.randf() < float(t["dry"]), int(t["blades"][0]) + int(r.randf() * (int(t["blades"][1]) - int(t["blades"][0]) + 1)), r)
		tuft_list.append([x, z])
		tufts += 1
	var bu: Dictionary = g["bushes"]
	var bushes := 0
	tries = 0
	while bushes < int(bu["count"]) and tries < int(bu["count"]) * 20:
		tries += 1
		var bx := rc.position.x + r.randf() * rc.size.x
		var bz := rc.position.y + r.randf() * rc.size.y
		if _blocked(solids, bx, bz, float(bu["margin"])) or _near_track(gy, bz, bx, float(bu["trackClear"])):
			continue
		var s := lerpf(float(bu["size"][0]), float(bu["size"][1]), r.randf())
		Depot6Trees._shrub(_batch(cells, bx, bz, cell), bx, bz, r, s)
		bushes += 1
	return {"cells": cells, "tufts": tufts, "bushes": bushes, "tuft_list": tuft_list}

static func _batch(cells: Dictionary, x: float, z: float, cell: float) -> Depot6Trees.Batch:
	var key := "%d,%d" % [floori(x / cell), floori(z / cell)]
	if not cells.has(key):
		cells[key] = Depot6Trees.Batch.new()
	return cells[key]

# Footprints as [cx, cz, yaw, halfX, halfZ] (turned rectangles: the leaning wagon is not axis-aligned).
static func _solids(gy: Dictionary, g: Dictionary) -> Array:
	var out: Array = []
	var wg: Dictionary = g["wagon"]
	for w in gy["wagons"]:
		out.append([float(w["x"]), float(w["z"]), float(w.get("ry", 0.0)), float(wg["halfLen"]), float(wg["halfW"])])
	var lo: Dictionary = gy["loco"]
	var pad: Array = g["locoPad"]
	out.append([(float(lo["x0"]) + float(lo["x1"])) * 0.5, float(lo["z"]), 0.0, (float(lo["x1"]) - float(lo["x0"])) * 0.5 + float(pad[0]), float(pad[2])])
	var sg: Dictionary = g["stack"]
	for s in gy["wheelStacks"]:
		var d: Array = sg["wheel"]
		out.append([float(s[0]), float(s[1]), 0.0, float(d[1]) if int(s[2]) == 1 else float(d[0]), float(d[0]) if int(s[2]) == 1 else float(d[1])])
	for s in gy["sleeperStacks"]:
		var d2: Array = sg["sleeper"]
		out.append([float(s[0]), float(s[1]), 0.0, float(d2[1]) if int(s[2]) == 1 else float(d2[0]), float(d2[0]) if int(s[2]) == 1 else float(d2[1])])
	return out

static func _blocked(solids: Array, x: float, z: float, margin: float) -> bool:
	for s in solids:
		var dx: float = x - s[0]
		var dz: float = z - s[1]
		var c := cos(s[2])
		var sn := sin(s[2])
		var lx := dx * c - dz * sn
		var lz := dx * sn + dz * c
		if absf(lx) < s[3] + margin and absf(lz) < s[4] + margin:
			return true
	return false

static func _between_rails(gy: Dictionary, x: float, z: float, half: float) -> bool:
	for tr in _tracks():
		if x >= float(tr[1]) and absf(z - float(tr[0])) < half:
			return true
	return false

static func _near_track(gy: Dictionary, z: float, x: float, clear: float) -> bool:
	for tr in _tracks():
		if x >= float(tr[1]) - 2.0 and absf(z - float(tr[0])) < clear:
			return true
	return false

# The three dead-end tracks of the yard: [z, fromX] (depot2.json TRACKS.graveyard).
static func _tracks() -> Array:
	if _trk.is_empty():
		for t in GameData.load_data("depot2")["TRACKS"]["graveyard"]:
			_trk.append([t["z"], t["fromX"]])
	return _trk

# One tuft: a few thin four-sided blades leaning out, dark at the foot and lighter at the tip.
static func _tuft(b: Depot6Trees.Batch, x: float, z: float, h: float, dry: bool, blades: int, r: RandomNumberGenerator) -> void:
	var cols: Array = [Palette.STRAW, Palette.GRASS_LIGHT] if dry else [Palette.GRASS_DULL, Palette.GUARD_GREEN, Palette.GRASS_DARK]
	var col: Color = cols[int(r.randf() * cols.size())]
	for i in blades:
		var a := r.randf() * TAU
		var lean := Vector3(cos(a), 0.0, sin(a)) * (0.05 + r.randf() * 0.28) * h
		var base := Vector3(x + (r.randf() - 0.5) * 0.25, 0.0, z + (r.randf() - 0.5) * 0.25)
		var bh := h * (0.65 + r.randf() * 0.35)
		var rad := 0.045 + r.randf() * 0.04
		var tip := base + Vector3(0.0, bh, 0.0) + lean
		var foot := Depot6Trees._k(col, 0.65)
		var top := Depot6Trees._k(col, 1.1)
		var ring: Array = []
		for k in 4:
			var th := TAU * k / 4.0 + a
			ring.append(base + Vector3(cos(th), 0.0, sin(th)) * rad)
		for k in 4:
			var p0: Vector3 = ring[k]
			var p1: Vector3 = ring[(k + 1) % 4]
			b.tri(p0, p1, tip, foot, foot, top, (p0 + p1) * 0.5 - base)
