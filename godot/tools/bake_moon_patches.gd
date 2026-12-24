# Bakes the moonlight that falls through the openings of a depot 6 hall (#581) into data/depot6/moon_patches.json.
#   godot --headless --path godot -s res://tools/bake_moon_patches.gd [-- picture.png] [only=<hall>: the others stay as they are]
# The map is laid out by RAYS, not by places: a texel is the spot of the floor plane a moon ray would reach if nothing stood in its way
# (MoonPatches.landing). For every ray that passes an opening (skylight line of the saw roof, steel window) it keeps
#   light   0..15: how much of the moon gets past the glazing bars, sheets, beams and dirty panes,
#   height  where the ray ends: on the floor, a walkway, a wagon roof ... Below that point the ray is dark.
# So one small picture answers for every point of the hall, at any height, and shadows of wagons and walkways are in it.
# Run it again after a change of the hall's roof, windows, walkways or wagons, or of the moon (test/depot6_moon_patches_test.gd tells).
# The block "look" is written by hand and is kept.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const FILE := "res://data/depot6/moon_patches.json"
# Every hall the moon can get into. The forge has windows only on the east and south, the compressor house has none; the garage, the loco
# shed and the material store have see-through windows since PR #943, but no map yet.
const HALLS := ["halaWag", "warsztaty", "halaLok", "zaplecze", "lakiernia", "odlewnia"]
const TEXEL := 0.025        # as the other surfaces of the halls: 40 pixels a metre
const BLOCK := 8
const RAYS := 16
const LEVELS := 15
const STEP_Y := 0.05        # one step of "height" (m)
const GLASS := 0.72         # what the dirty glass lets through; a missing pane lets all of it
const MOON_BLUR := 0.0022   # half the moon's width as a slope: the edge softens with the way the light has come
const FRAME := 1.3          # this far along the ray from an opening everything is still its frame, kerb or beam (m)
const MIN_AREA := 0.15      # smaller lit spots are not listed (m2)
const MIN_WIDE := 0.15      # nor slivers narrower than this: light grazing the edge of a deck (m)
const JOIN := {"odlewnia": 24}  # texels a post's shadow may cut out of one patch, across it (elsewhere 6)
const SHAFTS := 5
const SHAFT_GAP := 9.0      # shafts stand at least this far apart along the hall (m)
const SHAFT_DROP := 4.0     # a shaft that ends on a beam before it has fallen this far (m) is not worth it: it has barely come in
const OVER_WALKWAYS := ["halaWag"]  # accepted with a shaft across walkway 2; elsewhere none passes where a head can be
const SHAFT_LEN := 6.0      # piece of a skylight line that gets a shaft (m)

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	MoonPatches.halls().clear()  # the old bake is not drawn meanwhile
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await process_frame
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else {}
	var t0 := Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	var only := HALLS.filter(func(id: String) -> bool: return args.has("only=" + id))
	if only.is_empty():
		only = HALLS
		data["halls"] = {}
	for id: String in only:
		data["halls"][id] = bake(map, id)
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	f.store_string(to_text(data))
	f.close()
	for id: String in HALLS:
		var h: Dictionary = data["halls"][id]
		print("%s: %d patches, %d shafts, map %s, %d ms" % [id, h["patches"].size(), h["shafts"].size(), h["size"], Time.get_ticks_msec() - t0])
		for p: Dictionary in h["patches"]:
			print("  %s on %s y %s centre %s size %s lit %s m2" % [p["opening"], p["on"], p["y"], p["centre"], p["size"], p["lit"]])
		for p: Dictionary in h["shafts"]:
			print("  shaft ", p)
		if not args.is_empty() and not args[0].begins_with("only="):
			picture(h).save_png(args[0])
	quit(0)

# ---- where the openings are ------------------------------------------------------------------------------------------------

