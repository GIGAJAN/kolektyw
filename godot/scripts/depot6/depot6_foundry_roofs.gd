# Depot 6 foundry roofs (#1018): the same three tar roofs as before, old: the hall's sags between its gables, felt hangs in strips off
# the eaves, the two low slabs have uneven edges, the cap of the lantern is bent. The hall is open up to its roof: you see the slopes from
# below. Look only. Numbers: shells.json "foundry" (sizes) and "foundry.roofs" (wear, seeded).
class_name Depot6FoundryRoofs
extends RefCounted

static func build(zone: Depot6Zone, f: Dictionary, glazed: bool) -> void:
	var w: Dictionary = f["roofs"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w["seed"])
	var tar := Depot6Roofs.key(zone, "tar")
	_hall(zone, f, w, rng, tar)
	_lantern(zone, f, w, tar, glazed)
	var a: Dictionary = f["annex"]
	var xo := float(a["x1"]) + float(f["hall"]["overhang"])
	var fall := (float(a["yHigh"]) - float(a["yLow"])) / (xo - float(a["x0"]))
	Depot6Roofs.aim(zone, a["x0"], a["z0"], xo, a["z1"], a["yLow"], a["yHigh"])
	_slab(zone, w, rng, tar, float(a["x0"]), xo, float(a["z0"]), float(a["z1"]), func(x: float) -> float: return float(a["yHigh"]) - (x - float(a["x0"])) * fall, float(f["slabT"]), {"x1": 0.5, "z0": 1.0})
	var t: Array = f["topialnia"]  # x0, x1, z0, z1, y
	Depot6Roofs.aim(zone, t[0], t[2], t[1], t[3], t[4], t[4] + float(f["slabT"]))
	_slab(zone, w, rng, tar, t[0], t[1], t[2], t[3], func(_x: float) -> float: return float(t[4]) + float(f["slabT"]), float(f["slabT"]), {"x1": 1.0, "z0": 1.0, "z1": 1.0})

# The hall: between the brick gables, two slopes that hang through, a slab `hallT` thick (measured upright). Nothing moves at the gables
# and at the eaves. The underside follows the slopes down to eave height, which it meets inside the walls, and is flat from there out.
static func _hall(zone: Depot6Zone, f: Dictionary, w: Dictionary, rng: RandomNumberGenerator, tar: String) -> void:
	var h: Dictionary = f["hall"]
	var ey := float(h["eave"])
	var x0 := float(h["x0"]) - float(h["overhang"])
	var x1 := float(h["x1"]) + float(h["overhang"])
	var z0 := float(h["z0"]) + float(h["gableT"])
	var z1 := float(h["z1"]) - float(h["gableT"])
	var cx := float(h["ridgeX"])
	var rise := float(h["rise"])
	Depot6Roofs.aim(zone, x0, h["z0"], x1, h["z1"], ey, ey + rise)
	var xs := [x0, lerpf(x0, cx, 0.36), lerpf(x0, cx, 0.72), cx, lerpf(x1, cx, 0.66), lerpf(x1, cx, 0.3), x1]
	var share := [0.0, 0.8, 1.0, 0.8, 1.0, 0.65, 0.0]
	var n := int(w["rows"])
	var grid := []
	for i in n + 1:
		var t := float(i) / n
		var row := []
		for k in xs.size():
			var y := ey + rise * (1.0 - absf(xs[k] - cx) / (x1 - cx))
			var hang: float = sin(PI * t) * (float(w["sag"]) + float(w["dent"]) * rng.randf_range(-1.0, 1.0)) * share[k]
			row.append(Vector3(xs[k], y - clampf(hang, 0.0, float(w["most"])), lerpf(z0, z1, t)))
		grid.append(row)
	var pts := PackedVector3Array()
	_grid(pts, grid)
	zone.merge.crooked(pts, Vector3.UP, tar)
	var t := float(w["hallT"])
	var meet := t * (cx - x0) / rise  # this far in from the eave the slab has its full thickness
	var top := grid.map(func(row: Array) -> Array: return [row[0], (row[0] as Vector3).lerp(row[1], meet / (xs[1] - xs[0]))] + row.slice(1, -1) + [(row[-1] as Vector3).lerp(row[-2], meet / (xs[-1] - xs[-2])), row[-1]])
	var low := top.map(func(row: Array) -> Array: return row.map(func(p: Vector3) -> Vector3: return Vector3(p.x, maxf(ey, p.y - t) if p.x > x0 + meet + 0.01 and p.x < x1 - meet - 0.01 else ey, p.z)))
	var under := PackedVector3Array()
	_grid(under, low)
	zone.merge.crooked(under, Vector3.DOWN, tar)
	for i: int in [0, n]:
		var end := PackedVector3Array()
		for k in (top[i] as Array).size() - 1:
			_quad(end, top[i][k], top[i][k + 1], low[i][k + 1], low[i][k])
		zone.merge.crooked(end, Vector3(0, 0, -1 if i == 0 else 1), tar)
	# felt over the eaves: strips of different length, torn, some gone
	var e: Dictionary = w["eave"]
	for sd: float in [-1.0, 1.0]:
		var x := x0 if sd < 0.0 else x1
		var out := PackedVector3Array()
		var z := z0
		while z < z1 - 0.05:
			var b := minf(z + rng.randf_range(e["from"], e["to"]), z1)
			var d0 := rng.randf_range(e["short"], e["long"])
			var d1 := d0 * rng.randf_range(0.5, 1.4)
			if rng.randf() > float(e["gone"]):
				_quad(out, Vector3(x, ey + 0.01, z), Vector3(x, ey + 0.01, b), Vector3(x + sd * 0.04, ey - d1, b - 0.03), Vector3(x + sd * 0.03, ey - d0, z + 0.02))
			z = b
		zone.merge.crooked(out, Vector3(sd, 0, 0), tar)
		zone.merge.crooked(out, Vector3(-sd, 0, 0), tar)

