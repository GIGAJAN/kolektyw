# Depot 6 roads: rounded bends. areas.json stores roads as straight strips and boxes, so every corner came out square. This finds the corners
# of the finished road network and repaints them in the ground map (asphalt + cinder shoulder): the inside of a bend or a junction is
# filled with a curve, the outside of a bend and the corners of turning places are cut to one. Only paint: the ground stays flat, so
# collisions do not change. Straight road ends (gates, doors, ramps) stay square: the road goes on there. Numbers: ground.json "bend".
class_name Depot6RoadBends
extends RefCounted

const EPS := 0.05
const STEP := 0.25

# All corners to round: [{at, dir, r, fill}]. `dir` points from the corner to the centre of the curve (+-1, +-1).
# fill = true: inner corner, grass becomes road. false: outer corner, road becomes grass.
static func corners(rects: Array, solids: Array, b: Dictionary) -> Array:
	var xs := {}
	var zs := {}
	for r: Rect2 in rects:
		xs[snappedf(r.position.x, 0.001)] = true
		xs[snappedf(r.end.x, 0.001)] = true
		zs[snappedf(r.position.y, 0.001)] = true
		zs[snappedf(r.end.y, 0.001)] = true
	var inner := []
	var outer := []
	for x: float in xs:
		for z: float in zs:
			var c := Vector2(x, z)
			var on := []
			var off := []
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				(on if _road(rects, c + d * EPS) else off).append(d)
			if on.size() == 3:
				inner.append({"at": c, "dir": off[0], "fill": true})
			elif on.size() == 1:
				outer.append({"at": c, "dir": on[0], "fill": false})
	var fills := []
	for k: Dictionary in inner:
		var r := minf(float(b["inner"]), _edge(rects, k, float(b["inner"])))
		while r >= float(b["min"]) and _hits(solids, _box(k["at"], k["dir"], r)):
			r -= STEP
		if r >= float(b["min"]):
			k["r"] = r
			fills.append(k)
	var out := []  # cuts first: a fill next to one must not be cut again
	for k: Dictionary in outer:
		var r := float(b["pad"])
		for i: Dictionary in fills:  # an inner corner straight across the road: a real bend, both curves share one centre
			var v: Vector2 = (i["at"] - k["at"]) * k["dir"]
			if i["dir"] == k["dir"] and minf(v.x, v.y) > 0.0 and maxf(v.x, v.y) <= float(b["roadMax"]):
				r = maxf(r, float(i["r"]) + minf(v.x, v.y))
		var free := _edge(rects, k, maxf(r, float(b["roadMax"]) + STEP))
		if free <= float(b["roadMax"]):
			continue  # the short side of a strip: a road end
		k["r"] = minf(r, free)
		out.append(k)
	return out + fills

# Where two road pieces only touch, both edges crumble and a line of cinder would cross the road: strips [Rect2] of whole asphalt over it.
static func joints(rects: Array, crumble: float) -> Array:
	var out := []
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			var a: Rect2 = rects[i]
			var b: Rect2 = rects[j]
			var lo := a.position.max(b.position)
			var hi := a.end.min(b.end)
			for ax: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:  # ax: along the shared edge
				var across := Vector2(ax.y, ax.x)
				if absf((hi - lo).dot(across)) > 0.001 or (hi - lo).dot(ax) <= 2.0 * crumble:
					continue
				var from := lo
				var to := hi
				if not (_road(rects, lo - ax * EPS + across * EPS) and _road(rects, lo - ax * EPS - across * EPS)):
					from += ax * crumble  # the road ends here: its brim keeps crumbling
				if not (_road(rects, hi + ax * EPS + across * EPS) and _road(rects, hi + ax * EPS - across * EPS)):
					to -= ax * crumble
				out.append(Rect2(from - across * crumble, to - from + across * 2.0 * crumble))
	return out

static func _road(rects: Array, p: Vector2) -> bool:
	return rects.any(func(r: Rect2) -> bool: return r.has_point(p))

static func _box(c: Vector2, d: Vector2, r: float) -> Rect2:
	return Rect2(c, d * r).abs()

static func _hits(solids: Array, box: Rect2) -> bool:
	return solids.any(func(s: Rect2) -> bool: return s.intersects(box))

# How far (up to `most`) both road edges run on straight from the corner.
static func _edge(rects: Array, k: Dictionary, most: float) -> float:
	var c: Vector2 = k["at"]
	var d: Vector2 = k["dir"]
	var t := 0.0
	while t < most:
		var s := t + STEP * 0.5
		for ax: Vector2 in [Vector2(d.x, 0), Vector2(0, d.y)]:
			var side := (d - ax) * EPS
			if _road(rects, c + ax * s + side) == k["fill"] or _road(rects, c + ax * s - side) != k["fill"]:
				return t
		t += STEP
	return most

# Repaints the corners. `asphalt` and `cinder` are map images that already hold the straight pieces; `org` and `res` place their pixels.
static func paint(asphalt: Image, cinder: Image, org: Vector2, res: float, list: Array, road: Dictionary) -> void:
	var crumble := float(road["crumble"])
	var reach := float(road["shoulderMin"]) + float(road["shoulderMax"])  # twice the middle shoulder, as in the straight pieces
	for k: Dictionary in list:
		var r: float = k["r"]
		var fill: bool = k["fill"]
		var at: Vector2 = k["at"]
		var dir: Vector2 = k["dir"]
		var back := crumble if fill else 2.0 * float(road["shoulderMax"])  # the straight edge there has to be repainted as well
		var box := _box(at - dir * back, dir, r + back)
		for y in range(maxi(int(floor((box.position.y - org.y) * res)), 0), mini(int(ceil((box.end.y - org.y) * res)), asphalt.get_height())):
			for x in range(maxi(int(floor((box.position.x - org.x) * res)), 0), mini(int(ceil((box.end.x - org.x) * res)), asphalt.get_width())):
				var q := (Vector2(org.x + (x + 0.5) / res, org.y + (y + 0.5) / res) - at) * dir
				if q.x > r or q.y > r:
					continue
				var inside := q.distance_to(Vector2(r, r)) - r  # metres from the curve into the road
				if not fill:
					inside = -inside
				_mix(asphalt, x, y, clampf(inside / crumble, 0.0, 1.0), fill)
				_mix(cinder, x, y, clampf(1.0 + inside / reach, 0.0, 1.0), fill)

static func _mix(im: Image, x: int, y: int, w: float, fill: bool) -> void:
	var old := im.get_pixel(x, y).r
	var v := maxf(old, w) if fill else minf(old, w)
	if v != old:
		im.set_pixel(x, y, Color(v, v, v))
