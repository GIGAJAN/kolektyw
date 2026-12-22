# Depot 6: steel pipe railings of the walkways, stairs and stair holes (#896): a handrail, a middle pipe, uprights and a toe plate.
# LOOK ONLY. The colliders are the solid boxes Depot6Levels makes, as before the pipes: the railing is drawn along exactly those boxes.
# Everything goes into the Pen of the walkway being built (Depot6GalleryPhoto), so deck and railing are one mesh.
# Sizes: shells.json "levels"."rail". Wear: shaders/gallery_photo.gdshader, kinds handrail, pipe, upright, toe.
class_name Depot6Rails
extends RefCounted

# Railings along the boxes `boxes` ([centre, size, yaw, pitch]: thin upright slabs along x or z) standing on height y.
static func along(pen: Depot6GalleryPhoto.Pen, boxes: Array, y: float, rl: Dictionary) -> void:
	var t := float(rl["t"])
	var r := float(rl["pipe"]) * 0.5
	var runs := pieces(boxes)
	runs.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["b"] - p["a"] > q["b"] - q["a"])  # a stub next to a long run finds its upright there
	var feet: Array[Vector2] = []  # uprights standing already: two runs that meet share the one in the corner
	for run: Dictionary in runs:
		var at := func(s: float, h: float) -> Vector3: return Vector3(s, y + h, run["c"]) if run["x"] else Vector3(run["c"], y + h, s)
		var a := float(run["a"])
		var b := float(run["b"])
		var short := b - a < float(rl["short"])
		var spots := stations(a + t * 0.5, b - t * 0.5, float(rl["postStep"]))
		if short:
			spots = [(a + b) * 0.5]
		for s in spots:
			var p: Vector3 = at.call(s, 0.0)
			var foot := Vector2(p.x, p.z)
			if not feet.any(func(o: Vector2) -> bool: return o.distance_to(foot) < (float(rl["short"]) if short else t)):
				feet.append(foot)
				pen.pipe(p, at.call(s, float(rl["h"]) - r), r, "upright")
		if short:
			continue
		for i in spots.size() - 1:  # one stretch between two uprights; the outer ones run on to the end of the piece, so corners close
			var s0 := a if i == 0 else spots[i]
			var s1 := b if i == spots.size() - 2 else spots[i + 1]
			pen.pipe(at.call(s0, float(rl["h"]) - r), at.call(s1, float(rl["h"]) - r), r, "handrail", i == 0, i == spots.size() - 2)
			pen.pipe(at.call(s0, float(rl["midY"])), at.call(s1, float(rl["midY"])), float(rl["mid"]) * 0.5, "pipe", i == 0, i == spots.size() - 2)
		var half := float(rl["toeT"]) * 0.5
		var lo: Vector3 = at.call(a + t * 0.5 - half, 0.0)
		var hi: Vector3 = at.call(b - t * 0.5 + half, float(rl["toeH"]))
		var side := Vector3(0, 0, half) if run["x"] else Vector3(half, 0, 0)
		pen.add(lo - side, hi + side, pen.kinds.find("toe"))

# The boxes as runs {x: along x?, c: middle line, a, b}: pieces that touch end to end are one run again (box_cut also cuts at holes beside it).
static func pieces(boxes: Array) -> Array:
	var out := []
	for bx in boxes:
		var c: Vector3 = bx[0]
		var s: Vector3 = bx[1]
		var x := s.x >= s.z
		out.append({"x": x, "c": c.z if x else c.x, "a": (c.x - s.x * 0.5) if x else (c.z - s.z * 0.5), "b": (c.x + s.x * 0.5) if x else (c.z + s.z * 0.5)})
	out.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return [p["x"], p["c"], p["a"]] < [q["x"], q["c"], q["a"]])
	var i := 0
	while i < out.size() - 1:
		var p: Dictionary = out[i]
		var q: Dictionary = out[i + 1]
		if p["x"] == q["x"] and absf(p["c"] - q["c"]) < 0.01 and q["a"] < p["b"] + 0.01:
			p["b"] = maxf(p["b"], q["b"])
			out.remove_at(i + 1)
		else:
			i += 1
	return out