# Every opening that can throw moonlight into the hall: {id, kind, o, u, v} = corner and the two edges of the hole (m).
static func openings(map: Node, id: String) -> Array:
	var cfg: Dictionary = map.get("cfg")
	var hall := hall_rect(id)
	var out := []
	var sw: Dictionary = cfg["saw"]
	for r: Dictionary in map.get("info")["group_roofs"]:
		var strip := Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"])
		if not strip.grow(0.01).encloses(hall):
			continue
		var pitch := -1.0
		for g: Dictionary in cfg["roofGroups"]:
			if g["id"] == r["id"]:
				pitch = float(g.get("pitch", sw["pitch"]))
		var tt := Depot6Roofs.teeth(strip.size.y, cfg, pitch)
		var y0 := float(r["h"]) + float(cfg["roofFlatT"]) + float(sw["kerbH"])
		var y1 := float(r["h"]) + float(sw["rise"]) - float(cfg["roofFlatT"]) - float(sw["beamH"])
		for i in range(1, int(tt["n"]) + 1):
			var z := strip.position.y + i * float(tt["pitch"])
			out.append({"id": "skylight%d" % i, "kind": "skylight", "o": Vector3(strip.position.x + r["T"], y0, z),
				"u": Vector3(strip.size.x - 2.0 * r["T"], 0, 0), "v": Vector3(0, y1 - y0, 0), "n": Vector3(0, 0, 1)})
	for rec: Dictionary in Depot6Facade.records:
		if rec["id"] != id:
			continue
		for w: Dictionary in rec["windows"]:
			if w["kind"] != "steel":
				continue
			var along := Vector3(0, 0, 1) if rec["axis"] == "z" else Vector3(1, 0, 0)
			var across := Vector3(1, 0, 0) if rec["axis"] == "z" else Vector3(0, 0, 1)
			out.append({"id": "window%s%d" % [rec["side"], roundi((w["a0"] + w["a1"]) * 0.5)], "kind": "window",
				"o": across * float(rec["c"]) + along * float(w["a0"]) + Vector3(0, float(w["y0"]), 0),
				"u": along * (float(w["a1"]) - float(w["a0"])), "v": Vector3(0, float(w["y1"]) - float(w["y0"]), 0), "n": across * float(rec["out"])})
	if id == Depot6FoundryGlass.ID:  # its windows are holes in a baked wall, the facade does not know them; the brick round an arch or a round one stops the rays
		for r: Dictionary in Depot6FoundryGlass.records:
			out.append(_hole(r, "window%s%d" % [r["side"], roundi(r["at"])], r["a0"], r["a1"], r["low"], float(r["yt"]) + float(r["rise"])))
		for r: Dictionary in Depot6FoundryGlass.rounds:
			out.append(_hole(r, "round%s" % r["side"], float(r["at"]) - float(r["r"]), float(r["at"]) + float(r["r"]), float(r["y"]) - float(r["r"]), float(r["y"]) + float(r["r"])))
	return out.filter(func(o: Dictionary) -> bool: return (o["n"] as Vector3).dot(Depot6Moon.direction()) > 0.05)  # the moon stands on its other side

static func _hole(r: Dictionary, id: String, a0: float, a1: float, y0: float, y1: float) -> Dictionary:
	var along := Vector3(0, 0, 1) if r["axis"] == "z" else Vector3(1, 0, 0)
	var across := Vector3(1, 0, 0) if r["axis"] == "z" else Vector3(0, 0, 1)
	return {"id": id, "kind": "window", "o": across * float(r["c"]) + along * a0 + Vector3(0, y0, 0), "u": along * (a1 - a0), "v": Vector3(0, y1 - y0, 0), "n": across * float(r["out"])}

static func hall_rect(id: String) -> Rect2:
	for b: Dictionary in GameData.load_data("depot6/buildings")["ITEMS"]:
		if b["id"] == id:
			var r: Dictionary = b["rect"]
			return Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"])
	return Rect2()

# Where the rays through an opening meet the floor plane.
static func outline(o: Dictionary, floor_y: float) -> PackedVector2Array:
	var a: Vector3 = o["o"]
	var pts := PackedVector2Array()
	for p: Vector3 in [a, a + o["u"], a + o["u"] + o["v"], a + o["v"]]:
		pts.append(MoonPatches.landing(p, floor_y))
	return pts

static func _around(pts: PackedVector2Array) -> Rect2:
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	return box

# ---- the light -------------------------------------------------------------------------------------------------------------

