# How the things lie in the sack (#678). No physics: the heaviest goes in first, and each next one is tried in a ring of
# spots and lies where it sinks deepest without burying what is already there. It leans on whatever is under it and never
# sinks into it (heights are kept in a grid, one number per cell). Same bag = same pile: every wobble comes from the thing's
# id and its number among its own kind.
extends RefCounted

const Items := preload("res://scripts/bag_sack_items.gd")

static var _shapes := {}  # item id -> [x, z, lowest, highest] per small cell of the model

static func radii(f: float, s: Dictionary) -> Vector2:
	return Vector2(mix(s["halfX"], f), mix(s["halfZ"], f))

static func mix(pair: Array, f: float) -> float:
	return lerpf(pair[0], pair[1], clampf(f, 0.0, 1.0))

# Height of the cloth inside the sack; q = 0 in the middle, 1 at the rim.
static func cloth_y(q: float, f: float, s: Dictionary) -> float:
	var y0 := mix(s["floor"], f)
	var flat := float(s["flat"])
	var bowl := y0 + 0.02 * q * q
	if q <= flat:
		return bowl
	return lerpf(bowl, mix(s["rim"], f), pow((minf(q, 1.0) - flat) / (1.0 - flat), 2.2))

static func shape_of(id: String) -> Array:
	if not _shapes.has(id):
		var step := 0.014
		var cells := {}
		var v: PackedVector3Array = Items.mesh_of(id).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			var n := maxi(1, ceili(maxf(v[i].distance_to(v[i + 1]), maxf(v[i].distance_to(v[i + 2]), v[i + 1].distance_to(v[i + 2]))) / step * 1.4))
			for a in n + 1:
				for b in n + 1 - a:
					var p := v[i] + (v[i + 1] - v[i]) * a / n + (v[i + 2] - v[i]) * b / n
					var k := Vector2i(roundi(p.x / step), roundi(p.z / step))
					var c: Vector2 = cells.get(k, Vector2(INF, -INF))
					cells[k] = Vector2(minf(c.x, p.y), maxf(c.y, p.y))
		var out := []
		for k: Vector2i in cells:
			out.append([k.x * step, k.y * step, cells[k].x, cells[k].y])
		_shapes[id] = out
	return _shapes[id]

# Returns {"things": [{index, id, xform, seen}] in bag order, "cells": [[position, bag index]]} (cells = what lies on top, for pointing).
static func lay(bag: Array, f: float, cfg: Dictionary) -> Dictionary:
	var s: Dictionary = cfg["sack"]
	var c: Dictionary = cfg["pile"]
	var cell := float(c["cell"])
	var ab := radii(f, s)
	var nx := ceili(ab.x * 1.3 / cell)
	var nz := ceili(ab.y * 1.4 / cell)
	var w := nx * 2 + 1
	var field := PackedFloat32Array()
	var owner := PackedInt32Array()
	var outside := PackedFloat32Array()
	for j in range(-nz, nz + 1):
		for i in range(-nx, nx + 1):
			var q := Vector2(i * cell / ab.x, j * cell / ab.y).length()
			field.append(cloth_y(q, f, s))
			owner.append(-1)
			outside.append(maxf(0.0, q - 0.86))
	var weights: Dictionary = preload("res://scripts/game_data.gd").load_data("items")["ITEMS"]
	var order := []
	var nth := {}
	for i in bag.size():
		var id := String(bag[i])
		nth[id] = int(nth.get(id, -1)) + 1
		order.append({"index": i, "id": id, "nth": nth[id], "kg": float(weights.get(id, {}).get("weightKg", 1.0))})
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["kg"] != b["kg"]:
			return a["kg"] > b["kg"]
		return a["id"] < b["id"] if a["id"] != b["id"] else a["nth"] < b["nth"])
	var area := {}  # bag index -> cells it took
	var seen := {}  # bag index -> cells of it still on top
	var rng := RandomNumberGenerator.new()
	for t: Dictionary in order:
		rng.seed = hash("%s#%d" % [t["id"], t["nth"]])
		var turn := rng.randf_range(-0.35, 0.35) + float(c["askew"].get(t["id"], 0.0))
		var yaws := [turn, turn + 0.35, turn - 0.35]
		if not (c["upright"] as Array).has(t["id"]) and not c["askew"].has(t["id"]):
			turn = rng.randf_range(0.0, TAU)
			yaws = [turn, turn + PI * 0.25, turn + PI * 0.5, turn + PI * 0.75]
		var best := INF
		var at := {}
		for yaw: float in yaws:
			var foot := _footprint(t["id"], yaw, cell)
			for spot in 1 + int(c["ring"]) * 6:
				var ring := 0 if spot == 0 else 1 + (spot - 1) / (int(c["ring"]) * 2)
				var ang := spot * TAU / (int(c["ring"]) * 2) + ring * 0.4 + turn
				var o := Vector2i(roundi(cos(ang) * ring * 0.235 * ab.x / cell), roundi(sin(ang) * ring * 0.235 * ab.y / cell))
				var r := _rest(foot, o, field, outside, w, nx, nz, cell, float(c["maxTilt"]))
				if r.is_empty():
					continue
				var cover := {}
				var under: PackedInt32Array = r["at"]
				for k in under:
					if owner[k] >= 0:
						cover[owner[k]] = int(cover.get(owner[k], 0)) + 1
				var score: float = r["y"] * float(c["high"]) + r["out"] * float(c["outside"]) + Vector2(o).length() * cell * float(c["middle"]) + rng.randf() * 0.04
				for k: int in cover:
					var left: float = float(seen[k] - cover[k]) / area[k]
					score += float(c["hide"]) * (maxf(0.0, 1.0 - left - float(c["hideFrom"])) + (2.0 if left < 0.2 else 0.0))
				if score < best:
					best = score
					at = r
					at["yaw"] = yaw
					at["o"] = o
					at["foot"] = foot
		var idx: int = t["index"]
		var fp: Foot = at["foot"]
		var cells: PackedInt32Array = at["at"]
		area[idx] = cells.size()
		seen[idx] = cells.size()
		for k in cells.size():
			var m := cells[k]
			if owner[m] >= 0:
				seen[owner[m]] -= 1
			owner[m] = idx
			field[m] = maxf(field[m], at["y"] + at["g"].x * fp.x[k] * cell + at["g"].y * fp.z[k] * cell + fp.hi[k])
		var up := Vector3(-at["g"].x, 1.0, -at["g"].y).normalized()
		var lean := Basis(Quaternion(Vector3.UP, up))
		t["xform"] = Transform3D(lean * Basis(Vector3.UP, at["yaw"]), Vector3(at["o"].x * cell, at["y"], at["o"].y * cell))
	var tops := []
	for k in owner.size():
		if owner[k] >= 0:
			tops.append([Vector3((k % w - nx) * cell, field[k], (k / w - nz) * cell), owner[k]])
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["index"] < b["index"])
	for t: Dictionary in order:
		t["seen"] = float(seen[t["index"]]) / area[t["index"]]
	return {"things": order, "cells": tops}

