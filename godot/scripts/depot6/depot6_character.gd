# Depot 6 "character map" (#492): a small world map (0.5 m per pixel) that says what kind of dirt each spot has.
# R = soot, G = oil, B = paint overspray, A = 1 inside a roofed building. Built from data/depot6/character.json,
# deterministic, no asset file. shaders/wear_layers.gdshader reads it through the global shader uniforms
# place_char_map / place_char_rect / place_char_on, so every place that does NOT call install() keeps place_char_on = 0
# and looks exactly as before. Depot 6 installs on load and clears in _exit_tree.
class_name Depot6Character
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static var on := false  # mirror of the global (the headless renderer cannot read it back): read by the tests
static var image: Image
static var rect := Vector4()  # min x, min z, 1/width, 1/depth (metres)

# Profile weights {soot, oil, paint} of a building id (exact id first, then "prefix*"); clean when unlisted.
static func profile_of(id: String, ch: Dictionary) -> Dictionary:
	var b: Dictionary = ch["buildings"]
	var name := ""
	if b.has(id):
		name = String(b[id])
	else:
		for k in b:
			if String(k).ends_with("*") and id.begins_with(String(k).trim_suffix("*")):
				name = String(b[k])
	return (ch["profiles"] as Dictionary).get(name, {})

# Rect2 of an item, in metres (x, z, width, depth).
static func _r2(it: Dictionary) -> Rect2:
	var r: Dictionary = it["rect"]
	return Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"])

static func _hash(a: int, b: int) -> float:
	var h := (a * 374761393 + b * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10007) / 10007.0

static func _max_px(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	var o := img.get_pixel(x, y)
	img.set_pixel(x, y, Color(maxf(o.r, c.r), maxf(o.g, c.g), maxf(o.b, c.b), o.a))

# Soft circle: value * (1 - d/r)^2 into one channel mask c (a Color with only that channel set), keeping the maximum.
static func _blob(img: Image, res: float, org: Vector2, cx: float, cz: float, r: float, c: Color) -> void:
	var px0 := int(floor((cx - r - org.x) * res))
	var px1 := int(ceil((cx + r - org.x) * res))
	var py0 := int(floor((cz - r - org.y) * res))
	var py1 := int(ceil((cz + r - org.y) * res))
	for y in range(py0, py1 + 1):
		for x in range(px0, px1 + 1):
			var d := Vector2(org.x + (x + 0.5) / res - cx, org.y + (y + 0.5) / res - cz).length() / r
			if d < 1.0:
				var f := (1.0 - d) * (1.0 - d)
				_max_px(img, x, y, Color(c.r * f, c.g * f, c.b * f, 0.0))

# bld = buildings.json, trk = tracks.json, ch = character.json. Returns {image, rect}.
static func build(bld: Dictionary, trk: Dictionary, ch: Dictionary) -> Dictionary:
	var res := 1.0 / float(ch["mapResolution"])
	var m: Dictionary = trk["MAP"]
	var mg := float(ch["margin"])
	var org := Vector2(float(m["minX"]) - mg, float(m["minZ"]) - mg)
	var size := Vector2(float(m["maxX"]) - float(m["minX"]) + 2.0 * mg, float(m["maxZ"]) - float(m["minZ"]) + 2.0 * mg)
	var img := Image.create(int(ceil(size.x * res)), int(ceil(size.y * res)), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var kinds: Array = ch["indoorKinds"]
	var by_id := {}
	var oil_of := {}  # indoor rect -> oil weight, for the track stripes
	# 1. roofed footprints: indoor flag + the profile's weights (texel centres inside the rect)
	for it in bld["ITEMS"]:
		by_id[it["id"]] = it
		if not kinds.has(it["kind"]):
			continue
		var r := _r2(it)
		var p := profile_of(String(it["id"]), ch)
		var c := Color(float(p.get("soot", 0.0)), float(p.get("oil", 0.0)), float(p.get("paint", 0.0)), 1.0)
		var x0 := int(ceil((r.position.x - org.x) * res - 0.5))
		var x1 := int(floor((r.end.x - org.x) * res - 0.5))
		var y0 := int(ceil((r.position.y - org.y) * res - 0.5))
		var y1 := int(floor((r.end.y - org.y) * res - 0.5))
		if x1 >= x0 and y1 >= y0:
			img.fill_rect(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1), c)
		oil_of[it["id"]] = [r, c.g]
	# 2. soot sources: soft blooms (chimneys and furnaces)
	for s in ch["sources"]:
		var soot := Color(float(s["s"]), 0, 0, 0)
		if s.get("chimneys", false):
			for c in bld["CHIMNEYS"]:
				_blob(img, res, org, float(c[0]), float(c[1]), float(s["r"]), soot)
		elif by_id.has(s["id"]):
			var cr := _r2(by_id[s["id"]])
			var mid := cr.get_center()
			_blob(img, res, org, mid.x, mid.y, float(s["r"]), soot)
	# 3. oil stripes where a track runs inside an oily building, in broken dashes
	var ot: Dictionary = ch["oilAlongTracks"]
	var rad := float(ot["width"]) * 0.5
	for tr in trk["TRACKS"]:
		var i := 0
		var run_on := true
		for p in tr["pts"]:
			var w := 0.0
			for id in oil_of:
				var e: Array = oil_of[id]
				if (e[0] as Rect2).has_point(Vector2(p["x"], p["z"])):
					w = float(e[1])
			if w < float(ot["minOil"]):
				continue
			if i % int(ot["run"]) == 0:
				run_on = _hash(i, int(float(p["z"]) * 10.0)) > float(ot["gapChance"])
			i += 1
			if run_on:
				_blob(img, res, org, float(p["x"]), float(p["z"]), rad * 1.6, Color(0, w * float(ot["strength"]), 0, 0))
	return {"image": img, "rect": Vector4(org.x, org.y, 1.0 / size.x, 1.0 / size.y)}

# Nearest-pixel read at a world position (tests and tools); transparent black outside the map.
static func sample(img: Image, r: Vector4, x: float, z: float) -> Color:
	var px := int(floor((x - r.x) * r.z * img.get_width()))
	var py := int(floor((z - r.y) * r.w * img.get_height()))
	if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
		return Color(0, 0, 0, 0)
	return img.get_pixel(px, py)

# Depot 6 calls this on load: builds the map and switches the global shader uniforms on.
static func install() -> void:
	var out := build(GameData.load_data("depot6/buildings"), GameData.load_data("depot6/tracks"), GameData.load_data("depot6/character"))
	image = out["image"]
	rect = out["rect"]
	RenderingServer.global_shader_parameter_set("place_char_map", ImageTexture.create_from_image(image))
	RenderingServer.global_shader_parameter_set("place_char_rect", Color(rect.x, rect.y, rect.z, rect.w))
	RenderingServer.global_shader_parameter_set("place_char_on", 1.0)
	on = true

# Depot 6 calls this when it leaves the tree: every other place shows the plain wear layers again.
static func clear() -> void:
	RenderingServer.global_shader_parameter_set("place_char_on", 0.0)
	on = false
	image = null
