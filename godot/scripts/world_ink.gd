# Words on the painted labels of a world_screen.gd (#671): the game's font on whole pixels of the small picture, in dark ink,
# so the light that falls on the label under it does the rest. Each text takes the biggest whole step that fits its label.
extends Node

const PixelFont := preload("res://scripts/pixel_font.gd")

var _labels := {}  # id -> Label
var _words := {}   # id -> the text before it was broken into lines

func write(controls: Array) -> void:
	clear()
	for c: Dictionary in controls:
		if not c.has("plate"):
			continue
		var l := Label.new()
		l.add_theme_font_override("font", PixelFont.body())
		l.add_theme_color_override("font_color", Palette.NEAR_BLACK)
		l.add_theme_constant_override("line_spacing", 0)
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(l)
		_labels[c["id"]] = l
		_words[c["id"]] = String(c["plate"]["text"])

func clear() -> void:
	for l: Label in _labels.values():
		l.queue_free()
	_labels = {}

# `r` = the label's place on the picture, in its pixels.
func place(id: String, r: Rect2, shown: bool) -> void:
	var l: Label = _labels[id]
	l.visible = shown
	var f := PixelFont.body()
	var size := Vector2.ZERO
	for grow: int in [4, 3, 2, 1]:
		var px := PixelFont.size_of(f, grow)
		l.text = wrap_words(_words[id], int((r.size.x - 5.0) / (PixelFont.ADVANCE * grow)))
		size = f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		l.add_theme_font_size_override("font_size", px)
		if size.x <= r.size.x and size.y <= r.size.y:
			break
	l.size = size
	l.position = (r.get_center() - size * 0.5).round()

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
