# The old boiler in the grass of depot 6's overgrown yard (#1275): the drawn shell fills the numbers its colliders are made from, and no
# blade stands in the boiler, before its open end, in the wall or on the slabs; the same grass every time.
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
	var g: Dictionary = GameData.load_data("depot6/overgrown_yard")["grass"]
	var one := Depot6OvergrownYard.grow(g, works)
	var v: PackedVector3Array = (one["cards"] as Depot6Trees.Batch).v
	_check(v == (Depot6OvergrownYard.grow(g, works)["cards"] as Depot6Trees.Batch).v, "the grass is not the same every time")
	_check(int(one["plants"]) > 300, "hardly any grass: %d" % one["plants"])
	for p in v:
		_check(p.x < -14.0, "grass in the boiler works' wall")
		_check(not (p.z > b["z"][0] and p.z < b["z"][1] and Vector2(p.x - float(b["x"]), p.y - float(b["y"])).length() < r), "grass in the boiler")
		_check(not (p.z > b["z"][1] and absf(p.x - float(b["x"])) < 0.85), "grass before the open end")
	print("grass: %d plants, %d triangles" % [one["plants"], v.size() / 3])
	for f in _fails:
		print("DEPOT6 OVERGROWN YARD FAIL: %s" % f)
	if _fails.is_empty():
		print("DEPOT6 OVERGROWN YARD OK")
	quit(0 if _fails.is_empty() else 1)
