# Keeps the flat cards of the dark wood (scripts/outdoor/dark_edge.gd) off the ground where you walk and ride (#1189). A card is as wide as a crown is
# high, so one that stands well behind the edge still used to reach metres into the clearing and stood on the road as a black slab.
# Only for a closed edge whose data asks for it (edge.day.close, data/plots/site.json): wall = metres from edge.line to the line where you stop,
# over = how far a card may reach past that line, sight (optional) = nothing single grows higher than the line of sight from the eyes to these lamps, road = a line and the metres kept free on both sides of it, spots = [x, z, radius].
extends RefCounted

const STEP := 0.1
const CELL := 4.0  # metres; for every square of this size the stretches of the edge that lie near it are looked up only once
const FAR := 14.0  # further than this from the edge nobody asks how far (the widest card reaches 11 m)

var _loop: PackedVector2Array  # where you stop
var _over: float
var _road := PackedVector2Array()
var _by := 0.0
var _spots: Array
var _sight: Dictionary
var _near := {}   # square -> the stretches of _loop that may be the nearest one for a spot in it
var _known := {}  # the wood of the night and that of the day ask for most spots twice

func _init(pts: PackedVector2Array, n: Dictionary) -> void:
	_loop = Geometry2D.offset_polygon(pts, -float(n["wall"]), Geometry2D.JOIN_MITER)[0]
	_over = float(n["over"])
	for q: Array in n["road"]["line"]:
		_road.append(Vector2(q[0], q[1]))
	_by = float(n["road"]["by"])
	_spots = n["spots"]
	_sight = n.get("sight", {})

# Metres from q to where it would no longer be allowed; below 0 = not allowed here. So a search may step that far at once (this runs while the place loads).
# deep = so many metres of wood must lie between it and the open ground (the closed black thicket: seen close it is a flat black face).
func slack(q: Vector2, deep := 0.0) -> float:
	var key := Vector3(q.x, q.y, deep)
	if not _known.has(key):
		_known[key] = _slack(q, deep)
	return _known[key]

func _slack(q: Vector2, deep: float) -> float:
	var least := INF
	for i in _road.size() - 1:
		least = minf(least, q.distance_to(Geometry2D.get_closest_point_to_segment(q, _road[i], _road[i + 1])) - _by)
	for s: Array in _spots:
		least = minf(least, q.distance_to(Vector2(s[0], s[1])) - float(s[2]))
	if least < 0.0:
		return least
	var cell := Vector2i((q / CELL).floor())
	if not _near.has(cell):
		_near[cell] = _stretches((Vector2(cell) + Vector2(0.5, 0.5)) * CELL)
	var wall := FAR * FAR
	var ends: PackedVector2Array = _near[cell]
	for i in range(0, ends.size(), 2):
		wall = minf(wall, q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, ends[i], ends[i + 1])))
	wall = sqrt(wall) * (-1.0 if Geometry2D.is_point_in_polygon(q, _loop) else 1.0)
	return minf(least, wall + _over if deep <= 0.0 else wall - deep)

func _stretches(mid: Vector2) -> PackedVector2Array:
	var away := PackedFloat32Array()
	for i in _loop.size():
		away.append(mid.distance_to(Geometry2D.get_closest_point_to_segment(mid, _loop[i], _loop[(i + 1) % _loop.size()])))
	var least := INF
	for m in away:
		least = minf(least, m)
	var out := PackedVector2Array()
	for i in _loop.size():
		if away[i] <= minf(least + CELL * 1.42, FAR + CELL):  # the nearest to any spot in the square is among them
			out.append_array([_loop[i], _loop[(i + 1) % _loop.size()]])
	return out

# How high a plant may be here so that the two lamps in the wood stay in sight from the gateway: below the straight line from the eye to the lamp.
func low(p: Vector2, half: float) -> float:
	if _sight.is_empty():
		return INF
	var eyes: Array = _sight["eyes"]  # [x, x, z, height]
	for l: Array in _sight["lamps"]:  # [x, z, height]
		var k := (p.y - float(eyes[2])) / (float(l[1]) - float(eyes[2]))
		if k > 0.0 and k < 1.0 and p.x + half * 0.8 > lerpf(eyes[0], l[0], k) - 0.12 and p.x - half * 0.8 < lerpf(eyes[1], l[0], k) + 0.12:
			return maxf(lerpf(eyes[3], l[2], k) - 0.14, 0.3)
	return INF

# The nearest place deeper in the wood where the foot of this plant may stand.
func stand(p: Vector2, into: Vector2, deep := 0.0) -> Vector2:
	var t := 0.0
	while t < 12.0:
		var s := slack(p + into * t, deep)
		if s >= 0.0:
			break
		t += maxf(-s, STEP)
	return p + into * t

# How far a card at p may reach against and along d: (left, right), each at most `half`.
func reach(p: Vector2, d: Vector2, half: float, deep := 0.0) -> Vector2:
	var out := Vector2(half, half)
	var here := slack(p, deep)
	if here >= half:
		return out
	for side in 2:
		var way := d * (-1.0 if side == 0 else 1.0)
		var good := 0.0
		var s := maxf(here, STEP)
		while good < half:
			s = minf(s, half)
			var room := slack(p + way * s, deep)
			if room < 0.0:
				out[side] = good
				break
			good = s
			s += maxf(room, STEP)
	return out

# Turns the card the least that lets it keep most of its width; `flat` = the way the edge runs here.
func turned(p: Vector2, d: Vector2, flat: Vector2, half: float, deep := 0.0) -> Vector2:
	var best := d
	var most := -INF
	if slack(p, deep) >= half:
		return d
	for k in 6:
		var way := d.rotated(d.angle_to(flat) * k / 4.0)  # 4 = along the edge, 5 = a little past it
		var r := reach(p, way, half, deep)
		var wide := r.x + r.y - k * 0.06 * half
		if wide > most + 0.01:
			most = wide
			best = way
	return best
