# Raggedy UI pieces any screen can reuse (torn paper, tape label, tape-measure bar).
# Thin wrappers over menu_art.gd / menu_sheet.gd for the pieces not yet moved into the world (#655).
# Look rules: docs/MOODBOARD.md "Menus", docs/PROP_STYLE_LESSONS.md "Rules for our own props and UI".
class_name RaggedUI
extends RefCounted

const MenuArt := preload("res://scripts/menu_art.gd")
const MenuSheet := preload("res://scripts/menu_sheet.gd")

# A sheet of torn paper with two bits of tape; put content inside it, it sizes itself to the content.
static func paper_sheet(seed := 1) -> PanelContainer:
	var s := PanelContainer.new()
	s.set_script(MenuSheet)
	s.rnd_seed = seed
	return s

# Text on a strip of masking tape (dark marker ink).
static func tape_label(text: String, seed := 1, font_size := 18, font: Font = null) -> Control:
	var f: Font = font if font != null else preload("res://scripts/pixel_font.gd").body()
	var tw := int(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var art := MenuArt.scrap("tape", tw + 28, font_size + 18, seed)
	var tr := TextureRect.new()
	tr.texture = art["tex"]
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Palette.FOG_CELLAR)
	l.position = Vector2(14, 8)
	tr.add_child(l)
	tr.custom_minimum_size = (art["tex"] as ImageTexture).get_size()
	return tr

# Progress bar as a yellowed tape measure with a red marker at value 0..1.
static func tape_measure_bar(value: float, w := 340, h := 22, seed := 1) -> Control:
	var track := TextureRect.new()
	track.texture = MenuArt.tape_measure(w, h, seed)
	track.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	track.custom_minimum_size = Vector2(w, h)
	var mark := TextureRect.new()
	mark.texture = MenuArt.slider_mark(h + 10, seed)
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.position = Vector2(clampf(value, 0.0, 1.0) * (w - mark.texture.get_width()), -5.0)
	track.add_child(mark)
	return track
