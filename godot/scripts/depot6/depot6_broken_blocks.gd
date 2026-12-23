# Knocked-out and cracked glass blocks of the depot 6 material store (shells.json steelWindow.blockOf). Depot6SteelWindows._blocks draws the
# window; this file decides which blocks are hit (seeded per window, so no two windows repeat) and draws the cracks, leftover shards and dirt.
class_name Depot6BrokenBlocks
extends RefCounted

const NEAR: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

# {"gone": {cell: true}, "cracked": {cell: true}, "level": how battered, "rng"}; cell = (column, row from the bottom). Both empty without "holeShare".
static func plan(nc: int, nr: int, wid: int, seed: int, B: Dictionary) -> Dictionary:
	var gone := {}
	var cracked := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([wid, seed, int(B.get("seed", 0))])
	var out := {"gone": gone, "cracked": cracked, "level": 0.0, "rng": rng}
	if not B.has("holeShare"):
		return out
	var levels: Array = B["damage"]
	out["level"] = float(levels[rng.randi() % levels.size()])
	var holes := roundi(nc * nr * float(B["holeShare"]) * float(out["level"]))
	while gone.size() < holes:
		var c := Vector2i(rng.randi() % nc, rng.randi() % nr)
		var left := rng.randi_range(2, 4) if rng.randf() < float(B["clusterShare"]) else 1  # a stone takes a few blocks at once
		for k in 12:
			if left > 0 and gone.size() < holes and Rect2i(0, 0, nc, nr).has_point(c) and not gone.has(c):
				gone[c] = true
				left -= 1
			c += NEAR[rng.randi() % 4]
	var cracks := roundi(nc * nr * float(B["crackShare"]) * lerpf(1.0, float(out["level"]), 0.5))
	for k in 400:
		if cracked.size() >= cracks:
			break
		var c := Vector2i(rng.randi() % nc, rng.randi() % nr)
		var by_hole := NEAR.any(func(d: Vector2i) -> bool: return gone.has(c + d))
		if not gone.has(c) and (by_hole or rng.randf() < 0.3):  # most cracks sit round the holes
			cracked[c] = true
	return out

# Mortar pieces broken off between two missing blocks: {Vector3i(line, step, 0 = upright / 1 = lying): true}. A crossing always keeps two arms, so nothing floats.
static func broken_mortar(p: Dictionary, B: Dictionary) -> Dictionary:
	var out := {}
	var arms := {}
	var rng: RandomNumberGenerator = p["rng"]
	for c: Vector2i in p["gone"]:
		for up in [0, 1]:
			if not p["gone"].has(c + (Vector2i.UP * -1 if up == 1 else Vector2i.RIGHT)) or rng.randf() > float(B["mortarShare"]):
				continue
			var ends: Array = [c + Vector2i(1, 0), c + Vector2i(1, 1)] if up == 0 else [c + Vector2i(0, 1), c + Vector2i(1, 1)]
			if ends.any(func(e: Vector2i) -> bool: return int(arms.get(e, 4)) <= 2):
				continue
			for e: Vector2i in ends:
				arms[e] = int(arms.get(e, 4)) - 1
			out[Vector3i(c.x + 1, c.y, 0) if up == 0 else Vector3i(c.y + 1, c.x, 1)] = true
	return out

# The stretches [from, to] of one mortar line that still stand; a broken piece leaves a short stub at each end.
static func runs(broken: Dictionary, line: int, dir: int, steps: int, grid: float, rng: RandomNumberGenerator) -> Array:
	var out := []
	var from := 0.0
	for k in steps:
		if broken.has(Vector3i(line, k, dir)):
			out.append([from, k * grid + 0.025 * rng.randi_range(1, 2)])
			from = (k + 1) * grid - 0.025 * rng.randi_range(1, 2)
	out.append([from, steps * grid])
	return out

# Rain and splashes: the low rows and a few odd blocks are dirtier. 0 = clean.
static func dirt(j: int, nr: int, rng: RandomNumberGenerator, B: Dictionary) -> float:
	var low := 1.0 - float(j) / float(maxi(1, nr - 1))
	return clampf(float(B["dirtLow"]) * low * low + (float(B["dirtSpot"]) * rng.randf() if rng.randf() < 0.25 else 0.0), 0.0, 0.9)

# What is left of a knocked-out block: one to three jagged pieces of glass along one of its edges, corners on a pixel grid.
# put = func(x, y) -> Vector3 on the block plane, from the block's corner.
static func shards(g: Dictionary, put: Callable, size: float, out: Vector3, rng: RandomNumberGenerator, B: Dictionary) -> void:
	if rng.randf() > float(B["shardShare"]):
		return
	var px := float(B["px"])
	var side := rng.randi() % 4
	var at := px * rng.randi_range(0, 6)
	var col: Color = Palette.GLASS_BLOCK * rng.randf_range(0.7, 0.95)
	col.a = float(B["shardAlpha"])
	for k in rng.randi_range(1, 3):
		var to := minf(size, at + px * rng.randi_range(4, 8))
		if to - at < px * 2.0:
			return
		var tip := Vector2(snappedf(lerpf(at, to, rng.randf_range(-0.2, 1.2)), px), px * rng.randi_range(2, 8))
		var tri: Array = [Vector2(at, 0.0), Vector2(to, 0.0), Vector2(clampf(tip.x, 0.0, size), tip.y)].map(func(q: Vector2) -> Vector3:
			var r: Vector2 = [q, Vector2(q.y, q.x), Vector2(q.x, size - q.y), Vector2(size - q.y, q.x)][side]
			return put.call(r.x, r.y))
		Depot6SteelWindows._tri(g, tri[0], tri[1], tri[2], out, col)
		at = to

# Cracks run from the point of impact to the edges of the block, each with one kink; the picture's own hard pixels step them.
# One layer: the glass is see-through, so both sides show it.
static func cracks(g: Dictionary, put: Callable, size: float, out: Vector3, rng: RandomNumberGenerator, B: Dictionary) -> void:
	var hit := Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.2, 0.8)) * size
	var turn := rng.randf() * TAU
	var arms := rng.randi_range(3, 5)
	var col: Color = Palette.GLASS_DIRTY * float(B["crackTone"])
	col.a = float(B["crackAlpha"])
	for a in arms:
		var ang := turn + TAU * (a + rng.randf_range(-0.3, 0.3)) / arms
		var kink := _to_edge(hit, Vector2.from_angle(ang), size, rng.randf_range(0.3, 0.6))
		_line(g, put, hit, kink, out, col, B)
		_line(g, put, kink, _to_edge(kink, Vector2.from_angle(ang + rng.randf_range(-0.7, 0.7)), size, 1.0), out, col, B)

# The point `part` of the way from p along dir to the edge of the block.
static func _to_edge(p: Vector2, dir: Vector2, size: float, part: float) -> Vector2:
	var tx := ((size if dir.x > 0.0 else 0.0) - p.x) / dir.x if absf(dir.x) > 0.001 else INF
	var ty := ((size if dir.y > 0.0 else 0.0) - p.y) / dir.y if absf(dir.y) > 0.001 else INF
	return p + dir * minf(tx, ty) * part

static func _line(g: Dictionary, put: Callable, a: Vector2, b: Vector2, out: Vector3, col: Color, B: Dictionary) -> void:
	var w := (b - a).orthogonal().normalized() * float(B["crackW"]) * 0.5
	Depot6SteelWindows._quad(g, put.call(a.x - w.x, a.y - w.y), put.call(b.x - w.x, b.y - w.y), put.call(b.x + w.x, b.y + w.y), put.call(a.x + w.x, a.y + w.y), out, col)