static func bake(map: Node, id: String) -> Dictionary:
	var cfg: Dictionary = map.get("cfg")
	var hall := hall_rect(id)
	var inner := hall.grow(-float(cfg["wallT"]) + 0.03)  # the inner faces of the walls belong to it
	var floor_y := float(cfg["floorH"])
	var world := solids(map, hall)
	var shapes := []
	var all := Rect2()
	for o: Dictionary in openings(map, id):
		var poly := outline(o, floor_y)
		var lit := {}
		var box := _around(poly)
		for j in range(floori(box.position.y / TEXEL), ceili(box.end.y / TEXEL)):
			for i in range(floori(box.position.x / TEXEL), ceili(box.end.x / TEXEL)):
				var q := Vector2(i + 0.5, j + 0.5) * TEXEL
				if not Geometry2D.is_point_in_polygon(q, poly):
					continue
				var got := ray(world, o, q, floor_y, inner)
				if got.x > 0.0:
					lit[Vector2i(i, j)] = got
					var cell := Rect2(Vector2(i, j), Vector2.ONE)
					all = cell if all.size == Vector2.ZERO else all.merge(cell)
		if not lit.is_empty():
			shapes.append([o, lit])
	var w := int(all.size.x)
	var h := int(all.size.y)
	var rays := PackedByteArray()  # two bytes a ray: light x 17, height of its end in steps of STEP_Y
	rays.resize(w * h * 2)
	var bw := (w + BLOCK - 1) / BLOCK
	var bh := (h + BLOCK - 1) / BLOCK
	var blocks := PackedByteArray()  # two bytes a block of rays: the lowest and the highest end in it (255, 0 = all dark)
	blocks.resize(bw * bh * 2)
	for k in bw * bh:
		blocks[k * 2] = 255
	for k in w * h:
		rays[k * 2 + 1] = 255
	var patches := []
	for s: Array in shapes:
		for c: Vector2i in s[1]:
			var k := (c.y - int(all.position.y)) * w + c.x - int(all.position.x)
			var y := clampi(roundi(s[1][c].y / STEP_Y), 0, 254)
			rays[k * 2] = int(s[1][c].x) * 17
			rays[k * 2 + 1] = y
			var b := ((c.y - int(all.position.y)) / BLOCK * bw + (c.x - int(all.position.x)) / BLOCK) * 2
			blocks[b] = mini(blocks[b], y)
			blocks[b + 1] = maxi(blocks[b + 1], y)
		patches.append_array(spots(s[0], s[1], map, id, floor_y))
	patches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["lit"] > b["lit"])
	var m := Depot6Moon.numbers()
	var beams := shafts(shapes, floor_y, float(cfg["wallT"]) + 0.05, not OVER_WALKWAYS.has(id))
	return {"moon": [m["yaw"], m["height"]], "rect": _v2(hall.position) + _v2(hall.end), "floor": floor_y,
		"texel": TEXEL, "stepY": STEP_Y, "corner": _v2(all.position * TEXEL), "size": [w, h],
		"rays": _pack(rays), "block": BLOCK, "blocks": _pack(blocks), "patches": patches, "shafts": beams}

# One ray, seen from its end: (light 1..LEVELS, height of its end), or zero when it does not get into the hall.
static func ray(world: Array, o: Dictionary, q: Vector2, floor_y: float, inner: Rect2) -> Vector2:
	var d := Depot6Moon.direction()
	var n: Vector3 = o["n"]
	var from := Vector3(q.x, floor_y, q.y)
	var gate: Vector3 = o["o"]
	var in_hole := from + d * ((gate - from).dot(n) / d.dot(n))
	var start := in_hole - d * FRAME
	var hit: Dictionary = (world[0] as TriangleMesh).intersect_ray(start, -d)
	if hit.is_empty():
		return Vector2.ZERO
	var end: Vector3 = hit["position"]
	if not inner.has_point(Vector2(end.x, end.z)) or end.y < floor_y - 0.02:  # in a wall, in another hall, down in a pit
		return Vector2.ZERO
	var l := moonlight(world, end + d * 0.012)
	return Vector2(roundi(l * LEVELS), end.y)

