# Hall props atlas (#499): deterministic, regions inside the atlas and apart, every region varied but not noisy.
#   godot --headless --path godot -s res://test/obj_sheets_test.gd
# Prints "OBJ_SHEETS OK" (exit 0) or "OBJ_SHEETS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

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
	_check_props(cfg, size, fails)
	if fails.is_empty():
		print("OBJ_SHEETS OK")
		quit(0)
	else:
		for f in fails:
			print("OBJ_SHEETS FAIL: ", f)
		quit(1)

# Props built with atlas UVs (#499), every routed kind, long axis x and z.
func _build(defs: Dictionary) -> Depot6Merge:
	var zone := Depot6Zone.new("obj_test", {"colors": {}}, 0.0)
	var i := 0
	for k in ["drum", "bench", "shelf", "wheelset", "bogie", "jack", "trestle", "sandbox", "trolley", "compressor", "cart", "stepladder", "pallet"]:
		for ax in ["x", "z"]:
			Depot6HallParts.make(zone, {"k": k, "x": 3.0 + i * 5.0, "z": 7.0 + i * 2.0, "ax": ax}, defs, 0.0)
			i += 1
	return zone.merge

func _obj_bucket(m: Depot6Merge) -> Dictionary:
	for key in m._b:
		if String(m._b[key]["colour"]).begins_with("obj:"):
			return m._b[key]
	return {}

func _check_props(cfg: Dictionary, size: int, fails: Array[String]) -> void:
	var defs: Dictionary = GameData.load_data("depot6/interiors")["defs"]
	var b := _obj_bucket(_build(defs))
	if b.is_empty():
		fails.append("props built no obj bucket")
		return
	var v: PackedVector3Array = b["v"]
	var n: PackedVector3Array = b["n"]
	var uv: PackedVector2Array = b["uv"]
	if uv.size() != v.size():
		fails.append("uv count %d != vertex count %d" % [uv.size(), v.size()])
		return
	var rects: Array[Rect2] = []
	for name in cfg["regions"]:
		rects.append(Rect2(ObjSheets.rect_of(cfg["regions"][name])))
	var bad_in := 0
	for t in uv:
		var px := t * float(size)
		var ok := false
		for r in rects:
			if r.grow(1e-3).has_point(px):
				ok = true
				break
		if not ok:
			bad_in += 1
	if bad_in > 0:
		fails.append("%d UVs outside every region" % bad_in)
	var bad_up := 0
	var bad_mirror := 0
	for tri in v.size() / 3:
		var o := tri * 3
		if absf(n[o].y) > 0.01:
			continue
		var r := Vector2(n[o].z, -n[o].x)  # viewer's right on this face
		for i in 3:
			for j in range(i + 1, 3):
				var dy := v[o + i].y - v[o + j].y
				if absf(dy) > 1e-5 and (dy > 0.0) != (uv[o + i].y < uv[o + j].y):
					bad_up += 1
				var dr := Vector2(v[o + i].x - v[o + j].x, v[o + i].z - v[o + j].z).dot(r)
				var du := uv[o + i].x - uv[o + j].x
				if absf(dr) > 1e-5 and absf(du) > 1e-9 and (dr > 0.0) != (du > 0.0):
					bad_mirror += 1
	if bad_up > 0:
		fails.append("%d side-face vertex pairs upside down" % bad_up)
	if bad_mirror > 0:
		fails.append("%d side-face vertex pairs mirrored" % bad_mirror)
	var b2 := _obj_bucket(_build(defs))
	if b2["v"] != v or b2["uv"] != uv or b2["n"] != n:
		fails.append("same props built twice gave different arrays")
