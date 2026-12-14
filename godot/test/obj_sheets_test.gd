# Hall props atlas (#499): deterministic, regions inside the atlas and apart, every region varied but not noisy.
#   godot --headless --path godot -s res://test/obj_sheets_test.gd
# Prints "OBJ_SHEETS OK" (exit 0) or "OBJ_SHEETS FAIL: <reason>" (exit 1).
extends SceneTree

func _initialize() -> void:
	var fails: Array[String] = []
	var cfg := ObjSheets.config()
	var size := int(cfg["size"])
	var a := ObjSheets.paint(cfg)
	if a.get_data() != ObjSheets.paint(cfg).get_data():
		fails.append("same seed gave different pixels")
	var names: Array = cfg["regions"].keys()
	for want in ["drum_side_a", "drum_side_b", "drum_side_c", "drum_lid", "shelf_upright", "shelf_board_a", "shelf_board_b", "bench_top_a", "bench_top_b", "bench_frame", "wheel_face", "wheel_tread", "bogie_side", "steel_grime", "trestle", "cart_side", "trolley_side", "sandbox_side", "sandbox_top", "jack_body", "compressor_side", "stepladder", "pallet_top", "pallet_side", "steel_plain", "wood_plain"]:
		if not names.has(want):
			fails.append("missing region %s" % want)
	var lo := float(cfg["lumStdMin"])
	var hi := float(cfg["lumStdMax"])
	for i in names.size():
		var r := ObjSheets.rect_of(cfg["regions"][names[i]])
		if r.position.x < 0 or r.position.y < 0 or r.end.x > size or r.end.y > size:
			fails.append("%s outside the atlas" % names[i])
		for j in range(i + 1, names.size()):
			if r.intersects(ObjSheets.rect_of(cfg["regions"][names[j]])):
				fails.append("%s overlaps %s" % [names[i], names[j]])
		var sd := ObjSheets.luminance_std(a.get_region(r))
		if sd < lo or sd > hi:
			fails.append("%s luminance std %.3f outside %.3f..%.3f" % [names[i], sd, lo, hi])
	if not FileAccess.file_exists(ObjSheets.PNG_PATH):
		fails.append("no baked %s (run tools/bake_obj_sheets.gd)" % ObjSheets.PNG_PATH)
	if fails.is_empty():
		print("OBJ_SHEETS OK")
		quit(0)
	else:
		for f in fails:
			print("OBJ_SHEETS FAIL: ", f)
		quit(1)
