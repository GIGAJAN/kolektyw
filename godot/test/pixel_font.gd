# Headless test of the game's own typewriter font (#670): every character of the texts in data/*.json and every letter we
# promise has its own picture in both sizes, all steps are whole pixels, the baked sheets match their painter, and the
# caption of the title stairwell uses it on whole pixels.
#   godot --headless --path godot -s res://test/pixel_font.gd
# Prints "PIXEL FONT OK" (exit 0) or "PIXEL FONT FAIL: <reason>" (exit 1).
extends SceneTree

const PixelFont := preload("res://scripts/pixel_font.gd")
const Art := preload("res://scripts/pixel_font_art.gd")
const MUST := " ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789ąćęłńóśźżĄĆĘŁŃÓŚŹŻ" \
	+ ".,:;!?-–()[]/%+\"'·°<>=*АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"

var _failed := false
var _seen := {}   # character -> the file it was first met in

func _initialize() -> void:
	root.get_node("Places").autostart = false
	_run()

func _fail(reason: String) -> void:
	print("PIXEL FONT FAIL: %s" % reason)
	_failed = true

func _run() -> void:
	await process_frame
	for ch in MUST:
		_seen[ch] = "the list in the test"
	var files := 0
	for dir: String in ["res://data", "res://data/depot6"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json"):
				_collect(JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + f)), f)
				files += 1
	_seen.erase("\n")
	_sheet("body", PixelFont.body(), 1)
	_sheet("heading", PixelFont.heading(), 2)
	_line_endings()
	_twins()
	await _caption()
	if not _failed:
		print("  %d characters from %d data files and the list, %d on the sheet" % [_seen.size(), files, PixelFont.ORDER.length()])
		print("PIXEL FONT OK")
	quit(1 if _failed else 0)

func _collect(v: Variant, file: String) -> void:
	if v is String:
		for ch: String in v:
			if not _seen.has(ch):
				_seen[ch] = file
	elif v is Array:
		for e: Variant in v:
			_collect(e, file)
	elif v is Dictionary:
		for e: Variant in v.values():
			_collect(e, file)

func _sheet(id: String, f: FontFile, s: int) -> void:
	var baked := Image.load_from_file(ProjectSettings.globalize_path(PixelFont.DIR + "typewriter_%s.png" % id))
	var fresh := Art.paint(s)
	if baked == null or baked.get_size() != fresh.get_size():
		return _fail("typewriter_%s.png is missing or another size: run tools/bake_pixel_font.gd" % id)
	baked.convert(Image.FORMAT_LA8)
	if baked.get_data() != fresh.get_data():
		_fail("typewriter_%s.png is not what the painter paints: run tools/bake_pixel_font.gd" % id)
	for ch: String in _seen:
		var code := ch.unicode_at(0)
		if not f.has_char(code):
			_fail("%s has no '%s' (U+%04X, from %s)" % [id, ch, code, _seen[ch]])
			continue
		for k in [1, 2, 3]:
			var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelFont.size_of(f, k)).x
			if w != PixelFont.ADVANCE * s * k:
				_fail("%s '%s' is %f wide at x%d" % [id, ch, w, k])
		if ch != " " and not _inked(baked, ch, s):
			_fail("%s '%s' is an empty picture" % [id, ch])

func _cell(img: Image, ch: String, s: int) -> Image:
	var i := PixelFont.ORDER.find(ch)
	return img.get_region(Rect2i(Vector2i(i % PixelFont.COLUMNS, i / PixelFont.COLUMNS) * PixelFont.CELL * s, PixelFont.CELL * s))

func _inked(img: Image, ch: String, s: int) -> bool:
	return _cell(img, ch, s).get_used_rect().has_area()

# The glyph source must read the same from a Windows (CRLF) checkout as from a Linux one (#711).
func _line_endings() -> void:
	var lf: String = Art.Glyphs.ART.replace("\r", "")
	var want := Art.parse(lf)
	if want.is_empty() or Art.parse(lf.replace("\n", "\r\n")) != want:
		_fail("a CRLF copy of the glyph source gives other glyphs than the LF one")

# A Polish letter must not look like its plain one, nor ź like ż.
func _twins() -> void:
	var art := Art.parse()
	for p: String in ["ąa", "ćc", "ęe", "łl", "ńn", "óo", "śs", "źz", "żz", "źż", "ĄA", "ĆC", "ĘE", "ŁL", "ŃN", "ÓO", "ŚS", "ŹZ", "ŻZ", "ŹŻ"]:
		if Art.letter(p[0], art) == Art.letter(p[1], art):
			_fail("'%s' and '%s' are the same picture" % [p[0], p[1]])

func _caption() -> void:
	var menu := root.get_node("Menu")
	menu.call("open_title")
	await process_frame
	var s: Control = menu.get("_stair")
	s.set_off({"newGame": String(menu.get("_cfg")["texts"]["guestNoNew"])})
	s.focus("newGame")
	# Picture heights of a 720, 1080, 1440 window and of 1080 with the retro look off; the last is a squarer window
	for v: Vector2i in [Vector2i(768, 432), Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(576, 432)]:
		s.vp.size = v
		var k: int = s.caption_scale(v.y)
		var bottom := 0.0
		for n: String in ["_cap", "_why"]:
			var l: Label = s.get(n)
			var f := l.get_theme_font("font") as FontFile
			if f != (PixelFont.heading() if n == "_cap" else PixelFont.body()):
				_fail("%s is not in the typewriter font" % n)
				continue
			l.add_theme_font_size_override("font_size", PixelFont.size_of(f, k))
			l.text = ""
		s.focus("")
		s.focus("newGame")
		for n: String in ["_cap", "_why"]:
			var l: Label = s.get(n)
			var box := Rect2(l.position, l.size)
			var need := l.get_line_count() * l.get_line_height()
			if l.text == "" or l.size.y < need or l.get_visible_line_count() != l.get_line_count():
				_fail("%s shows %d of %d lines (%.0f px high, needs %d)" % [n, l.get_visible_line_count(), l.get_line_count(), l.size.y, need])
			if l.position != l.position.round():
				_fail("%s sits on %s, not on whole pixels" % [n, str(l.position)])
			if not Rect2(Vector2.ZERO, Vector2(v)).encloses(box) or box.position.y < bottom:
				_fail("%s at %s is off the picture %s or over the other line" % [n, str(box), str(v)])
			bottom = box.end.y
		print("  picture %s: letters x%d, the long reason in %d line(s)" % [str(v), k, s.get("_why").get_line_count()])
	menu.call("_close")