# The lit places of one opening: neighbouring rays that end at the same height on the floor or a walkway. Wagons are one entry each side.
static func spots(o: Dictionary, lit: Dictionary, map: Node, id: String, floor_y: float) -> Array:
	var t := Depot6Moon.travel()
	var out := []
	var seen := {}
	var join: int = JOIN.get(id, 6)
	for c0: Vector2i in lit:
		if seen.has(c0):
			continue
		var kind := _on(c0, lit[c0].y, map, id, floor_y)
		seen[c0] = true
		if kind == "":
			continue
		var todo := [c0]
		var box := Rect2()
		var sum := 0.0
		var y := 0.0
		var n := 0
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			var v: Vector2 = lit[c]
			var p := (Vector2(c) + Vector2.ONE * 0.5) * TEXEL + Vector2(t.x, t.z) / -t.y * (floor_y - v.y)
			var cell := Rect2(p - Vector2.ONE * TEXEL * 0.5, Vector2.ONE * TEXEL)
			box = cell if n == 0 else box.merge(cell)
			sum += v.x / LEVELS
			y += v.y
			n += 1
			for j in range(-join, join + 1):
				for i in range(-18, 19):  # over the shadow of a glazing bar
					var e := c + Vector2i(i, j)
					if lit.has(e) and not seen.has(e) and absf(lit[e].y - v.y) < 0.1 and _on(e, lit[e].y, map, id, floor_y) == kind:
						seen[e] = true
						todo.append(e)
		if sum * TEXEL * TEXEL >= MIN_AREA and minf(box.size.x, box.size.y) >= MIN_WIDE:
			out.append({"opening": o["id"], "on": kind, "y": snappedf(y / n, 0.01), "centre": _v2(box.get_center()), "size": _v2(box.size), "yaw": 0,
				"stripes": true, "lit": snappedf(sum * TEXEL * TEXEL, 0.01)})
	return out

static func _on(c: Vector2i, y: float, map: Node, id: String, floor_y: float) -> String:
	if absf(y - floor_y) < 0.03:
		return "floor"
	var t := Depot6Moon.travel()
	var p := (Vector2(c) + Vector2.ONE * 0.5) * TEXEL + Vector2(t.x, t.z) / -t.y * (floor_y - y)
	for e: Dictionary in GameData.load_data("depot6/levels")["ELEVATED"]:
		if absf(float(e["h"]) - y) < 0.03 and Depot6Levels.rect(e["rect"]).grow(0.03).has_point(p):
			return "walkway"
	return ""

# The pieces of the openings that get a shaft: the most lit air, spread over the hall. o, u, v = the piece, down = the height its light reaches.
static func shafts(shapes: Array, floor_y: float, wall: float, clear: bool) -> Array:
	var all := []
	for s: Array in shapes:
		var o: Dictionary = s[0]
		var u: Vector3 = o["u"]
		var t := Depot6Moon.travel()
		var first: Vector3 = o["o"]
		if o["kind"] == "window":  # the shaft begins at the inner face of the wall, not in the hole
			first += t * (wall / absf(t.dot(o["n"])))
		var pieces := maxi(1, floori(u.length() / SHAFT_LEN))
		var sums := PackedFloat32Array()
		var low := PackedFloat32Array()
		sums.resize(pieces)
		low.resize(pieces)
		low.fill(99.0)
		var a := MoonPatches.landing(o["o"], floor_y)
		var uv := Transform2D(Vector2(u.x, u.z), MoonPatches.landing(Vector3(o["o"]) + o["v"], floor_y) - a, a).affine_inverse()
		for c: Vector2i in s[1]:
			var v: Vector2 = s[1][c]
			var i := clampi(floori((uv * ((Vector2(c) + Vector2.ONE * 0.5) * TEXEL)).x * pieces), 0, pieces - 1)
			sums[i] += v.x / LEVELS * TEXEL * TEXEL * ((o["o"] as Vector3).y - v.y)  # lit air (m3, near enough)
			low[i] = minf(low[i], v.y)
		for i in pieces:
			var piece: Vector3 = first + u * (float(i) / pieces)
			if clear and (first.y + float(o["v"].y) * 0.5 - low[i] < SHAFT_DROP or _at_a_head(piece + o["v"] * 0.5, u / pieces)):
				continue
			all.append([sums[i], {"opening": o["id"], "o": _v3(first + u * (float(i) / pieces)), "u": _v3(u / pieces), "v": _v3(o["v"]), "down": snappedf(maxf(low[i], floor_y), 0.01)}])
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var out := []
	for x: Array in all:
		var mid := (Vector3(x[1]["o"][0], 0, x[1]["o"][2]) + Vector3(x[1]["u"][0], 0, x[1]["u"][2]) * 0.5)
		if out.size() < SHAFTS and x[0] > 0.0 and out.all(func(e: Dictionary) -> bool: return absf(float(e["o"][0]) + float(e["u"][0]) * 0.5 - mid.x) > SHAFT_GAP):
			out.append(x[1])
	return out

