# The first trees of the wood along edge.more (#1189), which you ride past at arm's length: round trunk and boughs all the way up into the crown, laid
# along the trunk and the boughs of the picture on the cards (forest_sheet_near.png). Each ends as a point among the needles or twigs and grows as dark
# as the picture on the way, so nothing shows where the round wood stops. Switched on by edge.more.wood.close.limbs; dark_edge.gd does the rest.
extends RefCounted

const Growth := preload("res://scripts/outdoor/wood_growth.gd")

# For each of the five trees. All numbers are shares of the tree's height, read off the picture: across from its middle, up, half as thick as it is.
# trunk; boughs (on both cards); second = the crossed card begins there, join = there its trunk runs through the round one.
const TREES := [
	{"second": 0.62, "join": 0.66, "boughs": [], "trunk": [[-0.012, 0.06, 0.030], [-0.021, 0.16, 0.028], [-0.028, 0.28, 0.026], [-0.031, 0.38, 0.024], [-0.035, 0.47, 0.021],
		[-0.043, 0.54, 0.020], [-0.062, 0.60, 0.019], [-0.070, 0.65, 0.018], [-0.078, 0.73, 0.014], [-0.084, 0.83, 0.008], [-0.088, 0.95, 0.001]]},
	{"second": 0.43, "join": 0.46, "boughs": [], "trunk": [[-0.003, 0.05, 0.034], [0.015, 0.13, 0.032], [0.006, 0.20, 0.030], [0.006, 0.25, 0.029], [0.018, 0.30, 0.027],
		[0.034, 0.37, 0.025], [0.037, 0.44, 0.023], [0.040, 0.50, 0.020], [0.032, 0.60, 0.016], [0.028, 0.72, 0.011], [0.026, 0.84, 0.006], [0.025, 0.96, 0.001]]},
	{"second": 0.30, "join": 0.45, "boughs": [], "trunk": [[0.009, 0.05, 0.034], [-0.001, 0.12, 0.033], [0.005, 0.21, 0.031], [0.0, 0.30, 0.029], [-0.015, 0.37, 0.026],
		[-0.012, 0.44, 0.024], [-0.028, 0.52, 0.023], [-0.030, 0.62, 0.021], [-0.034, 0.68, 0.016], [-0.04, 0.745, 0.002]]},
	{"second": 0.10, "join": 0.10, "trunk": [[0.030, 0.04, 0.030], [0.026, 0.085, 0.026], [0.024, 0.12, 0.014]], "boughs": [
		[[0.018, 0.08, 0.016], [-0.013, 0.12, 0.013], [-0.078, 0.19, 0.010], [-0.16, 0.245, 0.007], [-0.25, 0.28, 0.002]],
		[[-0.07, 0.18, 0.009], [-0.082, 0.24, 0.007], [-0.088, 0.31, 0.002]],
		[[0.03, 0.10, 0.012], [0.020, 0.16, 0.010], [0.028, 0.20, 0.008], [0.055, 0.25, 0.006], [0.072, 0.31, 0.002]],
		[[0.032, 0.08, 0.016], [0.052, 0.12, 0.014], [0.122, 0.22, 0.011], [0.177, 0.27, 0.008], [0.27, 0.31, 0.002]]]},
	{"second": 0.20, "join": 0.22, "trunk": [[0.014, 0.06, 0.037], [0.002, 0.13, 0.034], [-0.011, 0.21, 0.030], [-0.018, 0.26, 0.026]], "boughs": [
		[[-0.018, 0.23, 0.026], [-0.045, 0.27, 0.023], [-0.064, 0.305, 0.019], [-0.107, 0.36, 0.016], [-0.120, 0.395, 0.015], [-0.166, 0.42, 0.012], [-0.228, 0.485, 0.011], [-0.30, 0.545, 0.008], [-0.37, 0.60, 0.002]],
		[[-0.117, 0.38, 0.015], [-0.110, 0.45, 0.013], [-0.104, 0.50, 0.009], [-0.094, 0.56, 0.002]],
		[[-0.012, 0.23, 0.026], [0.0, 0.27, 0.023], [0.010, 0.31, 0.020], [0.028, 0.37, 0.019], [0.033, 0.43, 0.018], [0.024, 0.48, 0.014], [0.0, 0.54, 0.012], [-0.003, 0.60, 0.002]],
		[[0.032, 0.42, 0.016], [0.065, 0.46, 0.010], [0.102, 0.51, 0.009], [0.133, 0.58, 0.002]],
		[[0.028, 0.39, 0.014], [-0.002, 0.42, 0.012], [-0.028, 0.48, 0.011], [-0.045, 0.56, 0.002]]]},
]
const FOOT := 0.028  # as DarkEdge.STEM_THICK: thicker than the picture at the ground, where you stand before it

