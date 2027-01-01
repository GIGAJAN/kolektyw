# All metal of depot 6 wears photos (#896): nothing is left in the old drawn steel, rust or grating tiles; every walkway with railings and
# every flight of steel stairs has pipe railings; the pipes are drawn along the same solid boxes that were there before them.
#   godot --headless --path godot -s res://test/depot6_metal_photo_test.gd
# Prints "DEPOT6_METAL_PHOTO OK" (exit 0) or "DEPOT6_METAL_PHOTO FAIL: ..." (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const OLD := ["js_steel_dark", "js_rust", "js_loco_green", "grating_deck", "sheet_galvanized"]
# first node of the path -> why it may still wear one of them
const ALLOWED := {
	"Old_magazyn": "old exported model: its own look (Depot6OldSkin, depot6_old_photo_test)",
	"Old_dworzec": "the same", "Old_wieza": "the same", "Old_budka": "the same", "Old_nastawnia": "the same",
	"Doors": "handles and hinges of scripts/swing_door.gd, shared with the other places",
	"WorksLocked": "the same handles and hinges, on the shut doors of the new works buildings (#1163)",
	"UnderLocked": "the same, on the shut doors of the office cellar (#1164)",
}
# The solid boxes of the railings as they were with the sheet parapets (main, before #896). The pipes must not change them.
# Two less since the new office (#740): 11.2 m on each upper floor stood right against its west wall, across the new corridor window.
# Less the landing at +10 that the roof ladder replaced (7 boxes, 8 m).
# And 3 boxes, 11.6 m more round the cellar stairs of the annex (#945: 5.1 + 5.1 + 1.4).
# Plus the two landings under the open skylights (#612): three sides each (9.2 m), less the 2 m gap each opens in its crane walkway.
# Less 0.55 m: 11 railing ends now stop 5 cm inside an outer wall, with their deck (Depot6Levels.off_facade).
# And 3 boxes, 9.2 m round the cellar stairs of the old heat node (#1103).
# And 3 boxes, 1.5 m at the well end of the three half landings of the office stairs (#1164).
# The pipe walkways between the works buildings (#1165): 41 boxes, 115.05 m more than the old heat pipe deck had.
# The bogie hall's four walkways gave way to the one deck of its standing crane (#1177): 18 boxes, 37.4 m fewer.
const RAIL_BOXES := 205
const RAIL_METRES := 1322.75

