# Depot 6 sawtooth skylights (#578): the roof is a thin shell with open north glazing; the glass is its own mesh that casts no shadow.
#   godot --headless --path godot -s res://test/depot6_skylights_test.gd
# Prints "DEPOT6_SKYLIGHTS OK" (exit 0) or "DEPOT6_SKYLIGHTS FAIL: <reason>" (exit 1).
extends SceneTree

func _initialize() -> void:
	var fails: Array[String] = []
	var cfg: Dictionary = (Depot6Roofs.GameData.load_data("depot6/shells") as Dictionary).duplicate(true)
	cfg["saw"]["sheetShare"] = 0.0  # sheet patches are roof-coloured on purpose: leave them out of the open-face check
	var zone := Depot6Zone.new("t", cfg, 0.0)
	var r := {"id": "t", "item": {}, "h": 10.0, "T": 0.4, "x0": 0.0, "x1": 12.0, "z0": 0.0, "z1": 12.0}
	Depot6Roofs._saw(zone, r, "roof:tar", cfg)
	if zone.custom_meshes.size() != 1:
		fails.append("expected 1 glass mesh, got %d" % zone.custom_meshes.size())
	else:
		var cm: Dictionary = zone.custom_meshes[0]
		if cm.get("shadow", true):
			fails.append("glass must not cast shadows")
		if int(cm["tris"]) < 20:
			fails.append("glass has too few triangles: %s" % cm["tris"])
		var m := (cm["mesh"] as ArrayMesh).surface_get_material(0) as ShaderMaterial  # glass_proc (#616): alpha blend, cull_disabled in render_mode
		if m == null or m.shader == null or not m.shader.code.contains("blend_mix") or not m.shader.code.contains("cull_disabled"):
			fails.append("glass material must be transparent and double sided")
	# open face: no tar-coloured vertex at a glazing line between h+0.7 and h+2.2
	var bad := 0
	for key in zone.merge._b:
		var b: Dictionary = zone.merge._b[key]
		if not String(b["colour"]).begins_with("roof:tar"):
			continue
		for p in (b["v"] as PackedVector3Array):
			for zb in [6.0, 12.0]:
				if absf(p.z - zb) < 0.05 and p.y > 10.7 and p.y < 12.2:
					bad += 1
	if bad > 0:
		fails.append("%d roof vertices close the glazing" % bad)
	if fails.is_empty():
		print("DEPOT6_SKYLIGHTS OK")
		quit(0)
	else:
		print("DEPOT6_SKYLIGHTS FAIL: " + "; ".join(fails))
		quit(1)
