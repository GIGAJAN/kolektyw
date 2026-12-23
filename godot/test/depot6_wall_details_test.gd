# Depot 6 wall details (#477 stage B): downpipes on the wagon hall, gate leaves beside (never over) openings, few signs.
#   godot --headless --path godot -s res://test/depot6_wall_details_test.gd
# Prints "DEPOT6WALLDETAILS OK" (exit 0) or "DEPOT6WALLDETAILS FAIL: <reason>" (exit 1).
extends SceneTree

func _initialize() -> void:
	_run()

func _run() -> void:
	var fails: Array[String] = []
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var st: Dictionary = Depot6WallDetails.stats
	print("stats ", st)
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/depot6/shells.json"))
	if int(st["pipes"]) < 10:
		fails.append("too few downpipes (%d)" % st["pipes"])
	if int(st["leaves"]) < 1:
		fails.append("no gate leaves")
	if int(st["signs"]) > int(cfg["wallDetails"]["sign"]["max"]):
		fails.append("too many signs")
	if int(st["signs"]) < 1:
		fails.append("no signs")
	var labels := root.find_children("*", "Label3D", true, false).filter(func(l): return not (l as Label3D).text.begins_with("ВЛ") and String((l as Node).name) != "CrateSign" and (l as Label3D).text != "BIURO ZAKŁADU")  # not the office name board (depot6_office_shell.gd), the VL10 plates (#494) or the guards' crate (#241)
	if labels.size() != int(st["signs"]):
		fails.append("Label3D count %d != signs %d" % [labels.size(), st["signs"]])
	var hw := Depot6Facade.records.filter(func(r): return r["id"] == "halaWag")
	if hw.is_empty():
		fails.append("no halaWag records")
	var leaf_col := {}  # one gate-leaf colour per building (#492c)
	for l in Depot6WallDetails.leaves:
		if leaf_col.has(l["id"]) and leaf_col[l["id"]] != l["col"]:
			fails.append("gate leaves of %s differ in colour" % l["id"])
		leaf_col[l["id"]] = l["col"]
		for r in Depot6Facade.records:
			if r["id"] != l["id"]:
				continue
			for o in r["openings"]:
				if l["a1"] > o["a"] and l["a0"] < o["b"]:
					fails.append("gate leaf over an opening in %s" % l["id"])
	if not Depot6Facade.records.filter(func(r): return r["id"] == "odlewnia").is_empty():
		fails.append("foundry must not get wall details")
	if fails.is_empty():
		print("DEPOT6WALLDETAILS OK")
		quit(0)
	else:
		print("DEPOT6WALLDETAILS FAIL: ", "; ".join(fails.slice(0, 5)))
		quit(1)
