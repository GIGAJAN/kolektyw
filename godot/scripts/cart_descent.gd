# The pushed cart rolls DOWN a low ledge (#1234): off a pallet, a kerb, a platform edge up to CART.maxDropM (13 cm) high.
# Up nothing changes: scrap_cart.gd asks here only about a pose its own rule (no step above maxStepM anywhere under the
# cart) has refused, and the answer is yes only when the move is a pure way down:
#   1. all the floor under the cart is within maxDropM (so no second stair below the first);
#   2. the axle does not rise more than it may anyway, and drops at most maxDropM;
#   3. wherever two neighbouring floor points differ by more than a step, the higher one is the floor the wheels stand
#      on, or it was that high under the same point a moment ago (the ledge is left behind, never driven onto);
#   4. going straight on, the cart comes to stand with all of it on one floor (_level) within LOOK_M, every
#      pose on the way passing 1-3. So it never noses out over stairs or a drop it cannot finish, and never onto a tread.
# Nothing it decides by is remembered between ticks: a cart left half way down (let go, or unhitched from the bike astride an edge)
# goes on down the same way. First try, reverted, and why: issue #1234. Test: test/cart_ledge_test.gd.
extends RefCounted

const TOL := 0.005        # metres: a ledge of exactly maxDropM still counts
const BOX_LIFT := 0.006   # metres the box's bottom is raised on the way down: at 13 cm it only touches the edge it leaves
const LOOK_STEP := 0.11   # metres between two poses of the look ahead: half the spacing of the floor points
const LOOK_M := 2.4       # metres looked ahead: enough to get all of the cart over an edge met at up to about 55 degrees
const NEAR_Z := 0.22      # metres: the spacing of the floor points along the cart; "the same floor" is judged at this one

# The axle's height at the refused pose `at`, `yaw` if it is a step of the way down; null if not.
# `dist`: the metres this move rolls (+ nose first, - handle first, 0 a turn on the spot).
static func ground(cart: CharacterBody3D, body: CharacterBody3D, at: Vector3, yaw: float, dist: float) -> Variant:
	var cfg: Dictionary = cart.get("cfg")
	if float(cfg.get("maxDropM", 0.0)) <= float(cfg["maxStepM"]):
		return null   # also on the bike's hook, where the step is the bike's own
	var was: Variant = cart.call("_heights", body, cart.global_position, cart.rotation.y)
	var now: Variant = cart.call("_heights", body, at, yaw)
	if was == null or now == null:
		return null
	var y: Variant = _step(cart, was, cart.global_position.y, now, absf(dist))
	if y == null:
		return null
	var to := Vector3(at.x, y, at.z)
	if not bool(cart.call("_clear", body, to, yaw, BOX_LIFT)):
		return null
	if _on_known_way(cart, to, yaw, dist):
		return y
	for way: float in ([signf(dist)] if dist != 0.0 else [1.0, -1.0]):
		var end: Variant = _lands(cart, body, now, to, yaw, way)
		if end != null:
			_known = {"cart": cart.get_instance_id(), "from": cart.global_position, "to": end, "yaw": yaw}
			return y
	return null

# The straight way down found last (per game one cart is pushed at a time). It saves the look ahead (about a
# millisecond) on every tick of rolling on along it; each tick's own pose is still checked as always.
static var _known := {}

static func _on_known_way(cart: CharacterBody3D, at: Vector3, yaw: float, dist: float) -> bool:
	if dist == 0.0 or _known.get("cart", 0) != cart.get_instance_id() or absf(angle_difference(yaw, float(_known["yaw"]))) > 0.00001:
		return false
	var a: Vector3 = _known["from"]
	var b: Vector3 = _known["to"]
	var line := Vector2(b.x - a.x, b.z - a.z)
	var p := Vector2(at.x - a.x, at.z - a.z)
	var along := p.dot(line) / maxf(line.length_squared(), 0.000001)
	# On the line, between its ends, and still going towards the far one.
	return along >= 0.0 and along <= 1.0 and absf(p.cross(line)) / maxf(line.length(), 0.001) < 0.002 \
		and signf(dist) == signf(line.dot(-Vector2(Basis(Vector3.UP, yaw).z.x, Basis(Vector3.UP, yaw).z.z)))

