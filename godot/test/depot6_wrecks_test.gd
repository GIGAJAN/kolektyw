# The wrecks of the depot 6 wagon graveyard (depot6_wrecks.gd): one per wagon of depot2.json, each one mesh with one or two surfaces, inside its
# triangle budget and inside its collider (the player hides beside them and squeezes between them), all of them different; in the depot they
# stand where depot2.json says and what stops the player is Depot6Wrecks.solids() (walking there: depot6_graveyard_walk_test.gd). Prints DEPOT6 WRECKS OK.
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

# How many points of a mesh between `from` and `to` (m from the ground) stand more than SIDE outside all the solids, and one of them.
func _outside(mesh: Mesh, at: Transform3D, solids: Array, from: float, to: float) -> Array:
	var inv: Array = solids.map(func(s: Dictionary) -> Transform3D: return (s["xf"] as Transform3D).affine_inverse())
	var out := [0, Vector3.ZERO]
	for q: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p := at * q
		if p.y < from or p.y > to:
			continue
		var held := false
		for i in solids.size():
			var size: Vector3 = solids[i]["size"]
			held = held or AABB(size * -0.5, size).grow(SIDE).has_point((inv[i] as Transform3D) * p)
		if not held:
			out = [out[0] + 1, q]
	return out

func _run() -> void:
	var gy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/depot2.json"))["GRAVEYARD"]
	var cfg := Depot6Wrecks.cfg()
	var wagons: Array = gy["wagons"]
	_check(wagons.size() == (cfg["wagons"] as Array).size(), "wrecks.json has not one entry per wagon")
	var solids := Depot6Wrecks.solids()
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
		var free := _outside(mesh, Depot6Wrecks.stand(i, RAIL), solids, 0.95, 1.5 if w["kind"] == "flat" else 1.85)
		_check(free[0] == 0, "%s: %d points at body height stand outside what stops the player, one at %s" % [name, free[0], free[1]])
	var loco := Depot6Wrecks.loco()
	print("loco: %d triangles, %s" % [loco["tris"], (loco["mesh"] as Mesh).get_aabb()])
	_check(int(loco["tris"]) <= TRIS_LOCO, "the loco has too many triangles")
	_loco(loco["mesh"], gy["loco"], solids)
	_stacks(gy, cfg["stacks"])
	await _in_the_depot(gy, solids)
	if _bad == 0:
		print("DEPOT6 WRECKS OK")
	quit(1 if _bad > 0 else 0)

# Every point of the loco lies in its solids (15 cm to spare) up to the height of a man; what lies on the ground was never solid.
func _loco(mesh: Mesh, at: Dictionary, solids: Array) -> void:
	var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3((float(at["x0"]) + float(at["x1"])) * 0.5, RAIL, at["z"]))
	var free := _outside(mesh, xf, solids, 0.95, 1.85)
	_check(free[0] == 0, "%d points of the loco stand outside what stops the player, one at %s" % free)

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

func _in_the_depot(gy: Dictionary, solids: Array) -> void:
	root.get_node("Places").set("autostart", false)
	var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var node: Node3D = b.old_models["graveyard"]["node"]
	_check(node.find_children("*", "MeshInstance3D", true, false).size() == (gy["wagons"] as Array).size() + 2, "the graveyard should be one mesh per wagon, the loco and the stacks")
	_check(int(b.old_models["graveyard"]["colliders"]) == solids.size() and node.find_children("*", "CollisionShape3D", true, false).size() == solids.size(), "colliders have changed")
	for i in (gy["wagons"] as Array).size():
		var mi := node.get_node("Wreck%d" % i) as MeshInstance3D
		var w: Dictionary = gy["wagons"][i]
		_check(Vector2(mi.global_position.x, mi.global_position.z).distance_to(Vector2(w["x"], w["z"])) < 0.001, "wreck %d is not where depot2.json puts it" % i)