# Where the crossed card stands, so that both pictures show one trunk. way, across = the two cards' directions, side = the height, below 0 when mirrored.
static func second(tile: int, p: Vector2, way: Vector2, across: Vector2, side: float) -> Vector2:
	var t: Array = TREES[tile]["trunk"]
	var x := 0.0
	for i in t.size() - 1:
		if float(t[i][1]) <= float(TREES[tile]["join"]):
			x = lerpf(t[i][0], t[i + 1][0], clampf(inverse_lerp(t[i][1], t[i + 1][1], TREES[tile]["join"]), 0.0, 1.0))
	return p + (way - across) * side * x

# reach = how far this card may stand out to both sides of p (dark_edge_clear.gd); the round wood keeps to it too. first = with the trunk.
static func grow(st: Growth, tile: int, p: Vector2, way: Vector2, side: float, reach: Vector2, c: Color, first: bool, rng: RandomNumberGenerator) -> void:
	var h := absf(side)
	if first:
		var pts := [Vector3(p.x, -0.1, p.y), Vector3(p.x, 0.3, p.y)]
		var r := [h * FOOT * 1.35, h * FOOT * 1.1]
		for q: Array in TREES[tile]["trunk"]:
			var x := clampf(float(q[0]) * side, minf(float(q[2]) * h - reach.x, 0.0), maxf(reach.y - float(q[2]) * h, 0.0))
			pts.append(Vector3(p.x + way.x * x, float(q[1]) * h - 0.05, p.y + way.y * x))
			r.append(float(q[2]) * h)
		_tube(st, pts, r, 6, c, rng)
	for b: Array in TREES[tile]["boughs"]:
		var pts := []
		var r := []
		for q: Array in b:
			var x := float(q[0]) * side
			var out := x > reach.y - float(q[2]) * h or x < float(q[2]) * h - reach.x
			if out:  # the picture is torn off here too: a broken bough, pointed
				if r.size() > 1:
					r[-1] = 0.002 * h
				break
			pts.append(Vector3(p.x + way.x * x, float(q[1]) * h - 0.05, p.y + way.y * x))
			r.append(float(q[2]) * h)
		if pts.size() > 1:
			_tube(st, pts, r, 4, c, rng)

# Round wood through these points, bark in metres (UV2.x = 2 in forest_wall.gdshader). The bark is paler than the trunks of the picture, so the tone
# sinks towards the thin end.
static func _tube(st: Growth, pts: Array, r: Array, sides: int, c: Color, rng: RandomNumberGenerator) -> void:
	var u0 := rng.randf() * 4.0
	var v0 := rng.randf() * 8.0
	var turn := rng.randf() * TAU
	for i in pts.size() - 1:
		for k in sides:
			for e: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var at: Vector3 = pts[i + e.y]
				var n := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (k + e.x) / sides)
				var tone := c
				tone.r = c.r * clampf(float(r[i + e.y]) / float(r[0]) * 1.3, 0.25, 1.0)
				st.set_color(tone)
				st.set_normal(n)
				st.set_uv(Vector2(u0 + (k + e.x) * TAU * float(r[0]) / sides, v0 - at.y))
				st.put(at + n * float(r[i + e.y]))
