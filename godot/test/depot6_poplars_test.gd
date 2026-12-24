# The planted poplars round depot 6 (#1098): the same seed gives the same row, it is loose but still a row, every trunk
# stands clear of tracks, roads, paths, buildings, fences and the old groves, no lights or shadows, and it stays cheap; the sheet holds palette colours only.
#   godot --headless --path godot -s res://test/depot6_poplars_test.gd
# Prints "DEPOT6_POPLARS OK" (exit 0) or "DEPOT6_POPLARS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const MAX_MESHES := 10  # agreed budget for one row
const MAX_TRIS := 40000

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var cfg := GameData.load_data("depot6/poplars")
	for row: Dictionary in cfg["rows"]:
		_row(cfg, row)
	_places(cfg)
	var map := Node3D.new()
	root.add_child(map)
	var node := Depot6Poplars.build(map)
	_check(node.find_children("*", "CollisionObject3D", true, false).is_empty() and node.find_children("*", "Light3D", true, false).is_empty(), "the picture must have no colliders (they go to the trees zone) and no lights")
	var tris := 0
	for mi: MeshInstance3D in node.get_children():
		_check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts a shadow" % mi.name)
		tris += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	print("poplars: %d meshes, %d triangles" % [node.get_child_count(), tris])
	var rows: int = (cfg["rows"] as Array).size()
	_check(node.get_child_count() > 0 and node.get_child_count() <= MAX_MESHES * rows, "%d meshes" % node.get_child_count())
	_check(tris <= MAX_TRIS * rows, "%d triangles" % tris)
	_sheet()
	map.free()
	print("DEPOT6_POPLARS OK" if _fails.is_empty() else "DEPOT6_POPLARS FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

func _row(cfg: Dictionary, row: Dictionary) -> void:
	var trees := Depot6Poplars.plan(cfg, row)
	_check(trees == Depot6Poplars.plan(cfg, row), "%s: the same seed gives another row" % row["id"])
	var other := row.duplicate()
	other["seed"] = int(row["seed"]) + 1
	_check(trees != Depot6Poplars.plan(cfg, other), "%s: the seed changes nothing" % row["id"])
	var kinds := {}
	for t in trees:
		kinds[t["kind"]] = int(kinds.get(t["kind"], 0)) + 1
		var x: bool = row["axis"] == "x"
		var s: float = t["pos"].x if x else t["pos"].y
		var off: float = (t["pos"].y if x else t["pos"].x) - float(row["line"])
		_check(absf(off) <= float(cfg["jitter"]) + 0.0001, "%s: a trunk %.2f m off the line" % [row["id"], off])
		_check(s >= float(row["from"]) - 0.001 and s <= float(row["to"]) + 0.001, "%s: a trunk at %.2f, past the end" % [row["id"], s])
		_check((t["lean"] as Vector2).length() <= tan(deg_to_rad(float(cfg["lean"]))) + 0.0001, "%s: a tree leans too far" % row["id"])
		for g in row["gaps"]:
			_check(s <= float(g[0]) or s >= float(g[1]), "%s: a trunk in the gap at %.2f" % [row["id"], s])
		var tip: float = s + float(t["h"]) * (t["lean"].x if x else t["lean"].y)
		var half: float = float(t["crown"]) * 0.5
		for c in row["clear"]:
			_check(maxf(s, tip) + half <= float(c[0]) + 0.001 or minf(s, tip) - half >= float(c[1]) - 0.001, "%s: the crown at %.2f hangs into the clearing" % [row["id"], s])
	print("%s: %d places, %s" % [row["id"], trees.size(), kinds])
	_check(int(kinds.get("dead", 0)) == int(row["dead"]) and kinds.has("stump") and kinds.has("topped"), "%s: a row without its dead, sawn or topped trees" % row["id"])

# Clear of everything the player walks or drives on, and never inside an old tree; the spacing is uneven on purpose.
func _places(cfg: Dictionary) -> void:
	var areas := GameData.load_data("depot6/areas")
	var trk := GameData.load_data("depot6/tracks")
	var env := Depot6TreesEnv.make(areas, trk, GameData.load_data("depot6/buildings")["ITEMS"], [], Vector2(1e6, 1e6))
	var old: Array = Depot6Trees.generate(Depot6Trees.plan(areas, trk, env), env)["trunks"]
	for row: Dictionary in cfg["rows"]:
		var steps: Array[float] = []
		var last := Vector2.INF
		for t in Depot6Poplars.plan(cfg, row):
			var p: Vector2 = t["pos"]
			env.localise(p.x, p.y, 0.0, false)
			_check(env.open(p.x, p.y), "%s: a trunk in the way at %s" % [row["id"], p])
			_check(p.x > -98.0 and p.x < 98.0 and p.y > -38.0 and p.y < 154.0, "%s: a trunk on the map edge at %s" % [row["id"], p])
			for o: Array in old:
				_check(p.distance_to(Vector2(o[0], o[1])) > 1.0, "%s: a trunk in an old tree at %s" % [row["id"], p])
			for v: Dictionary in areas["VEHICLES"]:
				_check(not _rect(v).grow(1.0).has_point(p), "%s: a trunk in a vehicle at %s" % [row["id"], p])
			if last != Vector2.INF:
				steps.append(p.distance_to(last))
			last = p
		_check(steps.max() - steps.min() > 2.0, "%s: spaced too evenly" % row["id"])

func _rect(v: Dictionary) -> Rect2:
	var q: Dictionary = v.get("rect", v)
	return Rect2(q["x0"], q["z0"], float(q["x1"]) - float(q["x0"]), float(q["z1"]) - float(q["z0"]))

func _sheet() -> void:
	var img := (load(Depot6Poplars.SHEET) as Texture2D).get_image()
	var allowed := {}
	for c in ((Palette.new().get_script() as GDScript).get_script_constant_map() as Dictionary).values():
		if c is Color:
			allowed[(c as Color).to_rgba32()] = true
	_check(img.get_size() == Vector2i(Depot6Poplars.SHEET_PX) and img.has_mipmaps(), "the sheet should be 512 x 1024 with mipmaps")
	var bad := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and not allowed.has(c.to_rgba32()):
				bad[c.to_html()] = true
	_check(bad.is_empty(), "colours outside the palette: %s" % str(bad.keys()))
