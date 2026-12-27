# Depot 6, places that melt into each other (#1147): inside ONE rect of the ground map (data/depot6/ground.json "blend": from the tin
# garages over the wagon graveyard to the water works, #1154) nothing ends along a line. Drawn over the finished map, pixel by pixel: the thicket of
# the graveyard comes in by a wandering edge, the dug-over earth of the allotments is left in patches that die out toward it, ballast
# scatters into the grass, footpaths wind. Bigger rect = more of the map; no "blend" in the numbers = the old look.
# wild() is the one answer to "how overgrown is it here": the ground and everything that grows (depot6_wild_plots.gd) ask it.
class_name Depot6GroundBlend
extends RefCounted

const STEP := 0.4  # m between two points of a bent path

static func area(b: Dictionary) -> Rect2:
	var r: Array = b["rect"]
	return Rect2(r[0], r[1], float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))

static func noise(b: Dictionary) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = int(b["seed"])
	n.frequency = 1.0
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	return n

# -1..1; size = metres from hump to hump, layer = which pattern
static func _wave(n: FastNoiseLite, q: Vector2, size: float, layer: float) -> float:
	return clampf(n.get_noise_3d(q.x / size, q.y / size, layer * 17.3) * 1.4, -1.0, 1.0)

# How wild it is at q, 0 (trodden, by the garages) .. 1 (the graveyard).
static func wild(b: Dictionary, n: FastNoiseLite, q: Vector2) -> float:
	var w: Dictionary = b["wild"]
	var push := float(w["wander"]) * (0.7 * _wave(n, q, float(w["big_m"]), 1.0) + 0.3 * _wave(n, q, float(w["small_m"]), 2.0))
	return smoothstep(float(w["from_z"]), float(w["to_z"]), q.y + push) * smoothstep(float(w["from_x"]), float(w["to_x"]), q.x + push * 0.5)

# A path as a smooth curve through its points: [middle, half width, metres from its start].
static func curve(p: Dictionary, b: Dictionary, n: FastNoiseLite) -> Array:
	var pts: Array = (p["pts"] as Array).map(func(a: Array) -> Vector2: return Vector2(a[0], a[1]))
	var out := []
	var walked := 0.0
	var last: Vector2 = pts[0]
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var c: Vector2 = pts[i]
		var before: Vector2 = pts[i - 2] if i > 1 else a * 2.0 - c
		var after: Vector2 = pts[i + 1] if i < pts.size() - 1 else c * 2.0 - a
		var parts := maxi(1, ceili(a.distance_to(c) / STEP))
		for k in range(0 if i == 1 else 1, parts + 1):
			var q := a.cubic_interpolate(c, before, after, float(k) / parts)
			walked += last.distance_to(q)
			last = q
			out.append([q, float(p["w"]) * 0.5 * (1.0 + float(b["path"]["uneven"]) * _wave(n, q, float(b["path"]["uneven_m"]), 5.0)), walked])
	return out

# Metres from q to the edge of the nearest winding path (negative = on it).
static func off_paths(curves: Array, q: Vector2) -> float:
	var best := INF
	for c: Array in curves:
		for s: Array in c:
			best = minf(best, q.distance_to(s[0]) - float(s[1]))
	return best

static func curves(areas: Dictionary, b: Dictionary) -> Array:
	var n := noise(b)
	return (areas["PATHS"] as Array).filter(func(p: Dictionary) -> bool: return p.get("winds", false)).map(func(p: Dictionary) -> Array: return curve(p, b, n))

