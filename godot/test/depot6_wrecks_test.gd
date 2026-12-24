# The wrecks of the depot 6 wagon graveyard (depot6_wrecks.gd): one per wagon of depot2.json, each one mesh with one or two surfaces, inside its
# triangle budget and inside its collider (the player hides beside them and squeezes between them), all of them different; in the depot they
# stand where depot2.json says and the colliders are still those of graveyard.place.json. Prints DEPOT6 WRECKS OK.
extends SceneTree

const SIDE := 0.15          # m a wreck may stick out of its collider sideways
const TRIS := 4000
const TRIS_LOCO := 7000
const TRIS_STACK := 1200
const RAIL := 0.26
var _bad := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		push_error("wrecks test: " + what)

func _initialize() -> void:
	_run()

func _boxes() -> Array:   # the colliders in the plan of the depot: [Rect2, bottom, top]
	var out := []
	var data := JSON.parse_string(FileAccess.get_file_as_string("res://places/depot6_old/graveyard.place.json")) as Dictionary
	for c: Dictionary in data["colliders"]:
		var m: Array = c["center"]
		var s: Array = c["size"]
		out.append([Rect2(75.0 + float(m[0]) - float(s[0]) / 2.0, 100.0 + float(m[2]) - float(s[2]) / 2.0, s[0], s[2]), float(m[1]) - float(s[1]) / 2.0, float(m[1]) + float(s[1]) / 2.0])
	return out

func _run() -> void:
	var gy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/depot2.json"))["GRAVEYARD"]
	var cfg := Depot6Wrecks.cfg()
	var wagons: Array = gy["wagons"]
	_check(wagons.size() == (cfg["wagons"] as Array).size(), "wrecks.json has not one entry per wagon")
	var boxes := _boxes()
	var seen := {}
	for i in wagons.size():
		var w: Dictionary = wagons[i]
		var o: Dictionary = cfg["wagons"][i]
		_check(w["kind"] == o["kind"], "wagon %d is a %s, its wreck a %s" % [i, w["kind"], o["kind"]])
		var made := Depot6Wrecks.model(i)
		var mesh: ArrayMesh = made["mesh"]
		var box := mesh.get_aabb()
		var name := "wreck %d (%s)" % [i, w["kind"]]
		print("%s: %d triangles, %s" % [name, made["tris"], box])
		_check(mesh.get_surface_count() <= 2, name + ": too many surfaces")
		_check(int(made["tris"]) <= TRIS, name + ": too many triangles")
		var half := 4.4 if w["kind"] == "open" else 5.1
		_check(box.position.z >= -half - 0.001 and box.end.z <= half + 0.001, name + ": longer than its collider")
		_check(maxf(-box.position.x, box.end.x) <= 1.52 + SIDE, name + ": %.2f m wide on one side" % maxf(-box.position.x, box.end.x))
		if o.get("gear", true):
			_check(absf(box.position.y + Depot6RunningGear.FLANGE) < 0.01, name + ": its wheels are not at the rail head")
		var key := hash(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		_check(not seen.has(key), name + ": the same as wreck %s" % seen.get(key, ""))
		seen[key] = i
		if not w.has("ry") or absf(sin(float(w["ry"]))) < 0.05:   # the straight ones have one collider each
			var mine := boxes.filter(func(b: Array) -> bool: return (b[0] as Rect2).get_center().distance_to(Vector2(w["x"], w["z"])) < 0.1)
			_check(mine.size() == 1, name + ": no collider of its own")
			var at := Depot6Wrecks.stand(i, RAIL) * box
			_check((mine[0][0] as Rect2).grow(SIDE + 0.01).encloses(Rect2(at.position.x, at.position.z, at.size.x, at.size.z)), name + ": sticks out of its collider")
	var loco := Depot6Wrecks.loco()
	print("loco: %d triangles, %s" % [loco["tris"], (loco["mesh"] as Mesh).get_aabb()])
	_check(int(loco["tris"]) <= TRIS_LOCO, "the loco has too many triangles")
	_loco(loco["mesh"], gy["loco"], boxes)
	_stacks(gy, cfg["stacks"])
	await _in_the_depot(gy, boxes)
	if _bad == 0:
		print("DEPOT6 WRECKS OK")
	quit(1 if _bad > 0 else 0)

# Every point of the loco lies in one of its colliders (15 cm to spare), but for the open trough of the boiler and what lies on the ground.
func _loco(mesh: Mesh, at: Dictionary, boxes: Array) -> void:
	var mid := (float(at["x0"]) + float(at["x1"])) * 0.5
	var out := 0
	var worst := Vector3.ZERO
	for q: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var y := q.y + RAIL
		if y < 0.95:   # wheels, rods and what lies in the grass: nothing there was solid before either
			continue
		var p := Vector2(mid + q.z, float(at["z"]) - q.x)
		var trough := y < 2.75 and absf(q.x) < 0.9
		if not trough and not boxes.any(func(b: Array) -> bool: return (b[0] as Rect2).grow(SIDE).has_point(p) and y < float(b[2]) + SIDE):
			out += 1
			worst = q
	_check(out == 0, "%d points of the loco stand outside its colliders, one at %s" % [out, worst])

func _stacks(gy: Dictionary, _o: Dictionary) -> void:
	for id: String in ["wheelStacks", "sleeperStacks"]:
		var half := Vector2(1.6, 1.1) if id == "wheelStacks" else Vector2(0.85, 1.4)
		for k in (gy[id] as Array).size():
			var one := {"wheelStacks": [], "sleeperStacks": []}
			one[id] = [[0, 0, 0]]
			var p := Depot6WagonPen.new()
			Depot6WreckStacks.draw(p, one, {"seed": 1301 + k, "taken": [k]}, Vector2.ZERO)
			var box := AABB(p.v[0], Vector3.ZERO)
			for q in p.v:
				box = box.expand(q)
			_check(p.tris() <= TRIS_STACK, "%s %d: %d triangles" % [id, k, p.tris()])
			_check(maxf(-box.position.x, box.end.x) <= half.x + 0.02 and maxf(-box.position.z, box.end.z) <= half.y + 0.02 and box.end.y <= 1.96 and box.position.y > -0.03, "%s %d: %s is bigger than its collider" % [id, k, box])

func _in_the_depot(gy: Dictionary, boxes: Array) -> void:
	root.get_node("Places").set("autostart", false)
	var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var node: Node3D = b.old_models["graveyard"]["node"]
	_check(node.find_children("*", "MeshInstance3D", true, false).size() == (gy["wagons"] as Array).size() + 2, "the graveyard should be one mesh per wagon, the loco and the stacks")
	_check(int(b.old_models["graveyard"]["colliders"]) == boxes.size() and node.find_children("*", "CollisionShape3D", true, false).size() == boxes.size(), "colliders have changed")
	for i in (gy["wagons"] as Array).size():
		var mi := node.get_node("Wreck%d" % i) as MeshInstance3D
		var w: Dictionary = gy["wagons"][i]
		_check(Vector2(mi.global_position.x, mi.global_position.z).distance_to(Vector2(w["x"], w["z"])) < 0.001, "wreck %d is not where depot2.json puts it" % i)