# One move from the heights `was` (axle at `y_was`) to `now`, `travel` metres on: the new axle height, or null when
# something under the cart would be driven onto.
static func _step(cart: CharacterBody3D, was: Array, y_was: float, now: Array, travel: float) -> Variant:
	var cfg: Dictionary = cart.get("cfg")
	var step := float(cfg["maxStepM"])
	var drop := float(cfg["maxDropM"])
	var slope := tan(deg_to_rad(float(cfg["maxSlopeDeg"])))
	var xs: Array = cart.get("SAMPLE_X")
	var zs: Array = cart.get("SAMPLE_Z")
	var axle_row := int(cart.get("AXLE_ROW"))
	var lo := INF
	var hi := -INF
	for row: Array in now:
		for v: float in row:
			lo = minf(lo, v)
			hi = maxf(hi, v)
	var y: float = now[axle_row][1]
	if hi - lo > drop + TOL or y - y_was > step + slope * 0.1 or y_was - y > drop + TOL:
		return null
	var on_level := {}   # the floor the wheels stand on; worked out only when a point has risen (_wheel_floor)
	for i in zs.size():
		for j in xs.size():
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var n := Vector2i(i, j) + d
				if n.x >= zs.size() or n.y >= xs.size():
					continue
				var apart: float = (zs[n.x] - zs[i]) if d.x == 1 else (xs[n.y] - xs[j])
				if absf(now[i][j] - now[n.x][n.y]) <= step + slope * apart:
					continue
				var high := Vector2i(i, j) if now[i][j] > now[n.x][n.y] else n
				if now[high.x][high.y] <= was[high.x][high.y] + TOL + slope * travel:
					continue
				if on_level.is_empty():
					on_level = _wheel_floor(now, Vector2i(axle_row, 1), step + slope * NEAR_Z)
				if not on_level.has(high):
					return null
	return y

# The points on the floor the wheels stand on: reached from the axle over neighbours that differ by `same` at most.
static func _wheel_floor(now: Array, axle: Vector2i, same: float) -> Dictionary:
	var on_level := {axle: true}
	var todo: Array[Vector2i] = [axle]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if n.x < 0 or n.y < 0 or n.x >= now.size() or n.y >= (now[0] as Array).size() or on_level.has(n):
				continue
			if absf(now[n.x][n.y] - now[c.x][c.y]) <= same:
				on_level[n] = true
				todo.append(n)
	return on_level

# Rolling straight on from `at` (heights `h`), `way` +1 nose first / -1 handle first: where the cart comes to stand
# with all of it on one floor, box free, every pose until then a step of the way down; null if it does not.
# The poses are LOOK_STEP apart; what is thinner than that is felt by the leading row, every centimetre (_lead_free;
# going straight, all the rows run on its three lines).
static func _lands(cart: CharacterBody3D, body: CharacterBody3D, h: Array, at: Vector3, yaw: float, way: float) -> Variant:
	var along := -Basis(Vector3.UP, yaw).z * way * LOOK_STEP
	for i in int(LOOK_M / LOOK_STEP):
		var next := at + along
		var hn: Variant = cart.call("_heights", body, next, yaw)
		if hn == null or not bool(cart.call("_lead_free", body, at, next, yaw, way * LOOK_STEP)):
			return null
		var flat: Variant = cart.call("_flat", hn, at.y)
		if flat != null and _level(cart, hn) and bool(cart.call("_clear", body, Vector3(next.x, flat, next.z), yaw)):
			return Vector3(next.x, flat, next.z)
		var y: Variant = _step(cart, h, at.y, hn, LOOK_STEP)
		if y == null:
			return null
		next.y = y
		if not bool(cart.call("_clear", body, next, yaw, BOX_LIFT)):
			return null
		h = hn
		at = next
	return null

# All of the cart on one floor: no two neighbouring points a step apart. (The ordinary rule's slack for a slope lets a
# ledge of 8 cm pass between two points, so by it alone a cart astride such a ledge would count as down.)
static func _level(cart: CharacterBody3D, h: Array) -> bool:
	var step := float((cart.get("cfg") as Dictionary)["maxStepM"]) + TOL
	for i in h.size():
		for j in (h[i] as Array).size():
			if (i > 0 and absf(h[i][j] - h[i - 1][j]) > step) or (j > 0 and absf(h[i][j] - h[i][j - 1]) > step):
				return false
	return true
