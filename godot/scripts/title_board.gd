# The notice board of the title stairwell (#673): the credits are the papers pinned on it. What they say comes from
# data/credits.json; here is only which paper carries what and how the lines are laid out on it. Up close the words are ink
# (world_ink.gd); from further away the same words are a picture lying on the papers, so the board never changes as you walk.
# Papers: title_board_art.gd. Camera and reading: world_screen.gd (the view slides over the board, it is bigger than the picture).
# Local space: the middle of the board is 0, x right, y up, z out of the wall.
extends "res://scripts/title_cabinet_part.gd"

const Art := preload("res://scripts/title_board_art.gd")
const Labels := preload("res://scripts/title_cabinet_art.gd")
const WorldInk := preload("res://scripts/world_ink.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const PPM := 980.0        # pixels per metre of the smallest picture the board is read in; the lines are broken for it
const LINE := PixelFont.ASCENT + PixelFont.DESCENT
const GAP := 0.0022       # between two entries
const FACE := 0.012       # how far in front of the wall the papers are
const TAG := Vector3(0.05, 0.128, 0.03)
const FRAME := 0.035

var _far: MeshInstance3D  # the words as you see them from further away

func build(from: Node3D) -> void:
	_set = from
	var s: Vector2 = Art.SIZE
	_set._quad("board", Vector3(-s.x * 0.5, s.y * 0.5, FACE), Vector3(s.x, 0, 0), Vector3(0, -s.y, 0), self)
	for y: float in [s.y * 0.5 + 0.01, -s.y * 0.5 - 0.01]:
		_set._box("board_frame", Vector3(0.0, y, 0.015), Vector3(s.x + 0.06, FRAME, FRAME), self)
	for x: float in [-s.x * 0.5 - 0.012, s.x * 0.5 + 0.012]:
		_set._box("board_frame", Vector3(x, 0.0, 0.015), Vector3(FRAME, s.y, 0.033), self, Rect2(0, 0, 0.1, 1))
	_tabs()
	_back_tag()

# The strips of the advertisement are real paper: they curl off the board, two are gone, one hangs by a thread.
func _tabs() -> void:
	var t: Rect2 = Art.TABS
	var w := t.size.x / Art.TAB_COUNT
	for i: int in Art.TAB_COUNT:
		if i in [1, 4]:
			continue
		var n := Node3D.new()
		n.position = _spot(Vector2(t.position.x + (i + 0.5) * w, t.position.y), 0.001)
		n.rotation_degrees = Vector3([-14.0, 0.0, -30.0, -9.0, 0.0, -42.0, -20.0][i], 0.0, [1.0, 0.0, -2.0, 1.5, 0.0, 13.0, -1.0][i])
		add_child(n)
		var part := Rect2(float(i) / Art.TAB_COUNT, 0.0, 1.0 / Art.TAB_COUNT, 0.5)
		_set._quad("board_tabs", Vector3(-w * 0.46, 0, 0), Vector3(w * 0.92, 0, 0), Vector3(0, -t.size.y * 0.5, 0), n, part)
		part.position.y = 0.5
		_set._quad("board_tabs", Vector3(-w * 0.46, -t.size.y * 0.5, 0), Vector3(w * 0.92, 0, 0), Vector3(0, -t.size.y * 0.47, 0.009), n, part)

func _back_tag() -> void:  # the same cardboard tag as in the fuse cabinet, on a nail
	var r: Rect2 = Labels.LABELS["back"]
	var n := Node3D.new()
	n.position = TAG
	n.rotation_degrees.z = -3.0
	add_child(n)
	_set._bar("steel", Vector3(0.0, 0.0, -0.016), Vector3(0.0, 0.002, 0.01), 0.005, 0.005, n)
	for x: float in [-0.004, 0.004]:
		_set._bar("tag", Vector3(x * 0.3, 0.002, 0.004), Vector3(x, -0.022, 0.002), 0.002, 0.002, n)
	_set._quad("cab_labels", Vector3(-r.size.x * 0.5, -0.012, 0.002), Vector3(r.size.x, 0, 0), Vector3(0, -r.size.y, 0), n, _part(Labels.LABEL_SHEET, r))

func _spot(p: Vector2, over := 0.0) -> Vector3:  # metres from the top left of the board -> its own space
	return Vector3(p.x - Art.SIZE.x * 0.5, Art.SIZE.y * 0.5 - p.y, FACE + over)

func from_afar(on: bool) -> void:
	_far.visible = on

# ---- what the papers say ----

# The font has pictures for a few emoji, but on typed paper they read as dirt.
static func clean(text: String) -> String:
	var out := ""
	for c in text:
		if c.unicode_at(0) < 0x2600:
			out += c
	return out.strip_edges()

# Which entry of the credits goes on which paper, by what it is: the big name = the poster, the list with small print = the
# housing office, a longer list = the tenants, a short one = the advertisement, a line without a heading = the exercise book.
static func sort(credits: Array) -> Dictionary:
	var parts := []
	var part := []
	for e: Dictionary in credits + [{"gap": true}]:
		if e.has("gap"):
			if not part.is_empty():
				parts.append(part)
			part = []
		else:
			part.append(e)
	var on := {}
	for p: Array in parts:
		var has := func(what: String) -> bool: return p.any(func(e: Dictionary) -> bool: return e.has(what))
		var paper := "note"
		if has.call("big"):
			paper = "poster"
		elif has.call("small"):
			paper = "office"
		elif has.call("head"):
			paper = "people" if p.size() > 2 else "strip"
		on[paper] = on.get(paper, []) + p
	return on

# Everything written on the board: [{id, text, rect in metres of the board, ink, grow}]
static func lay_out(credits: Array) -> Array:
	var out := []
	var on := sort(credits)
	for paper: String in on:
		var room: Rect2 = Art.WORDS[paper]
		var y := room.position.y
		var row := 0
		for i: int in (on[paper] as Array).size():
			var e: Dictionary = on[paper][i]
			var what: String = e.keys()[0]
			var r := Rect2(room.position.x, y, room.size.x, 0.0)
			if paper == "people" and what == "line":  # beside the painted number of the flat
				r.position.x += Art.ROW_LEFT
				r.size.x -= Art.ROW_LEFT
				r.position.y = Art.ROWS[row] if row < Art.ROWS.size() else y
				row += 1
			var grow := 2 if what == "big" else 1
			var text := clean(e[what])
			var lines := WorldInk.wrap_words(text, letters(r.size.x * PPM, grow)).count("\n") + 1
			r.size.y = (lines * LINE * grow + 0.5) / PPM
			y = r.end.y + GAP
			out.append({"id": "%s%d" % [paper, i], "text": text, "rect": r, "grow": grow,
				"ink": {"big": Palette.EYE_VEIN_DARK, "head": Palette.EYE_VEIN_DARK}.get(what, Palette.GUARD_ARMBAND if paper == "note" else Palette.NEAR_BLACK),
				"hug": Vector2(0.5, 0.0) if paper == "poster" else Vector2.ZERO})
	return out

static func letters(px: float, grow: int) -> int:  # as world_ink.gd counts them
	return int((px - 5.0) / (PixelFont.ADVANCE * grow))

func write(credits: Array) -> void:
	_written = lay_out(credits)
	if _far == null:
		_far = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Art.SIZE
		_far.mesh = q
		_far.position.z = FACE + 0.0006
		_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_far)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _picture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	m.metallic_specular = 0.0
	_far.material_override = m

