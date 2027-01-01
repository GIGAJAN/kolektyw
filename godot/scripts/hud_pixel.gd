# A HUD layer drawn in the same fat pixels as the 3D picture (#677): one unit here = one pixel of the small picture retro_pass.gd
# makes (or of the window when "Styl retro" is off, then two or more, so the letters keep their size). Everything a raid keeps on
# the screen stands on such a layer: prompts, exit markers, the bag, the bars, notes, the trip card.
# Use: extend it (or HudPixel.new()), put children on WHOLE units inside `pic`, and place them again in _lay_out().
# Words: words() makes a label in the game's own font (pixel_font.gd) with its hard dark edge, like world_caption.gd.
# No small viewport as in world_caption.gd: the layer is only scaled, so five of these cost nothing extra.
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const WorldInk := preload("res://scripts/world_ink.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")

const PIXEL_EVERY := 460.0  # one more picture pixel per letter dot for every so many rows (720 rows and up: 2)

var pic := Vector2i(768, 432)   # the size of the screen in units
var _fitted_for := []

func _enter_tree() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # things are placed per drawn frame (#701)
	if not get_tree().process_frame.is_connected(_watch):
		get_tree().process_frame.connect(_watch)
	fit(Vector2(get_window().size), _retro())

func _exit_tree() -> void:
	get_tree().process_frame.disconnect(_watch)

# The window or the "Styl retro" setting changed (the setting has no signal; the check is two comparisons a frame).
func _watch() -> void:
	# A place swapped during this very signal (launch with a save, places.gd _start): Godot already has its list of whom
	# to call, so a layer that has just left the tree is called once more, after _exit_tree unhooked it (#1214).
	if not is_inside_tree():
		return
	var now := [Vector2(get_window().size), _retro()]
	if now != _fitted_for:
		fit(now[0], now[1])
		_lay_out()

static func _retro() -> bool:
	return bool(Engine.get_meta("retro_on", true))

func fit(win: Vector2, retro: bool) -> void:
	_fitted_for = [win, retro]
	pic = picture(win, retro)
	scale = win / Vector2(pic) if win.y >= 2.0 else Vector2.ONE

static func picture(win: Vector2, retro: bool) -> Vector2i:
	if win.y < 2.0:
		return Vector2i(768, 432)
	var h := RetroPass.small_height(win.y, GameData.load_data("retro")["RETRO"]) if retro else int(win.y)
	var k := maxi(1, roundi(h / PIXEL_EVERY))
	return Vector2i(maxi(1, roundi(win.x * h / win.y / k)), maxi(1, roundi(float(h) / k)))

# Override: put the children where they belong in `pic`.
func _lay_out() -> void:
	pass

# Screen pixels -> whole units (positions that are given on the screen: margins, points in the world).
func units(screen: Vector2) -> Vector2:
	return (screen / scale).round()

func words(ink: Color, heading := false) -> Label:
	var l := Label.new()
	var font := PixelFont.heading() if heading else PixelFont.body()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", PixelFont.size_of(font, 1))
	l.add_theme_color_override("font_color", ink)
	l.add_theme_color_override("font_outline_color", Palette.NEAR_BLACK)
	l.add_theme_constant_override("outline_size", 1)  # the font brings its own drawn outline
	l.add_theme_constant_override("line_spacing", 0)
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

# Writes `text` and stands the label with its top at y; side: -1 left edge at x, 0 middle at x, 1 right edge at x.
# `broken`: a long text (a note) goes into as many lines as the picture needs.
func put(l: Label, text: String, x: float, y: float, side := 0, broken := false) -> void:
	var font := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var letter := font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var fits := int(pic.x * 0.94 / letter)
	l.text = text if not broken or text.length() <= fits else WorldInk.wrap_words(text, fits)
	var longest := 0
	for line in l.text.split("\n"):
		longest = maxi(longest, line.length())
	l.size = Vector2(longest * letter, l.text.count("\n") * font.get_height(fs) + font.get_height(fs))
	l.position = Vector2(x - l.size.x * (side + 1) * 0.5, y).floor()
