# The tank wagon and the flat wagon of depot 6 (depot6_tank_wagon.gd, depot6_flat_wagon.gd): every variant and every wreck is one mesh with one
# material, inside its loading gauge (the collider and the gaps between wagons count on it) and its triangle budget; on wheels it stands on the
# rail, a wreck has no wheels. Prints TANK FLAT OK.
extends SceneTree

# highest point (m) and triangles of each variant; half width and buffer face of the type
var types := {
	"tank": {"script": Depot6TankWagon, "half": 1.5, "face": 6.0, "top": [4.46, 4.46], "tris": 5500},
	"flat": {"script": Depot6FlatWagon, "half": 1.48, "face": 6.95, "top": [1.80, 2.45, 2.20], "tris": 6000},
}
var _bad := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		push_error("tank flat test: " + what)

func _initialize() -> void:
	for id: String in types:
		var t: Dictionary = types[id]
		var cfg: Dictionary = t["script"].cfg()
		_check((cfg["variants"] as Array).size() == (t["top"] as Array).size(), "%s: a variant without its limits" % id)
		for wreck: bool in [false, true]:
			for i in (cfg["wrecks" if wreck else "variants"] as Array).size():
				var made: Dictionary = t["script"].model(i, wreck)
				var mesh: ArrayMesh = made["mesh"]
				var box := mesh.get_aabb()
				var name := "%s %s%d" % [id, "wreck " if wreck else "", i]
				print("%s: %d triangles, %s" % [name, made["tris"], box])
				_check(mesh.get_surface_count() == 1, name + ": more than one surface")
				_check(int(made["tris"]) <= int(t["tris"]), name + ": too many triangles")
				_check(box.position.z >= -float(t["face"]) - 0.001 and box.end.z <= float(t["face"]) + 0.001, name + ": longer than its buffers")
				if wreck:
					_check(box.position.y > 0.3, name + ": a wreck without bogies still has wheels")
				else:
					_check(maxf(-box.position.x, box.end.x) <= float(t["half"]) + 0.001, name + ": too wide")
					_check(box.end.y <= float(t["top"][i]) and box.end.y > float(t["top"][i]) - 0.15, name + ": wrong height")
					_check(absf(box.position.y + Depot6RunningGear.FLANGE) < 0.01, name + ": the wheels are not on the rail")
				_check(t["script"].model(i, wreck)["mesh"] == mesh, name + ": built twice instead of shared")
	if _bad == 0:
		print("TANK FLAT OK")
	quit(1 if _bad > 0 else 0)