# Places from a to b, both included, at most `step` apart and evenly spaced.
static func stations(a: float, b: float, step: float) -> Array[float]:
	var n := maxi(1, ceili((b - a) / step - 1e-4))
	var out: Array[float] = []
	for i in n + 1:
		out.append(lerpf(a, b, float(i) / n))
	return out

# Railings on both long sides of a flight of steel stairs, following the slope from lo to hi (Vector3 of its walking line) and standing on
# its side beams. A stretch is left out where something solid closes that side already: a wall or a deck railing in `solids`
# ([centre, size, yaw, pitch]) within rl.clear of it. Returns what was built: [{side, from, to}] in metres along the run.
static func stairs(pen: Depot6GalleryPhoto.Pen, lo: Vector3, hi: Vector3, w: float, beam: Dictionary, solids: Array, rl: Dictionary) -> Array:
	var run := Vector2(hi.x - lo.x, hi.z - lo.z).length()
	var u := Vector3((hi.x - lo.x) / run, 0.0, (hi.z - lo.z) / run)
	var out_dir := Vector3(-u.z, 0.0, u.x)
	var slope := (hi.y - lo.y) / run
	var r := float(rl["pipe"]) * 0.5
	var r_up := r * sqrt(1.0 + slope * slope)  # half the handrail's thickness, measured straight up
	var built := []
	for sg: float in [1.0, -1.0]:
		var line := lo + out_dir * sg * (w * 0.5 - float(beam["t"]) * 0.5)
		var at := func(s: float, h: float) -> Vector3: return line + u * s + Vector3.UP * (slope * s + h)
		var free := []  # stretches nothing closes, [from, to]
		var n := ceili(run / 0.1)
		for i in n:
			var s := (float(i) + 0.5) * run / n
			if _closed(at.call(s, float(rl["midY"])), out_dir * sg, float(beam["t"]) * 0.5 + float(rl["clear"]), u, solids):
				continue
			if free.is_empty() or s - run / n * 1.5 > free[-1][1]:
				free.append([s - run / n * 0.5, s])
			free[-1][1] = s + run / n * 0.5
		for f in free:
			var a := float(f[0]) + r
			var b := float(f[1]) - r
			if b - a < float(rl["short"]):
				continue
			var spots := stations(a, b, float(rl["postStep"]))
			for s in spots:  # its foot stands in the side beam
				pen.pipe(at.call(s, minf(float(beam["up"]) * 0.5, hi.y - lo.y - slope * s)), at.call(s, float(rl["h"]) - r_up), r, "upright")
			for i in spots.size() - 1:
				var s0: float = a - r if i == 0 else spots[i]
				var s1: float = b + r if i == spots.size() - 2 else spots[i + 1]
				pen.pipe(at.call(s0, float(rl["h"]) - r_up), at.call(s1, float(rl["h"]) - r_up), r, "handrail", i == 0, i == spots.size() - 2)
				pen.pipe(at.call(s0, float(rl["midY"])), at.call(s1, float(rl["midY"])), float(rl["mid"]) * 0.5, "pipe", i == 0, i == spots.size() - 2)
			built.append({"side": sg, "from": float(f[0]), "to": float(f[1])})
	return built

# Is there something solid at p or within `reach` of it to the side, that runs along the flight for at least a metre
# (a post does not count) and is at least half a metre high (nor does the edge of a floor it passes)?
static func _closed(p: Vector3, side: Vector3, reach: float, u: Vector3, solids: Array) -> bool:
	for bx in solids:
		if absf(float(bx[2])) > 1e-6 or absf(float(bx[3])) > 1e-6:
			continue
		var c: Vector3 = bx[0]
		var h: Vector3 = (bx[1] as Vector3) * 0.5
		if absf(h.dot(u)) < 0.5 or h.y < 0.25 or absf(p.y - c.y) > h.y:
			continue
		var q := p + side * reach
		var box := AABB(c - h, h * 2.0)
		if box.intersects(AABB(p.min(q), (q - p).abs()).grow(0.001)):
			return true
	return false