# The lantern's cap: an uneven slab, its overhang bent where something hit it. `dents`: [x, z, reach (m), up or down (m)].
static func _lantern(zone: Depot6Zone, f: Dictionary, w: Dictionary, tar: String, glazed: bool) -> void:
	var l: Array = f["lantern"]  # x0, x1, y0, y1, z0, z1, capOut, capT
	if not glazed:  # else its glass is a baked shape (shells.json "skins")
		zone.box(l[0], l[1], l[2], l[3], l[4], l[5], "glass", false)
	var o := float(l[6])
	Depot6Roofs.aim(zone, l[0] - o, l[4] - o, l[1] + o, l[5] + o, l[3], l[3] + l[7])
	var top := []
	var low := []
	var n := int(w["capRows"])
	for i in n + 1:
		var a := []
		var b := []
		for x: float in [l[0] - o, l[0], (l[0] + l[1]) * 0.5, l[1], l[1] + o]:
			var z := lerpf(float(l[4]) - o, float(l[5]) + o, float(i) / n)
			var edge := x < float(l[0]) - 0.01 or x > float(l[1]) + 0.01 or i == 0 or i == n
			var d := 0.0
			for q: Array in w["dents"]:
				d += float(q[3]) * maxf(0.0, 1.0 - Vector2(x - q[0], z - q[1]).length() / float(q[2]))
			a.append(Vector3(x, float(l[3]) + float(l[7]) + (d if edge else maxf(d, 0.0) * 0.5) + (0.05 if x == (l[0] + l[1]) * 0.5 else 0.0), z))
			b.append(Vector3(x, float(l[3]) + (d if edge else 0.0), z))
		top.append(a)
		low.append(b)
	_closed(zone, top, low, tar)

# A flat slab with a crooked rim. edges = how much of the common overhang each open side gets; a side left out stays where it is.
static func _slab(zone: Depot6Zone, w: Dictionary, rng: RandomNumberGenerator, tar: String, x0: float, x1: float, z0: float, z1: float, height: Callable, t: float, edges: Dictionary) -> void:
	var e: Array = w["rim"]  # least, most (m)
	var nx := maxi(2, roundi((x1 - x0) / float(w["cell"])))
	var nz := maxi(2, roundi((z1 - z0) / float(w["cell"])))
	var top := []
	var low := []
	for i in nz + 1:
		var a := []
		var b := []
		for k in nx + 1:
			var x := lerpf(x0, x1, float(k) / nx)
			var z := lerpf(z0, z1, float(i) / nz)
			var p := Vector2(x, z)
			if k == nx:
				p.x += rng.randf_range(e[0], e[1]) * float(edges.get("x1", 0.0))
			if i == 0:
				p.y -= rng.randf_range(e[0], e[1]) * float(edges.get("z0", 0.0))
			if i == nz:
				p.y += rng.randf_range(e[0], e[1]) * float(edges.get("z1", 0.0))
			var y: float = height.call(p.x)
			var inner := k > 0 and k < nx and i > 0 and i < nz
			a.append(Vector3(p.x, y - rng.randf_range(0.0, float(w["pool"]) if inner else float(w["pool"]) * 0.5), p.y))
			b.append(Vector3(p.x, y - t, p.y))
		top.append(a)
		low.append(b)
	_closed(zone, top, low, tar)

# Top, bottom and the four sides between them.
static func _closed(zone: Depot6Zone, top: Array, low: Array, tar: String) -> void:
	var up := PackedVector3Array()
	_grid(up, top)
	zone.merge.crooked(up, Vector3.UP, tar)
	var down := PackedVector3Array()
	_grid(down, low)
	zone.merge.crooked(down, Vector3.DOWN, tar)
	var n := top.size() - 1
	var m: int = (top[0] as Array).size() - 1
	for side: Array in [[Vector3.FORWARD, range(m + 1).map(func(k: int) -> Array: return [0, k])], [Vector3.BACK, range(m + 1).map(func(k: int) -> Array: return [n, k])],
			[Vector3.LEFT, range(n + 1).map(func(i: int) -> Array: return [i, 0])], [Vector3.RIGHT, range(n + 1).map(func(i: int) -> Array: return [i, m])]]:
		var pts := PackedVector3Array()
		var line: Array = side[1]
		for q in line.size() - 1:
			var a: Array = line[q]
			var b: Array = line[q + 1]
			_quad(pts, top[a[0]][a[1]], top[b[0]][b[1]], low[b[0]][b[1]], low[a[0]][a[1]])
		zone.merge.crooked(pts, side[0], tar)

static func _grid(out: PackedVector3Array, g: Array) -> void:
	for i in g.size() - 1:
		for k in (g[i] as Array).size() - 1:
			_quad(out, g[i][k], g[i][k + 1], g[i + 1][k + 1], g[i + 1][k])

static func _quad(out: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	out.append_array([a, b, c, a, c, d])
