# Depot 6 facade (#477): outer walls get plinth/window/lintel pieces and the collider count stays what the walls need.
#   godot --headless --path godot -s res://test/depot6_facade_test.gd
# Prints "DEPOT6FACADE OK" (exit 0) or "DEPOT6FACADE FAIL: <reason>" (exit 1).
extends SceneTree

func _initialize() -> void:
	_run()

func _run() -> void:
	var fails: Array[String] = []
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var recs := Depot6Facade.records
	if recs.is_empty():
		fails.append("no facade records")
	var hw := recs.filter(func(r): return r["id"] == "halaWag")
	var tall_windows := 0
	for r in hw:
		tall_windows += (r["windows"] as Array).size()
		if not r.has("plinthH"):
			fails.append("halaWag segment without plinth")
	if tall_windows == 0:
		fails.append("halaWag has no windows")
	if not recs.filter(func(r): return r["id"] == "odlewnia").is_empty():
		fails.append("foundry should not get the generic facade")
	if not recs.filter(func(r): return r["id"].begins_with("g1_") and not (r["windows"] as Array).is_empty()).is_empty():
		fails.append("rust garages must have no windows")
	for r in recs:
		for w in r["windows"]:
			# Hand-placed rows (#618, shells.json windowRows: one small window per floor) keep the sill rule but not the hall size.
			var rows: bool = ((preload("res://scripts/game_data.gd").load_data("depot6/shells") as Dictionary).get("windowRows", {}) as Dictionary).has(String(r["id"]))
			# The low walls' small steel window ("low") has the size and sill of shells.json facade lowW / lowY0 / lowY1.
			if w.has("low"):
				var F: Dictionary = (preload("res://scripts/game_data.gd").load_data("depot6/shells") as Dictionary)["facade"]
				if r["h"] >= float(F["tallMinH"]) or absf(w["a1"] - w["a0"] - float(F["lowW"])) > 0.001 or absf(w["y0"] - float(F["lowY0"])) > 0.001 or absf(w["y1"] - float(F["lowY1"])) > 0.001:
					fails.append("small steel window of the wrong size or on a tall wall in %s" % r["id"])
			elif w["kind"] == "steel" and (w["y0"] < 1.2 - 0.001 or (not rows and ((w["a1"] - w["a0"]) < 3.5 or (w["y1"] - w["y0"]) < 2.0))):
				fails.append("steel window too low or small in %s" % r["id"])  # #579: sill never below 1.2 m
			if w["kind"] == "flat" and r["h"] >= 6.0 and (r["color"] == "brick" or r["color"] == "silicate") and not ["zaplecze", "przybudowka", "socjal"].has(r["id"]):
				fails.append("tall brick window left as a flat sticker in %s" % r["id"])
			if w["a0"] < r["a0"] or w["a1"] > r["a1"]:
				fails.append("window outside its wall in %s" % r["id"])
			for o in r["openings"]:
				if w["a1"] > o["a"] and w["a0"] < o["b"]:
					fails.append("window over an opening in %s" % r["id"])
	if fails.is_empty():
		print("DEPOT6FACADE OK")
		quit(0)
	else:
		print("DEPOT6FACADE FAIL: ", "; ".join(fails.slice(0, 5)))
		quit(1)