var _written := []

# The same words in the same places, typed into a see-through picture.
func _picture() -> ImageTexture:
	var img := Image.create(int(Art.SIZE.x * PPM), int(Art.SIZE.y * PPM), false, Image.FORMAT_RGBA8)
	img.fill(Color(Palette.NEAR_BLACK, 0.0))
	var sheet := (load(PixelFont.DIR + "typewriter_body.png") as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	for w: Dictionary in _written:
		var g: int = w["grow"]
		var r: Rect2 = w["rect"]
		var rows := WorldInk.wrap_words(w["text"], letters(r.size.x * PPM, g)).split("\n")
		for j in rows.size():
			var left := r.position.x * PPM + (r.size.x * PPM - rows[j].length() * PixelFont.ADVANCE * g) * (w["hug"] as Vector2).x
			for i in rows[j].length():
				var n := PixelFont.ORDER.find(rows[j][i])
				if n > 0:
					_letter(img, sheet, Vector2i(n % PixelFont.COLUMNS, n / PixelFont.COLUMNS) * PixelFont.CELL, Vector2i(int(left) + (i * PixelFont.ADVANCE - 1) * g, int(r.position.y * PPM) + (j * LINE - 1) * g), g, w["ink"])
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _letter(img: Image, sheet: Image, from: Vector2i, to: Vector2i, g: int, ink: Color) -> void:
	for y in PixelFont.CELL.y * g:
		for x in PixelFont.CELL.x * g:
			var a := sheet.get_pixel(from.x + x / g, from.y + y / g).a
			var p := to + Vector2i(x, y)
			if a > 0.0 and Rect2i(Vector2i.ZERO, img.get_size()).has_point(p):
				img.set_pixelv(p, Color(ink, a))

# ---- for world_screen.gd ----

# What the camera wants to know: straight in front of the board (it hangs crooked, and so do you), sliding over all of it.
func pose(near: Dictionary) -> Dictionary:
	var s: float = global_basis.get_scale().x
	return {"pos": _out(Vector3(0, 0, FACE + float(near["away"]) / s)), "rot": rotation_degrees, "fov": float(near["fov"]), "wide": float(near["wide"]),
		"look": _out(Vector3(0, 0, FACE)), "lean": (Art.SIZE * 0.5 + Vector2.ONE * 0.03) * s, "roam": true, "sideways": 2.2, "seconds": float(near["seconds"])}

func controls(back: String) -> Array:
	var s: float = global_basis.get_scale().x
	var list := []
	for id: String in ["people", "poster", "note", "strip", "office"]:
		var r: Rect2 = Art.PAPERS[id]
		list.append({"id": id, "kind": "still", "at": _out(_spot(r.get_center())), "half": r.size * 0.5 * s})
	var size: Vector2 = Labels.LABELS["back"].size
	var at := _out(TAG + Vector3(-0.002, -0.056, 0.002))
	list.append({"id": "back", "kind": "button", "at": at, "half": size * 0.5 * s, "plate": {"at": at, "half": (size * 0.5 - Vector2(0.007, 0.001)) * s, "text": back}})
	return list

func notes() -> Array:
	var s: float = global_basis.get_scale().x
	return _written.map(func(w: Dictionary) -> Dictionary:
		var r: Rect2 = w["rect"]
		return {"id": w["id"], "at": _out(_spot(r.get_center(), 0.001)), "half": r.size * 0.5 * s, "text": w["text"], "ink": w["ink"], "hug": w["hug"]})
