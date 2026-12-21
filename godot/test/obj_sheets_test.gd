# Hall props (#499, whole-object since #616): every part is valid data, the material is the procedural prop shader with NO texture,
# and every routed prop kind carries face data the shader can draw from (part index, face size, UV 0..1, not mirrored / upside down).
#   godot --headless --path godot -s res://test/obj_sheets_test.gd
# Prints "OBJ_SHEETS OK" (exit 0) or "OBJ_SHEETS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var fails: Array[String] = []
	var cfg := ObjSheets.config()
	var names := ObjSheets.part_names(cfg)
	if names.size() > ObjSheets.MAX_PARTS:
		fails.append("%d parts, the shader takes %d" % [names.size(), ObjSheets.MAX_PARTS])
	var pal: Dictionary = (load("res://scripts/palette.gd") as Script).get_script_constant_map()
	for n in names:
		var e: Dictionary = cfg["parts"][n]
		if not ObjSheets.DRAWS.has(String(e["draw"])):
			fails.append("part %s: unknown draw %s" % [n, e["draw"]])
		if not ObjSheets.MATS.has(String(e.get("mat", "paint"))):
			fails.append("part %s: unknown mat %s" % [n, e.get("mat")])
		for c in e["colours"]:
			if not pal.has(c):
				fails.append("part %s: %s is not a palette colour" % [n, c])
	for c in cfg["wearColours"].values():
		if not pal.has(c):
			fails.append("wear colour %s is not in the palette" % c)
	for kind in cfg["hallProps"]["kinds"]:
		for key in cfg["hallProps"]["kinds"][kind]:
			if not names.has(cfg["hallProps"]["kinds"][kind][key]):
				fails.append("hallProps %s.%s -> missing part" % [kind, key])
	var m := ObjSheets.material()
	if not m.shader.resource_path.ends_with("prop_wear.gdshader"):
		fails.append("prop material uses %s" % m.shader.resource_path)
	for u in RenderingServer.get_shader_parameter_list(m.shader.get_rid()):
		if int(u["type"]) == TYPE_OBJECT and m.get_shader_parameter(u["name"]) != null:
			fails.append("prop material samples a texture: %s (#616: no image)" % u["name"])
	if FileAccess.file_exists("res://materials/obj/hall_props.png"):
		fails.append("the old atlas hall_props.png is back")
	_check_props(names.size(), fails)
	if fails.is_empty():
		print("OBJ_SHEETS OK")
		quit(0)
	else:
		for f in fails:
			print("OBJ_SHEETS FAIL: ", f)
		quit(1)

# Every routed kind, long axis x and z.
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

func _check_props(nparts: int, fails: Array[String]) -> void:
	var defs: Dictionary = GameData.load_data("depot6/interiors")["defs"]
	var b := _obj_bucket(_build(defs))
	if b.is_empty():
		fails.append("props built no obj bucket")
		return
	var v: PackedVector3Array = b["v"]
	var n: PackedVector3Array = b["n"]
	var uv: PackedVector2Array = b["uv"]
	var pf: PackedFloat32Array = b["pf"]
	if uv.size() != v.size() or pf.size() != v.size() * 4:
		fails.append("uv / face data count does not match %d vertices" % v.size())
		return
	var bad := 0
	var used := {}
	for i in v.size():
		var t := uv[i]
		if t.x < -1e-4 or t.x > 1.0001 or t.y < -1e-4 or t.y > 1.0001:
			bad += 1
		var id := pf[i * 4]
		used[int(id)] = true
		if id < 0.0 or id >= nparts or absf(id - roundf(id)) > 1e-4 or pf[i * 4 + 1] <= 0.0 or pf[i * 4 + 2] <= 0.0:
			bad += 1
	if bad > 0:
		fails.append("%d vertices with UV outside 0..1 or bad part data" % bad)
	if used.size() < 15:
		fails.append("only %d different parts used by the props" % used.size())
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
	if b2["v"] != v or b2["uv"] != uv or b2["n"] != n or b2["pf"] != pf:
		fails.append("same props built twice gave different arrays")
