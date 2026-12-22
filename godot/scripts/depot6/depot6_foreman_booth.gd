# Depot 6 foreman's booth (#608): a small glass office standing on the foreman's gallery (levels.json galLok, +4 m) over the
# loco hall / workshops line. Numbers: data/depot6/halls/halaLok/interiors.json, "booth" of the hall halaLok.
# The long sides face the two halls: steel sill, then dirty see-through glass (a collider, so nobody and no ray passes), then a
# steel band under the flat steel roof. The two short sides are painted steel walls with a door gap each: the gallery is only
# 5 m wide and the booth 4.4 m, so the way from the west stairs to the east stairs leads THROUGH the booth. Inside: desk,
# chair, cabinets, a plan table, papers. Everything goes into the zone of the hall cell (drawn while the hall is).
# Model: depot6_workshop_strip.gd (a builder called by depot6_builder.gd with a zone), surfaces and glass: depot6_gallery_photo.gd.
class_name Depot6ForemanBooth
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

# zone: the cell zone of halaLok. Returns {rect, floor, doors: [Rect2], glass: [Rect2], props} for the tests.
static func build(zone: Depot6Zone) -> Dictionary:
	var b: Dictionary = GameData.load_data("depot6/interiors")["halls"]["halaLok"].get("booth", {})
	var info := {"rect": Rect2(), "floor": 0.0, "doors": [], "glass": [], "props": 0}
	if b.is_empty():
		return info
	var x0 := float(b["x0"])
	var x1 := float(b["x1"])
	var z0 := float(b["z0"])
	var z1 := float(b["z1"])
	var f := float(b["floor"])
	var t := float(b["wallT"])
	var top := f + float(b["wallH"])
	var sill := f + float(b["sillH"])
	var gtop := f + float(b["glassTop"])
	var col: Dictionary = b["colors"]
	var skin := Depot6GalleryPhoto.begin(zone)  # photo surfaces: colours "layer:gallery_<kind>" (data/gallery_photo.json)
	info["rect"] = Rect2(x0, z0, x1 - x0, z1 - z0)
	info["floor"] = f
	# the long sides: sill, glass, band, mullions
	var glass_v := PackedVector3Array()
	var glass_c := PackedColorArray()
	var gcol: Color = Palette.GLASS_DIRTY
	gcol.a = float(b["glassAlpha"])
	var n := maxi(1, roundi((x1 - x0) / float(b["mullionEvery"])))
	var mw := float(b["mullionW"])
	for side in [0, 1]:
		var a := z0 if side == 0 else z1 - t
		zone.box(x0, x1, f, sill, a, a + t, col["sill"])
		zone.box(x0, x1, gtop, top, a, a + t, col["frame"])
		zone.collider(x0, x1, sill, gtop, a, a + t)  # the glass is shut
		info["glass"].append(Rect2(x0, a, x1 - x0, t))
		for i in n:  # one pane per bay, its two faces drawn (the material shows both sides)
			var pa := x0 + (x1 - x0) * float(i) / float(n) + mw * 0.5
			var pb := x0 + (x1 - x0) * float(i + 1) / float(n) - mw * 0.5
			_quad(glass_v, glass_c, pa, pb, sill, gtop, a + t * 0.5, gcol)
		for i in n + 1:
			var mx := x0 + (x1 - x0) * float(i) / float(n)
			zone.box(clampf(mx - mw * 0.5, x0, x1 - mw), clampf(mx + mw * 0.5, x0 + mw, x1), sill, gtop, a - 0.02, a + t + 0.02, col["frame"], false)
	_add_glass(zone, glass_v, glass_c)
	# the short sides: painted steel with a door gap (open: no leaf, a lintel over it)
	var dc := float(b["doorC"])
	var dw := float(b["doorW"]) * 0.5
	var dh := f + float(b["doorH"])
	for xs in [[x0, x0 + t], [x1 - t, x1]]:
		zone.box(xs[0], xs[1], f, top, z0 + t, dc - dw, col["wall"])
		zone.box(xs[0], xs[1], f, top, dc + dw, z1 - t, col["wall"])
		zone.box(xs[0], xs[1], dh, top, dc - dw, dc + dw, col["wall"])
		zone.box(xs[0] - 0.03, xs[1] + 0.03, f, dh, dc - dw - 0.06, dc - dw, col["frame"], false)  # door posts
		zone.box(xs[0] - 0.03, xs[1] + 0.03, f, dh, dc + dw, dc + dw + 0.06, col["frame"], false)
		info["doors"].append(Rect2(xs[0], dc - dw, xs[1] - xs[0], 2.0 * dw))
	# flat steel roof, a little proud of the walls
	var ro := float(b["roofOver"])
	zone.box(x0 - ro, x1 + ro, top, top + float(b["roofT"]), z0 - ro, z1 + ro, col["roof"])
	# furniture: [x0, x1, y0, y1, z0, z1, colour, solid], y above the floor
	for fb in b.get("furniture", []):
		zone.box(float(fb[0]), float(fb[1]), f + float(fb[2]), f + float(fb[3]), float(fb[4]), float(fb[5]), String(fb[6]), bool(fb[7]))
		info["props"] += 1
	skin.end("ForemanBooth")
	return info

static func _quad(v: PackedVector3Array, c: PackedColorArray, xa: float, xb: float, ya: float, yb: float, z: float, col: Color) -> void:
	v.append_array([Vector3(xa, ya, z), Vector3(xb, ya, z), Vector3(xb, yb, z), Vector3(xa, ya, z), Vector3(xb, yb, z), Vector3(xa, yb, z)])
	for j in 6:
		c.append(col)

# The glass as one see-through mesh (own surface, no shadow: the moon shines through), like the saw-roof glazing.
static func _add_glass(zone: Depot6Zone, gv: PackedVector3Array, gc: PackedColorArray) -> void:
	if gv.is_empty():
		return
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for p in gv:
		lo = lo.min(p)
		hi = hi.max(p)
	var centre := (lo + hi) * 0.5
	var nrm := PackedVector3Array()
	for j in gv.size():
		gv[j] -= centre
		nrm.append(Vector3(0, 0, 1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = gv
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_COLOR] = gc
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Depot6GalleryPhoto.glass_material())
	zone.custom_meshes.append({"mesh": mesh, "pos": centre, "radius": (hi - lo).length() * 0.5, "tris": gv.size() / 3, "shadow": false, "name": "ForemanBoothGlass"})
