# Depot 6's overgrown yard (#1275): the boiler, the table and the benches are drawn as big as the boxes you bump into; no blade stands in the
# boiler, before its open end, in a wall, on a slab, at the foot of the ladder or under the table; slabs are low and have no collider; the
# trees keep off the walls and the boiler; one lamp, by the side door. The same yard every time.
#   godot --headless --path godot -s res://test/depot6_overgrown_yard_test.gd
# Prints "DEPOT6 OVERGROWN YARD OK" (exit 0) or "DEPOT6 OVERGROWN YARD FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok and not why in _fails:
		_fails.append(why)

func _initialize() -> void:
	var works := Depot6Works.data()
	var b: Dictionary = works["BOILER"]
	var r := float(b["r"])
	var half := (float(b["z"][1]) - float(b["z"][0])) / 2.0
	var wide := 0.0
	var box := AABB()
	for m: Dictionary in Depot6Shapes._load("yardgrown")["boiler"]:
		box = m["bounds"]
		for p: Vector3 in m["pos"]:
			if p.y > 0.3:  # over the earth banked against it
				wide = maxf(wide, absf(p.x))
	print("shell: %.2f m to the side (r %.2f), z %.2f .. %.2f, top %.2f" % [wide, r, box.position.z, box.end.z, box.end.y])
	_check(absf(wide - r) < 0.03, "the shell is not as wide as its colliders")
	_check(absf(box.position.z + half) < 0.15 and absf(box.end.z - half) < 0.1, "the shell is not as long as its colliders")
	var d: Dictionary = GameData.load_data("depot6/overgrown_yard")
	var g: Dictionary = d["grass"]
	var one := Depot6OvergrownYard.grow(g, works)
	var v := _all(one)
	_check(v == _all(Depot6OvergrownYard.grow(g, works)), "the grass is not the same every time")
	_check(int(one["plants"]) > 1500, "hardly any grass: %d" % one["plants"])
	var slabs := Depot6WorksYard.path(works["YARD_PATH"])
	for p in v:
		_check(p.x < -14.0 and p.x > -24.0, "grass in a wall")
		_check(not (p.z > b["z"][0] and p.z < b["z"][1] and Vector2(p.x - float(b["x"]), p.y - float(b["y"])).length() < r), "grass in the boiler")
		_check(not (p.z > b["z"][1] and p.z < 94.2 and absf(p.x - float(b["x"])) < 0.85), "grass before the open end")
		_check(not (p.x > -21.0 and p.x < -20.0 and p.z > 84.8 and p.z < 86.4), "grass at the foot of the ladder")
		_check(not (p.x < -21.95 and p.z > 96.6 and p.z < 98.2), "grass under the table or a bench")
		_check(not Depot6OvergrownYard.on_slab(slabs, works["YARD_PATH"]["size"], Vector2(p.x, p.z)), "grass on a slab")
	print("grass: %d plants, %d triangles; %d slabs" % [one["plants"], v.size() / 3, slabs.size()])
	_solid(d, works)
	_slabs(d, works)
	_trees(d, b)
	_lamp()
	for f in _fails:
		print("DEPOT6 OVERGROWN YARD FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 OVERGROWN YARD OK")
	quit(0 if _fails.is_empty() else 1)

func _all(grown: Dictionary) -> PackedVector3Array:
	var v := PackedVector3Array()
	for c: Depot6Trees.Batch in grown["cells"]:
		v.append_array(c.v)
	return v

# The boxes agreed for #1275 (a guard walks past at x -21.5), one per trunk and nothing else; the drawn table fills them.
func _solid(d: Dictionary, works: Dictionary) -> void:
	var z := Depot6Zone.new("yard", GameData.load_data("depot6/shells"), 50.0)
	Depot6OvergrownYard.build(z, works)
	var got: Array = []
	for c: Array in z.boxes:
		got.append(AABB((c[0] as Vector3) - (c[1] as Vector3) / 2.0, c[1]))
	var want := [AABB(Vector3(-23.1, 0, 96.6), Vector3(0.7, 0.75, 1.6)), AABB(Vector3(-23.52, 0, 96.7), Vector3(0.25, 0.45, 1.4)), AABB(Vector3(-22.2, 0, 96.7), Vector3(0.25, 0.45, 1.4))]
	for w: AABB in want:
		_check(got.any(func(q: AABB) -> bool: return q.is_equal_approx(w)), "no collider %s" % w)
	_check(got.size() == want.size() + (d["trees"] as Array).size(), "%d colliders in the yard" % got.size())
	var box: AABB = Depot6Shapes._load("yardthings")["table"][0]["bounds"]
	box.position += Vector3(-22.75, 0, 97.4)
	_check(box.position.x > -23.57 and box.position.x < -23.47 and box.end.x < -21.9 and box.end.x > -22.0, "the benches are not where their colliders are: %s" % box)
	_check(box.position.z > 96.55 and box.end.z < 98.25 and box.end.z > 98.1, "the table is not as long as its collider: %s" % box)

func _slabs(d: Dictionary, works: Dictionary) -> void:
	var size: Array = works["YARD_PATH"]["size"]
	for i in int(d["slabs"]["looks"]):
		var box: AABB = Depot6Shapes._load("yardthings")["slab%d" % i][0]["bounds"]
		_check(box.end.y < 0.11 and box.end.y > 0.05, "slab %d stands %.3f m high" % [i, box.end.y])
		_check(absf(box.size.x - float(size[0])) < 0.06 and absf(box.size.z - float(size[1])) < 0.06, "slab %d is not the size of the path's slabs" % i)

func _trees(d: Dictionary, b: Dictionary) -> void:
	_check((d["trees"] as Array).size() <= 3, "more than five trees with the two old ones")
	for t: Dictionary in d["trees"]:
		var one := Depot6Trees.Batch.new()
		Depot6OvergrownYard._tree(one, t)
		for p in one.v:
			_check(p.x > -23.9 and p.x < -14.1, "the tree at %s grows into a wall" % [t["at"]])
			_check(p.z > 84.9 or p.z < 83.5, "the tree at %s grows into the gangway" % [t["at"]])
		_check(not (float(t["at"][1]) > float(b["z"][0]) and float(t["at"][1]) < 95.0 and absf(float(t["at"][0]) - float(b["x"])) < 1.5), "a tree at the boiler")

func _lamp() -> void:
	var at: Array = GameData.load_data("depot6/lamps")["lamps"].filter(func(l: Dictionary) -> bool: return l["id"] == "kotlarnia" and l["side"] == "W")
	_check(at.size() == 1 and absf(float(at[0]["at"]) - 94.75) < 1.5 and not at[0].get("flicker", false), "not one lamp by the side door")
