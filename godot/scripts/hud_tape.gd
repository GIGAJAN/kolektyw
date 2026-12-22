# A text on a strip of masking tape, in marker ink (cellar clock, cuffs hint, multiplayer waiting screen).
# The tape texture is cached per size, so changing the text every second does not redraw anything.
class_name HudTape
extends RefCounted

const MenuArt := preload("res://scripts/menu_art.gd")
static var _cache := {}
static var _marker: SystemFont

# A system handwriting stack, so the ink looks written with a marker. Not pixel_font.gd yet: the callers use sizes 14-40
# on the full-size canvas, the game's font only draws 17 / 34 (follow-up to #690).
static func marker_font() -> Font:
	if _marker == null:
		_marker = SystemFont.new()
		_marker.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
		_marker.font_weight = 700
	return _marker

# Returns the tape (TextureRect); its only child is the Label (use label_of). align: "left"/"center"/"right".
static func make(font_size := 22, seed := 1, font: Font = null, align := "center", tilt := 0.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_meta("fs", font_size)
	tr.set_meta("seed", seed)
	tr.set_meta("align", align)
	tr.rotation = tilt
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font if font != null else marker_font())
	l.add_theme_font_size_override("font_size", font_size)
	l.position = Vector2(14, 8)
	tr.add_child(l)
	return tr

static func label_of(tape: Control) -> Label:
	return tape.get_child(0) as Label

# Sets text and ink colour; resizes the tape only when the text width changed (texture comes from the cache).
static func set_text(tape: TextureRect, text: String, ink: Color) -> void:
	var l := label_of(tape)
	l.text = text
	l.add_theme_color_override("font_color", ink)
	var fs: int = tape.get_meta("fs")
	var f: Font = l.get_theme_font("font")
	var w := int(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 8.0 + 1.0) * 8 + 28  # steps of 8: few textures
	var key := "%d_%d_%d" % [w, fs, tape.get_meta("seed")]
	if not _cache.has(key):
		_cache[key] = MenuArt.scrap("tape", w, fs + 18, tape.get_meta("seed"))["tex"]
	var tex: ImageTexture = _cache[key]
	if tape.texture == tex:
		return
	tape.texture = tex
	var sz := tex.get_size()
	tape.custom_minimum_size = sz
	tape.size = sz
	tape.pivot_offset = sz * 0.5
	# Keep the chosen edge fixed when the width changes (anchors are set by the caller).
	match String(tape.get_meta("align")):
		"center":
			tape.offset_left = -sz.x * 0.5
			tape.offset_right = sz.x * 0.5
		"right":
			var edge: float = tape.get_meta("edge", -24.0)  # distance of the right edge from the screen edge
			tape.offset_right = edge
			tape.offset_left = edge - sz.x
