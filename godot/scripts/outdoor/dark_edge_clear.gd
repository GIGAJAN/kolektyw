# Keeps the flat cards of the dark wood (scripts/outdoor/dark_edge.gd) off the ground where you walk and ride (#1189). A card is as wide as a crown is
# high, so one that stands well behind the edge still used to reach metres into the clearing and stood on the road as a black slab.
# Only for a closed edge whose data asks for it (edge.day.close, data/plots/site.json): wall = metres from edge.line to the line where you stop,
# over = how far a card may reach past that line, road = a line and the metres kept free on both sides of it, spots = [x, z, radius].
extends RefCounted

const STEP := 0.1

var _loop: PackedVector2Array  # where you stop
var _over: float
var _road := PackedVector2Array()
var _by := 0.0
var _spots: Array

func _init(line: Array, n: Dictionary) -> void:
	var pts := PackedVector2Array()
	for i in line.size() - 1:
		pts.append(Vector2(line[i][0], line[i][1]))
	_loop = Geometry2D.offset_polygon(pts, -float(n["wall"]), Geometry2D.JOIN_MITER)[0]
	_over = float(n["over"])
	for q: Array in n["road"]["line"]:
		_road.append(Vector2(q[0], q[1]))
	_by = float(n["road"]["by"])
	_spots = n["spots"]

# deep = so many metres of wood must lie between it and the open ground (the closed black thicket: seen close it is a flat black face).
func open_to(q: Vector2, deep := 0.0) -> bool:
	for i in _road.size() - 1:
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, _road[i], _road[i + 1])) < _by:
			return false
	for s: Array in _spots:
		if q.distance_to(Vector2(s[0], s[1])) < float(s[2]):
			return false
	if deep > 0.0:
		return not Geometry2D.is_point_in_polygon(q, _loop) and _to_wall(q) > deep
	return not Geometry2D.is_point_in_polygon(q, _loop) or _to_wall(q) < _over

func _to_wall(q: Vector2) -> float:
	var d := INF
	for i in _loop.size():
		d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, _loop[i], _loop[(i + 1) % _loop.size()])))
	return d

# The nearest place deeper in the wood where the foot of this plant may stand.
func stand(p: Vector2, into: Vector2, deep := 0.0) -> Vector2:
	for i in 120:
		var q := p + into * (i * STEP)
		if open_to(q, deep):
			return q
	return p + into * 12.0

# How far a card at p may reach against and along d: (left, right), each at most `half`.
func reach(p: Vector2, d: Vector2, half: float, deep := 0.0) -> Vector2:
	var out := Vector2(half, half)
	for side in 2:
		var s := STEP
		while s < half + STEP:
			if not open_to(p + d * minf(s, half) * (-1.0 if side == 0 else 1.0), deep):
				out[side] = s - STEP
				break
			s += STEP
	return out

# Turns the card the least that lets it keep most of its width; `flat` = the way the edge runs here.
func turned(p: Vector2, d: Vector2, flat: Vector2, half: float, deep := 0.0) -> Vector2:
	var best := d
	var most := -INF
	for k in 6:
		var way := d.rotated(d.angle_to(flat) * k / 4.0)  # 4 = along the edge, 5 = a little past it
		var r := reach(p, way, half, deep)
		var wide := r.x + r.y - k * 0.06 * half
		if wide > most + 0.01:
			most = wide
			best = way
	return best
