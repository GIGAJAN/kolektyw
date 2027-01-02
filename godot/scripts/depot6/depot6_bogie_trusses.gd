# The steel roof trusses of the bogie hall (#1277): a straight bottom chord, a top chord bent along the arch, posts and diagonals between
# them, a plate at every joint. Only to look at, nothing here has a collider. Drawn into the zone's merged props, so they cost no mesh of their own.
# Places, sizes and the damage: data/depot6/bogie_inside.json "trusses".
class_name Depot6BogieTrusses
extends RefCounted

const CHORD := "prop:beam"
const BAR := "prop:steel"
const PLATE := "prop:metal_rust"
# The torch hardly reaches 7-9 m and the night light not at all, so the faces seen from below are drawn unshaded and very dim:
# without them the roof is a black patch (#1277 audit). Nothing is lit by them, and no guard counts them.
const FAINT := "CINDER@glow"
const FAINTER := "MORTAR_DARK@glow"

var _zone: Depot6Zone
var _lo := Vector3.INF
var _hi := -Vector3.INF

# Returns what every truss takes up, an AABB each.
static func build(zone: Depot6Zone, t: Dictionary) -> Array[AABB]:
	var out: Array[AABB] = []
	for i in (t["z"] as Array).size():
		var one := Depot6BogieTrusses.new()
		one._zone = zone
		one._truss(t, i)
		out.append(AABB(one._lo, one._hi - one._lo))
	var p: Dictionary = t["purlins"]
	var roof := Depot6BogieTrusses.new()
	roof._zone = zone
	for x: float in p["x"]:
		var y := roof_y(x) - 0.04
		var z0 := float(p["z"][0])
		var z1 := float(p["z"][1])
		roof._quad(Vector3(x - 0.05, y, z0), Vector3(x + 0.05, y, z0), Vector3(x + 0.05, y, z1), Vector3(x - 0.05, y, z1), Vector3.DOWN, FAINTER)
		for e: float in [-0.05, 0.05]:
			roof._quad(Vector3(x + e, y, z0), Vector3(x + e, y + 0.035, z0), Vector3(x + e, y + 0.035, z1), Vector3(x + e, y, z1), Vector3(signf(e), 0, 0), FAINTER)
	return out

# The under side of the roof at x: the same flat pieces as Depot6WorksRoofs draws, or the top chord would poke through between two corners.
static func roof_y(x: float) -> float:
	var d := Depot6Works.data()
	var hall: Dictionary = (d["BUILDINGS"] as Array).filter(func(b: Dictionary) -> bool: return b["id"] == "halaWoz")[0]
	var r: Dictionary = hall["roofs"][0]
	var q: Array = r["rect"]
	var top := float(r["top"]) - float(d["roofT"])
	var wide := (float(q[1]) - float(q[0])) / Depot6WorksRoofs.ARCH_N
	var a := float(q[0]) + floorf((x - float(q[0])) / wide) * wide
	return lerpf(Depot6WorksRoofs.arch_y(a, q[0], q[1], r["y"], top), Depot6WorksRoofs.arch_y(a + wide, q[0], q[1], r["y"], top), (x - a) / wide)

