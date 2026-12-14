# Headless test of the depot 6 groves (#490).
#   godot --headless --path godot -s res://test/depot6_trees_test.gd
# Checks: the plan and the generator are deterministic, at least 15 groves, trunks exist, no trunk collider within 3.1 m of a
# track centreline or inside a building rect, tree meshes sit under the trees zone and fade by distance.
# Prints "TREES6 OK" (exit 0) or "TREES6 FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TRACK_CLEAR := 3.1

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _fail(why: String) -> void:
	print("TREES6 FAIL: ", why)
	quit(1)

func _run() -> void:
	var areas := GameData.load_data("depot6/areas")
	var trk := GameData.load_data("depot6/tracks")
	var bld := GameData.load_data("depot6/buildings")
	var env := Depot6TreesEnv.make(areas, trk, bld["ITEMS"], [], Vector2(31.5, 33))
	var g1 := Depot6Trees.plan(areas, trk, env)
	var g2 := Depot6Trees.plan(areas, trk, env)
	if g1.size() != g2.size() or g1 != g2:
		return _fail("plan is not deterministic")
	if g1.size() < 15:
		return _fail("only %d groves" % g1.size())
	var a := Depot6Trees.generate(g1, env)
	var b := Depot6Trees.generate(g2, env)
	if a["trunks"] != b["trunks"] or a["shrubs"] != b["shrubs"]:
		return _fail("generator is not deterministic")
	if (a["trunks"] as Array).size() < 15:
		return _fail("only %d trunks" % (a["trunks"] as Array).size())

	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await physics_frame
	var info: Dictionary = scene.tree_info
	if int(info["trunks"]) != (a["trunks"] as Array).size():
		return _fail("scene has %d trunks, generator %d" % [info["trunks"], (a["trunks"] as Array).size()])
	var zone: Depot6Zone = scene.zones["trees"]
	var segs: Array = []
	for t in trk["TRACKS"]:
		var pts: Array = t["pts"]
		for i in range(1, pts.size()):
			segs.append([pts[i - 1]["x"], pts[i - 1]["z"], pts[i]["x"], pts[i]["z"]])
	var rects: Array = []
	for it in bld["ITEMS"]:
		for p in it.get("parts", [it["rect"]]):
			rects.append(p)
	for bx in zone.boxes:
		var c: Vector3 = bx[0]
		for s in segs:
			if Depot6TreesEnv.dist_seg(c.x, c.z, s[0], s[1], s[2], s[3]) < TRACK_CLEAR:
				return _fail("trunk at (%.1f, %.1f) is within %.1f m of a track" % [c.x, c.z, TRACK_CLEAR])
		for r in rects:
			if c.x > r["x0"] and c.x < r["x1"] and c.z > r["z0"] and c.z < r["z1"]:
				return _fail("trunk at (%.1f, %.1f) is inside building %s" % [c.x, c.z, str(r)])
	var node := scene.get_node("trees")
	var meshes := 0
	for ch in node.get_children():
		if ch is MeshInstance3D:
			meshes += 1
			if (ch as MeshInstance3D).visibility_range_end <= 0.0:
				return _fail("tree mesh has no distance fade")
	if meshes < 3 or meshes != int(info["meshes"]):
		return _fail("tree meshes: %d (info %s)" % [meshes, info["meshes"]])
	print("groves %d, trunks %d, shrubs %d, meshes %d, tris %d" % [info["groves"], info["trunks"], info["shrubs"], info["meshes"], info["tris"]])
	print("TREES6 OK")
	quit(0)