# p = the painter of the ground map after everything else is on it; beds = [x, z, length, width, degrees] of the sunken beds, earth = the
# same for spots where nothing grows (under the shed).
static func paint(p: Depot6GroundMap.Painter, areas: Dictionary, tracks: Array, g: Dictionary, beds: Array, earth: Array) -> void:
	var b: Dictionary = g["blend"]
	var n := noise(b)
	var r := area(b)
	var im_wild: Image = p.imgs["thicket"]
	var im_dug: Image = p.imgs["allotment"]
	var im_stone: Image = p.imgs["ballast"]
	var im_mud: Image = p.imgs["mud"]
	var im_bare: Image = p.imgs["dirt"]
	var lines := []
	for t: Dictionary in tracks:
		for run: Array in Depot6GroundMap._runs(t["pts"]):
			if r.grow(6.0).intersects(Rect2(run[0], Vector2.ZERO).expand(run[1]).grow(0.1)):
				lines.append(run)
	var dug: Dictionary = b["dug"]
	var st: Dictionary = b["ballast"]
	var join: Dictionary = b["join"]
	var beds_end := -INF  # north of it lies no bed and no bare spot: most of the rect
	for e: Array in beds + earth:
		beds_end = maxf(beds_end, float(e[1]) + float(e[2]) + 2.0)
	var px := p.px(r.position.x, r.position.y, r.end.x, r.end.y)
	for y in range(px.position.y, px.end.y):
		for x in range(px.position.x, px.end.x):
			var q := p.org + (Vector2(x, y) + Vector2(0.5, 0.5)) / p.res
			var w := wild(b, n, q)
			var from_track := INF
			for run: Array in lines:
				from_track = minf(from_track, Geometry2D.get_closest_point_to_segment(q, run[0], run[1]).distance_to(q))
			if from_track < float(st["none"]) + float(st["wander"]):  # stones: whole beside the bed, then fewer and fewer
				var at := from_track + float(st["wander"]) * (0.65 * _wave(n, q, float(st["wander_m"]), 3.0) + 0.35 * _wave(n, q, float(st["wander_m"]) * 0.3, 9.0))
				var s := 1.0 - smoothstep(float(st["full"]), float(st["none"]), at) if from_track > float(st["full"]) else 1.0
				im_stone.set_pixel(x, y, Color(s, s, s))
				w *= smoothstep(float(st["full"]), float(st["none"]), from_track)
			# clearings in the thicket, so it is not one green field
			var t := w * lerpf(1.0, 0.2, smoothstep(float(b["wild"]["clearing"]), 0.9, _wave(n, q, float(b["wild"]["clearing_m"]), 6.0)))
			var north := r.end.y - q.y
			if north < float(join["m"]) + float(join["wander"]):
				t = lerpf(t, w, 1.0 - smoothstep(0.0, float(join["m"]), north + float(join["wander"]) * _wave(n, q, 4.0, 13.0) * smoothstep(0.0, 2.0, north)))
			im_wild.set_pixel(x, y, Color(t, t, t))
			if q.x < float(dug["to_x"]) and q.y < float(dug["to_z"]) + 2.0:
				var d := (1.0 - w) * smoothstep(float(dug["cut"]) - 0.25, float(dug["cut"]) + 0.25, _wave(n, q, float(dug["size_m"]), 4.0)) * smoothstep(float(b["wild"]["from_x"]), float(b["wild"]["to_x"]), q.x) * (1.0 - smoothstep(float(dug["to_z"]), float(dug["to_z"]) + 2.0, q.y))
				im_dug.set_pixel(x, y, Color(d, d, d))
			if q.y > beds_end:
				continue
			for e: Array in earth:
				var l := (q - Vector2(e[0], e[1])).rotated(deg_to_rad(e[4]))
				var bare := clampf(1.0 - maxf(absf(l.x) - float(e[2]) * 0.5, absf(l.y) - float(e[3]) * 0.5) / 0.9 + 0.3 * _wave(n, q, 1.1, 10.0), 0.0, 1.0)
				if bare > im_bare.get_pixel(x, y).r:
					im_bare.set_pixel(x, y, Color(bare, bare, bare))
			for bed: Array in beds:
				var l := (q - Vector2(bed[0], bed[1])).rotated(deg_to_rad(bed[4]))
				var out := maxf(absf(l.x) - float(bed[2]) * 0.5, absf(l.y) - float(bed[3]) * 0.5) + 0.16 * _wave(n, q, 0.9, 8.0)
				var m := clampf(1.0 - (out + 0.15) / 0.5, 0.0, 1.0) * (1.0 - 0.45 * w)  # swallowed toward the graveyard
				if m > im_mud.get_pixel(x, y).r:
					im_mud.set_pixel(x, y, Color(m, m, m))
	for pa: Dictionary in areas["PATHS"]:
		if pa.get("winds", false):
			_path(p, curve(pa, b, n), g, b, n, float(pa.get("weight", 1.0)))

# Trodden earth, whole where feet fall; in places the middle has grown over again (weight under 0.9 = the shader lets dead grass through).
static func _path(p: Depot6GroundMap.Painter, c: Array, g: Dictionary, b: Dictionary, n: FastNoiseLite, weight: float) -> void:
	var im: Image = p.imgs["dirt"]
	var spill := float(b["path"]["spill"])
	for i in range(1, c.size()):
		var a: Vector2 = c[i - 1][0]
		var e: Vector2 = c[i][0]
		var hw := float(c[i][1])
		var full := float(b["path"]["inner"]) * weight
		var grown := smoothstep(0.0, 0.5, _wave(n, Vector2(float(c[i][2]), 0.0), float(b["path"]["grown_m"]), 7.0 + weight)) * float(b["path"]["grown"])
		var reach := hw + spill
		var box := p.px(minf(a.x, e.x) - reach, minf(a.y, e.y) - reach, maxf(a.x, e.x) + reach, maxf(a.y, e.y) + reach)
		for y in range(maxi(box.position.y, 0), mini(box.end.y, im.get_height())):
			for x in range(maxi(box.position.x, 0), mini(box.end.x, im.get_width())):
				var q := p.org + (Vector2(x, y) + Vector2(0.5, 0.5)) / p.res
				var d := Geometry2D.get_closest_point_to_segment(q, a, e).distance_to(q)
				if d >= reach:
					continue
				var w := full * (1.0 - clampf((d - hw) / spill, 0.0, 1.0)) * (1.0 - grown * (1.0 - smoothstep(0.1, hw * 0.75, d)))
				if w > im.get_pixel(x, y).r:
					im.set_pixel(x, y, Color(w, w, w))