# The model turned by `yaw`, in cells of the grid. Packed arrays: this is the part that runs thousands of times.
class Foot:
	var n := 0
	var x := PackedInt32Array()
	var z := PackedInt32Array()
	var lo := PackedFloat32Array()  # its underside and its top in each cell
	var hi := PackedFloat32Array()
	var cx := 0.0
	var cz := 0.0
	var xx := 0.001
	var zz := 0.001

static func _footprint(id: String, yaw: float, cell: float) -> Foot:
	var cells := {}
	var b := Basis(Vector3.UP, yaw)
	for p: Array in shape_of(id):
		var q := b * Vector3(p[0], 0, p[1])
		var k := Vector2i(roundi(q.x / cell), roundi(q.z / cell))
		var c: Vector2 = cells.get(k, Vector2(INF, -INF))
		cells[k] = Vector2(minf(c.x, p[2]), maxf(c.y, p[3]))
	var f := Foot.new()
	f.n = cells.size()
	for k: Vector2i in cells:
		f.x.append(k.x)
		f.z.append(k.y)
		f.lo.append(cells[k].x)
		f.hi.append(cells[k].y)
		f.cx += float(k.x) / f.n
		f.cz += float(k.y) / f.n
	for i in f.n:
		f.xx += (f.x[i] - f.cx) * (f.x[i] - f.cx)
		f.zz += (f.z[i] - f.cz) * (f.z[i] - f.cz)
	return f

# Where a thing comes to rest at the cell `o`: its lean `g` (rise per metre in x and z) and its height `y`.
static func _rest(foot: Foot, o: Vector2i, field: PackedFloat32Array, outside: PackedFloat32Array, w: int, nx: int, nz: int, cell: float, max_tilt: float) -> Dictionary:
	var n := foot.n
	var fx := foot.x
	var fz := foot.z
	var lo := foot.lo
	var at := PackedInt32Array()
	at.resize(n)
	var out := 0.0
	var sx := 0.0
	var sz := 0.0
	for i in n:
		var x := fx[i] + o.x + nx
		var z := fz[i] + o.y + nz
		if x < 0 or z < 0 or x >= w or z > nz * 2:
			return {}
		var k := z * w + x
		at[i] = k
		out += outside[k]
		sx += (fx[i] - foot.cx) * field[k]
		sz += (fz[i] - foot.cz) * field[k]
	var g := (Vector2(sx / foot.xx, sz / foot.zz) / cell * 0.8).limit_length(max_tilt)
	var gx := g.x * cell
	var gz := g.y * cell
	var y := -INF
	for i in n:
		y = maxf(y, field[at[i]] - lo[i] - gx * fx[i] - gz * fz[i])
	return {"at": at, "g": g, "y": y, "out": out}
