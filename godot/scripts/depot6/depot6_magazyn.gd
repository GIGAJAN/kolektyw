# The warehouse with the pattern shop (works building sklad2, #1272): what its walls still draw as boxes behind the baked shapes
# (tools/depot_magazyn_shapes.py). Like Depot6Works._seen, but two lower wings stand against the courtyard wall, so its entry in shells.json
# "skins" has a "cover" and a "cover2" ([along0, along1, y0, y1], map metres): there is no shape there and the wall stays a whole box.
class_name Depot6Magazyn
extends RefCounted

const EPS := 0.01

static func covers(b: Dictionary, w: Dictionary, cfg: Dictionary) -> Array:
	var mid := Depot6Works._mid(w)
	for p: Dictionary in Depot6Skins.pieces(Depot6Skins.of(b["id"], cfg)):
		if (p.get("only", []) as Array).any(func(q: Array) -> bool: return Depot6Skins._is(q, w["side"], w["c"], mid)):
			return ["cover", "cover2"].filter(func(k: String) -> bool: return p.has(k)).map(func(k: String) -> Array: return p[k])
	return []

# The boxes of a wall: [[along, across, height], ...].
static func seen(b: Dictionary, w: Dictionary, cfg: Dictionary) -> Array:
	var ys: Array[float] = [float(w["y"][0]), float(w["y"][1])]
	for o: Dictionary in b["walls"]:
		if o != w and Depot6Works.axis_of(o) == Depot6Works.axis_of(w):
			continue
		for h: Array in covers(b, o, cfg):
			for y: float in [h[2], h[3]]:
				if y > ys[0] + EPS and y < float(w["y"][1]) - EPS and not ys.has(y):
					ys.append(y)
	ys.sort()
	var out := []
	for i in ys.size() - 1:
		var mid := (ys[i] + ys[i + 1]) / 2.0
		var cuts: Array[float] = [float(w["a"][0]), float(w["a"][1])]
		for h: Array in covers(b, w, cfg):
			if mid > h[2] and mid < h[3]:
				for a: float in [h[0], h[1]]:
					if a > float(w["a"][0]) + EPS and a < float(w["a"][1]) - EPS:
						cuts.append(a)
		cuts.sort()
		for k in cuts.size() - 1:
			out.append([_along(b, w, cfg, mid, Vector2(cuts[k], cuts[k + 1])), _across(b, w, cfg, mid, (cuts[k] + cuts[k + 1]) / 2.0), Vector2(ys[i], ys[i + 1])])
	return out

# Is the outside of this wall a baked shape at the height y and the place `a` along it?
static func _shaped(b: Dictionary, w: Dictionary, cfg: Dictionary, y: float, a: float) -> bool:
	if not Depot6Skins.drawn(b["id"], cfg, w["side"], w["c"], Depot6Works._mid(w)):
		return false
	return not covers(b, w, cfg).any(func(h: Array) -> bool: return a > h[0] - EPS and a < h[1] + EPS and y > h[2] and y < h[3])

static func _across(b: Dictionary, w: Dictionary, cfg: Dictionary, y: float, a: float) -> Vector2:
	var c := Depot6Works.faces(w)
	if not _shaped(b, w, cfg, y, a):
		return c
	var depth := float(Depot6Skins.of(b["id"], cfg)["depth"])
	return Vector2(c.x + depth, c.y) if w["side"] in ["W", "S"] else Vector2(c.x, c.y - depth)

# At its own ends a wall stops at the strip of a shaped wall round the corner, or its end would show in the face of the shape.
static func _along(b: Dictionary, w: Dictionary, cfg: Dictionary, y: float, a: Vector2) -> Vector2:
	var both := Depot6Works.axis_of(w) == "x" and _shaped(b, w, cfg, y, (a.x + a.y) / 2.0)
	var pull := float(Depot6Skins.of(b["id"], cfg)["depth"]) if both else float(Depot6Works.data()["wallT"])
	for o: Dictionary in b["walls"]:
		if Depot6Works.axis_of(o) == Depot6Works.axis_of(w) or float(w["c"]) < float(o["a"][0]) - EPS or float(w["c"]) > float(o["a"][1]) + EPS or not _shaped(b, o, cfg, y, float(w["c"])):
			continue
		if absf(float(o["c"]) - a.x) < EPS and absf(float(w["a"][0]) - a.x) < EPS:
			a.x += pull
		elif absf(float(o["c"]) - a.y) < EPS and absf(float(w["a"][1]) - a.y) < EPS:
			a.y -= pull
	return a