func _truss(t: Dictionary, which: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(t["seed"]) + which
	var z := float(t["z"][which])
	var n := int(t["panels"])
	var x0 := float(t["x"][0])
	var x1 := float(t["x"][1])
	var deep := float(t["chord"])
	var half := float(t["flange"]) / 2.0
	var bar := float(t["bar"])
	var low: Array[Vector2] = []
	var high: Array[Vector2] = []
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		low.append(Vector2(x, float(t["y"]) + rng.randf() * float(t["uneven"])))  # never straight to the millimetre
		high.append(Vector2(x, roof_y(x) - float(t["gap"])))
	for i in n:  # chords: a flat flange and a web on it, like two angles riveted back to back
		_bar(low[i], low[i + 1], 0.0, 0.025, z - half, z + half, CHORD)
		_bar(low[i], low[i + 1], 0.025, deep, z - 0.02, z + 0.02, CHORD)
		_bar(high[i], high[i + 1], -0.025, 0.0, z - half, z + half, CHORD)
		_bar(high[i], high[i + 1], -deep, -0.025, z - 0.02, z + 0.02, CHORD)
	var lost: Array = (t["lost"] as Array).filter(func(l: Array) -> bool: return int(l[0]) == which).map(func(l: Array) -> int: return int(l[1]))
	var bent: Array = (t["bent"] as Array).filter(func(l: Array) -> bool: return int(l[0]) == which)
	for i in n + 1:
		var foot := low[i] + Vector2(0, 0.025)
		var head := high[i] - Vector2(0, 0.025)
		_bar(foot, head, -bar / 2.0, bar / 2.0, z + 0.02, z + 0.06, BAR)
		if i < n and not i in lost:  # diagonals fall towards the middle, so each half mirrors the other
			var a := high[i] if i < n / 2 else low[i]
			var b := low[i + 1] if i < n / 2 else high[i + 1]
			a.y += -deep * 0.5 if i < n / 2 else deep * 0.5
			b.y += deep * 0.5 if i < n / 2 else -deep * 0.5
			var mid := (a + b) / 2.0
			for l: Array in bent:
				if int(l[1]) == i:
					mid += (b - a).orthogonal().normalized() * float(l[2])
			_bar(a, mid, -bar / 2.0, bar / 2.0, z - 0.06, z - 0.02, BAR)
			_bar(mid, b, -bar / 2.0, bar / 2.0, z - 0.06, z - 0.02, BAR)
		for s: float in [1.0, -1.0]:  # the plates, no two cut alike
			var at := low[i] if s > 0.0 else high[i]
			var w := rng.randf_range(0.13, 0.19)
			var tall := minf(rng.randf_range(0.2, 0.27), (high[i].y - low[i].y) * 0.5)
			var l := maxf(at.x - w, x0)
			var r := minf(at.x + w, x1)
			_plate(PackedVector2Array([Vector2(l, at.y + s * 0.03), Vector2(r, at.y + s * 0.03), Vector2(r, at.y + s * tall * 0.55), Vector2(lerpf(at.x, r, 0.45), at.y + s * tall), Vector2(lerpf(at.x, l, 0.45), at.y + s * tall), Vector2(l, at.y + s * tall * 0.55)]), z)
	for s: Array in [[x0, 0.025], [x1, -0.025]]:  # the plate on the wall it hangs on
		var q := Vector2(float(s[0]), float(t["y"]))
		_bar(q, Vector2(q.x, roof_y(q.x) - float(t["gap"])), minf(0.0, -float(s[1])), maxf(0.0, -float(s[1])), z - 0.17, z + 0.17, PLATE)

# A bar from a to b in the plane of the truss, from c0 to c1 beside that line (+ = to its left), z0..z1 thick. Its ends are inside the joints.
func _bar(a: Vector2, b: Vector2, c0: float, c1: float, z0: float, z1: float, colour: String) -> void:
	var face := FAINTER if colour == BAR else colour
	var under := FAINT if colour == CHORD else colour
	var side := Vector2(-(b - a).y, (b - a).x).normalized()
	var p := [a + side * c0, b + side * c0, b + side * c1, a + side * c1]
	_quad(_at(p[0], z0), _at(p[1], z0), _at(p[2], z0), _at(p[3], z0), Vector3.FORWARD, face)
	_quad(_at(p[0], z1), _at(p[1], z1), _at(p[2], z1), _at(p[3], z1), Vector3.BACK, face)
	_quad(_at(p[0], z0), _at(p[1], z0), _at(p[1], z1), _at(p[0], z1), Vector3(-side.x, -side.y, 0), under if side.y > 0.0 else colour)
	_quad(_at(p[3], z0), _at(p[2], z0), _at(p[2], z1), _at(p[3], z1), Vector3(side.x, side.y, 0), under if side.y < 0.0 else colour)

# A joint plate on both sides of the truss; its rim is a few millimetres, nobody sees it from the floor.
func _plate(p: PackedVector2Array, z: float) -> void:
	for s: float in [-1.0, 1.0]:
		var c := z + s * 0.065
		_quad(_at(p[0], c), _at(p[1], c), _at(p[2], c), _at(p[5], c), Vector3(0, 0, s), PLATE)
		_quad(_at(p[5], c), _at(p[2], c), _at(p[3], c), _at(p[4], c), Vector3(0, 0, s), PLATE)

static func _at(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, colour: String) -> void:
	_lo = _lo.min(a).min(b).min(c).min(d)
	_hi = _hi.max(a).max(b).max(c).max(d)
	_zone.merge.quad(a, b, c, d, n, colour)
