# The warehouse's courtyard wall (works building sklad2, #1272) is a baked shape with two lower wings standing against it ("cover" and "cover2" in
# shells.json "skins"): behind the wings the whole wall is still drawn and no point of the shape pokes into them, everywhere else only the inner
# strip; the walls round the corner make room for the shape over the wings' roofs only. No scene, just the data. Prints DEPOT6 MAGAZYN OK.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
var _fails: Array[String] = []

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)

func _initialize() -> void:
	var cfg: Dictionary = GameData.load_data("depot6/shells")
	var b: Dictionary = (Depot6Works.data()["BUILDINGS"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == "sklad2")[0]
	var wall := func(side: String, c: float, a0: float) -> Dictionary:
		return (b["walls"] as Array).filter(func(w: Dictionary) -> bool: return w["side"] == side and is_equal_approx(w["c"], c) and is_equal_approx(w["a"][0], a0))[0]
	var east: Dictionary = wall.call("E", -78.0, 109.0)
	var covers := Depot6Magazyn.covers(b, east, cfg)
	_check(covers.size() == 2, "%d wings against the wall, want 2" % covers.size())
	var depth := float(Depot6Skins.of("sklad2", cfg)["depth"])
	var boxes := Depot6Works._seen(b, east, cfg)
	var n := 0
	for i in 88:
		for j in 48:
			var a := 109.125 + 0.25 * i
			var y := 0.125 + 0.25 * j
			var at := boxes.filter(func(q: Array) -> bool: return q[0].x < a and q[0].y > a and q[2].x < y and q[2].y > y)
			var wing := (a < 115.0 or a > 125.0) and y < 8.0
			n += 1
			_check(at.size() == 1, "%d boxes at %.2f, %.2f" % [at.size(), a, y])
			if at.size() == 1:
				_check(is_equal_approx(at[0][1].y, -78.0 if wing else -78.0 - depth), "the wall at %.2f, %.2f ends at %.2f" % [a, y, at[0][1].y])
	for q: Array in [["S", 109.0, -96.0], ["N", 131.0, -96.0]]:
		var w: Dictionary = wall.call(q[0], q[1], q[2])
		for m: Array in Depot6Works._seen(b, w, cfg):
			_check(is_equal_approx(m[0].y, -78.0 if m[2].y <= 8.0 else -78.0 - float(Depot6Works.data()["wallT"])), "%s: ends at %.2f at %s m" % [q[0], m[0].y, m[2]])
	for q: Array in [["S", 109.0], ["N", 115.0], ["S", 125.0], ["N", 131.0]]:
		for m: Array in Depot6Works._seen(b, wall.call(q[0], q[1], -78.0), cfg):
			_check(is_equal_approx(m[0].x, -78.0), "the wing's %s wall on %.0f leaves a gap at the warehouse" % q)
	var inside := 0
	var pts := _points()
	for v: Vector3 in pts:   # u = metres from the wall's left end, seen from outside = 131 - z
		var z := 120.0 - v.x
		inside += int((z < 114.99 or z > 125.01) and v.y + 6.0 < 7.99)
	_check(pts.size() > 1000 and inside == 0, "%d of %d points of the shape are inside a wing" % [inside, pts.size()])
	print("sklad2: %d spots of the wall, %d points of the shape" % [n, pts.size()])
	for f in _fails.slice(0, 12):
		print("DEPOT6 MAGAZYN FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 MAGAZYN OK")
	quit(0 if _fails.is_empty() else 1)

func _points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for l: Dictionary in Depot6Shapes._load("works_sklad2_e")["wall"]:
		out.append_array(l["pos"])
	return out
