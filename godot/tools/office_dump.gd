# Dumps the office (biuro) plan data to a JSON file for godot/tools/office_plan.py (a top-down plan PNG per floor, #618).
#   godot --headless --path godot -s res://tools/office_dump.gd -- out.json
extends SceneTree

func _rect(a: AABB) -> Array:
	return [a.position.x, a.position.x + a.size.x, a.position.z, a.position.z + a.size.z, a.position.y, a.position.y + a.size.y]

func _initialize() -> void:
	var out_path := String(OS.get_cmdline_user_args()[0])
	var b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	for i in 3:
		await physics_frame
	var off: Dictionary = b.office
	var d := {"shell": [], "partitions": [], "solids": [], "faces": [], "props": [], "rooms": off["rooms"], "doorGaps": []}
	for r in Depot6Facade.records:
		if str(r["id"]).begins_with("biuro"):
			d["shell"].append({"id": r["id"], "axis": r["axis"], "c": r["c"], "side": r["side"], "a0": r["a0"], "a1": r["a1"], "h": r["h"], "ops": r["openings"], "wins": r["windows"]})
	for p in off["partitions"]:
		d["partitions"].append({"id": p["id"], "floor": p["floor"], "axis": p["axis"], "rect": _rect(p["aabb"]), "gaps": p["gaps"]})
	for s in off["solids"]:
		d["solids"].append({"id": s["id"], "rect": _rect(s["aabb"])})
	for f in off["faces"]:
		d["faces"].append({"id": f["id"], "axis": f["axis"], "c": f["c"], "side": f["side"], "a0": f["a0"], "a1": f["a1"], "y": f["y"], "top": f["top"], "open": f["open"], "zone": f["zone"]})
	for p in off["prop_list"]:
		var r: Rect2 = p["rect"]
		d["props"].append({"room": p["room"], "floor": p["floor"], "kind": p["kind"], "rect": [r.position.x, r.end.x, r.position.y, r.end.y]})
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	quit(0)