# Does a shaft pass where the head of somebody on a walkway would be? There it fills the whole picture.
static func _at_a_head(from: Vector3, along: Vector3) -> bool:
	var t := Depot6Moon.travel()
	for e: Dictionary in GameData.load_data("depot6/levels")["ELEVATED"]:
		var down := from.y - float(e["h"]) - 1.6
		if down <= 0.0:
			continue
		var over := 0
		for k in 5:
			var p := from + along * (k / 4.0) + t * (down / -t.y)
			if Depot6Levels.rect(e["rect"]).grow(0.3).has_point(Vector2(p.x, p.z)):
				over += 1
		if over > 1:  # one end grazing it does no harm
			return true
	return false

static func _pack(b: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_DEFLATE))

static func _v2(p: Vector2) -> Array:
	return [snappedf(p.x, 0.001), snappedf(p.y, 0.001)]

static func _v3(p: Vector3) -> Array:
	return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]

# 0..1: how much of the moon a point of the floor sees.
static func moonlight(world: Array, p: Vector3) -> float:
	var to_moon := Depot6Moon.direction()
	var side := to_moon.cross(Vector3.UP).normalized()
	var up := side.cross(to_moon)
	var sum := 0.0
	for k in RAYS:  # a fixed pattern: every bake is the same
		var r := sqrt((k + 0.5) / RAYS)
		var a := k * 2.39996
		var from := p + Vector3((((k * 5) % RAYS + 0.5) / RAYS - 0.5) * TEXEL, 0, ((k + 0.5) / RAYS - 0.5) * TEXEL)
		var dir := (to_moon + (side * cos(a) + up * sin(a)) * r * MOON_BLUR).normalized()
		if (world[0] as TriangleMesh).intersect_ray(from, dir).is_empty():
			sum += GLASS if not (world[1] as TriangleMesh).intersect_ray(from, dir).is_empty() else 1.0
	return sum / RAYS

# Everything that stops moonlight on its way to the hall, and the glass, as two shapes for rays.
static func solids(map: Node, inner: Rect2) -> Array:
	var d := Depot6Moon.direction()
	var way := AABB(Vector3(inner.position.x, -3.0, inner.position.y), Vector3(inner.size.x, 16.0, inner.size.y))
	way = way.merge(AABB(way.position + d * 40.0, way.size))
	way.end.y = 30.0
	var walls := PackedVector3Array()
	var glass := PackedVector3Array()
	for mi: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.skin != null or _moves(mi, map) or String(mi.name).begins_with("Moonlit"):
			continue
		var clear := _is_glass(mi)
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not clear:
			continue
		var at := mi.global_transform
		if not way.intersects(at * mi.get_aabb()):
			continue
		for p in mi.mesh.get_faces():
			(glass if clear else walls).append(at * p)
	var out := []
	for faces: PackedVector3Array in [_near(walls, way), _near(glass, way)]:
		var t := TriangleMesh.new()
		t.create_from_faces(faces)
		out.append(t)
	return out

static func _near(faces: PackedVector3Array, way: AABB) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		if way.intersects(AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2]).grow(0.001)):
			out.append_array([faces[i], faces[i + 1], faces[i + 2]])
	return out

static func _is_glass(mi: MeshInstance3D) -> bool:
	for i in mi.mesh.get_surface_count():
		if mi.get_active_material(i) == Depot6Roofs.glass_material():
			return true
	return false

# The player, guards, loot and doors are not part of the picture.
static func _moves(n: Node, map: Node) -> bool:
	while n != map:
		if n is CharacterBody3D or n.name in [&"Loot", &"Stones", &"CuffProps", &"Player"] or n is AnimatableBody3D:
			return true
		n = n.get_parent()
	return false

# ---- the file ----------------------------------------------------------------------------------------------------------------

static func to_text(data: Dictionary) -> String:
	return JSON.stringify(data, "\t", false) + "\n"

static func picture(h: Dictionary) -> Image:
	var raw := MoonPatches.unpack(h, "rays", int(h["size"][0]) * int(h["size"][1]) * 2)
	return Image.create_from_data(int(h["size"][0]), int(h["size"][1]), false, Image.FORMAT_RG8, raw)
