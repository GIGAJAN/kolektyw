# Words on the painted labels of a world_screen.gd (#671): the game's font on whole pixels of the small picture, in dark ink,
# so the light that falls on the label under it does the rest. Each text takes the biggest whole step that fits its label.
extends Node

const PixelFont := preload("res://scripts/pixel_font.gd")

var _plates := {}  # id -> what stands there: text and, if given, ink, hug, tail (see world_screen.gd)
var _labels := {}  # id -> Label
var _tails := {}   # id -> Label at the right end of the same line

func write(plates: Array) -> void:
	clear()
	for p: Dictionary in plates:
		var id: String = p["id"]
		_plates[id] = p.duplicate()
		_labels[id] = _label()
		if p.has("tail"):
			_tails[id] = _label()
		_colour(id)

func _label() -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", PixelFont.body())
	l.add_theme_constant_override("line_spacing", 0)
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(l)
	return l

func _colour(id: String) -> void:
	var ink: Color = _plates[id].get("ink", Palette.NEAR_BLACK)
	_labels[id].add_theme_color_override("font_color", ink)
	if _tails.has(id):
		_tails[id].add_theme_color_override("font_color", _plates[id].get("tail_ink", ink))

func clear() -> void:
	for l: Label in _labels.values() + _tails.values():
		l.queue_free()
	_plates = {}
	_labels = {}
	_tails = {}

# New words on a label; call place() after it.
func say(id: String, more: Dictionary) -> void:
	_plates[id].merge(more, true)
	_colour(id)

# `r` = the label's place on the picture, in its pixels.
func place(id: String, r: Rect2, shown: bool) -> void:
	var l: Label = _labels[id]
	l.visible = shown
	var hug: Vector2 = _plates[id].get("hug", Vector2(0.5, 0.5))  # 0 = left / top, 1 = right / bottom
	var tail: Label = _tails.get(id)
	var f := PixelFont.body()
	var size := Vector2.ZERO
	for grow: int in [4, 3, 2, 1]:
		var px := PixelFont.size_of(f, grow)
		if tail != null:
			l.text = leader(_plates[id]["text"], _plates[id]["tail"], int(r.size.x / (PixelFont.ADVANCE * grow)))
			tail.text = _plates[id]["tail"]
			tail.add_theme_font_size_override("font_size", px)
			size = Vector2((l.text + tail.text).length() * PixelFont.ADVANCE * grow, f.get_height(px))
		else:
			l.text = wrap_words(_plates[id]["text"], int((r.size.x - 5.0) / (PixelFont.ADVANCE * grow)))
			size = f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		l.add_theme_font_size_override("font_size", px)
		if size.x <= r.size.x and maxf(size.y, f.get_height(px) * int(_plates[id].get("lines", 1))) <= r.size.y:
			break
	l.position = (r.position + (r.size - size) * hug).round()
	l.size = size
	if tail != null:
		tail.visible = shown
		var wide := float(tail.text.length()) / maxi(1, (l.text + tail.text).length()) * size.x
		tail.position = l.position + Vector2(size.x - wide, 0.0)
		tail.size = Vector2(wide, size.y)
		l.size.x = size.x - wide

# "Do przodu ........ ": the first part of a typed line of `letters` letters; its tail follows it. Too long: cut with a dot.
static func leader(text: String, tail: String, letters: int) -> String:
	var room := letters - tail.length() - 1
	if text.length() > room:
		return text.left(maxi(1, room - 1)) + ". "
	return text + ("" if text.length() == room else " " + ".".repeat(room - text.length() - 1)) + " "

# Lines of about the same length, never "a long line / one word".
static func wrap_words(text: String, letters: int) -> String:
	var best := _wrap(text, letters)
	for tighter in range(letters - 1, 3, -1):
		var other := _wrap(text, tighter)
		if other.count("\n") > best.count("\n") or Array(other.split("\n")).any(func(l: String) -> bool: return l.length() > tighter):
			break
		best = other
	return best

static func _wrap(text: String, letters: int) -> String:
	var out := ""
	var line := 0
	for w in text.split(" "):
		if line > 0 and line + 1 + w.length() > letters:
			out += "\n"
			line = 0
		elif line > 0:
			out += " "
			line += 1
		out += w
		line += w.length()
	return out