var _fails: Array[String] = []

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _run() -> void:
	var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await process_frame
	_materials(b)
	var solids := _solids(b)
	var rails := solids.filter(func(x: Array) -> bool: return absf(x[1].y - 1.0) < 1e-3 and minf(x[1].x, x[1].z) < 0.0501 and x[2] == 0.0 and x[3] == 0.0)
	var metres := 0.0
	for r: Array in rails:
		metres += maxf(r[1].x, r[1].z)
	_check(rails.size() == RAIL_BOXES and absf(metres - RAIL_METRES) < 0.01, "%d solid railings, %.2f m long (want %d, %.2f m)" % [rails.size(), metres, RAIL_BOXES, RAIL_METRES])
	var pipes := _railings(b, rails)
	if _fails.is_empty():
		print("DEPOT6_METAL_PHOTO OK (%d solid railings, %.1f m, %d triangles of pipes)" % [rails.size(), metres, pipes])
	else:
		print("DEPOT6_METAL_PHOTO FAIL: ", "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

func _materials(b: Node) -> void:
	var bad := {}
	for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var file := mat.resource_path.get_file() if mat != null else ""
			var top := String(b.get_path_to(mi)).get_slice("/", 0)
			if OLD.any(func(o: String) -> bool: return file.begins_with(o)) and not ALLOWED.has(top):
				bad["%s in %s" % [file, top]] = true
	_check(bad.is_empty(), "old metal: %s" % [bad.keys()])

func _solids(b: Node) -> Array:
	var out := []
	for z: Depot6Zone in b.zones.values() + b.cells.cells.map(func(c: Dictionary) -> Depot6Zone: return c["zone"]):
		out.append_array(z.boxes)
	return out

# kind name -> corners (world) of one walkway or flight of stairs; {} = it has none. All steel of one hall is one mesh, its "parts" say whose is what.
func _corners(b: Node, id: String) -> Dictionary:
	var kinds: Array = Depot6GalleryPhoto.cfg()["kinds"]
	var out := {}
	var found := b.find_children("Gallery_*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh.get_meta("parts", {}).has(id))
	_check(found.size() == 1, "%s is in %d meshes" % [id, found.size()])
	if found.size() != 1:
		return out
	var mi: MeshInstance3D = found[0]
	var arr := mi.mesh.surface_get_arrays(0)
	var span: Vector2i = mi.mesh.get_meta("parts")[id]
	for i in range(span.x, span.y):
		var k: String = kinds[roundi(arr[Mesh.ARRAY_TEX_UV][i].x)]
		if not out.has(k):
			out[k] = PackedVector3Array()
		out[k].append(mi.global_transform * arr[Mesh.ARRAY_VERTEX][i])
	return out

func _railings(b: Node, rails: Array) -> int:
	var lv: Dictionary = GameData.load_data("depot6/levels")
	var lc: Dictionary = GameData.load_data("depot6/shells")["levels"]
	var rl: Dictionary = lc["rail"]
	var boxes: Array = rails.map(func(r: Array) -> AABB: return AABB(r[0] - r[1] * 0.5, r[1]).grow(0.002))
	var tris := 0
	var decks := {}  # id -> top of its floor
	for e: Dictionary in lv["ELEVATED"]:
		if not (lc["noSlab"] as Array).has(e["id"]) and e.get("rails", ["z0"]) != []:
			decks[e["id"]] = float(e["h"])
	for s: Dictionary in lv["UNDER"]["stairs"]:
		decks[s["id"]] = 0.0
	for id: String in decks:
		var c := _corners(b, id)
		var stray := 0
		var top := -INF
		for k in ["handrail", "pipe", "upright", "toe"]:
			_check(c.has(k), "%s has no %s" % [id, k])
			tris += c.get(k, PackedVector3Array()).size() / 3
			for p: Vector3 in c.get(k, PackedVector3Array()):
				top = maxf(top, p.y)
				if not boxes.any(func(a: AABB) -> bool: return a.has_point(p)):
					stray += 1
		_check(stray == 0, "%s: %d corners of its railing stand outside the solid one" % [id, stray])
		_check(absf(top - float(decks[id]) - float(rl["h"])) < 0.002, "%s: handrail at %.3f m above its floor" % [id, top - float(decks[id])])
	for s: Dictionary in b.levels["stairs"]:
		if not s.has("rails"):
			continue
		var c := _corners(b, String(s["id"]))
		_check(c.has("handrail") and c.has("upright"), "stairs %s have no pipe railing" % s["id"])
		var lo: Vector3 = s["lo"]
		var hi: Vector3 = s["hi"]
		var u := Vector3(hi.x - lo.x, 0, hi.z - lo.z)
		var over := -INF
		for p: Vector3 in c.get("handrail", PackedVector3Array()):
			over = maxf(over, p.y - lerpf(lo.y, hi.y, (p - lo).dot(u) / u.length_squared()))
		_check(absf(over - float(rl["h"])) < 0.005, "stairs %s: handrail %.3f m above the walking line" % [s["id"], over])
		var out_dir := Vector3(-u.z, 0, u.x).normalized()
		for r: Dictionary in s["rails"]:  # and it stops the player: a line from the middle of the flight outwards hits it
			var at := lo.lerp(hi, (float(r["from"]) + float(r["to"])) * 0.5 / u.length()) + Vector3.UP * 0.8
			var hit: Dictionary = root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + out_dir * float(r["side"]) * (float(s["w"]) * 0.5 + 0.02)))
			_check(not hit.is_empty(), "stairs %s: you can step through the railing" % s["id"])
		tris += c.get("handrail", PackedVector3Array()).size() / 3 + c.get("pipe", PackedVector3Array()).size() / 3 + c.get("upright", PackedVector3Array()).size() / 3
	return tris
